// Sincronizacion con Cloud Firestore en tiempo real.

import 'dart:async';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';
import 'package:sqflite/sqflite.dart';
import 'auth.dart';
import 'bd.dart';
import 'firebase_options.dart';
import 'semilla.dart';
import 'util.dart';

enum EstadoNube { conectando, enLinea, sinConexion, error }

/// Se lanza al borrar algo que todavía tiene registros que dependen de él.
class ErrorRelacionados implements Exception {
  const ErrorRelacionados();
}

/// Se lanza cuando una clase ya alcanzó su cupo para la semana.
class CupoLleno implements Exception {
  const CupoLleno();
}

class Nube {
  Nube._();

  static const tablas = [
    'socios',
    'entrenadores',
    'membresias',
    'socio_membresias',
    'ejercicios',
    'rutinas',
    'rutina_ejercicios',
    'clases',
    'asistencias',
    'pagos',
    'progreso',
    'clase_inscripciones',
  ];

  /// Sube cada vez que la base local cambió por una actualización de la nube.
  static final cambios = ValueNotifier<int>(0);
  static final estado = ValueNotifier<EstadoNube>(EstadoNube.conectando);
  static String? mensajeError;

  static late FirebaseFirestore _fs;
  static final _primeraCarga = <String>{};
  static Future<void> _cola = Future.value();
  static Timer? _avisar;
  static Timer? _sinConexion;
  static int _ultimoId = 0;

  static bool _iniciada = false;
  static bool _escuchando = false;
  static final _subs = <StreamSubscription<dynamic>>[];

  static Future<void> inicializarFirebase() async {
    if (_iniciada) return;
    _iniciada = true;
    try {
      await Firebase.initializeApp(
          options: DefaultFirebaseOptions.currentPlatform);
      _fs = FirebaseFirestore.instance;
      _fs.settings = const Settings(persistenceEnabled: true);
      await Autenticacion.iniciar();
    } catch (e) {
      _fallo(e);
    }
  }

  /// Empieza a escuchar las colecciones. Nunca lanza: si algo falla deja el
  /// motivo en [mensajeError] y la app abre igual con los datos locales.
  static Future<void> iniciar() async {
    // al personal, así que para ellos no se abren escuchas ni se siembra demo.
    if (_escuchando ||
        Autenticacion.cambios.value == null ||
        Autenticacion.esSocio) {
      return;
    }
    _escuchando = true;
    try {
      _vigilarConexion();
      for (final t in tablas) {
        _escuchar(t);
      }
      // Solo el admin puede escribir la semilla; un recepcionista solo lee.
      if (Autenticacion.esAdmin) {
        unawaited(_sembrar());
      }
    } catch (e) {
      _fallo(e);
    }
  }

  /// Al cerrar sesión se cortan las escuchas para no pedir datos protegidos.
  static void detener() {
    if (!_escuchando) return;
    for (final s in _subs) {
      s.cancel();
    }
    _subs.clear();
    _sinConexion?.cancel();
    _avisar?.cancel();
    _escuchando = false;
    estado.value = EstadoNube.conectando;
  }

  // ---------------------------------------------------------------- lectura

  static void _fallo(Object e) {
    estado.value = EstadoNube.error;
    if (e is FirebaseException && e.code == 'permission-denied') {
      mensajeError = 'Las reglas de Firestore no permiten el acceso. '
          'Publica firestore.rules en la consola de Firebase.';
    } else if (e is UnsupportedError) {
      mensajeError = 'Nube sin configurar: ejecuta flutterfire configure.';
    } else {
      mensajeError =
          'Error de Firebase: ${e is FirebaseException ? e.code : e}';
    }
  }

  static void _vigilarConexion() {
    _subs.add(_fs
        .collection('meta')
        .doc('semilla')
        .snapshots(includeMetadataChanges: true)
        .listen((d) {
      _sinConexion?.cancel();
      if (!d.metadata.isFromCache) {
        estado.value = EstadoNube.enLinea;
      } else {
        // Al abrir, el primer dato siempre sale de la caché; solo se avisa
        // de que no hay conexión si el servidor no responde en unos segundos.
        estado.value = EstadoNube.conectando;
        _sinConexion = Timer(const Duration(seconds: 5), () {
          if (estado.value == EstadoNube.conectando) {
            estado.value = EstadoNube.sinConexion;
          }
        });
      }
    }, onError: _fallo));
  }

  static void _escuchar(String tabla) {
    _subs.add(_fs.collection(tabla).snapshots().listen(
      (snap) {
        // Una sola cola: los cambios se aplican en el orden en que llegan.
        _cola = _cola.then((_) => _aplicar(tabla, snap)).catchError(_fallo);
      },
      onError: _fallo,
    ));
  }

  static Future<void> _aplicar(
      String tabla, QuerySnapshot<Map<String, dynamic>> snap) async {
    final db = await BD.instancia.db;
    final columnas = columnasTabla[tabla]!;
    // La primera vez se reemplaza toda la tabla (por si algo se borró mientras
    // la app estaba cerrada); después solo se aplican los cambios.
    final completa = !_primeraCarga.contains(tabla);

    Map<String, Object?> fila(int id, Map<String, dynamic> datos) {
      return {
        'id': id,
        for (final c in columnas) c: datos[c],
      };
    }

    await db.transaction((txn) async {
      final b = txn.batch();
      final idsNumericos = <int>{
        for (final d in snap.docs)
          if (int.tryParse(d.id) != null) int.parse(d.id),
      };
      if (completa) {
        final idsDocumentos = {for (final d in snap.docs) d.id};
        final mapeados = await txn.query(
          'nube_ids',
          columns: ['firestore_id'],
          where: 'tabla = ?',
          whereArgs: [tabla],
        );
        for (final m in mapeados) {
          final firestoreId = m['firestore_id'] as String;
          if (!idsDocumentos.contains(firestoreId)) {
            await txn.delete(
              'nube_ids',
              where: 'tabla = ? AND firestore_id = ?',
              whereArgs: [tabla, firestoreId],
            );
          }
        }
        b.delete(tabla);
        for (final d in snap.docs) {
          final id = await _idLocal(
            txn,
            tabla,
            d,
            idsNumericos: idsNumericos,
            reemplazaTabla: true,
          );
          b.insert(tabla, fila(id, d.data()));
        }
      } else {
        for (final c in snap.docChanges) {
          if (c.type == DocumentChangeType.removed) {
            final id = await _idLocalExistente(txn, tabla, c.doc);
            if (id != null) {
              b.delete(tabla, where: 'id = ?', whereArgs: [id]);
            }
            await txn.delete(
              'nube_ids',
              where: 'tabla = ? AND firestore_id = ?',
              whereArgs: [tabla, c.doc.id],
            );
          } else {
            final id = await _idLocal(
              txn,
              tabla,
              c.doc,
              idsNumericos: idsNumericos,
              reemplazaTabla: false,
            );
            b.insert(tabla, fila(id, c.doc.data() ?? const {}),
                conflictAlgorithm: ConflictAlgorithm.replace);
          }
        }
      }
      await b.commit(noResult: true);
    });
    _primeraCarga.add(tabla);

    // Varias colecciones llegan juntas al abrir: se avisa una sola vez.
    _avisar?.cancel();
    _avisar = Timer(const Duration(milliseconds: 120), () => cambios.value++);
  }

  static Future<int?> _idLocalExistente(
    DatabaseExecutor txn,
    String tabla,
    DocumentSnapshot<Map<String, dynamic>> doc,
  ) async {
    final directo = int.tryParse(doc.id);
    if (directo != null) return directo;
    final mapeo = await txn.query(
      'nube_ids',
      columns: ['local_id'],
      where: 'tabla = ? AND firestore_id = ?',
      whereArgs: [tabla, doc.id],
      limit: 1,
    );
    if (mapeo.isNotEmpty) return (mapeo.first['local_id'] as num).toInt();
    final id = doc.data()?['id'];
    if (id is num) return id.toInt();
    return int.tryParse('$id');
  }

  static Future<int> _idLocal(
    DatabaseExecutor txn,
    String tabla,
    DocumentSnapshot<Map<String, dynamic>> doc, {
    required Set<int> idsNumericos,
    required bool reemplazaTabla,
  }) async {
    final directo = int.tryParse(doc.id);
    if (directo != null) return directo;

    final mapeo = await txn.query(
      'nube_ids',
      columns: ['local_id'],
      where: 'tabla = ? AND firestore_id = ?',
      whereArgs: [tabla, doc.id],
      limit: 1,
    );
    final idMapeado =
        mapeo.isEmpty ? null : (mapeo.first['local_id'] as num).toInt();

    Future<bool> ocupado(int id) async {
      if (idsNumericos.contains(id)) return true;
      final otroMapeo = await txn.query(
        'nube_ids',
        columns: ['firestore_id'],
        where: 'tabla = ? AND local_id = ? AND firestore_id != ?',
        whereArgs: [tabla, id, doc.id],
        limit: 1,
      );
      if (otroMapeo.isNotEmpty) return true;
      if (reemplazaTabla) return false;
      return (await txn.query(
            tabla,
            columns: ['id'],
            where: 'id = ?',
            whereArgs: [id],
            limit: 1,
          ))
              .isNotEmpty &&
          id != idMapeado;
    }

    if (idMapeado != null && !await ocupado(idMapeado)) return idMapeado;

    final bruto = (doc.data() ?? const <String, dynamic>{})['id'];
    final sugerido = bruto is num ? bruto.toInt() : int.tryParse('$bruto');
    var id = sugerido;
    if (id == null || await ocupado(id)) {
      do {
        id = nuevoId();
      } while (await ocupado(id));
    }

    if (idMapeado == null) {
      await txn.insert('nube_ids', {
        'tabla': tabla,
        'firestore_id': doc.id,
        'local_id': id,
      });
    } else {
      await txn.update(
        'nube_ids',
        {'local_id': id},
        where: 'tabla = ? AND firestore_id = ?',
        whereArgs: [tabla, doc.id],
      );
    }
    return id;
  }

  // ------------------------------------------------------- primera subida

  static Future<void> _sembrar() async {
    try {
      final meta = _fs.collection('meta').doc('semilla');
      if ((await meta.get()).exists) return;

      var ocupada = false;
      for (final tabla in tablas) {
        if ((await _fs.collection(tabla).limit(1).get()).docs.isNotEmpty) {
          ocupada = true;
          break;
        }
      }
      if (ocupada) {
        await meta.set(
            {'origen': 'existente', 'fecha': FieldValue.serverTimestamp()});
        return;
      }

      final anterior = await BD.instancia.leerBaseAnterior();
      final datos = anterior ?? datosSemilla();

      final escrituras = <(String, Map<String, Object?>)>[
        for (final e in datos.entries)
          for (final fila in e.value) (e.key, fila),
      ];
      for (var i = 0; i < escrituras.length; i += 400) {
        final b = _fs.batch();
        for (final (tabla, fila) in escrituras.skip(i).take(400)) {
          final datosFila = Map<String, Object?>.from(fila)..remove('id');
          b.set(_fs.collection(tabla).doc('${fila['id']}'), datosFila);
        }
        await b.commit();
      }
      await meta.set({
        'origen': anterior != null ? 'base_local' : 'demo',
        'fecha': FieldValue.serverTimestamp(),
      });
    } catch (e) {
      _fallo(e);
    }
  }

  // ------------------------------------------------------------- escritura

  static int nuevoId() {
    final t = DateTime.now().microsecondsSinceEpoch;
    _ultimoId = t > _ultimoId ? t : _ultimoId + 1;
    return _ultimoId;
  }

  static Future<void> _esperar(Future<void> f) async {
    try {
      await f.timeout(const Duration(seconds: 3));
    } on TimeoutException {
      // Se enviará cuando vuelva la conexión.
    }
  }

  static Future<String> _idFirestore(String tabla, int id) async {
    final db = await BD.instancia.db;
    final filas = await db.query(
      'nube_ids',
      columns: ['firestore_id'],
      where: 'tabla = ? AND local_id = ?',
      whereArgs: [tabla, id],
      limit: 1,
    );
    return filas.isEmpty ? '$id' : filas.first['firestore_id'] as String;
  }

  static void _validarValores(String tabla, Map<String, Object?> valores) {
    final columnas = columnasTabla[tabla];
    if (columnas == null) {
      throw ArgumentError.value(tabla, 'tabla');
    }
    final desconocidas =
        valores.keys.where((c) => c != 'id' && !columnas.contains(c));
    if (desconocidas.isNotEmpty) {
      throw ArgumentError(
          'Columnas no válidas para $tabla: ${desconocidas.join(', ')}');
    }
  }

  static Future<void> _guardarLocal(
    String tabla,
    int id,
    Map<String, Object?> valores,
  ) async {
    _validarValores(tabla, valores);
    final datos = Map<String, Object?>.from(valores)..remove('id');
    final db = await BD.instancia.db;
    await db.transaction((txn) async {
      final existe = await txn.query(
        tabla,
        columns: ['id'],
        where: 'id = ?',
        whereArgs: [id],
        limit: 1,
      );
      if (existe.isEmpty) {
        await txn.insert(tabla, {'id': id, ...datos});
      } else if (datos.isNotEmpty) {
        await txn.update(tabla, datos, where: 'id = ?', whereArgs: [id]);
      }
    });
    cambios.value++;
  }

  /// Inserta (id == null) o actualiza una fila. Devuelve su id.
  static Future<int> guardar(String tabla, Map<String, Object?> valores,
      {int? id}) async {
    _validarValores(tabla, valores);
    final n = id ?? nuevoId();
    final datos = Map<String, Object?>.from(valores)..remove('id');
    final firestoreId = id == null ? '$n' : await _idFirestore(tabla, n);
    await _esperar(
      _fs
          .collection(tabla)
          .doc(firestoreId)
          .set(datos, SetOptions(merge: id != null)),
    );
    await _guardarLocal(tabla, n, datos);
    return n;
  }

  static Future<void> eliminar(String tabla, int id) async {
    if (!columnasTabla.containsKey(tabla)) {
      throw ArgumentError.value(tabla, 'tabla');
    }
    final db = await BD.instancia.db;
    final ops = <void Function(WriteBatch)>[];

    Future<DocumentReference<Map<String, dynamic>>> ref(
            String t, int i) async =>
        _fs.collection(t).doc(await _idFirestore(t, i));

    Future<List<int>> hijos(String t, String col) async => [
          for (final f in await db.query(t,
              columns: ['id'], where: '$col = ?', whereArgs: [id]))
            (f['id'] as num).toInt(),
        ];
    Future<void> borrar(String t, String col) async {
      for (final i in await hijos(t, col)) {
        final documento = await ref(t, i);
        ops.add((b) => b.delete(documento));
      }
    }

    Future<void> anular(String t, String col) async {
      for (final i in await hijos(t, col)) {
        final documento = await ref(t, i);
        ops.add((b) => b.update(documento, {col: null}));
      }
    }

    switch (tabla) {
      case 'socios':
        await borrar('socio_membresias', 'socio_id');
        await borrar('asistencias', 'socio_id');
        await borrar('pagos', 'socio_id');
        await borrar('progreso', 'socio_id');
        await borrar('clase_inscripciones', 'socio_id');
        await anular('rutinas', 'socio_id');
      case 'entrenadores':
        await anular('rutinas', 'entrenador_id');
        await anular('clases', 'entrenador_id');
      case 'membresias':
        if ((await hijos('socio_membresias', 'membresia_id')).isNotEmpty) {
          throw const ErrorRelacionados();
        }
        await anular('pagos', 'membresia_id');
      case 'ejercicios':
        await borrar('rutina_ejercicios', 'ejercicio_id');
      case 'rutinas':
        await borrar('rutina_ejercicios', 'rutina_id');
      case 'clases':
        await anular('asistencias', 'clase_id');
        await borrar('clase_inscripciones', 'clase_id');
    }
    final documento = await ref(tabla, id);
    ops.add((b) => b.delete(documento));

    for (var i = 0; i < ops.length; i += 400) {
      final b = _fs.batch();
      for (final op in ops.skip(i).take(400)) {
        op(b);
      }
      await _esperar(b.commit());
    }
    await _eliminarLocal(tabla, id);
  }

  static Future<void> _eliminarLocal(String tabla, int id) async {
    final db = await BD.instancia.db;
    await db.transaction((txn) async {
      Future<void> borrar(String t, String col) async {
        final filas = await txn.query(
          t,
          columns: ['id'],
          where: '$col = ?',
          whereArgs: [id],
        );
        for (final fila in filas) {
          final hijo = (fila['id'] as num).toInt();
          await txn.delete(t, where: 'id = ?', whereArgs: [hijo]);
          await txn.delete(
            'nube_ids',
            where: 'tabla = ? AND local_id = ?',
            whereArgs: [t, hijo],
          );
        }
      }

      Future<void> anular(String t, String col) async {
        await txn.update(t, {col: null}, where: '$col = ?', whereArgs: [id]);
      }

      switch (tabla) {
        case 'socios':
          await borrar('socio_membresias', 'socio_id');
          await borrar('asistencias', 'socio_id');
          await borrar('pagos', 'socio_id');
          await borrar('progreso', 'socio_id');
          await borrar('clase_inscripciones', 'socio_id');
          await anular('rutinas', 'socio_id');
        case 'entrenadores':
          await anular('rutinas', 'entrenador_id');
          await anular('clases', 'entrenador_id');
        case 'membresias':
          final relacionadas = await txn.query(
            'socio_membresias',
            columns: ['id'],
            where: 'membresia_id = ?',
            whereArgs: [id],
            limit: 1,
          );
          if (relacionadas.isNotEmpty) throw const ErrorRelacionados();
          await anular('pagos', 'membresia_id');
        case 'ejercicios':
          await borrar('rutina_ejercicios', 'ejercicio_id');
        case 'rutinas':
          await borrar('rutina_ejercicios', 'rutina_id');
        case 'clases':
          await anular('asistencias', 'clase_id');
          await borrar('clase_inscripciones', 'clase_id');
      }

      await txn.delete(tabla, where: 'id = ?', whereArgs: [id]);
      await txn.delete(
        'nube_ids',
        where: 'tabla = ? AND local_id = ?',
        whereArgs: [tabla, id],
      );
    });
    cambios.value++;
  }

  // ------------------------------------------------------------ cupo de clases

  static Future<void> inscribirClase({
    required int claseId,
    required int socioId,
    required int cupo,
  }) async {
    final semana = semanaDe(DateTime.now());
    final id = nuevoId();
    final contador = _fs.collection('cupos').doc('${claseId}_$semana');
    final valores = <String, Object?>{
      'clase_id': claseId,
      'socio_id': socioId,
      'semana': semana,
      'fecha': fmtFechaHora(DateTime.now()),
    };
    await _fs.runTransaction((txn) async {
      final actual = await txn.get(contador);
      final n = actual.exists ? (actual.data()!['count'] as num).toInt() : 0;
      if (n >= cupo) throw const CupoLleno();
      txn.set(contador, {
        'clase_id': claseId,
        'semana': semana,
        'count': n + 1,
      });
      txn.set(_fs.collection('clase_inscripciones').doc('$id'), valores);
    });
    await _guardarLocal('clase_inscripciones', id, valores);
  }

  static Future<void> desinscribirClase(
      int inscripcionId, int claseId, String semana) async {
    final contador = _fs.collection('cupos').doc('${claseId}_$semana');
    await _fs.runTransaction((txn) async {
      final actual = await txn.get(contador);
      final n = actual.exists ? (actual.data()!['count'] as num).toInt() : 0;
      if (n > 1) {
        txn.update(contador, {'count': n - 1});
      } else {
        txn.delete(contador);
      }
      txn.delete(_fs.collection('clase_inscripciones').doc('$inscripcionId'));
    });
    final db = await BD.instancia.db;
    await db.transaction((txn) async {
      await txn.delete(
        'clase_inscripciones',
        where: 'id = ?',
        whereArgs: [inscripcionId],
      );
      await txn.delete(
        'nube_ids',
        where: 'tabla = ? AND local_id = ?',
        whereArgs: ['clase_inscripciones', inscripcionId],
      );
    });
    cambios.value++;
  }
}
