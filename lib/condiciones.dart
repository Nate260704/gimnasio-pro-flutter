// Recomendaciones de entrenamiento segun clima y validacion GPS.

import 'dart:math' as math;

// ---------------------------------------------------------------------------
// Clima → recomendación de entrenamiento
// ---------------------------------------------------------------------------

/// Pronóstico de una hora del día en la ubicación consultada.
class HoraClima {
  const HoraClima(this.hora, this.sensacion, this.lluvia);

/// Hora local (0-23).
  final int hora;

/// Sensación térmica en °C.
  final double sensacion;

/// Probabilidad de lluvia (0-100).
  final int lluvia;
}

/// Niveles de riesgo según la sensación térmica.
enum Nivel { frio, comodo, precaucion, alto, peligro }

Nivel nivelPorSensacion(double sensacion) {
  if (sensacion < 12) return Nivel.frio;
  if (sensacion < 27) return Nivel.comodo;
  if (sensacion < 32) return Nivel.precaucion;
  if (sensacion < 41) return Nivel.alto;
  return Nivel.peligro;
}

String tituloNivel(Nivel n) => switch (n) {
      Nivel.frio => 'Fresco',
      Nivel.comodo => 'Buenas condiciones',
      Nivel.precaucion => 'Calor moderado',
      Nivel.alto => 'Calor alto',
      Nivel.peligro => 'Calor extremo',
    };

String consejo(Nivel n, double humedad) {
  final base = switch (n) {
    Nivel.frio => 'Hace fresco: alarga el calentamiento antes de cargar peso.',
    Nivel.comodo => 'Buen día para entrenar, también al aire libre.',
    Nivel.precaucion =>
      'Calor moderado: lleva agua y toma pausas cortas para hidratarte.',
    Nivel.alto =>
      'Calor alto: prefiere entrenar bajo techo, bebe agua seguido y baja la intensidad si te mareas.',
    Nivel.peligro =>
      'Calor extremo: evita el ejercicio al aire libre y elige clases bajo techo con ventilación.',
  };
  final calor = n == Nivel.precaucion || n == Nivel.alto || n == Nivel.peligro;
  if (calor && humedad >= 70) {
    return '$base La humedad alta hace que el sudor enfríe menos.';
  }
  return base;
}

/// La hora más fresca que queda hoy para entrenar al aire libre.
HoraClima? mejorHoraExterior(
  List<HoraClima> horas,
  int horaActual, {
  int desde = 5,
  int hasta = 21,
}) {
  HoraClima? mejor;
  for (final h in horas) {
    if (h.hora < horaActual || h.hora < desde || h.hora > hasta) continue;
    if (h.lluvia >= 50) continue;
    if (mejor == null || h.sensacion < mejor.sensacion) mejor = h;
  }
  return mejor;
}

String textoMejorHora(HoraClima? mejor, int horaActual) {
  if (mejor == null) {
    return 'Hoy ya no hay un buen horario para entrenar al aire libre '
        '(lluvia o se hizo tarde).';
  }
  final grados = mejor.sensacion.round();
  if (mejor.hora == horaActual) {
    return 'El mejor momento para salir es ahora (sensación de $grados °C).';
  }
  final hh = mejor.hora.toString().padLeft(2, '0');
  return 'Mejor hora para entrenar al aire libre: $hh:00 (sensación de $grados °C).';
}

// ---------------------------------------------------------------------------
// Ubicación → validación de la entrada
// ---------------------------------------------------------------------------

/// Distancia en metros entre dos coordenadas.
double distanciaMetros(double lat1, double lon1, double lat2, double lon2) {
  const radioTierra = 6371000.0;
  double rad(double g) => g * math.pi / 180;
  final dLat = rad(lat2 - lat1);
  final dLon = rad(lon2 - lon1);
  final a = math.pow(math.sin(dLat / 2), 2) +
      math.cos(rad(lat1)) * math.cos(rad(lat2)) * math.pow(math.sin(dLon / 2), 2);
  return 2 * radioTierra * math.asin(math.sqrt(a.toDouble()));
}

/// «35 m» por debajo del kilómetro, «2.3 km» por encima.
String fmtDistancia(double metros) {
  if (metros < 1000) return '${metros.round()} m';
  return '${(metros / 1000).toStringAsFixed(1)} km';
}

// Recomendación de entrenamiento

/// Recomendación para la tarjeta de clima del home.
String recomendarEntrenamiento(ClimaData clima) {
  final nivel = nivelPorSensacion(clima.sensacion);
  final mejor = mejorHoraExterior(clima.horas, clima.horaActual);
  final base = consejo(nivel, clima.humedad);
  final extra = mejor != null && nivel != Nivel.peligro && nivel != Nivel.alto
      ? ' ${textoMejorHora(mejor, clima.horaActual)}'
      : '';
  return '$base$extra';
}

abstract class ClimaData {
  double get sensacion;
  double get humedad;
  int get horaActual;
  List<HoraClima> get horas;
}
