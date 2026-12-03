// Codigos QR para check-in de socios.

import 'package:flutter/material.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'auth.dart';
import 'bd.dart';
import 'entrada.dart';
import 'foto_socio.dart';
import 'nube.dart';
import 'rutas.dart';
import 'tema.dart';
import 'util.dart';
import 'widgets.dart';

const _prefijo = 'GYM';

String datoQr(int socioId, String token) => '$_prefijo|$socioId|$token';

class PantallaQrSocio extends StatefulWidget {
  final ArgsSocio socio;
  const PantallaQrSocio({super.key, required this.socio});

  @override
  State<PantallaQrSocio> createState() => _EstadoQrSocio();
}

class _EstadoQrSocio extends State<PantallaQrSocio> {
  String? _token;
  Map<String, Object?>? _socio;
  bool _cargando = true;

  @override
  void initState() {
    super.initState();
    _preparar();
  }

  Future<void> _preparar() async {
    final db = await BD.instancia.db;
    final filas = await db.query('socios', where: 'id = ?', whereArgs: [widget.socio.socioId]);
    if (filas.isEmpty || !mounted) return;
    var socio = filas.first;
    var token = socio['qr_token'] as String?;
    if (token == null || token.isEmpty) {
      token = nuevoToken();
      if (Autenticacion.esSocio) {
        await db.update('socios', {'qr_token': token},
            where: 'id = ?', whereArgs: [widget.socio.socioId]);
      } else {
        await Nube.guardar('socios', {'qr_token': token}, id: widget.socio.socioId);
      }
      socio = {...socio, 'qr_token': token};
    }
    if (mounted) {
      setState(() {
        _socio = socio;
        _token = token;
        _cargando = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    return Scaffold(
      appBar: AppBar(title: const Text('Código QR')),
      body: _cargando || _token == null
          ? const Center(child: CircularProgressIndicator())
          : SafeArea(
              child: ListView(
                padding: const EdgeInsets.all(24),
                children: [
                  Center(
                    child: AvatarSocio(
                      foto: _socio!['foto'] as String?,
                      nombre: widget.socio.nombre,
                      tamano: 84,
                    ),
                  ),
                  const SizedBox(height: 12),
                  Text(widget.socio.nombre, style: t.textTheme.titleLarge, textAlign: TextAlign.center),
                  const SizedBox(height: 24),
                  Superficie(
                    padding: const EdgeInsets.all(22),
                    child: Column(
                      children: [
                        Container(
                          padding: const EdgeInsets.all(14),
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(radioTarjeta),
                          ),
                          child: QrImageView(
                            data: datoQr(widget.socio.socioId, _token!),
                            version: QrVersions.auto,
                            size: 230,
                            backgroundColor: Colors.white,
                          ),
                        ),
                        const SizedBox(height: 16),
                        Text('Muestra este código en la entrada', style: etiqueta(context)),
                      ],
                    ),
                  ),
                  const SizedBox(height: 18),
                  Text(
                    'El código es personal e intransferible. Si se pierde, '
                    'genera uno nuevo editando al socio.',
                    style: TextStyle(fontSize: 12, color: t.colorScheme.onSurfaceVariant),
                    textAlign: TextAlign.center,
                  ),
                ],
              ),
            ),
    );
  }
}

class PantallaEscanear extends StatefulWidget {
  const PantallaEscanear({super.key});

  @override
  State<PantallaEscanear> createState() => _EstadoEscanear();
}

class _EstadoEscanear extends State<PantallaEscanear> {
  bool _procesando = false;
  bool _registrando = false;

  Future<void> _leer(String raw) async {
    if (_procesando) return;
    final partes = raw.split('|');
    if (partes.length != 3 || partes[0] != _prefijo) {
      aviso(context, 'No es un código de socio de este gimnasio.');
      return;
    }
    final id = int.tryParse(partes[1]);
    if (id == null) return;
    final perfil = Autenticacion.cambios.value;
    if (perfil != null && perfil.esSocio && perfil.socioId != id) {
      aviso(context, 'Solo puedes usar tu propio código QR.');
      return;
    }
    setState(() => _procesando = true);
    final db = await BD.instancia.db;
    final socios = await db.query('socios', where: 'id = ?', whereArgs: [id]);
    if (socios.isEmpty || !mounted) {
      if (mounted) setState(() => _procesando = false);
      return;
    }
    final socio = socios.first;
    final token = socio['qr_token'] as String?;
    if (token != partes[2]) {
      if (mounted) {
        aviso(context, 'Código no válido para este socio.');
        setState(() => _procesando = false);
      }
      return;
    }
    final planes = await db.rawQuery(
        'SELECT MAX(fin) AS fin FROM socio_membresias WHERE socio_id = ?', [id]);
    final fin = planes.first['fin'] as String?;
    final vigente = fin != null && fin.compareTo(fmtFecha(DateTime.now())) >= 0;

    if (!mounted) return;
    await showModalBottomSheet<void>(
      context: context,
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 20, 20, 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              AvatarSocio(foto: socio['foto'] as String?, nombre: '${socio['nombre']}', tamano: 110),
              const SizedBox(height: 12),
              Text('${socio['nombre']}', style: Theme.of(ctx).textTheme.titleLarge),
              const SizedBox(height: 14),
              FranjaEstado(
                ok: vigente,
                texto: fin == null ? 'Sin membresía' : vigente ? 'Membresía vigente' : 'Membresía vencida',
                detalle: fin == null ? 'Sin plan registrado' : 'Vence el ${fechaCorta(fin)}',
              ),
              const SizedBox(height: 18),
              BotonPrincipal(
                texto: 'Registrar entrada',
                icono: Icons.fingerprint,
                cargando: _registrando,
                onPressed: () async {
                  setState(() => _registrando = true);
                  final r = await registrarEntrada(context, socioId: id, metodo: 'qr');
                  if (mounted) setState(() => _registrando = false);
                  if (r.registrada) {
                    if (ctx.mounted) Navigator.pop(ctx);
                    if (mounted) aviso(context, r.mensaje);
                  } else if (r.mensaje != 'Acción cancelada' && mounted) {
                    aviso(context, r.mensaje);
                  }
                },
              ),
              const SizedBox(height: 8),
              TextButton(
                onPressed: () => Navigator.pop(ctx),
                child: const Text('Cancelar'),
              ),
            ],
          ),
        ),
      ),
    );
    if (mounted) setState(() => _procesando = false);
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Escanear QR')),
        body: Stack(
          children: [
            MobileScanner(
              onDetect: (capture) {
                final raw = capture.barcodes.isEmpty ? null : capture.barcodes.first.rawValue;
                if (raw != null) _leer(raw);
              },
              errorBuilder: (ctx, error) => Center(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Text(
                    'No se pudo abrir la cámara: ${error.errorDetails?.message ?? error}. '
                    'Revisa el permiso de cámara.',
                    textAlign: TextAlign.center,
                  ),
                ),
              ),
            ),
            if (_procesando)
              const ColoredBox(
                color: Color(0x99000000),
                child: Center(child: CircularProgressIndicator()),
              ),
          ],
        ),
      );
}
