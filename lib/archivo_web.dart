// Descarga de archivos en web.

import 'dart:js_interop';

import 'package:web/web.dart' as web;

Future<String> guardarArchivoTexto(String nombre, String contenido) async {
  final partes = <web.BlobPart>[contenido.toJS].toJS;
  final blob = web.Blob(partes, web.BlobPropertyBag(type: 'text/plain;charset=utf-8'));
  final url = web.URL.createObjectURL(blob);
  final ancla = web.document.createElement('a') as web.HTMLAnchorElement
    ..href = url
    ..download = nombre;
  ancla.click();
  web.URL.revokeObjectURL(url);
  return 'Archivo descargado por el navegador';
}
