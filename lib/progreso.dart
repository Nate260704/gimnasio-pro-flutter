// Graficas de progreso fisico: peso y medidas.

import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';

import 'ajustes.dart';
import 'bd.dart';
import 'nube.dart';
import 'rutas.dart';
import 'tema.dart';
import 'util.dart';
import 'widgets.dart';

class PantallaProgreso extends StatefulWidget {
  final ArgsSocio socio;
  const PantallaProgreso({super.key, required this.socio});

  @override
  State<PantallaProgreso> createState() => _EstadoProgreso();
}

class _EstadoProgreso extends State<PantallaProgreso> {
  // Mediciones del socio, usadas para construir su evolución.
  List<Map<String, Object?>> _filas = [];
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
    final filas = await db.query('progreso',
        where: 'socio_id = ?', whereArgs: [widget.socio.socioId], orderBy: 'fecha');
    if (mounted) {
      setState(() {
        _filas = filas;
        _cargando = false;
      });
    }
  }

  Future<void> _nuevo() async {
    final clave = GlobalKey<FormState>();
    final peso = TextEditingController();
    final cintura = TextEditingController();
    final pecho = TextEditingController();
    final brazo = TextEditingController();
    final nota = TextEditingController();
    final u = Ajustes.unidadPeso.value;
    final minPeso = kgAUnidad(20);
    final maxPeso = kgAUnidad(400);
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Nueva medición'),
        content: SingleChildScrollView(
          child: Form(
            key: clave,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextFormField(
                  controller: peso,
                  keyboardType: const TextInputType.numberWithOptions(decimal: true),
                  decoration: InputDecoration(labelText: 'Peso ($u) *'),
                  validator: (t) => Validar.rango(t, minPeso, maxPeso, obligatorio: true),
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: cintura,
                  keyboardType: const TextInputType.numberWithOptions(decimal: true),
                  decoration: const InputDecoration(labelText: 'Cintura (cm)'),
                  validator: (t) => Validar.rango(t, 30, 250),
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: pecho,
                  keyboardType: const TextInputType.numberWithOptions(decimal: true),
                  decoration: const InputDecoration(labelText: 'Pecho (cm)'),
                  validator: (t) => Validar.rango(t, 30, 250),
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: brazo,
                  keyboardType: const TextInputType.numberWithOptions(decimal: true),
                  decoration: const InputDecoration(labelText: 'Brazo (cm)'),
                  validator: (t) => Validar.rango(t, 10, 100),
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: nota,
                  maxLength: 120,
                  decoration: const InputDecoration(labelText: 'Nota (opcional)'),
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
    );
    if (ok == true) {
      double? opcional(String t) => double.tryParse(t.trim().replaceAll(',', '.'));
      final valor = unidadAKg(opcional(peso.text)!);
      await Nube.guardar('progreso', {
        'socio_id': widget.socio.socioId,
        'fecha': fmtFecha(DateTime.now()),
        'peso': double.parse(valor.toStringAsFixed(2)),
        'cintura': opcional(cintura.text),
        'pecho': opcional(pecho.text),
        'brazo': opcional(brazo.text),
        'nota': nota.text.trim().isEmpty ? null : nota.text.trim(),
      });
    }
    peso.dispose();
    cintura.dispose();
    pecho.dispose();
    brazo.dispose();
    nota.dispose();
    if (ok == true) _cargar();
  }

  Future<void> _borrar(Map<String, Object?> f) async {
    final ok = await confirmar(context, 'Eliminar medición', 'Se borrará la medición del ${f['fecha']}.');
    if (!ok) return;
    await Nube.eliminar('progreso', (f['id'] as num).toInt());
    _cargar();
  }

  @override
  Widget build(BuildContext context) {
    final pesos = _filas
        .where((f) => f['peso'] != null)
        .map((f) => kgAUnidad((f['peso'] as num).toDouble()))
        .toList();
    final minimo = pesos.isEmpty ? 0.0 : pesos.reduce((a, b) => a < b ? a : b) - 1;
    final maximo = pesos.isEmpty ? 1.0 : pesos.reduce((a, b) => a > b ? a : b) + 1;
    final ultimo = _filas.isEmpty ? null : _filas.last;

    // Una línea por medida con al menos dos valores registrados.
    final series = <_SerieMedida>[];
    for (final (clave, nombre, color) in <(String, String, Color)>[
      ('cintura', 'Cintura', Colors.lightBlueAccent),
      ('pecho', 'Pecho', exito),
      ('brazo', 'Brazo', Colors.amber),
    ]) {
      final puntos = <FlSpot>[
        for (var i = 0; i < _filas.length; i++)
          if (_filas[i][clave] != null)
            FlSpot(i.toDouble(), (_filas[i][clave] as num).toDouble()),
      ];
      if (puntos.length > 1) series.add(_SerieMedida(nombre, color, puntos));
    }

    return Scaffold(
      appBar: AppBar(title: Text('Progreso · ${widget.socio.nombre}')),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _nuevo,
        icon: const Icon(Icons.add),
        label: const Text('Medición'),
      ),
      body: _cargando
          ? const Padding(padding: EdgeInsets.all(20), child: BloquesCarga())
          : SafeArea(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(20, 12, 20, 100),
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Superficie(
                          child: Text(pesos.isEmpty ? '—' : '${pesos.last.toStringAsFixed(1)} ${Ajustes.unidadPeso.value}',
                              style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w800)),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Superficie(
                          child: Text(
                              ultimo == null || ultimo['cintura'] == null ? '—' : '${ultimo['cintura']} cm',
                              style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w800)),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Superficie(
                          child: Text('${_filas.length}',
                              style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w800)),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Expanded(child: Text('Peso', style: etiqueta(context))),
                      Expanded(child: Text('Cintura', style: etiqueta(context))),
                      Expanded(child: Text('Mediciones', style: etiqueta(context))),
                    ],
                  ),
                  if (pesos.length > 1) ...[
                    const SizedBox(height: 10),
                    Builder(builder: (_) {
                      final delta = pesos.last - pesos.first;
                      final color = delta < 0
                          ? exito
                          : delta > 0
                              ? Theme.of(context).colorScheme.primary
                              : Theme.of(context).colorScheme.onSurfaceVariant;
                      return Text(
                        '${delta > 0 ? '+' : ''}${delta.toStringAsFixed(1)} ${Ajustes.unidadPeso.value} desde la primera medición',
                        style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: color),
                      );
                    }),
                  ],
                  const SizedBox(height: 22),
                  if (pesos.length > 1)
                    Superficie(
                      child: SizedBox(
                        height: 200,
                        child: LineChart(
                          LineChartData(
                            minY: minimo,
                            maxY: maximo,
                            borderData: FlBorderData(show: false),
                            gridData: const FlGridData(show: false),
                            titlesData: const FlTitlesData(show: false),
                            lineBarsData: [
                              LineChartBarData(
                                spots: [
                                  for (var i = 0; i < pesos.length; i++)
                                    FlSpot(i.toDouble(), pesos[i]),
                                ],
                                isCurved: true,
                                color: Theme.of(context).colorScheme.primary,
                                barWidth: 3,
                                dotData: const FlDotData(show: true),
                                belowBarData: BarAreaData(
                                  show: true,
                                  color: Theme.of(context).colorScheme.primary.withAlpha(35),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  if (series.isNotEmpty) ...[
                    const SizedBox(height: 14),
                    Superficie(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text('Medidas corporales (cm)',
                              style: TextStyle(fontWeight: FontWeight.w800)),
                          const SizedBox(height: 10),
                          Wrap(
                            spacing: 14,
                            children: [
                              for (final m in series)
                                Row(mainAxisSize: MainAxisSize.min, children: [
                                  Container(
                                    width: 10,
                                    height: 10,
                                    decoration:
                                        BoxDecoration(color: m.color, shape: BoxShape.circle),
                                  ),
                                  const SizedBox(width: 6),
                                  Text(m.nombre, style: const TextStyle(fontSize: 12)),
                                ]),
                            ],
                          ),
                          const SizedBox(height: 12),
                          SizedBox(
                            height: 200,
                            child: LineChart(
                              LineChartData(
                                borderData: FlBorderData(show: false),
                                gridData: const FlGridData(show: false),
                                titlesData: const FlTitlesData(show: false),
                                lineBarsData: [
                                  for (final m in series)
                                    LineChartBarData(
                                      spots: m.puntos,
                                      isCurved: true,
                                      color: m.color,
                                      barWidth: 3,
                                      dotData: const FlDotData(show: true),
                                    ),
                                ],
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                  const SizedBox(height: 22),
                  TituloPantalla(titulo: 'Historial'),
                  const SizedBox(height: 8),
                  if (_filas.isEmpty)
                    const EstadoVacio(
                      icono: Icons.monitor_weight_outlined,
                      titulo: 'Sin mediciones',
                      detalle: 'Registra peso y medidas para ver la evolución.',
                    )
                  else
                    Superficie(
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
                      child: Column(
                        children: [
                          for (final f in _filas.reversed)
                            ListTile(
                              contentPadding: EdgeInsets.zero,
                              title: Text(
                                  '${fmtPeso(f['peso'] as num?)} · ${f['cintura'] ?? '—'} cm'
                                  '${f['brazo'] == null ? '' : ' · brazo ${f['brazo']} cm'}',
                                  style: const TextStyle(fontWeight: FontWeight.w700)),
                              subtitle: Text('${f['fecha']} ${f['nota'] ?? ''}'),
                              trailing: IconButton(
                                icon: const Icon(Icons.delete_outline, size: 20),
                                onPressed: () => _borrar(f),
                              ),
                            ),
                        ],
                      ),
                    ),
                ],
              ),
            ),
    );
  }
}

class _SerieMedida {
  final String nombre;
  final Color color;
  final List<FlSpot> puntos;
  const _SerieMedida(this.nombre, this.color, this.puntos);
}
