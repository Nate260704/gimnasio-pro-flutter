// Exportacion de tablas a CSV.

import 'dart:convert';

import 'package:csv/csv.dart';
import 'package:flutter/material.dart';
import 'package:share_plus/share_plus.dart';

/// Exporta cualquier lista a CSV. Usa compartir en móvil/escritorio y, si la
/// plataforma no puede compartir, muestra el texto para copiarlo.
Future<void> exportarCsv(
  BuildContext context, {
  required String nombre,
  required List<String> encabezados,
  required List<List<Object?>> filas,
}) async {
  final datos = <List<dynamic>>[
    encabezados,
    for (final f in filas)
      [for (final v in f) v == null ? '' : v.toString()],
  ];
  final texto = const CsvEncoder().convert(datos);

  try {
    await SharePlus.instance.share(
      ShareParams(
        files: [XFile.fromData(utf8.encode(texto), name: '$nombre.csv', mimeType: 'text/csv')],
        subject: nombre,
      ),
    );
  } catch (_) {
    if (!context.mounted) return;
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('$nombre.csv'),
        content: SizedBox(
          width: double.maxFinite,
          child: SelectableText(texto),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cerrar')),
        ],
      ),
    );
  }
}
