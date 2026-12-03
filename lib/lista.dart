// Lista generica de registros con busqueda.

import 'package:flutter/material.dart';
import 'bd.dart';
import 'exportar.dart';
import 'foto_socio.dart';
import 'modulos.dart';
import 'nube.dart';
import 'rutas.dart';
import 'tema.dart';
import 'widgets.dart';

class PantallaLista extends StatefulWidget {
  final Modulo modulo;
  const PantallaLista({super.key, required this.modulo});

  @override
  State<PantallaLista> createState() => _EstadoLista();
}

class _EstadoLista extends State<PantallaLista> {
  List<Map<String, Object?>> _filas = [];
  bool _cargando = true;
  String _filtro = '';
  final _control = TextEditingController();

  @override
  void initState() {
    super.initState();
    _cargar();
    Nube.cambios.addListener(_cargar); // se refresca solo con cambios de la nube
  }

  @override
  void dispose() {
    _control.dispose();
    Nube.cambios.removeListener(_cargar);
    super.dispose();
  }

  Future<void> _cargar() async {
    final db = await BD.instancia.db;
    final r = await db.rawQuery(widget.modulo.consulta);
    if (mounted) {
      setState(() {
        _filas = r;
        _cargando = false;
      });
    }
  }

  Future<void> _abrir([Map<String, Object?>? fila]) async {
    final ok = await Navigator.pushNamed(
      context,
      Rutas.formulario,
      arguments: ArgsFormulario(widget.modulo, fila),
    );
    if (ok == true) _cargar();
  }

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    final m = widget.modulo;
    final q = _filtro.toLowerCase();
    final visibles = _filas
        .where((f) => '${f['_t']} ${f['_d']} ${f['_x']}'.toLowerCase().contains(q))
        .toList();

    return Scaffold(
      appBar: AppBar(
        title: Text(m.titulo),
        actions: [
          IconButton(
            tooltip: 'Exportar CSV',
            icon: const Icon(Icons.ios_share),
            onPressed: () => exportarCsv(
              context,
              nombre: m.tabla,
              encabezados: ['Nombre', 'Detalle', 'Estado'],
              filas: [for (final f in visibles) [f['_t'], f['_d'], f['_x']]],
            ),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _abrir,
        icon: const Icon(Icons.add),
        label: Text('Nuevo ${m.singular}'),
      ),
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 10),
              child: BarraBusqueda(
                control: _control,
                hint: 'Buscar en ${m.titulo.toLowerCase()}',
                onChanged: (v) => setState(() => _filtro = v),
              ),
            ),
            Expanded(
              child: _cargando
                  ? const Padding(padding: EdgeInsets.all(20), child: BloquesCarga())
                  : visibles.isEmpty
                      ? EstadoVacio(
                          icono: Icons.search_off,
                          titulo: _filas.isEmpty ? 'Aún no hay registros' : 'Sin resultados',
                          detalle: _filas.isEmpty
                              ? 'Agrega el primero con el botón +.'
                              : 'Prueba con otro texto.',
                        )
                      : ListView.separated(
                          padding: const EdgeInsets.fromLTRB(20, 4, 20, 100),
                          itemCount: visibles.length,
                          separatorBuilder: (_, __) => const SizedBox(height: 8),
                          itemBuilder: (_, i) => _fila(visibles[i], t),
                        ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _fila(Map<String, Object?> f, ThemeData t) {
    final estado = '${f['_x'] ?? ''}';
    final bueno = estado == 'ACTIVO' || estado == 'VIGENTE';
    return Superficie(
      onTap: () => _abrir(f),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      child: Row(
        children: [
          if (widget.modulo.tabla == 'socios') ...[
            AvatarSocio(foto: f['foto'] as String?, nombre: '${f['_t']}', tamano: 46),
            const SizedBox(width: 12),
          ],
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('${f['_t']}',
                    style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
                if ('${f['_d']}'.isNotEmpty) ...[
                  const SizedBox(height: 3),
                  Text('${f['_d']}',
                      style: TextStyle(fontSize: 13, color: t.colorScheme.onSurfaceVariant)),
                ],
              ],
            ),
          ),
          if (estado.isNotEmpty)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
              decoration: BoxDecoration(
                color: (bueno ? exito : t.colorScheme.primary).withAlpha(30),
                borderRadius: BorderRadius.circular(20),
              ),
              child: Text(estado,
                  style: TextStyle(
                      fontSize: 10,
                      fontWeight: FontWeight.w800,
                      color: bueno ? exito : t.colorScheme.primary)),
            ),
          if (widget.modulo.tabla == 'rutinas')
            TextButton(
              onPressed: () => Navigator.pushNamed(
                context,
                Rutas.rutina,
                arguments: ArgsRutina(f['id'] as int, '${f['nombre']}'),
              ).then((_) => _cargar()),
              child: const Text('Ejercicios'),
            ),
        ],
      ),
    );
  }
}
