// Pantalla de presentacion.

import 'dart:async';
import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'ajustes.dart';
import 'nube.dart';
import 'rutas.dart';

/// Pantalla de presentación.
class PantallaSplash extends StatefulWidget {
  const PantallaSplash({super.key});

  @override
  State<PantallaSplash> createState() => _EstadoSplash();
}

class _EstadoSplash extends State<PantallaSplash> {
  final _reproductor = AudioPlayer();
  Timer? _temporizador;

  @override
  void initState() {
    super.initState();
    _temporizador = Timer(const Duration(seconds: 3), _abrirInicio);
    unawaited(_reproducirBienvenida());
    unawaited(Nube.inicializarFirebase());
  }

  Future<void> _reproducirBienvenida() async {
    try {
      await _reproductor.play(AssetSource('sonidos/bienvenida.mp3'));
    } catch (error) {
      debugPrint('Error al reproducir el sonido de inicio: $error');
    }
  }

  void _abrirInicio() {
    if (!mounted) return;
    Navigator.of(context).pushReplacementNamed(Rutas.inicio);
  }

  @override
  void dispose() {
    _temporizador?.cancel();
    unawaited(_reproductor.dispose());
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    return Scaffold(
      backgroundColor: t.scaffoldBackgroundColor,
      body: Container(
        // Glow radial detrás del logo
        decoration: BoxDecoration(
          gradient: RadialGradient(
            center: Alignment.center,
            radius: 0.6,
            colors: [
              t.colorScheme.primary.withAlpha(20),
              t.scaffoldBackgroundColor,
            ],
          ),
        ),
        child: SafeArea(
          child: Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                // Logo
                Container(
                  width: 96,
                  height: 96,
                  decoration: BoxDecoration(
                    color: t.colorScheme.primary.withAlpha(15),
                    borderRadius: BorderRadius.circular(28),
                  ),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(28),
                    child: Image.asset(
                      'assets/imagenes/logo.png',
                      fit: BoxFit.cover,
                      errorBuilder: (_, __, ___) => Icon(
                        Icons.fitness_center,
                        size: 48,
                        color: t.colorScheme.primary,
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 24),
                ValueListenableBuilder<String>(
                  valueListenable: Ajustes.nombre,
                  builder: (_, n, __) => Text(
                    n,
                    textAlign: TextAlign.center,
                    style: GoogleFonts.inter(
                      fontSize: 28,
                      fontWeight: FontWeight.w900,
                      letterSpacing: -0.8,
                      height: 1.1,
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  'Gestión integral del gimnasio',
                  style: GoogleFonts.inter(
                    fontSize: 14,
                    fontWeight: FontWeight.w500,
                    color: t.colorScheme.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: 32),
                SizedBox(
                  width: 24,
                  height: 24,
                  child: CircularProgressIndicator(
                    color: t.colorScheme.primary,
                    strokeWidth: 2.5,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
