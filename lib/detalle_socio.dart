// Ficha del socio: datos, membresia, rutinas, pagos y progreso.

import 'package:flutter/material.dart';
import 'auth.dart';
import 'avisos.dart';
import 'bd.dart';
import 'foto_socio.dart';
import 'modulos.dart';
import 'nube.dart';
import 'pagos.dart';
import 'rutas.dart';
import 'tema.dart';
import 'util.dart';
import 'widgets.dart';

class PantallaDetalleSocio extends StatefulWidget {
  final ArgsSocio socio;
  const PantallaDetalleSocio({super.key, required this.socio});

  @override
  State<PantallaDetalleSocio> createState() => _EstadoDetalleSocio();
}

class _EstadoDetalleSocio extends State<PantallaDetalleSocio> {
  Map<String, Object?>? _socio;
  // Actividad y pagos asociados al socio que se está consultando.
  List<Map<String, Object?>> _historial = [];
  List<Map<String, Object?>> _pagos = [];
  String? _fin;
  String? _plan;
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
    final socios = await db.query('socios', where: 'id = ?', whereArgs: [widget.socio.socioId]);
    final planes = await db.rawQuery('''
      SELECT sm.id, sm.inicio, sm.fin, m.nombre AS plan, m.precio
      FROM socio_membresias sm JOIN membresias m ON m.id = sm.membresia_id
      WHERE sm.socio_id = ? ORDER BY sm.fin DESC''', [widget.socio.socioId]);
    final pagos = await db.rawQuery('''
      SELECT p.*, m.nombre AS plan FROM pagos p
      LEFT JOIN membresias m ON m.id = p.membresia_id
      WHERE p.socio_id = ? ORDER BY p.fecha DESC LIMIT 8''', [widget.socio.socioId]);
    if (!mounted) return;
    setState(() {
      _socio = socios.isEmpty ? null : socios.first;
      _historial = planes.take(5).toList();
      _pagos = pagos;
      _fin = planes.isEmpty ? null : '${planes.first['fin']}';
      _plan = planes.isEmpty ? null : '${planes.first['plan']}';
      _cargando = false;
    });
  }

  bool get _vigente {
    final f = _fin;
    return f != null && f.compareTo(fmtFecha(DateTime.now())) >= 0;
  }

  Future<void> _editar() async {
    final modulo = modulos.firstWhere((m) => m.tabla == 'socios');
    final ok = await Navigator.pushNamed(
      context,
      Rutas.formulario,
      arguments: ArgsFormulario(modulo, _socio),
    );
    if (ok == true) _cargar();
  }

  Future<void> _eliminar() async {
    final ok = await confirmar(context, 'Eliminar socio',
        'Se borrarán sus membresías, pagos y asistencias. Esta acción no se puede deshacer.');
    if (!ok) return;
    try {
      await Nube.eliminar('socios', widget.socio.socioId);
      if (mounted) Navigator.pop(context, true);
    } on ErrorRelacionados {
      if (mounted) aviso(context, 'No se puede eliminar: tiene registros relacionados.');
    } catch (_) {
      if (mounted) aviso(context, 'No se pudo eliminar. Revisa la conexión.');
    }
  }

  Future<void> _renovar() async {
    final db = await BD.instancia.db;
    final planes = await db.query('membresias', orderBy: 'nombre');
    if (!mounted) return;
    if (planes.isEmpty) {
      aviso(context, 'Primero crea un plan en Más → Gestión → Membresías.');
      return;
    }
    final suscripciones = await db.query('socio_membresias',
        columns: ['membresia_id'],
        where: 'socio_id = ?',
        whereArgs: [widget.socio.socioId],
        orderBy: 'fin DESC');
    int? elegido = suscripciones.isEmpty
        ? (planes.first['id'] as num).toInt()
        : (suscripciones.first['membresia_id'] as num).toInt();

    if (!mounted) return;
    final membresiaId = await showDialog<int>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Renovar membresía'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text('Se sumará el tiempo al vencimiento actual.', style: etiqueta(ctx)),
            const SizedBox(height: 12),
            DropdownButtonFormField<int>(
              initialValue: elegido,
              isExpanded: true,
              items: [
                for (final m in planes)
                  DropdownMenuItem<int>(
                    value: (m['id'] as num).toInt(),
                    child: Text('${m['nombre']} · ${money(m['precio'] as num?)}'),
                  ),
              ],
              onChanged: (v) => elegido = v,
            ),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancelar')),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, elegido),
            child: const Text('Renovar'),
          ),
        ],
      ),
    );
    if (membresiaId == null || !mounted) return;
    final fila = planes.firstWhere((m) => (m['id'] as num).toInt() == membresiaId);
    await renovarMembresia(
      context,
      socioId: widget.socio.socioId,
      membresiaId: membresiaId,
      monto: (fila['precio'] as num?)?.toDouble() ?? 0,
      nota: 'Renovación desde perfil',
    );
    _cargar();
  }

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    final s = _socio;
    final esSocio = Autenticacion.esSocio;
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.socio.nombre),
        actions: [
          if (!esSocio)
            IconButton(tooltip: 'Editar', icon: const Icon(Icons.edit_outlined), onPressed: _editar),
        ],
      ),
      floatingActionButton: esSocio
          ? null
          : FloatingActionButton.extended(
              onPressed: _renovar,
              icon: const Icon(Icons.autorenew),
              label: const Text('Renovar'),
            ),
      body: _cargando
          ? const Padding(padding: EdgeInsets.all(20), child: BloquesCarga(cantidad: 4))
          : s == null
              ? const EstadoVacio(icono: Icons.person_off, titulo: 'El socio ya no existe')
              : SafeArea(
                  child: ListView(
                    padding: const EdgeInsets.fromLTRB(20, 12, 20, 100),
                    children: [
                      Center(
                        child: AvatarSocio(
                          foto: s['foto'] as String?,
                          nombre: '${s['nombre']}',
                          tamano: 120,
                          ampliable: true,
                        ),
                      ),
                      const SizedBox(height: 14),
                      Text('${s['nombre']}', style: t.textTheme.displaySmall, textAlign: TextAlign.center),
                      const SizedBox(height: 4),
                      Text('${s['telefono'] ?? 'Sin teléfono'}',
                          style: etiqueta(context), textAlign: TextAlign.center),
                      if (s['objetivo'] != null || s['altura_cm'] != null) ...[
                        const SizedBox(height: 4),
                        Text(
                          [
                            if (s['objetivo'] != null) '${s['objetivo']}',
                            if (s['altura_cm'] != null) '${s['altura_cm']} cm',
                          ].join(' · '),
                          style: etiqueta(context),
                          textAlign: TextAlign.center,
                        ),
                      ],
                      if ('${s['notas'] ?? ''}'.isNotEmpty) ...[
                        const SizedBox(height: 4),
                        Text('${s['notas']}',
                            style: etiqueta(context), textAlign: TextAlign.center),
                      ],
                      const SizedBox(height: 20),
                      FranjaEstado(
                        ok: _vigente,
                        texto: _fin == null ? 'Sin membresía' : _vigente ? 'Membresía vigente' : 'Membresía vencida',
                        detalle: _fin == null
                            ? 'Registra un pago para activar su plan'
                            : '${_plan ?? 'Plan'} · ${_vigente ? 'Vence' : 'Venció'} el ${fechaCorta(_fin!)}',
                      ),
                      const SizedBox(height: 12),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          ActionChip(
                            avatar: const Icon(Icons.qr_code, size: 18),
                            label: const Text('Código QR'),
                            onPressed: () => Navigator.pushNamed(context, Rutas.qr, arguments: widget.socio),
                          ),
                          if (!esSocio)
                            ActionChip(
                              avatar: const Icon(Icons.chat_bubble_outline, size: 18),
                              label: const Text('Avisar por WhatsApp'),
                              onPressed: () => enviarAviso(context, socio: s),
                            ),
                          ActionChip(
                            avatar: const Icon(Icons.trending_up, size: 18),
                            label: const Text('Progreso'),
                            onPressed: () => Navigator.pushNamed(context, Rutas.progreso, arguments: widget.socio),
                          ),
                          if (!esSocio)
                            ActionChip(
                              avatar: const Icon(Icons.receipt_long_outlined, size: 18),
                              label: const Text('Pagos'),
                              onPressed: () => Navigator.pushNamed(context, Rutas.pagos),
                            ),
                        ],
                      ),
                      const SizedBox(height: 26),
                      TituloPantalla(titulo: 'Membresías'),
                      const SizedBox(height: 8),
                      if (_historial.isEmpty)
                        const EstadoVacio(icono: Icons.card_membership, titulo: 'Sin membresías')
                      else
                        Superficie(
                          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
                          child: Column(
                            children: [
                              for (final h in _historial)
                                ListTile(
                                  contentPadding: EdgeInsets.zero,
                                  title: Text('${h['plan']}', style: const TextStyle(fontWeight: FontWeight.w700)),
                                  subtitle: Text('${h['inicio']} → ${h['fin']}'),
                                  trailing: Text(money(h['precio'] as num?)),
                                ),
                            ],
                          ),
                        ),
                      const SizedBox(height: 24),
                      TituloPantalla(titulo: 'Últimos pagos'),
                      const SizedBox(height: 8),
                      if (_pagos.isEmpty)
                        const EstadoVacio(icono: Icons.receipt_long, titulo: 'Sin pagos registrados')
                      else
                        Superficie(
                          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
                          child: Column(
                            children: [
                              for (final p in _pagos)
                                ListTile(
                                  contentPadding: EdgeInsets.zero,
                                  title: Text('${p['plan'] ?? 'Pago'}', style: const TextStyle(fontWeight: FontWeight.w700)),
                                  subtitle: Text('${p['fecha']} · ${p['metodo'] ?? 'Efectivo'}'),
                                  trailing: Text(money(p['monto'] as num?),
                                      style: TextStyle(color: exito, fontWeight: FontWeight.w700)),
                                ),
                            ],
                          ),
                        ),
                      if (Autenticacion.esAdmin) ...[
                        const SizedBox(height: 28),
                        OutlinedButton.icon(
                          onPressed: _eliminar,
                          icon: const Icon(Icons.delete_outline, size: 18),
                          label: const Text('Eliminar socio'),
                          style: OutlinedButton.styleFrom(foregroundColor: peligro),
                        ),
                      ],
                    ],
                  ),
                ),
    );
  }
}
