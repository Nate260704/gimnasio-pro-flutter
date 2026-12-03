// Definicion de modulos CRUD.

import 'package:sqflite/sqflite.dart';
import 'util.dart';

enum Tipo { texto, entero, decimal, fecha, hora, relacion, opcion, foto }

class Campo {
  final String clave;
  final String etiqueta;
  final Tipo tipo;
  final bool obligatorio;
  final String? tabla;
  final List<String> opciones;
  final bool hoy;
  final String? Function(String)? validar;

  const Campo(
    this.clave,
    this.etiqueta,
    this.tipo, {
    this.obligatorio = false,
    this.tabla,
    this.opciones = const [],
    this.hoy = false,
    this.validar,
  });
}

typedef Preparar = Future<void> Function(
    Database db, Map<String, Object?> valores, bool nuevo, int? id);

/// ¿Ya hay otra fila con ese valor? Sirve para evitar duplicados.
Future<bool> _existe(Database db, String tabla, String col, Object valor, int? id) async {
  final r = await db.rawQuery(
    'SELECT id FROM $tabla WHERE lower($col) = lower(?)${id == null ? '' : ' AND id != ?'} LIMIT 1',
    [valor, if (id != null) id],
  );
  return r.isNotEmpty;
}

Future<void> _unico(Database db, String tabla, Map<String, Object?> v, int? id,
    String col, String mensaje) async {
  final valor = v[col];
  if (valor == null || '$valor'.isEmpty) return;
  if (await _existe(db, tabla, col, valor, id)) throw ErrorValidacion(mensaje);
}

// La consulta devuelve las columnas de la tabla más _t (título), _d (detalle) y _x (estado).
class Modulo {
  final String tabla;
  final String titulo;
  final String singular;
  final String consulta;
  final List<Campo> campos;
  final Preparar? preparar;

  Modulo({
    required this.tabla,
    required this.titulo,
    required this.singular,
    required this.consulta,
    required this.campos,
    this.preparar,
  });
}

const _objetivos = ['Perder peso', 'Ganar músculo', 'Resistencia', 'Salud general', 'Rendimiento'];
const _grupos = ['Pecho', 'Espalda', 'Piernas', 'Hombros', 'Brazos', 'Core', 'Cardio'];

final modulos = <Modulo>[
  Modulo(
    tabla: 'socios',
    titulo: 'Socios',
    singular: 'socio',
    consulta: r'''
      SELECT s.*, s.nombre AS _t,
        COALESCE((SELECT m.nombre || ' · vence ' || sm.fin
                  FROM socio_membresias sm JOIN membresias m ON m.id = sm.membresia_id
                  WHERE sm.socio_id = s.id ORDER BY sm.fin DESC LIMIT 1), 'Sin membresía') AS _d,
        CASE WHEN EXISTS (SELECT 1 FROM socio_membresias sm
                          WHERE sm.socio_id = s.id AND sm.fin >= date('now','localtime'))
             THEN 'ACTIVO' ELSE 'SIN PLAN' END AS _x
      FROM socios s ORDER BY s.nombre''',
    campos: const [
      Campo('foto', 'Foto del socio', Tipo.foto),
      Campo('nombre', 'Nombre completo', Tipo.texto, obligatorio: true, validar: Validar.nombre),
      Campo('telefono', 'Teléfono (10 dígitos)', Tipo.texto, validar: Validar.telefono),
      Campo('correo', 'Correo', Tipo.texto, validar: Validar.correo),
      Campo('fecha_nacimiento', 'Fecha de nacimiento', Tipo.fecha, validar: Validar.nacimiento),
      Campo('objetivo', 'Objetivo', Tipo.opcion, opciones: _objetivos),
      Campo('altura_cm', 'Estatura (cm)', Tipo.entero, validar: Validar.altura),
      Campo('notas', 'Notas (lesiones, observaciones)', Tipo.texto, validar: Validar.texto200),
    ],
    preparar: (db, v, nuevo, id) async {
      // El socio entra con su nombre, así que no puede repetirse.
      await _unico(db, 'socios', v, id, 'nombre', 'Ya hay un socio con ese nombre.');
      await _unico(db, 'socios', v, id, 'correo', 'Ya hay un socio con ese correo.');
      if (nuevo) {
        v['alta'] = fmtFecha(DateTime.now());
        v['qr_token'] = nuevoToken();
      }
    },
  ),
  Modulo(
    tabla: 'entrenadores',
    titulo: 'Entrenadores',
    singular: 'entrenador',
    consulta: r'''
      SELECT e.*, e.nombre AS _t,
        COALESCE(e.especialidad, 'Sin especialidad') AS _d,
        (SELECT COUNT(*) FROM clases c WHERE c.entrenador_id = e.id) || ' clases' AS _x
      FROM entrenadores e ORDER BY e.nombre''',
    campos: const [
      Campo('nombre', 'Nombre completo', Tipo.texto, obligatorio: true, validar: Validar.nombre),
      Campo('especialidad', 'Especialidad', Tipo.texto, validar: Validar.texto80),
      Campo('telefono', 'Teléfono (10 dígitos)', Tipo.texto, validar: Validar.telefono),
    ],
    preparar: (db, v, nuevo, id) =>
        _unico(db, 'entrenadores', v, id, 'nombre', 'Ya hay un entrenador con ese nombre.'),
  ),
  Modulo(
    tabla: 'membresias',
    titulo: 'Membresías',
    singular: 'membresía',
    consulta: r'''
      SELECT m.*, m.nombre AS _t,
        m.duracion_dias || ' días' AS _d,
        '$' || printf('%.0f', m.precio) AS _x
      FROM membresias m ORDER BY m.duracion_dias''',
    campos: const [
      Campo('nombre', 'Nombre del plan', Tipo.texto, obligatorio: true, validar: Validar.texto80),
      Campo('duracion_dias', 'Duración (días)', Tipo.entero, obligatorio: true, validar: Validar.duracion),
      Campo('precio', 'Precio', Tipo.decimal, obligatorio: true, validar: Validar.precio),
    ],
    preparar: (db, v, nuevo, id) =>
        _unico(db, 'membresias', v, id, 'nombre', 'Ya existe un plan con ese nombre.'),
  ),
  Modulo(
    tabla: 'socio_membresias',
    titulo: 'Suscripciones',
    singular: 'suscripción',
    consulta: r'''
      SELECT sm.*, s.nombre AS _t,
        m.nombre || ' · ' || sm.inicio || ' a ' || sm.fin AS _d,
        CASE WHEN sm.fin >= date('now','localtime') THEN 'VIGENTE' ELSE 'VENCIDA' END AS _x
      FROM socio_membresias sm
      JOIN socios s ON s.id = sm.socio_id
      JOIN membresias m ON m.id = sm.membresia_id
      ORDER BY sm.fin DESC''',
    campos: const [
      Campo('socio_id', 'Socio', Tipo.relacion, obligatorio: true, tabla: 'socios'),
      Campo('membresia_id', 'Membresía', Tipo.relacion, obligatorio: true, tabla: 'membresias'),
      Campo('inicio', 'Inicio', Tipo.fecha, obligatorio: true, hoy: true, validar: Validar.inicioPlan),
    ],
    preparar: (db, v, nuevo, id) async {
      final m = await db.query('membresias', where: 'id = ?', whereArgs: [v['membresia_id']]);
      if (m.isEmpty) throw const ErrorValidacion('Ese plan ya no existe.');
      final dias = m.first['duracion_dias'] as int;
      final inicio = DateTime.parse(v['inicio'] as String);
      v['fin'] = fmtFecha(inicio.add(Duration(days: dias)));
    },
  ),
  Modulo(
    tabla: 'rutinas',
    titulo: 'Rutinas',
    singular: 'rutina',
    consulta: r'''
      SELECT r.*, r.nombre AS _t,
        COALESCE(s.nombre, 'Sin socio') || ' · ' || COALESCE(e.nombre, 'Sin entrenador') AS _d,
        (SELECT COUNT(*) FROM rutina_ejercicios re WHERE re.rutina_id = r.id) || ' ejercicios' AS _x
      FROM rutinas r
      LEFT JOIN socios s ON s.id = r.socio_id
      LEFT JOIN entrenadores e ON e.id = r.entrenador_id
      ORDER BY r.nombre''',
    campos: const [
      Campo('nombre', 'Nombre de la rutina', Tipo.texto, obligatorio: true, validar: Validar.nombreItem),
      Campo('objetivo', 'Objetivo', Tipo.texto, validar: Validar.texto80),
      Campo('socio_id', 'Socio', Tipo.relacion, tabla: 'socios'),
      Campo('entrenador_id', 'Entrenador', Tipo.relacion, tabla: 'entrenadores'),
    ],
  ),
  Modulo(
    tabla: 'ejercicios',
    titulo: 'Ejercicios',
    singular: 'ejercicio',
    consulta: r'''
      SELECT x.*, x.nombre AS _t, COALESCE(x.grupo_muscular, '') AS _d, '' AS _x
      FROM ejercicios x ORDER BY x.grupo_muscular, x.nombre''',
    campos: const [
      Campo('nombre', 'Nombre del ejercicio', Tipo.texto, obligatorio: true, validar: Validar.texto80),
      Campo('grupo_muscular', 'Grupo muscular', Tipo.opcion, obligatorio: true, opciones: _grupos),
    ],
    preparar: (db, v, nuevo, id) =>
        _unico(db, 'ejercicios', v, id, 'nombre', 'Ya existe un ejercicio con ese nombre.'),
  ),
  Modulo(
    tabla: 'clases',
    titulo: 'Clases',
    singular: 'clase',
    consulta: r'''
      SELECT c.*, c.nombre AS _t,
        c.dia || ' ' || c.hora || ' · ' || COALESCE(e.nombre, 'Sin entrenador') AS _d,
        'cupo ' || c.cupo AS _x
      FROM clases c LEFT JOIN entrenadores e ON e.id = c.entrenador_id
      ORDER BY c.nombre''',
    campos: const [
      Campo('nombre', 'Nombre de la clase', Tipo.texto, obligatorio: true, validar: Validar.texto80),
      Campo('entrenador_id', 'Entrenador', Tipo.relacion, tabla: 'entrenadores'),
      Campo('dia', 'Día', Tipo.opcion, obligatorio: true, opciones: nombresDia),
      Campo('hora', 'Hora', Tipo.hora, obligatorio: true),
      Campo('cupo', 'Cupo', Tipo.entero, obligatorio: true, validar: Validar.cupo),
    ],
    preparar: (db, v, nuevo, id) async {
      final choque = await db.rawQuery(
        'SELECT id FROM clases WHERE dia = ? AND hora = ?'
        '${v['entrenador_id'] == null ? '' : ' AND entrenador_id = ?'}'
        '${id == null ? '' : ' AND id != ?'} LIMIT 1',
        [v['dia'], v['hora'], if (v['entrenador_id'] != null) v['entrenador_id'], if (id != null) id],
      );
      if (choque.isNotEmpty) {
        throw const ErrorValidacion('Ya hay una clase a esa hora (con ese entrenador).');
      }
    },
  ),
];
