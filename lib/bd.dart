// Base de datos local SQLite (espejo de Firestore).

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:path/path.dart';
import 'package:sqflite/sqflite.dart';
import 'bd_plataforma.dart';

const columnasTabla = <String, List<String>>{
  'socios': [
    'nombre',
    'telefono',
    'correo',
    'fecha_nacimiento',
    'alta',
    'foto',
    'qr_token',
    'objetivo',
    'altura_cm',
    'notas'
  ],
  'entrenadores': ['nombre', 'especialidad', 'telefono'],
  'membresias': ['nombre', 'duracion_dias', 'precio'],
  'socio_membresias': ['socio_id', 'membresia_id', 'inicio', 'fin'],
  'ejercicios': ['nombre', 'grupo_muscular'],
  'rutinas': ['nombre', 'objetivo', 'socio_id', 'entrenador_id'],
  'rutina_ejercicios': ['rutina_id', 'ejercicio_id', 'series', 'repeticiones'],
  'clases': ['nombre', 'entrenador_id', 'dia', 'hora', 'cupo'],
  'asistencias': [
    'socio_id',
    'clase_id',
    'fecha',
    'latitud',
    'longitud',
    'metodo'
  ],
  'pagos': ['socio_id', 'membresia_id', 'fecha', 'monto', 'metodo', 'nota'],
  'progreso': [
    'socio_id',
    'fecha',
    'peso',
    'cintura',
    'pecho',
    'brazo',
    'nota'
  ],
  'clase_inscripciones': ['clase_id', 'socio_id', 'fecha', 'semana'],
};

// genera la app (ver Nube.nuevoId) y las relaciones se mantienen en la nube.
const _tablas = [
  'CREATE TABLE socios(id INTEGER PRIMARY KEY, nombre TEXT, telefono TEXT, correo TEXT, fecha_nacimiento TEXT, alta TEXT, foto TEXT, qr_token TEXT, objetivo TEXT, altura_cm INTEGER, notas TEXT)',
  'CREATE TABLE entrenadores(id INTEGER PRIMARY KEY, nombre TEXT, especialidad TEXT, telefono TEXT)',
  'CREATE TABLE membresias(id INTEGER PRIMARY KEY, nombre TEXT, duracion_dias INTEGER, precio REAL)',
  'CREATE TABLE socio_membresias(id INTEGER PRIMARY KEY, socio_id INTEGER, membresia_id INTEGER, inicio TEXT, fin TEXT)',
  'CREATE TABLE ejercicios(id INTEGER PRIMARY KEY, nombre TEXT, grupo_muscular TEXT)',
  'CREATE TABLE rutinas(id INTEGER PRIMARY KEY, nombre TEXT, objetivo TEXT, socio_id INTEGER, entrenador_id INTEGER)',
  'CREATE TABLE rutina_ejercicios(id INTEGER PRIMARY KEY, rutina_id INTEGER, ejercicio_id INTEGER, series INTEGER, repeticiones INTEGER)',
  'CREATE TABLE clases(id INTEGER PRIMARY KEY, nombre TEXT, entrenador_id INTEGER, dia TEXT, hora TEXT, cupo INTEGER)',
  'CREATE TABLE asistencias(id INTEGER PRIMARY KEY, socio_id INTEGER, clase_id INTEGER, fecha TEXT, latitud REAL, longitud REAL, metodo TEXT)',
  'CREATE TABLE pagos(id INTEGER PRIMARY KEY, socio_id INTEGER, membresia_id INTEGER, fecha TEXT, monto REAL, metodo TEXT, nota TEXT)',
  'CREATE TABLE progreso(id INTEGER PRIMARY KEY, socio_id INTEGER, fecha TEXT, peso REAL, cintura REAL, pecho REAL, brazo REAL, nota TEXT)',
  'CREATE TABLE clase_inscripciones(id INTEGER PRIMARY KEY, clase_id INTEGER, socio_id INTEGER, fecha TEXT, semana TEXT)',
];

const _tablaIdsNube =
    'CREATE TABLE nube_ids(tabla TEXT NOT NULL, firestore_id TEXT NOT NULL, local_id INTEGER NOT NULL, PRIMARY KEY(tabla, firestore_id), UNIQUE(tabla, local_id))';

class BD {
  BD._();
  static final instancia = BD._();

  Future<Database>? _abriendo;

  Future<Database> get db => _abriendo ??= _abrir();

  Future<String> _ruta(String nombre) async =>
      // En web la ruta es solo el nombre lógico del archivo dentro de IndexedDB.
      kIsWeb ? nombre : join(await getDatabasesPath(), nombre);

  Future<Database> _abrir() async {
    configurarBaseDeDatos();
    return openDatabase(
      await _ruta('gimnasio_nube.db'),
      version: 5,
      onCreate: (d, _) async {
        for (final sql in _tablas) {
          await d.execute(sql);
        }
        await d.execute(_tablaIdsNube);
      },
      onUpgrade: (d, anterior, _) async {
        // v2: foto del socio (JPEG en base64).
        if (anterior < 2) {
          await d.execute('ALTER TABLE socios ADD COLUMN foto TEXT');
        }
        // v3: QR por socio, pagos, progreso e inscripciones a clases.
        if (anterior < 3) {
          await d.execute('ALTER TABLE socios ADD COLUMN qr_token TEXT');
          await d.execute(_tablas[_tablas.length - 3]);
          await d.execute(_tablas[_tablas.length - 2]);
          await d.execute(_tablas[_tablas.length - 1]);
        }
        // v4: objetivo, estatura y notas del socio; brazo en el progreso;
        // método con el que se registró cada entrada.
        if (anterior < 4) {
          await d.execute('ALTER TABLE socios ADD COLUMN objetivo TEXT');
          await d.execute('ALTER TABLE socios ADD COLUMN altura_cm INTEGER');
          await d.execute('ALTER TABLE socios ADD COLUMN notas TEXT');
          await d.execute('ALTER TABLE progreso ADD COLUMN brazo REAL');
          await d.execute('ALTER TABLE asistencias ADD COLUMN metodo TEXT');
        }
        if (anterior < 5) {
          await d.execute(_tablaIdsNube);
        }
      },
    );
  }

  Future<Map<String, List<Map<String, Object?>>>?> leerBaseAnterior() async {
    try {
      configurarBaseDeDatos();
      final ruta = await _ruta('gimnasio.db');
      if (!await databaseExists(ruta)) return null;
      final d = await openReadOnlyDatabase(ruta);
      try {
        final datos = <String, List<Map<String, Object?>>>{};
        // La base anterior no tiene las columnas/tablas nuevas; se lee solo lo
        // que existía para que la migración no falle por un campo desconocido.
        final antiguas = columnasTabla.keys.take(9);
        for (final tabla in antiguas) {
          final info = await d.rawQuery('PRAGMA table_info($tabla)');
          if (info.isEmpty) continue;
          final existentes = {for (final c in info) c['name'] as String};
          final columnas = [
            for (final c in columnasTabla[tabla]!)
              if (existentes.contains(c)) c,
          ];
          final filas = await d.query(tabla);
          datos[tabla] = [
            for (final f in filas)
              {
                'id': f['id'],
                for (final c in columnas) c: f[c],
              },
          ];
        }
        final hayDatos =
            datos['socios']!.isNotEmpty || datos['membresias']!.isNotEmpty;
        return hayDatos ? datos : null;
      } finally {
        await d.close();
      }
    } catch (_) {
      return null;
    }
  }
}
