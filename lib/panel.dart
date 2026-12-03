// Panel de control del admin.

import 'package:flutter/material.dart';
import 'package:sqflite/sqflite.dart';
import 'ajustes.dart';
import 'bd.dart';
import 'modulos.dart';
import 'nube.dart';
import 'rutas.dart';
import 'tarjeta_clima.dart';
import 'tema.dart';
import 'util.dart';

class PantallaPanel extends StatefulWidget {
  final VoidCallback irAsistencia;
  const PantallaPanel({super.key, required this.irAsistencia});

  @override
  State<PantallaPanel> createState() => _EstadoPanel();
}

class _EstadoPanel extends State<PantallaPanel> {
  final _conteo = <String, int>{};
  int _activos = 0;
  int _hoy = 0;
  int _porVencer = 0;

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

  /// Línea discreta bajo la fecha: dice si los datos están al día en la nube.
  Widget _estadoNube(EstadoNube e, ThemeData t) {
    final suave = t.colorScheme.onSurfaceVariant;
    final (texto, color) = switch (e) {
      EstadoNube.enLinea => ('Sincronizado con la nube', const Color(0xFF5E9C6B)),
      EstadoNube.conectando => ('Conectando…', suave),
      EstadoNube.sinConexion =>
        ('Sin conexión · los cambios se envían al volver', t.colorScheme.primary),
      EstadoNube.error => (Nube.mensajeError ?? 'Error de conexión', t.colorScheme.error),
    };
    return Padding(
      padding: const EdgeInsets.only(top: 3),
      child: Row(
        children: [
          Container(
            width: 6,
            height: 6,
            decoration: BoxDecoration(color: color, shape: BoxShape.circle),
          ),
          const SizedBox(width: 6),
          Flexible(child: Text(texto, style: TextStyle(fontSize: 12, color: color))),
        ],
      ),
    );
  }

  Future<int> _n(Database db, String sql) async =>
      Sqflite.firstIntValue(await db.rawQuery(sql)) ?? 0;

  Future<void> _cargar() async {
    final db = await BD.instancia.db;
    for (final m in modulos) {
      _conteo[m.tabla] = await _n(db, 'SELECT COUNT(*) FROM ${m.tabla}');
    }
    _conteo['asistencias'] = await _n(db, 'SELECT COUNT(*) FROM asistencias');
    _activos = await _n(db,
        "SELECT COUNT(DISTINCT socio_id) FROM socio_membresias WHERE fin >= date('now','localtime')");
    _hoy = await _n(db,
        "SELECT COUNT(*) FROM asistencias WHERE fecha LIKE date('now','localtime') || '%'");
    _porVencer = await _n(db, '''
      SELECT COUNT(*) FROM (SELECT MAX(fin) AS fin FROM socio_membresias GROUP BY socio_id)
      WHERE fin BETWEEN date('now','localtime') AND date('now','localtime','+7 day')''');
    if (mounted) setState(() {});
  }

  Future<void> _abrir(Modulo m) async {
    await Navigator.pushNamed(context, Rutas.lista, arguments: ArgsLista(m));
    _cargar();
  }

  Widget _dato(String numero, String texto) {
    return Expanded(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(numero,
                style: const TextStyle(
                  fontSize: 30,
                  fontWeight: FontWeight.w700,
                  fontFeatures: [FontFeature.tabularFigures()],
                )),
            const SizedBox(height: 4),
            Text(texto.toUpperCase(), style: etiqueta(context).copyWith(fontSize: 10)),
          ],
        ),
      ),
    );
  }

  Widget _fila(int i, String titulo, int cuenta, VoidCallback onTap) {
    final t = Theme.of(context);
    return InkWell(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 17),
        decoration: BoxDecoration(
          border: Border(bottom: BorderSide(color: t.colorScheme.outline)),
        ),
        child: Row(
          children: [
            SizedBox(
              width: 34,
              child: Text(dos(i + 1),
                  style: TextStyle(
                    color: t.colorScheme.onSurfaceVariant,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  )),
            ),
            Expanded(
              child: Text(titulo, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w500)),
            ),
            Text('$cuenta', style: TextStyle(color: t.colorScheme.onSurfaceVariant)),
            const SizedBox(width: 6),
            Icon(Icons.chevron_right, size: 20, color: t.colorScheme.onSurfaceVariant),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    final borde = t.colorScheme.outline;
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 24, 20, 24),
      children: [
        Row(
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(6),
              child: Image.asset(
                'assets/imagenes/logo.png',
                width: 52,
                height: 52,
                errorBuilder: (_, __, ___) => const SizedBox(width: 52, height: 52),
              ),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  ValueListenableBuilder<String>(
                    valueListenable: Ajustes.nombre,
                    builder: (_, n, __) => Text(n,
                        style: t.textTheme.headlineMedium
                            ?.copyWith(fontWeight: FontWeight.w700, letterSpacing: -0.5)),
                  ),
                  const SizedBox(height: 2),
                  Text(fechaLarga(DateTime.now()),
                      style: TextStyle(color: t.colorScheme.onSurfaceVariant)),
                  ValueListenableBuilder<EstadoNube>(
                    valueListenable: Nube.estado,
                    builder: (_, e, __) => _estadoNube(e, t),
                  ),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: 24),
        Container(
          decoration: BoxDecoration(
            border: Border.all(color: borde),
            borderRadius: BorderRadius.circular(4),
          ),
          child: IntrinsicHeight(
            child: Row(
              children: [
                _dato('$_activos', 'Socios activos'),
                VerticalDivider(width: 1, color: borde),
                _dato('$_hoy', 'Entradas hoy'),
                VerticalDivider(width: 1, color: borde),
                _dato('$_porVencer', 'Vencen en 7 días'),
              ],
            ),
          ),
        ),
        const SizedBox(height: 16),
        const TarjetaCondiciones(),
        const SizedBox(height: 32),
        Text('GESTIÓN', style: etiqueta(context)),
        const SizedBox(height: 6),
        for (var i = 0; i < modulos.length; i++)
          _fila(i, modulos[i].titulo, _conteo[modulos[i].tabla] ?? 0, () => _abrir(modulos[i])),
        _fila(modulos.length, 'Asistencias', _conteo['asistencias'] ?? 0, widget.irAsistencia),
      ],
    );
  }
}
