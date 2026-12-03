// Clima actual de La Paz BCS via Open-Meteo.

import 'dart:convert';

import 'package:http/http.dart' as http;

import 'condiciones.dart';

/// Coordenadas de La Paz, B.C.S.
const latitudPredeterminada = 24.1426;
const longitudPredeterminada = -110.3128;

class Clima implements ClimaData {
  const Clima({
    required this.temperatura,
    required this.humedad,
    required this.sensacion,
    required this.hora,
    required this.horas,
  });

  final double temperatura;
  @override
  final double humedad;

  /// Sensación térmica actual (temperatura + humedad + viento).
  @override
  final double sensacion;

  /// Hora del dato actual, p. ej. «2026-11-17T14:15».
  final String hora;

  /// Pronóstico por hora del día de hoy.
  @override
  final List<HoraClima> horas;

  /// Hora local (0-23) de la ubicación consultada, no la del dispositivo.
  @override
  int get horaActual => DateTime.tryParse(hora)?.hour ?? DateTime.now().hour;

  factory Clima.desdeJson(Object? json) {
    if (json is! Map<String, dynamic>) {
      throw const FormatException('Se esperaba un objeto JSON.');
    }

    final actual = json['current'];
    if (actual is! Map<String, dynamic>) {
      throw const FormatException('Falta el objeto current.');
    }

    final temperatura = actual['temperature_2m'];
    final humedad = actual['relative_humidity_2m'];
    final hora = actual['time'];

    if (temperatura is! num || humedad is! num || hora is! String) {
      throw const FormatException('Los datos del clima están incompletos.');
    }

    // Si el servicio no manda la sensación térmica se usa la temperatura.
    final sensacion = actual['apparent_temperature'];

    return Clima(
      temperatura: temperatura.toDouble(),
      humedad: humedad.toDouble(),
      sensacion: (sensacion is num ? sensacion : temperatura).toDouble(),
      hora: hora,
      horas: _leerHoras(json['hourly']),
    );
  }
}

List<HoraClima> _leerHoras(Object? horario) {
  final horas = <HoraClima>[];
  if (horario is! Map<String, dynamic>) return horas;

  final tiempos = horario['time'];
  final sensaciones = horario['apparent_temperature'];
  final lluvias = horario['precipitation_probability'];
  if (tiempos is! List || sensaciones is! List) return horas;

  for (var i = 0; i < tiempos.length && i < sensaciones.length; i++) {
    final t = tiempos[i];
    final s = sensaciones[i];
    if (t is! String || s is! num) continue;
    final hora = DateTime.tryParse(t)?.hour;
    if (hora == null) continue;
    final l = (lluvias is List && i < lluvias.length) ? lluvias[i] : null;
    horas.add(HoraClima(hora, s.toDouble(), l is num ? l.round() : 0));
  }
  return horas;
}

// Caché en memoria
class _Guardado {
  _Guardado(this.clima) : cuando = DateTime.now();
  final Clima clima;
  final DateTime cuando;
}

final _cache = <String, _Guardado>{};
const _vigencia = Duration(minutes: 10);

Future<Clima> consultarClima({
  double latitud = latitudPredeterminada,
  double longitud = longitudPredeterminada,
  bool forzar = false,
}) async {
  final clave = '${latitud.toStringAsFixed(2)},${longitud.toStringAsFixed(2)}';
  final guardado = _cache[clave];
  if (!forzar &&
      guardado != null &&
      DateTime.now().difference(guardado.cuando) < _vigencia) {
    return guardado.clima;
  }

  final uri = Uri.https('api.open-meteo.com', '/v1/forecast', {
    'latitude': latitud.toString(),
    'longitude': longitud.toString(),
    'current': 'temperature_2m,relative_humidity_2m,apparent_temperature',
    'hourly': 'apparent_temperature,precipitation_probability',
    'forecast_days': '1',
    'timezone': 'auto',
  });

  final respuesta = await http.get(uri).timeout(const Duration(seconds: 10));

  if (respuesta.statusCode != 200) {
    throw Exception('El servicio respondió HTTP ${respuesta.statusCode}.');
  }

  final clima = Clima.desdeJson(jsonDecode(utf8.decode(respuesta.bodyBytes)));
  _cache[clave] = _Guardado(clima);
  return clima;
}
