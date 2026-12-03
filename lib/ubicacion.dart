// Ubicacion GPS del dispositivo.

import 'dart:async';

import 'package:geolocator/geolocator.dart';

class ProblemaUbicacion implements Exception {
  const ProblemaUbicacion(this.mensaje);
  final String mensaje;
}

Future<Position> obtenerUbicacion({int segundos = 20}) async {
  if (!await Geolocator.isLocationServiceEnabled()) {
    throw const ProblemaUbicacion('Activa la ubicación del dispositivo.');
  }

  var permiso = await Geolocator.checkPermission();
  if (permiso == LocationPermission.denied) {
    permiso = await Geolocator.requestPermission();
  }
  if (permiso == LocationPermission.deniedForever) {
    throw const ProblemaUbicacion(
      'Habilita el permiso de ubicación en los ajustes de la app.',
    );
  }
  if (permiso != LocationPermission.whileInUse &&
      permiso != LocationPermission.always) {
    throw const ProblemaUbicacion('Permiso de ubicación no concedido.');
  }

  return Geolocator.getCurrentPosition(
    locationSettings: LocationSettings(
      accuracy: LocationAccuracy.high,
      timeLimit: Duration(seconds: segundos),
    ),
  );
}

/// Convierte cualquier fallo de [obtenerUbicacion] en un texto para el usuario.
String motivoUbicacion(Object error) {
  if (error is ProblemaUbicacion) return error.mensaje;
  if (error is TimeoutException) {
    return 'No se obtuvo una posición a tiempo. Intenta de nuevo.';
  }
  return 'No se pudo obtener la ubicación. Revisa el servicio y el permiso.';
}
