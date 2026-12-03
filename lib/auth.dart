// Autenticacion con Firebase Auth y roles: socio, recepcionista, admin.

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite/sqflite.dart';

import 'bd.dart';
import 'semilla.dart';

enum Rol { admin, recepcionista, socio }

/// Clave compartida para el acceso de socios.
const claveSocios = '123456';

class Perfil {
  final String uid;
  final String correo;
  final String nombre;
  final Rol rol;

  /// Id del socio en la base local. Solo existe cuando [rol] es [Rol.socio].
  final int? socioId;

  const Perfil({
    required this.uid,
    required this.correo,
    required this.nombre,
    required this.rol,
    this.socioId,
  });

  bool get esAdmin => rol == Rol.admin;
  bool get esEquipo => rol == Rol.admin || rol == Rol.recepcionista;
  bool get esSocio => rol == Rol.socio;

  String get rolTexto => switch (rol) {
        Rol.admin => 'Administrador',
        Rol.recepcionista => 'Recepcionista',
        Rol.socio => 'Socio',
      };

  factory Perfil.desde(Map<String, Object?> d, String uid) {
    final r = '${d['rol'] ?? 'recepcionista'}'.trim().toLowerCase();
    return Perfil(
      uid: uid,
      correo: '${d['correo'] ?? ''}',
      nombre: '${d['nombre'] ?? d['correo'] ?? 'Usuario'}',
      rol: r == 'admin' ? Rol.admin : Rol.recepcionista,
    );
  }

  factory Perfil.socio(int id, String nombre) => Perfil(
        uid: 'socio:$id',
        correo: '',
        nombre: nombre,
        rol: Rol.socio,
        socioId: id,
      );
}

class Autenticacion {
  Autenticacion._();

  static const _sesionSocio = 'gimnasio.sesion_socio';
  static const _nombreSocio = 'gimnasio.sesion_nombre';

  static final cambios = ValueNotifier<Perfil?>(null);
  static final cargando = ValueNotifier<bool>(true);
  static final error = ValueNotifier<String?>(null);
  static bool _escuchando = false;

  static FirebaseAuth get _auth => FirebaseAuth.instance;
  static CollectionReference<Map<String, dynamic>> get _usuarios =>
      FirebaseFirestore.instance.collection('usuarios');

  static Future<void> iniciar() async {
    if (_escuchando) return;
    _escuchando = true;
    await _restaurarSesionSocio();
    _auth.authStateChanges().listen(
      (user) async {
        if (user == null) {
          // Cerrar sesión siempre vuelve al login. La sesión de socio solo se
          // recupera al abrir la app, no al salir de una cuenta de admin.
          cambios.value = null;
          cargando.value = false;
          return;
        }
        cargando.value = true;
        try {
          // Si antes hubo un socio en este dispositivo, se borra esa sesión
          // para que al cerrar la sesión del admin no reaparezca el socio.
          await _borrarSesionSocio();
          cambios.value = await _perfil(user);
          error.value = null;
        } catch (e) {
          error.value = 'No se pudo leer tu perfil: $e';
          await _auth.signOut();
        } finally {
          cargando.value = false;
        }
      },
      onError: (Object e) {
        error.value = 'Error de autenticación: $e';
        cargando.value = false;
      },
    );
  }

  static Future<void> _borrarSesionSocio() async {
    try {
      final prefs = SharedPreferencesAsync();
      await prefs.remove(_sesionSocio);
      await prefs.remove(_nombreSocio);
    } catch (_) {
      // Preferencias no disponibles: no hay sesión que borrar.
    }
  }

  static Future<void> _restaurarSesionSocio() async {
    try {
      final prefs = SharedPreferencesAsync();
      final id = await prefs.getInt(_sesionSocio);
      if (id == null) return;
      final nombre = await prefs.getString(_nombreSocio) ?? 'Socio';
      cambios.value = Perfil.socio(id, nombre);
    } catch (_) {
      // Sin preferencias no hay sesión recordada: se muestra el login.
    }
  }

  static Future<Perfil> _perfil(User user) async {
    final ref = _usuarios.doc(user.uid);
    final doc = await ref.get();
    if (doc.exists) return Perfil.desde(doc.data() ?? const {}, user.uid);

    // Perfil nuevo: siempre recepcionista. El administrador se crea en la
    // consola para que cualquiera no pueda darse permisos a sí mismo.
    final datos = <String, Object?>{
      'correo': user.email ?? '',
      'nombre': user.displayName ?? (user.email ?? 'Usuario').split('@').first,
      'rol': 'recepcionista',
      'alta': FieldValue.serverTimestamp(),
    };
    await ref.set(datos);
    return Perfil.desde(datos, user.uid);
  }

  static Future<String?> entrar(String correo, String clave) async {
    try {
      error.value = null;
      await _auth.signInWithEmailAndPassword(
          email: correo.trim(), password: clave);
      return null;
    } on FirebaseAuthException catch (e) {
      final texto = switch (e.code) {
        'invalid-email' => 'El correo no es válido.',
        'user-disabled' => 'Este usuario está desactivado.',
        'user-not-found' => 'No existe un usuario con ese correo.',
        'wrong-password' => 'Contraseña incorrecta.',
        'invalid-credential' => 'Correo o contraseña incorrectos.',
        'operation-not-allowed' =>
          'Activa Correo/Contraseña en Firebase Authentication.',
        'too-many-requests' => 'Muchos intentos. Espera un momento.',
        'network-request-failed' => 'Sin conexión. Revisa tu internet.',
        _ => 'No se pudo iniciar sesión (${e.code}).',
      };
      error.value = texto;
      return texto;
    } catch (e) {
      error.value = 'No se pudo iniciar sesión: $e';
      return error.value;
    }
  }

  /// Cuentas demo del login: si el usuario aún no existe en Firebase se crea
  /// (queda como recepcionista; el admin real se marca en la consola).
  static Future<String?> entrarDemo(String correo, String clave) async {
    final primero = await entrar(correo, clave);
    if (primero == null) return null;
    final faltaUsuario = primero.contains('incorrectos') ||
        primero.contains('No existe un usuario');
    if (!faltaUsuario) return primero;
    try {
      error.value = null;
      await _auth.createUserWithEmailAndPassword(
          email: correo.trim(), password: clave);
      return null;
    } on FirebaseAuthException catch (e) {
      final texto = e.code == 'email-already-in-use'
          ? 'Contraseña incorrecta para esa cuenta.'
          : 'No se pudo crear la cuenta demo (${e.code}).';
      error.value = texto;
      return texto;
    } catch (e) {
      error.value = 'No se pudo iniciar sesión: $e';
      return error.value;
    }
  }

  static Future<void> _sembrarSiVacio(Database db) async {
    final cantidad = Sqflite.firstIntValue(
            await db.rawQuery('SELECT COUNT(*) FROM socios')) ??
        0;
    if (cantidad > 0) return;
    final datos = datosSemilla();
    for (final tabla in [
      'membresias',
      'ejercicios',
      'entrenadores',
      'clases',
      'socios',
      'socio_membresias',
    ]) {
      for (final fila in datos[tabla] ?? const <Map<String, Object?>>[]) {
        await db.insert(tabla, fila,
            conflictAlgorithm: ConflictAlgorithm.replace);
      }
    }
  }

  static String _sinAcentos(String t) {
    const de = 'áàäâéèëêíìïîóòöôúùüûñÁÀÄÂÉÈËÊÍÌÏÎÓÒÖÔÚÙÜÛÑ';
    const a = 'aaaaeeeeiiiioooouuuunAAAAEEEEIIIIOOOOUUUUN';
    final sb = StringBuffer();
    for (final c in t.trim().toLowerCase().split('')) {
      final i = de.indexOf(c);
      sb.write(i >= 0 ? a[i].toLowerCase() : c);
    }
    return sb.toString().replaceAll(RegExp(r'\s+'), ' ');
  }

  /// Verifica la clave y guarda la sesión local del socio.
  static Future<String?> entrarSocio(String nombre, String clave) async {
    error.value = null;
    final n = nombre.trim();
    if (n.isEmpty) {
      error.value = 'Escribe tu nombre para entrar.';
      return error.value;
    }
    if (clave != claveSocios) {
      error.value = 'La contraseña de socios no es correcta.';
      return error.value;
    }
    try {
      final db = await BD.instancia.db;
      await _sembrarSiVacio(db);
      final todos = await db.rawQuery('SELECT id, nombre FROM socios');
      final buscado = _sinAcentos(n);
      final filas =
          todos.where((f) => _sinAcentos('${f['nombre']}') == buscado).toList();
      if (filas.isEmpty) {
        error.value = 'No hay un socio registrado con ese nombre.';
        return error.value;
      }
      final id = (filas.first['id'] as num).toInt();
      final perfil = Perfil.socio(id, '${filas.first['nombre']}');
      final prefs = SharedPreferencesAsync();
      await prefs.setInt(_sesionSocio, id);
      await prefs.setString(_nombreSocio, perfil.nombre);
      cambios.value = perfil;
      return null;
    } catch (e) {
      error.value = 'No se pudo iniciar sesión: $e';
      return error.value;
    }
  }

  static Future<void> salir() async {
    await _borrarSesionSocio();
    if (cambios.value?.esSocio ?? false) {
      cambios.value = null;
      return;
    }
    try {
      await _auth.signOut();
    } finally {
      // En web el stream de auth puede tardar; sacar al usuario de la UI
      // enseguida evita que el botón Cerrar sesión parezca no responder.
      cambios.value = null;
    }
  }

  static bool get esAdmin => cambios.value?.esAdmin ?? false;
  static bool get esEquipo => cambios.value?.esEquipo ?? false;
  static bool get esSocio => cambios.value?.esSocio ?? false;

  static Future<void> cambiarRol(String uid, Rol rol) async {
    if (!esAdmin) {
      throw StateError('Solo un administrador puede cambiar roles.');
    }
    await _usuarios.doc(uid).update({'rol': rol.name});
  }

  static Future<void> cambiarNombre(String uid, String nombre) async {
    await _usuarios.doc(uid).update({'nombre': nombre.trim()});
  }
}
