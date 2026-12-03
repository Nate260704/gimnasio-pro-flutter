// Lista de avisos del gimnasio.

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';

import 'auth.dart';
import 'bd.dart';
import 'foto_socio.dart';
import 'nube.dart';
import 'tema.dart';
import 'util.dart';
import 'widgets.dart';

/// Mensaje listo para WhatsApp según el estado de la membresía.
String mensajeAviso(String nombre, String? fin) {
  final n = nombre.trim().split(' ').first;
  final hoy = fmtFecha(DateTime.now());
  if (fin == null) {
    return 'Hola $n 👋 Te recordamos que no tenemos una membresía vigente registrada a tu nombre. '
        'Pásanos a regularizarla y seguimos entrenando juntos. 💪';
  }
  final vencida = fin.compareTo(hoy) < 0;
  return vencida
      ? 'Hola $n 👋 Tu membresía venció el ${fechaCorta(fin)}. '
          'Puedes renovarla hoy y volver a entrenar. ¿Te esperamos? 💪'
      : 'Hola $n 👋 Tu membresía vence el ${fechaCorta(fin)}. '
          'Renueva a tiempo para seguir sin interrupciones. 💪';
}

/// Abre WhatsApp con el mensaje ya escrito. Si no hay WhatsApp, copia el texto.
Future<void> enviarAviso(BuildContext context, {required Map<String, Object?> socio}) async {
  String? fin = socio['fin'] as String?;
  if (!socio.containsKey('fin')) {
    final db = await BD.instancia.db;
    final r = await db.rawQuery(
        'SELECT MAX(fin) AS fin FROM socio_membresias WHERE socio_id = ?',
        [(socio['id'] as num).toInt()]);
    fin = r.first['fin'] as String?;
  }
  final nombre = '${socio['nombre'] ?? ''}';
  final mensaje = mensajeAviso(nombre, fin);
  final telefono = telefonoWhatsApp(socio['telefono'] as String?);
  if (telefono.isEmpty) {
    await Clipboard.setData(ClipboardData(text: mensaje));
    if (context.mounted) aviso(context, 'Sin teléfono: mensaje copiado al portapapeles.');
    return;
  }
  final uri = Uri.https('wa.me', '/$telefono', {'text': mensaje});
  try {
    if (await canLaunchUrl(uri)) {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    } else {
      await Clipboard.setData(ClipboardData(text: mensaje));
      if (context.mounted) aviso(context, 'No se pudo abrir WhatsApp: mensaje copiado.');
    }
  } catch (_) {
    await Clipboard.setData(ClipboardData(text: mensaje));
    if (context.mounted) aviso(context, 'Mensaje copiado al portapapeles.');
  }
}

class PantallaAvisos extends StatefulWidget {
  const PantallaAvisos({super.key});

  @override
  State<PantallaAvisos> createState() => _EstadoAvisos();
}

class _EstadoAvisos extends State<PantallaAvisos> {
  // Avisos que se muestran en la lista de esta pantalla.
  List<Map<String, Object?>> _filas = [];
  bool _porVencer = true;
  bool _cargando = true;

  @override
  void initState() {
    super.initState();
    _cargar();
    Nube.cambios.addListener(_cargar);
  }

  @override
  void dispose() {
    Nube.cambios.removeListener(_cargar);
    super.dispose();
  }

  Future<void> _cargar() async {
    final db = await BD.instancia.db;
    // Un socio únicamente ve su propio aviso; el personal ve todos.
    final socioId = Autenticacion.cambios.value?.socioId;
    final filas = socioId == null
        ? await db.rawQuery('''
            SELECT s.id, s.nombre, s.telefono, s.foto, MAX(sm.fin) AS fin
            FROM socios s LEFT JOIN socio_membresias sm ON sm.socio_id = s.id
            GROUP BY s.id ORDER BY fin''')
        : await db.rawQuery('''
            SELECT s.id, s.nombre, s.telefono, s.foto, MAX(sm.fin) AS fin
            FROM socios s LEFT JOIN socio_membresias sm ON sm.socio_id = s.id
            WHERE s.id = ?
            GROUP BY s.id ORDER BY fin''', [socioId]);
    if (mounted) {
      setState(() {
        _filas = filas;
        _cargando = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final hoy = fmtFecha(DateTime.now());
    final lim = fmtFecha(DateTime.now().add(const Duration(days: 7)));
    final esSocio = Autenticacion.esSocio;
    final visibles = _filas.where((f) {
      final fin = f['fin'] as String?;
      if (fin == null) return !_porVencer;
      return _porVencer ? fin.compareTo(hoy) >= 0 && fin.compareTo(lim) <= 0 : fin.compareTo(hoy) < 0;
    }).toList();

    return Scaffold(
      appBar: AppBar(title: Text(esSocio ? 'Mis avisos' : 'Avisos de vencimiento')),
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 8),
              child: Row(
                children: [
                  Expanded(
                    child: ChipFiltro(
                      texto: 'Por vencer (7 días)',
                      seleccionado: _porVencer,
                      onTap: () => setState(() => _porVencer = true),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: ChipFiltro(
                      texto: 'Vencidos',
                      seleccionado: !_porVencer,
                      onTap: () => setState(() => _porVencer = false),
                    ),
                  ),
                ],
              ),
            ),
            Expanded(
              child: _cargando
                  ? const Padding(padding: EdgeInsets.all(20), child: BloquesCarga())
                  : visibles.isEmpty
                      ? EstadoVacio(
                          icono: Icons.chat_bubble_outline,
                          titulo: esSocio
                              ? (_porVencer
                                  ? 'Tu membresía no vence esta semana'
                                  : 'No tienes vencimientos')
                              : (_porVencer ? 'Nadie vence esta semana' : 'No hay vencidos'),
                          detalle: esSocio
                              ? 'Aquí verás solo avisos de tu membresía.'
                              : 'Los avisos aparecerán aquí automáticamente.',
                        )
                      : ListView.separated(
                          padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
                          itemCount: visibles.length,
                          separatorBuilder: (_, __) => const SizedBox(height: 8),
                          itemBuilder: (_, i) {
                            final f = visibles[i];
                            final fin = f['fin'] as String?;
                            return Superficie(
                              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                              child: Row(
                                children: [
                                  AvatarSocio(
                                      foto: f['foto'] as String?,
                                      nombre: '${f['nombre']}',
                                      tamano: 46),
                                  const SizedBox(width: 12),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Text('${f['nombre']}',
                                            style: const TextStyle(fontWeight: FontWeight.w700)),
                                        Text(
                                          fin == null ? 'Sin membresía' : 'Vence el ${fechaCorta(fin)}',
                                          style: TextStyle(
                                              fontSize: 12,
                                              color: _porVencer ? exito : peligro),
                                        ),
                                      ],
                                    ),
                                  ),
                                  if (esSocio)
                                    const Icon(Icons.notifications_none, color: exito)
                                  else
                                    FilledButton.icon(
                                      onPressed: () => enviarAviso(context, socio: f),
                                      icon: const Icon(Icons.chat, size: 18),
                                      label: const Text('Avisar'),
                                      style: FilledButton.styleFrom(
                                          minimumSize: const Size(0, 44),
                                          backgroundColor: exito,
                                          foregroundColor: Colors.white),
                                    ),
                                ],
                              ),
                            );
                          },
                        ),
            ),
          ],
        ),
      ),
    );
  }
}
