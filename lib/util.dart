// Utilidades: formato de fechas, avisos, confirmaciones.

import 'dart:convert';
import 'dart:math';

import 'package:flutter/material.dart';

const nombresDia = ['Lunes', 'Martes', 'Miércoles', 'Jueves', 'Viernes', 'Sábado', 'Domingo'];
const nombresMes = [
  'enero', 'febrero', 'marzo', 'abril', 'mayo', 'junio',
  'julio', 'agosto', 'septiembre', 'octubre', 'noviembre', 'diciembre',
];

String dos(int n) => n.toString().padLeft(2, '0');
String fmtFecha(DateTime d) => '${d.year}-${dos(d.month)}-${dos(d.day)}';
String fmtFechaHora(DateTime d) => '${fmtFecha(d)} ${dos(d.hour)}:${dos(d.minute)}';
String fechaLarga(DateTime d) =>
    '${nombresDia[d.weekday - 1]} ${d.day} de ${nombresMes[d.month - 1]}';

/// Fecha corta para subtítulos: «vence el 12 dic».
String fechaCorta(String iso) {
  final d = DateTime.tryParse(iso);
  if (d == null) return iso;
  return '${d.day} ${nombresMes[d.month - 1].substring(0, 3)}';
}

/// Dinero en pesos mexicanos: MXN $ 1,234.50
String money(num? valor) {
  final texto = (valor ?? 0).toStringAsFixed(2);
  final negativo = texto.startsWith('-');
  final partes = (negativo ? texto.substring(1) : texto).split('.');
  final entero = partes[0].replaceAllMapped(
      RegExp(r'(\d{1,3})(?=(\d{3})+$)'), (m) => '${m[1]},');
  return '${negativo ? '-' : ''}MXN \$ $entero.${partes[1]}';
}

/// Lunes de la semana de [d]. Sirve para agrupar inscripciones por clase.
String semanaDe(DateTime d) => fmtFecha(d.subtract(Duration(days: d.weekday - 1)));

/// Token del QR del socio, imposible de adivinar a partir del id.
String nuevoToken() {
  final r = Random.secure();
  final bytes = List<int>.generate(18, (_) => r.nextInt(256));
  return base64Url.encode(bytes).replaceAll('=', '');
}

/// Normaliza un número mexicano a 52XXXXXXXXXX para wa.me.
/// Acepta 10 dígitos locales, con clave 52 o con 0052.
String telefonoWhatsApp(String? telefono) {
  var d = (telefono ?? '').replaceAll(RegExp(r'\D'), '');
  if (d.isEmpty) return '';
  if (d.startsWith('0052')) d = d.substring(4);
  if (d.startsWith('52') && d.length > 12) d = d.substring(2);
  if (d.length == 10) d = '52$d';
  return d;
}

Future<bool> confirmar(BuildContext context, String titulo, String texto,
    {String si = 'Eliminar'}) async {
  final r = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(6)),
      title: Text(titulo),
      content: Text(texto),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancelar')),
        TextButton(onPressed: () => Navigator.pop(ctx, true), child: Text(si)),
      ],
    ),
  );
  return r ?? false;
}

void aviso(BuildContext context, String texto) {
  ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(texto)));
}

/// Error de regla de negocio: el mensaje se muestra tal cual al usuario.
class ErrorValidacion implements Exception {
  final String mensaje;
  const ErrorValidacion(this.mensaje);
  @override
  String toString() => mensaje;
}

/// Validadores reutilizables de formularios. Reciben el texto ya recortado.
class Validar {
  static String? nombre(String t) {
    if (t.length < 3) return 'Mínimo 3 letras';
    if (t.length > 60) return 'Máximo 60 caracteres';
    if (!RegExp(r'^[\p{L}][\p{L} .-]*$', unicode: true).hasMatch(t)) {
      return 'Solo letras y espacios';
    }
    return null;
  }

  static String? telefono(String t) {
    if (!RegExp(r'^[\d\s()+-]+$').hasMatch(t)) return 'Solo números';
    var d = t.replaceAll(RegExp(r'\D'), '');
    if (d.startsWith('52') && d.length == 12) d = d.substring(2);
    return d.length == 10 ? null : 'Debe tener 10 dígitos';
  }

  static String? correo(String t) {
    if (t.length > 80) return 'Correo demasiado largo';
    return RegExp(r'^[\w.+-]+@[\w-]+(\.[\w-]+)+$').hasMatch(t) ? null : 'Correo no válido';
  }

  static String? nacimiento(String t) {
    final f = DateTime.tryParse(t);
    if (f == null) return 'Fecha no válida';
    final hoy = DateTime.now();
    if (f.isAfter(hoy)) return 'No puede ser futura';
    var edad = hoy.year - f.year;
    if (hoy.month < f.month || (hoy.month == f.month && hoy.day < f.day)) edad--;
    if (edad < 12) return 'Edad mínima: 12 años';
    if (edad > 100) return 'Fecha no válida';
    return null;
  }

  static String? inicioPlan(String t) {
    final f = DateTime.tryParse(t);
    if (f == null) return 'Fecha no válida';
    final hoy = DateTime.now();
    if (f.isBefore(hoy.subtract(const Duration(days: 365)))) return 'Más de un año atrás';
    if (f.isAfter(hoy.add(const Duration(days: 365)))) return 'Más de un año adelante';
    return null;
  }

  static String? altura(String t) => rango(t, 100, 250, entero: true);
  static String? duracion(String t) => rango(t, 1, 3650, entero: true);
  static String? cupo(String t) => rango(t, 1, 200, entero: true);
  static String? precio(String t) => rango(t, 1, 100000);
  static String? nombreItem(String t) {
    if (t.length < 3) return 'Mínimo 3 caracteres';
    if (t.length > 80) return 'Máximo 80 caracteres';
    return null;
  }

  static String? texto80(String t) => t.length > 80 ? 'Máximo 80 caracteres' : null;
  static String? texto200(String t) => t.length > 200 ? 'Máximo 200 caracteres' : null;

  /// Número entre [min] y [max]. Vacío es válido salvo que sea [obligatorio].
  static String? rango(String? texto, double min, double max,
      {bool obligatorio = false, bool entero = false}) {
    final t = (texto ?? '').trim().replaceAll(',', '.');
    if (t.isEmpty) return obligatorio ? 'Requerido' : null;
    final n = double.tryParse(t);
    if (n == null) return 'Número inválido';
    if (entero && n != n.roundToDouble()) return 'Número entero';
    if (n < min || n > max) return 'Entre ${min.round()} y ${max.round()}';
    return null;
  }
}
