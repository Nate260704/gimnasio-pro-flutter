// Escritura de archivos en Android/iOS.

import 'dart:io';

import 'package:path_provider/path_provider.dart';

/// Escribe el texto en la carpeta Documentos y devuelve la ruta completa.
Future<String> guardarArchivoTexto(String nombre, String contenido) async {
  final dir = await getApplicationDocumentsDirectory();
  final archivo = File('${dir.path}${Platform.pathSeparator}$nombre');
  await archivo.writeAsString(contenido, flush: true);
  return archivo.path;
}
