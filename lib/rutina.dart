// Detalle de rutina: ejercicios con series y reps.

import 'package:flutter/material.dart';
import 'bd.dart';
import 'nube.dart';
import 'rutas.dart';
import 'tema.dart';
import 'util.dart';

class PantallaRutina extends StatefulWidget {
  final int rutinaId;
  final String nombre;
  const PantallaRutina({super.key, required this.rutinaId, required this.nombre});

  @override
  State<PantallaRutina> createState() => _EstadoRutina();
}

class _EstadoRutina extends State<PantallaRutina> {
  // Ejercicios incluidos en la rutina que se está editando.
  List<Map<String, Object?>> _items = [];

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
    final r = await db.rawQuery('''
      SELECT re.id, e.nombre, e.grupo_muscular, re.series, re.repeticiones
      FROM rutina_ejercicios re JOIN ejercicios e ON e.id = re.ejercicio_id
      WHERE re.rutina_id = ? ORDER BY re.id''', [widget.rutinaId]);
    if (mounted) setState(() => _items = r);
  }

  Future<void> _agregar() async {
    final db = await BD.instancia.db;
    final ejercicios = await db.query('ejercicios', orderBy: 'nombre');
    if (!mounted) return;
    if (ejercicios.isEmpty) {
      aviso(context, 'Primero crea ejercicios en el catálogo');
      return;
    }
    final datos = await showDialog<Map<String, int>>(
      context: context,
      builder: (_) => _DialogoEjercicio(ejercicios: ejercicios),
    );
    if (datos == null) return;
    final repetido = await db.query('rutina_ejercicios',
        where: 'rutina_id = ? AND ejercicio_id = ?',
        whereArgs: [widget.rutinaId, datos['ejercicio']],
        limit: 1);
    if (repetido.isNotEmpty) {
      if (mounted) aviso(context, 'Ese ejercicio ya está en la rutina');
      return;
    }
    await Nube.guardar('rutina_ejercicios', {
      'rutina_id': widget.rutinaId,
      'ejercicio_id': datos['ejercicio'],
      'series': datos['series'],
      'repeticiones': datos['reps'],
    });
    _cargar();
  }

  Future<void> _quitar(int id) async {
    await Nube.eliminar('rutina_ejercicios', id);
    _cargar();
  }

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    return Scaffold(
      appBar: AppBar(title: Text(widget.nombre)),
      floatingActionButton: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (_items.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(right: 12),
              child: FloatingActionButton.extended(
                heroTag: 'empezar',
                onPressed: () => Navigator.pushNamed(
                  context,
                  Rutas.ejecucion,
                  arguments: ArgsRutina(widget.rutinaId, widget.nombre),
                ),
                icon: const Icon(Icons.play_arrow),
                label: const Text('Empezar'),
                backgroundColor: exito,
                foregroundColor: Colors.white,
              ),
            ),
          FloatingActionButton.extended(
            heroTag: 'agregar',
            onPressed: _agregar,
            icon: const Icon(Icons.add),
            label: const Text('Agregar ejercicio'),
          ),
        ],
      ),
      body: _items.isEmpty
          ? Center(
              child: Text('Esta rutina no tiene ejercicios',
                  style: TextStyle(color: t.colorScheme.onSurfaceVariant)),
            )
          : ListView.builder(
              padding: const EdgeInsets.only(bottom: 90),
              itemCount: _items.length,
              itemBuilder: (_, i) {
                final e = _items[i];
                return Container(
                  padding: const EdgeInsets.fromLTRB(20, 12, 8, 12),
                  decoration: BoxDecoration(
                    border: Border(bottom: BorderSide(color: t.colorScheme.outline)),
                  ),
                  child: Row(
                    children: [
                      SizedBox(
                        width: 30,
                        child: Text(dos(i + 1),
                            style: TextStyle(
                              color: t.colorScheme.onSurfaceVariant,
                              fontFeatures: const [FontFeature.tabularFigures()],
                            )),
                      ),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text('${e['nombre']}',
                                style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600)),
                            Text('${e['grupo_muscular'] ?? ''}',
                                style: TextStyle(fontSize: 13, color: t.colorScheme.onSurfaceVariant)),
                          ],
                        ),
                      ),
                      Text('${e['series']} × ${e['repeticiones']}',
                          style: const TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w600,
                            fontFeatures: [FontFeature.tabularFigures()],
                          )),
                      IconButton(
                        tooltip: 'Quitar',
                        icon: const Icon(Icons.close, size: 20),
                        onPressed: () => _quitar(e['id'] as int),
                      ),
                    ],
                  ),
                );
              },
            ),
    );
  }
}

class _DialogoEjercicio extends StatefulWidget {
  final List<Map<String, Object?>> ejercicios;
  const _DialogoEjercicio({required this.ejercicios});

  @override
  State<_DialogoEjercicio> createState() => _EstadoDialogo();
}

class _EstadoDialogo extends State<_DialogoEjercicio> {
  int? _ejercicio;
  final _series = TextEditingController(text: '3');
  final _reps = TextEditingController(text: '10');

  @override
  void dispose() {
    _series.dispose();
    _reps.dispose();
    super.dispose();
  }

  void _aceptar() {
    final s = int.tryParse(_series.text.trim());
    final r = int.tryParse(_reps.text.trim());
    if (_ejercicio == null || s == null || r == null) {
      aviso(context, 'Completa los tres datos');
      return;
    }
    if (s < 1 || s > 20) {
      aviso(context, 'Las series deben estar entre 1 y 20');
      return;
    }
    if (r < 1 || r > 100) {
      aviso(context, 'Las repeticiones deben estar entre 1 y 100');
      return;
    }
    Navigator.pop(context, {'ejercicio': _ejercicio!, 'series': s, 'reps': r});
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(6)),
      title: const Text('Agregar ejercicio'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          DropdownButtonFormField<int>(
            initialValue: _ejercicio,
            isExpanded: true,
            decoration: const InputDecoration(labelText: 'Ejercicio'),
            items: [
              for (final e in widget.ejercicios)
                DropdownMenuItem<int>(value: e['id'] as int, child: Text('${e['nombre']}')),
            ],
            onChanged: (v) => setState(() => _ejercicio = v),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _series,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(labelText: 'Series'),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: TextField(
                  controller: _reps,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(labelText: 'Repeticiones'),
                ),
              ),
            ],
          ),
        ],
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancelar')),
        TextButton(onPressed: _aceptar, child: const Text('Agregar')),
      ],
    );
  }
}
