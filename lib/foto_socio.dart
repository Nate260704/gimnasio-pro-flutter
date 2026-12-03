// Foto del socio con camara o galeria.

import 'dart:convert';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image/image.dart' as img;
import 'package:image_picker/image_picker.dart';

import 'util.dart';

String iniciales(String nombre) {
  final p =
      nombre.trim().split(RegExp(r'\s+')).where((x) => x.isNotEmpty).toList();
  if (p.isEmpty) return '?';
  if (p.length == 1) return p.first[0].toUpperCase();
  return (p.first[0] + p[1][0]).toUpperCase();
}

// Decodificar base64 en cada reconstrucción de una lista sería un desperdicio.
final _cache = <String, Uint8List>{};

Uint8List? bytesDeFoto(String? foto) {
  if (foto == null || foto.isEmpty) return null;
  final guardada = _cache[foto];
  if (guardada != null) return guardada.isEmpty ? null : guardada;
  if (_cache.length > 48) _cache.clear();
  Uint8List b;
  try {
    b = base64Decode(foto);
  } catch (_) {
    b = Uint8List(0);
  }
  _cache[foto] = b;
  return b.isEmpty ? null : b;
}

Future<String?> comprimirFoto(Uint8List original) async {
  for (final ancho in const [480, 320, 220]) {
    try {
      final codec =
          await ui.instantiateImageCodec(original, targetWidth: ancho);
      final cuadro = await codec.getNextFrame();
      final imagen = cuadro.image;
      final datos = await imagen.toByteData(format: ui.ImageByteFormat.rawRgba);
      final w = imagen.width;
      final h = imagen.height;
      imagen.dispose();
      codec.dispose();
      if (datos == null) return null;
      final jpg = img.encodeJpg(
        img.Image.fromBytes(
            width: w, height: h, bytes: datos.buffer, numChannels: 4),
        quality: 75,
      );
      final texto = base64Encode(jpg);
      if (texto.length <= 300000) return texto;
    } catch (_) {
      return null;
    }
  }
  return null;
}

/// Foto cuadrada del socio, o sus iniciales si todavía no tiene.
class AvatarSocio extends StatelessWidget {
  final String? foto;
  final String nombre;
  final double tamano;
  final bool ampliable;
  final bool circular;

  const AvatarSocio({
    super.key,
    required this.foto,
    required this.nombre,
    this.tamano = 40,
    this.ampliable = false,
    this.circular = true,
  });

  BorderRadius get _radio => BorderRadius.circular(circular ? tamano / 2 : 12);

  Widget _iniciales(ThemeData t) {
    return Container(
      width: tamano,
      height: tamano,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: t.colorScheme.surfaceContainerHighest,
        borderRadius: _radio,
      ),
      child: Text(
        iniciales(nombre),
        style: TextStyle(
          fontSize: tamano * 0.34,
          fontWeight: FontWeight.w600,
          color: t.colorScheme.onSurfaceVariant,
        ),
      ),
    );
  }

  void _ampliar(BuildContext context, Uint8List bytes) {
    showDialog<void>(
      context: context,
      builder: (ctx) => Dialog(
        insetPadding: const EdgeInsets.all(20),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(6)),
        clipBehavior: Clip.antiAlias,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Flexible(
              child: InteractiveViewer(
                child: Image.memory(bytes, fit: BoxFit.contain),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 8, 8),
              child: Row(
                children: [
                  Expanded(
                    child: Text(nombre,
                        style: const TextStyle(
                            fontSize: 16, fontWeight: FontWeight.w600)),
                  ),
                  TextButton(
                      onPressed: () => Navigator.pop(ctx),
                      child: const Text('Cerrar')),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    final bytes = bytesDeFoto(foto);
    if (bytes == null) return _iniciales(t);
    final imagen = ClipRRect(
      borderRadius: _radio,
      child: Image.memory(
        bytes,
        width: tamano,
        height: tamano,
        fit: BoxFit.cover,
        gaplessPlayback: true,
        errorBuilder: (_, __, ___) => _iniciales(t),
      ),
    );
    if (!ampliable) return imagen;
    return GestureDetector(
        onTap: () => _ampliar(context, bytes), child: imagen);
  }
}

/// Campo del formulario del socio: vista previa y botones para tomar la foto
/// con la cámara o elegirla de la galería.
class SelectorFoto extends StatefulWidget {
  final String? foto;
  final String nombre;
  final ValueChanged<String?> onChanged;

  const SelectorFoto({
    super.key,
    required this.foto,
    required this.nombre,
    required this.onChanged,
  });

  @override
  State<SelectorFoto> createState() => _EstadoSelectorFoto();
}

class _EstadoSelectorFoto extends State<SelectorFoto> {
  final _selector = ImagePicker();
  bool _ocupado = false;
  String? _origen;

  // En Windows, macOS y Linux el selector solo abre archivos, sin cámara.
  bool get _hayCamara =>
      kIsWeb ||
      defaultTargetPlatform == TargetPlatform.android ||
      defaultTargetPlatform == TargetPlatform.iOS;

  Future<void> _elegir(ImageSource fuente) async {
    if (_ocupado) return;
    setState(() => _ocupado = true);
    try {
      final archivo = await _selector.pickImage(
        source: fuente,
        maxWidth: 1280,
        imageQuality: 85,
        requestFullMetadata: false,
      );
      if (!mounted) return;
      if (archivo == null) {
        aviso(context, 'Operación cancelada.');
        return;
      }
      final foto = await comprimirFoto(await archivo.readAsBytes());
      if (!mounted) return;
      if (foto == null) {
        aviso(context, 'No se pudo procesar la imagen. Prueba con otra.');
        return;
      }
      setState(() => _origen = fuente == ImageSource.camera
          ? 'Tomada con la cámara'
          : 'Elegida de la galería');
      widget.onChanged(foto);
    } on PlatformException catch (error) {
      if (!mounted) return;
      switch (error.code) {
        case 'camera_access_denied':
        case 'photo_access_denied':
          aviso(context, 'Acceso denegado. Revisa los permisos en Ajustes.');
        case 'camera_access_restricted':
        case 'photo_access_restricted':
          aviso(context, 'El dispositivo restringe el acceso a este recurso.');
        case 'no_available_camera':
          aviso(context, 'No hay una cámara disponible.');
        default:
          aviso(context, 'No se pudo obtener la imagen.');
      }
    } catch (_) {
      if (mounted) aviso(context, 'No se pudo obtener la imagen.');
    } finally {
      if (mounted) setState(() => _ocupado = false);
    }
  }

  void _quitar() {
    setState(() => _origen = null);
    widget.onChanged(null);
  }

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    final suave = t.colorScheme.onSurfaceVariant;
    final tiene = widget.foto != null && widget.foto!.isNotEmpty;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        AvatarSocio(
            foto: widget.foto,
            nombre: widget.nombre,
            tamano: 104,
            ampliable: true),
        const SizedBox(width: 16),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (_hayCamara)
                OutlinedButton.icon(
                  onPressed:
                      _ocupado ? null : () => _elegir(ImageSource.camera),
                  icon: const Icon(Icons.photo_camera_outlined, size: 18),
                  label: const Text('Tomar foto'),
                ),
              if (_hayCamara) const SizedBox(height: 8),
              OutlinedButton.icon(
                onPressed: _ocupado ? null : () => _elegir(ImageSource.gallery),
                icon: const Icon(Icons.photo_library_outlined, size: 18),
                label: const Text('Elegir de galería'),
              ),
              if (tiene)
                TextButton(
                  onPressed: _ocupado ? null : _quitar,
                  child: const Text('Quitar foto'),
                ),
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Text(
                  _ocupado
                      ? 'Procesando…'
                      : (_origen ??
                          (tiene
                              ? 'Toca la foto para verla grande'
                              : 'Sin foto todavía')),
                  style: TextStyle(fontSize: 12, color: suave),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
