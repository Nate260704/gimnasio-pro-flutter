// Registro de pagos y renovacion de membresias.

import 'package:flutter/material.dart';
import 'bd.dart';
import 'exportar.dart';
import 'nube.dart';
import 'tema.dart';
import 'util.dart';
import 'widgets.dart';

const metodosPago = ['Efectivo', 'Transferencia', 'Tarjeta', 'QR'];

/// Registra el cobro y crea la suscripción nueva, sumando el tiempo al
/// vencimiento que ya tenía el socio (así no se pierden días).
Future<void> renovarMembresia(
  BuildContext context, {
  required int socioId,
  required int membresiaId,
  required double monto,
  String metodo = 'Efectivo',
  String nota = 'Renovación',
}) async {
  final db = await BD.instancia.db;
  final planes = await db.query('membresias', where: 'id = ?', whereArgs: [membresiaId]);
  if (planes.isEmpty) {
    if (context.mounted) aviso(context, 'No existe ese plan.');
    return;
  }
  final dias = (planes.first['duracion_dias'] as num?)?.toInt() ?? 30;
  final fecha = await db.rawQuery(
      "SELECT MAX(fin) AS fin FROM socio_membresias WHERE socio_id = ?", [socioId]);
  final ultimo = fecha.first['fin'] as String?;
  final hoy = DateTime.now();
  final base = ultimo != null && DateTime.tryParse(ultimo) != null && ultimo.compareTo(fmtFecha(hoy)) >= 0
      ? DateTime.parse(ultimo)
      : hoy;
  final fin = base.add(Duration(days: dias));

  await Nube.guardar('pagos', {
    'socio_id': socioId,
    'membresia_id': membresiaId,
    'fecha': fmtFechaHora(DateTime.now()),
    'monto': monto,
    'metodo': metodo,
    'nota': nota,
  });
  await Nube.guardar('socio_membresias', {
    'socio_id': socioId,
    'membresia_id': membresiaId,
    'inicio': fmtFecha(base),
    'fin': fmtFecha(fin),
  });
  if (context.mounted) aviso(context, 'Membresía renovada hasta el ${fechaCorta(fmtFecha(fin))}');
}

class PantallaPagos extends StatefulWidget {
  const PantallaPagos({super.key});

  @override
  State<PantallaPagos> createState() => _EstadoPagos();
}

class _EstadoPagos extends State<PantallaPagos> {
  // Pagos existentes y opciones para asociar un socio y un plan.
  List<Map<String, Object?>> _filas = [];
  List<Map<String, Object?>> _socios = [];
  List<Map<String, Object?>> _planes = [];
  bool _cargando = true;
  String _busca = '';
  int? _filtroSocio;
  final _control = TextEditingController();

  @override
  void initState() {
    super.initState();
    _cargar();
    Nube.cambios.addListener(_cargar);
  }

  @override
  void dispose() {
    _control.dispose();
    Nube.cambios.removeListener(_cargar);
    super.dispose();
  }

  Future<void> _cargar() async {
    final db = await BD.instancia.db;
    final filas = await db.rawQuery('''
      SELECT p.*, s.nombre AS socio, m.nombre AS plan
      FROM pagos p JOIN socios s ON s.id = p.socio_id
      LEFT JOIN membresias m ON m.id = p.membresia_id
      ORDER BY p.fecha DESC LIMIT 300''');
    final socios = await db.query('socios', orderBy: 'nombre');
    final planes = await db.query('membresias', orderBy: 'nombre');
    if (mounted) {
      setState(() {
        _filas = filas;
        _socios = socios;
        _planes = planes;
        _cargando = false;
      });
    }
  }

  List<Map<String, Object?>> get _visibles {
    final q = _busca.toLowerCase().trim();
    return _filas.where((f) {
      if (_filtroSocio != null && f['socio_id'] != _filtroSocio) return false;
      return '${f['socio']} ${f['plan'] ?? ''} ${f['nota'] ?? ''}'.toLowerCase().contains(q);
    }).toList();
  }

  Future<void> _nuevo() async {
    if (_socios.isEmpty || _planes.isEmpty) {
      aviso(context, 'Registra primero socios y planes de membresía.');
      return;
    }
    int? socio = _socios.first['id'] as int;
    int plan = (_planes.first['id'] as num).toInt();
    final monto = TextEditingController(
        text: (_planes.first['precio'] as num?)?.toStringAsFixed(2) ?? '0');
    String metodo = metodosPago.first;
    bool renovar = true;
    final clave = GlobalKey<FormState>();

    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialog) => AlertDialog(
          title: const Text('Registrar pago'),
          content: SingleChildScrollView(
            child: Form(
              key: clave,
              child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                DropdownButtonFormField<int>(
                  initialValue: socio,
                  isExpanded: true,
                  decoration: const InputDecoration(labelText: 'Socio'),
                  items: [
                    for (final s in _socios)
                      DropdownMenuItem<int>(
                          value: (s['id'] as num).toInt(), child: Text('${s['nombre']}')),
                  ],
                  onChanged: (v) => setDialog(() => socio = v),
                ),
                const SizedBox(height: 12),
                DropdownButtonFormField<int>(
                  initialValue: plan,
                  isExpanded: true,
                  decoration: const InputDecoration(labelText: 'Plan'),
                  items: [
                    for (final p in _planes)
                      DropdownMenuItem<int>(
                        value: (p['id'] as num).toInt(),
                        child: Text('${p['nombre']} · ${money(p['precio'] as num?)}'),
                      ),
                  ],
                  onChanged: (v) {
                    if (v == null) return;
                    setDialog(() {
                      plan = v;
                      final p = _planes.firstWhere((x) => (x['id'] as num).toInt() == v);
                      monto.text = (p['precio'] as num?)?.toStringAsFixed(2) ?? '0';
                    });
                  },
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: monto,
                  keyboardType: const TextInputType.numberWithOptions(decimal: true),
                  decoration: const InputDecoration(labelText: 'Monto'),
                  validator: (t) => Validar.rango(t, 1, 100000, obligatorio: true),
                ),
                const SizedBox(height: 12),
                DropdownButtonFormField<String>(
                  initialValue: metodo,
                  isExpanded: true,
                  decoration: const InputDecoration(labelText: 'Método'),
                  items: [for (final m in metodosPago) DropdownMenuItem(value: m, child: Text(m))],
                  onChanged: (v) => setDialog(() => metodo = v ?? metodosPago.first),
                ),
                const SizedBox(height: 6),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Renovar membresía'),
                  subtitle: const Text('Crea la suscripción con este pago'),
                  value: renovar,
                  onChanged: (v) => setDialog(() => renovar = v),
                ),
              ],
            ),
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancelar')),
            FilledButton(
              onPressed: () {
                if (clave.currentState!.validate()) Navigator.pop(ctx, true);
              },
              child: const Text('Guardar'),
            ),
          ],
        ),
      ),
    );
    if (ok != true || socio == null || !mounted) return;
    final valor = double.tryParse(monto.text.replaceAll(',', '.')) ?? 0;
    if (renovar) {
      await renovarMembresia(context,
          socioId: socio!, membresiaId: plan, monto: valor, metodo: metodo);
    } else {
      await Nube.guardar('pagos', {
        'socio_id': socio,
        'membresia_id': plan,
        'fecha': fmtFechaHora(DateTime.now()),
        'monto': valor,
        'metodo': metodo,
        'nota': 'Pago registrado',
      });
      if (mounted) aviso(context, 'Pago registrado');
    }
    monto.dispose();
    _cargar();
  }

  @override
  Widget build(BuildContext context) {
    final visibles = _visibles;
    final total = visibles.fold<double>(
        0, (s, f) => s + ((f['monto'] as num?)?.toDouble() ?? 0));
    return Scaffold(
      appBar: AppBar(
        title: const Text('Pagos'),
        actions: [
          IconButton(
            tooltip: 'Exportar CSV',
            icon: const Icon(Icons.ios_share),
            onPressed: () => exportarCsv(
              context,
              nombre: 'pagos',
              encabezados: ['Fecha', 'Socio', 'Plan', 'Monto', 'Método', 'Nota'],
              filas: [
                for (final f in visibles)
                  [f['fecha'], f['socio'], f['plan'], f['monto'], f['metodo'], f['nota']],
              ],
            ),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _nuevo,
        icon: const Icon(Icons.add),
        label: const Text('Registrar pago'),
      ),
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 8),
              child: BarraBusqueda(
                control: _control,
                hint: 'Buscar socio o plan',
                onChanged: (v) => setState(() => _busca = v),
              ),
            ),
            SizedBox(
              height: 40,
              child: ListView(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 20),
                children: [
                  Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: ChipFiltro(
                      texto: 'Todos',
                      seleccionado: _filtroSocio == null,
                      onTap: () => setState(() => _filtroSocio = null),
                    ),
                  ),
                  for (final s in _socios.take(20))
                    Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: ChipFiltro(
                        texto: '${s['nombre']}'.split(' ').first,
                        seleccionado: _filtroSocio == s['id'],
                        onTap: () => setState(() => _filtroSocio = s['id'] as int),
                      ),
                    ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 4),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text('${visibles.length} pagos', style: etiqueta(context)),
                  Text(money(total),
                      style: TextStyle(color: exito, fontWeight: FontWeight.w800, fontSize: 16)),
                ],
              ),
            ),
            Expanded(
              child: _cargando
                  ? const Padding(padding: EdgeInsets.all(20), child: BloquesCarga())
                  : visibles.isEmpty
                      ? const EstadoVacio(
                          icono: Icons.receipt_long,
                          titulo: 'Sin pagos',
                          detalle: 'Registra el primero con el botón +.',
                        )
                      : ListView.separated(
                          padding: const EdgeInsets.fromLTRB(20, 8, 20, 100),
                          itemCount: visibles.length,
                          separatorBuilder: (_, __) => const SizedBox(height: 8),
                          itemBuilder: (_, i) {
                            final f = visibles[i];
                            return Superficie(
                              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                              child: Row(
                                children: [
                                  Container(
                                    padding: const EdgeInsets.all(10),
                                    decoration: BoxDecoration(
                                      color: exito.withAlpha(30),
                                      borderRadius: BorderRadius.circular(12),
                                    ),
                                    child: const Icon(Icons.payments_outlined, color: exito),
                                  ),
                                  const SizedBox(width: 12),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Text('${f['socio']}',
                                            style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16)),
                                        Text('${f['plan'] ?? 'Pago'} · ${f['fecha']}',
                                            style: TextStyle(fontSize: 12, color: Theme.of(context).colorScheme.onSurfaceVariant)),
                                      ],
                                    ),
                                  ),
                                  Text(money(f['monto'] as num?),
                                      style: TextStyle(color: exito, fontWeight: FontWeight.w800)),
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
