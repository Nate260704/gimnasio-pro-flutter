// Reportes y estadisticas.

import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:sqflite/sqflite.dart';

import 'bd.dart';
import 'exportar.dart';
import 'nube.dart';
import 'tema.dart';
import 'util.dart';
import 'widgets.dart';

class PantallaReportes extends StatefulWidget {
  const PantallaReportes({super.key});

  @override
  State<PantallaReportes> createState() => _EstadoReportes();
}

class _EstadoReportes extends State<PantallaReportes> {
  // Series resumidas por periodo para los gráficos del reporte.
  List<(String, int)> _asistencia = [];
  List<(String, double)> _ingresos = [];
  List<(String, int)> _clases = [];
  int _hoy = 0;
  double _ingresoMes = 0;
  int _activos = 0;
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
    final asist = await db.rawQuery('''
      SELECT substr(fecha, 1, 10) AS dia, COUNT(*) AS n FROM asistencias
      WHERE fecha >= date('now','localtime','-6 day')
      GROUP BY dia ORDER BY dia''');
    final pagos = await db.rawQuery('''
      SELECT substr(fecha, 1, 7) AS mes, SUM(monto) AS total FROM pagos
      GROUP BY mes ORDER BY mes DESC LIMIT 6''');
    final clases = await db.rawQuery('''
      SELECT c.nombre AS nombre, COUNT(i.id) AS n
      FROM clase_inscripciones i JOIN clases c ON c.id = i.clase_id
      WHERE i.semana = ? GROUP BY c.id ORDER BY n DESC LIMIT 6''', [semanaDe(DateTime.now())]);
    final hoy = Sqflite.firstIntValue(await db.rawQuery(
            "SELECT COUNT(*) FROM asistencias WHERE fecha LIKE date('now','localtime') || '%'")) ??
        0;
    final mes = Sqflite.firstIntValue(await db.rawQuery(
            "SELECT COALESCE(SUM(monto), 0) FROM pagos WHERE substr(fecha,1,7) = substr(date('now','localtime'),1,7)")) ??
        0;
    final activos = Sqflite.firstIntValue(await db.rawQuery(
        "SELECT COUNT(DISTINCT socio_id) FROM socio_membresias WHERE fin >= date('now','localtime')")) ?? 0;

    // Rellena los días sin entradas para que la gráfica no tenga huecos.
    const cortos = ['L', 'M', 'X', 'J', 'V', 'S', 'D'];
    final porDia = {for (final r in asist) '${r['dia']}': (r['n'] as num).toInt()};
    final dias = <(String, int)>[];
    for (var i = 6; i >= 0; i--) {
      final d = DateTime.now().subtract(Duration(days: i));
      final clave = fmtFecha(d);
      dias.add((cortos[d.weekday - 1], porDia[clave] ?? 0));
    }
    if (!mounted) return;
    setState(() {
      _asistencia = dias;
      _ingresos = [
        for (final r in pagos.reversed)
          ('${r['mes']}', (r['total'] as num?)?.toDouble() ?? 0),
      ];
      _clases = [
        for (final r in clases) ('${r['nombre']}', (r['n'] as num).toInt()),
      ];
      _hoy = hoy;
      _ingresoMes = mes.toDouble();
      _activos = activos;
      _cargando = false;
    });
  }

  Widget _dato(String valor, String texto) => Expanded(
        child: Superficie(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(valor, style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800)),
              const SizedBox(height: 2),
              Text(texto, style: etiqueta(context)),
            ],
          ),
        ),
      );

  Widget _grafica(List<(String, int)> datos, Color color) {
    if (datos.isEmpty) {
      return const EstadoVacio(icono: Icons.bar_chart, titulo: 'Sin datos para mostrar');
    }
    final max = datos.fold<int>(1, (m, d) => d.$2 > m ? d.$2 : m);
    return SizedBox(
      height: 220,
      child: BarChart(
        BarChartData(
          minY: 0,
          maxY: max.toDouble() + 1,
          alignment: BarChartAlignment.spaceAround,
          barGroups: [
            for (var i = 0; i < datos.length; i++)
              BarChartGroupData(
                x: i,
                barRods: [
                  BarChartRodData(
                    toY: datos[i].$2.toDouble(),
                    color: color,
                    width: 18,
                    borderRadius: const BorderRadius.vertical(top: Radius.circular(6)),
                  ),
                ],
              ),
          ],
          borderData: FlBorderData(show: false),
          gridData: const FlGridData(show: false),
          titlesData: FlTitlesData(
            topTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
            rightTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
            leftTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
            bottomTitles: AxisTitles(
              sideTitles: SideTitles(
                showTitles: true,
                reservedSize: 30,
                getTitlesWidget: (v, meta) {
                  final i = v.toInt();
                  if (i < 0 || i >= datos.length) return const SizedBox.shrink();
                  return Text(datos[i].$1,
                      style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w600));
                },
              ),
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 3,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Reportes'),
          bottom: const TabBar(
            tabs: [
              Tab(text: 'Asistencia'),
              Tab(text: 'Ingresos'),
              Tab(text: 'Clases'),
            ],
          ),
          actions: [
            IconButton(
              tooltip: 'Exportar CSV',
              icon: const Icon(Icons.ios_share),
              onPressed: () => exportarCsv(
                context,
                nombre: 'reporte_asistencia',
                encabezados: ['Día', 'Entradas'],
                filas: [for (final d in _asistencia) [d.$1, d.$2]],
              ),
            ),
          ],
        ),
        body: _cargando
            ? const Padding(padding: EdgeInsets.all(20), child: BloquesCarga())
            : SafeArea(
                child: Column(
                  children: [
                    Padding(
                      padding: const EdgeInsets.fromLTRB(20, 16, 20, 8),
                      child: Row(
                        children: [
                          _dato('$_hoy', 'Entradas hoy'),
                          const SizedBox(width: 8),
                          _dato(money(_ingresoMes), 'Ingresos del mes'),
                          const SizedBox(width: 8),
                          _dato('$_activos', 'Socios activos'),
                        ],
                      ),
                    ),
                    Expanded(
                      child: TabBarView(
                        children: [
                          SingleChildScrollView(
                            padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
                            child: Superficie(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text('Entradas en los últimos 7 días',
                                      style: Theme.of(context).textTheme.titleLarge),
                                  const SizedBox(height: 16),
                                  _grafica(_asistencia, exito),
                                ],
                              ),
                            ),
                          ),
                          SingleChildScrollView(
                            padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
                            child: Superficie(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text('Ingresos por mes',
                                      style: Theme.of(context).textTheme.titleLarge),
                                  const SizedBox(height: 16),
                                  if (_ingresos.isEmpty)
                                    const EstadoVacio(icono: Icons.payments, titulo: 'Sin pagos aún')
                                  else
                                    SizedBox(
                                      height: 220,
                                      child: BarChart(
                                        BarChartData(
                                          minY: 0,
                                          barGroups: [
                                            for (var i = 0; i < _ingresos.length; i++)
                                              BarChartGroupData(
                                                x: i,
                                                barRods: [
                                                  BarChartRodData(
                                                    toY: _ingresos[i].$2,
                                                    color: Theme.of(context).colorScheme.primary,
                                                    width: 22,
                                                    borderRadius: const BorderRadius.vertical(
                                                        top: Radius.circular(6)),
                                                  ),
                                                ],
                                              ),
                                          ],
                                          borderData: FlBorderData(show: false),
                                          gridData: const FlGridData(show: false),
                                          titlesData: FlTitlesData(
                                            topTitles: const AxisTitles(
                                                sideTitles: SideTitles(showTitles: false)),
                                            rightTitles: const AxisTitles(
                                                sideTitles: SideTitles(showTitles: false)),
                                            leftTitles: const AxisTitles(
                                                sideTitles: SideTitles(showTitles: false)),
                                            bottomTitles: AxisTitles(
                                              sideTitles: SideTitles(
                                                showTitles: true,
                                                reservedSize: 36,
                                                getTitlesWidget: (v, meta) {
                                                  final i = v.toInt();
                                                  if (i < 0 || i >= _ingresos.length) {
                                                    return const SizedBox.shrink();
                                                  }
                                                  final mes = _ingresos[i].$1.split('-').last;
                                                  return Text(mes, style: const TextStyle(fontSize: 11));
                                                },
                                              ),
                                            ),
                                          ),
                                        ),
                                      ),
                                    ),
                                ],
                              ),
                            ),
                          ),
                          SingleChildScrollView(
                            padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
                            child: Superficie(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text('Clases más llenas (esta semana)',
                                      style: Theme.of(context).textTheme.titleLarge),
                                  const SizedBox(height: 16),
                                  if (_clases.isEmpty)
                                    const EstadoVacio(
                                      icono: Icons.fitness_center,
                                      titulo: 'Sin inscripciones esta semana',
                                      detalle: 'Inscribe socios desde Más → Clases.',
                                    )
                                  else
                                    _grafica(_clases, Theme.of(context).colorScheme.primary),
                                ],
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
      ),
    );
  }
}
