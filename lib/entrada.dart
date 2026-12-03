// Modelo de entrada al gym.

import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import 'package:sqflite/sqflite.dart';

import 'ajustes.dart';
import 'auth.dart';
import 'bd.dart';
import 'condiciones.dart';
import 'nube.dart';
import 'ubicacion.dart';
import 'util.dart';

class ResultadoEntrada {
  final bool registrada;
  final String mensaje;

  const ResultadoEntrada(this.registrada, this.mensaje);
}

Future<ResultadoEntrada> registrarEntrada(
  BuildContext context, {
  required int socioId,
  int? claseId,
  String metodo = 'manual',
}) async {
  final db = await BD.instancia.db;
  final filas = await db.query('socios', columns: ['nombre'], where: 'id = ?', whereArgs: [socioId]);
  final nombre = filas.isEmpty ? 'el socio' : '${filas.first['nombre']}';

  // Una sola entrada por día (y por clase) para no duplicar asistencias.
  final hoy = fmtFecha(DateTime.now());
  final repetida = await db.rawQuery(
    "SELECT id FROM asistencias WHERE socio_id = ? AND substr(fecha, 1, 10) = ?"
    "${claseId == null ? ' AND clase_id IS NULL' : ' AND clase_id = ?'} LIMIT 1",
    [socioId, hoy, if (claseId != null) claseId],
  );
  if (repetida.isNotEmpty) {
    return ResultadoEntrada(false, '$nombre ya registró su entrada hoy.');
  }

  final vigentes = Sqflite.firstIntValue(await db.rawQuery(
        "SELECT COUNT(*) FROM socio_membresias WHERE socio_id = ? AND fin >= date('now','localtime')",
        [socioId],
      )) ??
      0;
  if (vigentes == 0) {
    if (!context.mounted) return const ResultadoEntrada(false, 'Acción cancelada');
    final seguir = await confirmar(
      context,
      'Membresía no vigente',
      '$nombre no tiene una suscripción activa. ¿Registrar la entrada de todos modos?',
      si: 'Registrar',
    );
    if (!seguir) return const ResultadoEntrada(false, 'Acción cancelada');
  }

  Position? pos;
  String? motivo;
  try {
    pos = await obtenerUbicacion(segundos: 12);
  } catch (e) {
    motivo = motivoUbicacion(e);
  }
  if (!context.mounted) return const ResultadoEntrada(false, 'Acción cancelada');

  double? distancia;
  if (Ajustes.hayUbicacion) {
    final p = pos;
    final radio = Ajustes.radio.value;
    String? pregunta;
    if (p == null) {
      pregunta = 'No se pudo verificar tu ubicación ($motivo) y no se puede '
          'comprobar que estés en el gimnasio. ¿Registrar sin validar?';
    } else {
      distancia = distanciaMetros(
          p.latitude, p.longitude, Ajustes.gimLat.value!, Ajustes.gimLon.value!);
      if (distancia > radio) {
        pregunta = 'Estás a ${fmtDistancia(distancia)} del gimnasio y el límite es '
            '${radio.round()} m. ¿Registrar de todos modos?';
      }
    }
    if (pregunta != null) {
      final seguir = await confirmar(context, 'Entrada fuera del gimnasio', pregunta,
          si: 'Registrar');
      if (!seguir) return const ResultadoEntrada(false, 'Acción cancelada');
    }
  }

  final valores = <String, Object?>{
    'socio_id': socioId,
    'clase_id': claseId,
    'fecha': fmtFechaHora(DateTime.now()),
    'latitud': pos?.latitude,
    'longitud': pos?.longitude,
    'metodo': metodo,
  };
  if (Autenticacion.esSocio) {
    // y el personal la ve en el control de entradas de este dispositivo.
    final db = await BD.instancia.db;
    await db.insert('asistencias', {'id': Nube.nuevoId(), ...valores});
    Nube.cambios.value++;
  } else {
    await Nube.guardar('asistencias', valores);
  }

  if (pos == null) return ResultadoEntrada(true, 'Entrada registrada sin ubicación: $motivo');
  if (distancia != null && distancia > Ajustes.radio.value) {
    return const ResultadoEntrada(true, 'Entrada registrada fuera del gimnasio');
  }
  return const ResultadoEntrada(true, 'Entrada registrada');
}
