// Lista de socios con busqueda y estado de membresia.

import 'package:flutter/material.dart';
import 'auth.dart';
import 'bd.dart';
import 'exportar.dart';
import 'modulos.dart';
import 'nube.dart';
import 'rutas.dart';
import 'tema.dart';
import 'util.dart';
import 'widgets.dart';

enum FiltroSocio { todos, vigentes, porVencer, vencidos }

class PantallaSocios extends StatefulWidget {
  final Perfil perfil;
  const PantallaSocios({super.key, required this.perfil});

  @override
  State<PantallaSocios> createState() => _EstadoSocios();
}

class _EstadoSocios extends State<PantallaSocios> {
  // Socios cargados para filtrar y mostrar en la tabla/lista.
  List<Map<String, Object?>> _filas = [];
  bool _cargando = true;
  String _busca = '';
  FiltroSocio _filtro = FiltroSocio.todos;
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
      SELECT s.*,
        (SELECT MAX(sm.fin) FROM socio_membresias sm WHERE sm.socio_id = s.id) AS fin,
        (SELECT m.nombre FROM socio_membresias sm JOIN membresias m ON m.id = sm.membresia_id
          WHERE sm.socio_id = s.id ORDER BY sm.fin DESC LIMIT 1) AS plan
      FROM socios s ORDER BY s.nombre''');
    if (mounted) {
      setState(() {
        _filas = filas;
        _cargando = false;
      });
    }
  }

  String _estado(Map<String, Object?> f) {
    final fin = f['fin'] as String?;
    if (fin == null) return 'SIN PLAN';
    final hoy = fmtFecha(DateTime.now());
    final limite = fmtFecha(DateTime.now().add(const Duration(days: 7)));
    if (fin.compareTo(hoy) >= 0) return fin.compareTo(limite) <= 0 ? 'POR VENCER' : 'VIGENTE';
    return 'VENCIDA';
  }

  List<Map<String, Object?>> get _visibles {
    final q = _busca.toLowerCase().trim();
    return _filas.where((f) {
      final nombreOk = '${f['nombre']} ${f['telefono'] ?? ''} ${f['correo'] ?? ''}'
          .toLowerCase()
          .contains(q);
      if (!nombreOk) return false;
      return switch (_filtro) {
        FiltroSocio.todos => true,
        FiltroSocio.vigentes => _estado(f) == 'VIGENTE',
        FiltroSocio.porVencer => _estado(f) == 'POR VENCER' || _estado(f) == 'SIN PLAN',
        FiltroSocio.vencidos => _estado(f) == 'VENCIDA',
      };
    }).toList();
  }

  Future<void> _nuevo() async {
    final modulo = modulos.firstWhere((m) => m.tabla == 'socios');
    final ok = await Navigator.pushNamed(
      context,
      Rutas.formulario,
      arguments: ArgsFormulario(modulo),
    );
    if (ok == true) _cargar();
  }

  Future<void> _exportar() async {
    final visibles = _visibles;
    await exportarCsv(
      context,
      nombre: 'socios',
      encabezados: ['Nombre', 'Teléfono', 'Correo', 'Plan', 'Vencimiento', 'Estado'],
      filas: [
        for (final f in visibles)
          [
            f['nombre'],
            f['telefono'],
            f['correo'],
            f['plan'],
            f['fin'],
            _estado(f),
          ],
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    final visibles = _visibles;
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 8),
          child: Row(
            children: [
              Expanded(child: Text('Socios', style: t.textTheme.titleLarge)),
              IconButton(
                tooltip: 'Exportar CSV',
                icon: const Icon(Icons.ios_share),
                onPressed: _exportar,
              ),
            ],
          ),
        ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 10),
              child: BarraBusqueda(
                control: _control,
                onChanged: (v) => setState(() => _busca = v),
              ),
            ),
            SizedBox(
              height: 44,
              child: ListView(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 20),
                children: [
                  for (final (i, texto) in const [
                    'Todos',
                    'Vigentes',
                    'Por vencer',
                    'Vencidos',
                  ].indexed)
                    Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: ChipFiltro(
                        texto: texto,
                        seleccionado: _filtro.index == i,
                        onTap: () => setState(() => _filtro = FiltroSocio.values[i]),
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 8),
            const SizedBox(height: 10),
            Expanded(
              child: _cargando
                  ? const Padding(
                      padding: EdgeInsets.all(20),
                      child: BloquesCarga(),
                    )
                  : visibles.isEmpty
                      ? EstadoVacio(
                          icono: Icons.search_off,
                          titulo: _filas.isEmpty ? 'Aún no hay socios' : 'Sin resultados',
                          detalle: _filas.isEmpty
                              ? 'Registra al primer socio con el botón +.'
                              : 'Prueba con otro nombre o cambia el filtro.',
                          accion: _filas.isEmpty
                              ? BotonPrincipal(texto: 'Nuevo socio', icono: Icons.add, onPressed: _nuevo)
                              : null,
                        )
                      : RefreshIndicator(
                          onRefresh: _cargar,
                          child: ListView.separated(
                            padding: const EdgeInsets.fromLTRB(20, 8, 20, 20),
                            itemCount: visibles.length,
                            separatorBuilder: (_, __) => const SizedBox(height: 2),
                            itemBuilder: (_, i) {
                              final f = visibles[i];
                              final estado = _estado(f);
                              final fin = f['fin'] as String?;
                              final plan = '${f['plan'] ?? 'Sin plan'}';
                              final subtitulo = fin == null
                                  ? 'Sin membresía registrada'
                                  : '$plan · ${estado == 'VENCIDA' ? 'Venció' : 'Vence'} el ${fechaCorta(fin)}';
                              final color = estado == 'VENCIDA'
                                  ? peligro
                                  : estado == 'POR VENCER'
                                      ? t.colorScheme.primary
                                      : exito;
                              return FilaSocio(
                                foto: f['foto'] as String?,
                                nombre: '${f['nombre']}',
                                subtitulo: subtitulo,
                                trailing: Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                                  decoration: BoxDecoration(
                                    color: color.withAlpha(32),
                                    borderRadius: BorderRadius.circular(20),
                                  ),
                                  child: Text(
                                    estado == 'POR VENCER' ? 'POR VENCER' : estado,
                                    style: TextStyle(
                                      fontSize: 10,
                                      fontWeight: FontWeight.w800,
                                      color: color,
                                    ),
                                  ),
                                ),
                                onTap: () => Navigator.pushNamed(
                                  context,
                                  Rutas.socio,
                                  arguments: ArgsSocio((f['id'] as num).toInt(), '${f['nombre']}'),
                                ),
                              );
                            },
                          ),
                        ),
            ),
      ],
    );
  }
}
