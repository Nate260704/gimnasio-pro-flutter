// Clases grupales con cupo e inscripciones.

import 'package:flutter/material.dart';
import 'auth.dart';
import 'bd.dart';
import 'modulos.dart';
import 'nube.dart';
import 'rutas.dart';
import 'tema.dart';
import 'util.dart';
import 'widgets.dart';

class PantallaClases extends StatefulWidget {
  const PantallaClases({super.key});

  @override
  State<PantallaClases> createState() => _EstadoClases();
}

class _EstadoClases extends State<PantallaClases> {
  List<Map<String, Object?>> _clases = [];
  List<Map<String, Object?>> _socios = [];
  final _inscritos = <int, List<Map<String, Object?>>>{};
  bool _cargando = true;
  final _control = TextEditingController();
  String _busca = '';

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
    final semana = semanaDe(DateTime.now());
    final esSocio = Autenticacion.esSocio;
    final clases = await db.rawQuery('''
      SELECT c.*, COALESCE(e.nombre, 'Sin entrenador') AS entrenador
      FROM clases c LEFT JOIN entrenadores e ON e.id = c.entrenador_id
      ORDER BY c.dia, c.hora''');
    // El socio no gestiona inscripciones: no necesita el listado de socios.
    final socios = esSocio
        ? const <Map<String, Object?>>[]
        : await db.query('socios', orderBy: 'nombre');
    final inscripciones = await db.rawQuery('''
      SELECT i.*, s.nombre AS socio FROM clase_inscripciones i
      JOIN socios s ON s.id = i.socio_id WHERE i.semana = ?''', [semana]);
    final porClase = <int, List<Map<String, Object?>>>{};
    for (final i in inscripciones) {
      final id = (i['clase_id'] as num).toInt();
      (porClase[id] ??= []).add(i);
    }
    if (!mounted) return;
    setState(() {
      _clases = clases;
      _socios = socios;
      _inscritos
        ..clear()
        ..addAll(porClase);
      _cargando = false;
    });
  }

  Future<void> _inscribir(Map<String, Object?> clase) async {
    if (_socios.isEmpty) {
      aviso(context, 'Registra socios antes de inscribirlos.');
      return;
    }
    final claseId = (clase['id'] as num).toInt();
    final cupo = (clase['cupo'] as num?)?.toInt() ?? 0;
    final ocupados = _inscritos[claseId]?.length ?? 0;
    if (ocupados >= cupo) {
      aviso(context, 'Esta clase ya alcanzó su cupo.');
      return;
    }
    int? socio = _socios.first['id'] as int;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Inscribir en ${clase['nombre']}'),
        content: DropdownButtonFormField<int>(
          initialValue: socio,
          isExpanded: true,
          decoration: const InputDecoration(labelText: 'Socio'),
          items: [
            for (final s in _socios)
              DropdownMenuItem<int>(
                  value: (s['id'] as num).toInt(),
                  child: Text('${s['nombre']}')),
          ],
          onChanged: (v) => socio = v,
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Cancelar')),
          FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Inscribir')),
        ],
      ),
    );
    if (!mounted) return;
    if (ok != true || socio == null) return;
    final yaEsta =
        _inscritos[claseId]?.any((i) => i['socio_id'] == socio) ?? false;
    if (yaEsta) {
      aviso(context, 'Ese socio ya está inscrito esta semana.');
      return;
    }
    try {
      await Nube.inscribirClase(claseId: claseId, socioId: socio!, cupo: cupo);
      if (mounted) aviso(context, 'Inscripción confirmada');
    } on CupoLleno {
      if (mounted) aviso(context, 'Otro dispositivo ocupó el último lugar.');
    } catch (e) {
      if (mounted) aviso(context, 'No se pudo inscribir: $e');
    }
    _cargar();
  }

  Future<void> _salir(Map<String, Object?> inscripcion) async {
    final ok = await confirmar(context, 'Cancelar inscripción',
        'Se liberará el lugar de ${inscripcion['socio']}.',
        si: 'Cancelar inscripción');
    if (!ok) return;
    await Nube.desinscribirClase(
      (inscripcion['id'] as num).toInt(),
      (inscripcion['clase_id'] as num).toInt(),
      '${inscripcion['semana']}',
    );
    _cargar();
  }

  Future<void> _gestionar() async {
    final modulo = modulos.firstWhere((m) => m.tabla == 'clases');
    await Navigator.pushNamed(context, Rutas.formulario,
        arguments: ArgsFormulario(modulo));
    _cargar();
  }

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    final esSocio = Autenticacion.esSocio;
    final visibles = _clases
        .where((c) => '${c['nombre']} ${c['entrenador']} ${c['dia']}'
            .toLowerCase()
            .contains(_busca.toLowerCase()))
        .toList();
    return Scaffold(
      appBar: AppBar(
        title: const Text('Clases y cupos'),
        actions: [
          if (Autenticacion.esAdmin)
            IconButton(
                tooltip: 'Nueva clase',
                icon: const Icon(Icons.add),
                onPressed: _gestionar),
        ],
      ),
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 12),
              child: BarraBusqueda(
                control: _control,
                hint: 'Buscar clase o entrenador',
                onChanged: (v) => setState(() => _busca = v),
              ),
            ),
            Expanded(
              child: _cargando
                  ? const Padding(
                      padding: EdgeInsets.all(20), child: BloquesCarga())
                  : visibles.isEmpty
                      ? const EstadoVacio(
                          icono: Icons.fitness_center, titulo: 'Sin clases')
                      : ListView.separated(
                          padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
                          itemCount: visibles.length,
                          separatorBuilder: (_, __) =>
                              const SizedBox(height: 10),
                          itemBuilder: (_, i) {
                            final c = visibles[i];
                            final id = (c['id'] as num).toInt();
                            final cupo = (c['cupo'] as num?)?.toInt() ?? 0;
                            final inscritos = _inscritos[id] ?? const [];
                            final libres = cupo - inscritos.length;
                            final color = libres <= 0
                                ? peligro
                                : libres <= 3
                                    ? t.colorScheme.primary
                                    : exito;
                            return Superficie(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    children: [
                                      Expanded(
                                        child: Text('${c['nombre']}',
                                            style: const TextStyle(
                                                fontSize: 17,
                                                fontWeight: FontWeight.w800)),
                                      ),
                                      Container(
                                        padding: const EdgeInsets.symmetric(
                                            horizontal: 10, vertical: 6),
                                        decoration: BoxDecoration(
                                          color: color.withAlpha(32),
                                          borderRadius:
                                              BorderRadius.circular(20),
                                        ),
                                        child: Text(
                                          libres <= 0
                                              ? 'COMPLETA'
                                              : '$libres lugares',
                                          style: TextStyle(
                                              fontSize: 11,
                                              fontWeight: FontWeight.w800,
                                              color: color),
                                        ),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 6),
                                  Text(
                                      '${c['dia']} ${c['hora']} · ${c['entrenador']}',
                                      style: etiqueta(context)),
                                  const SizedBox(height: 12),
                                  LinearProgressIndicator(
                                    value:
                                        cupo == 0 ? 0 : inscritos.length / cupo,
                                    backgroundColor:
                                        t.colorScheme.surfaceContainerHighest,
                                    color: color,
                                    minHeight: 6,
                                  ),
                                  const SizedBox(height: 12),
                                  if (inscritos.isNotEmpty && !esSocio)
                                    Wrap(
                                      spacing: 6,
                                      runSpacing: 6,
                                      children: [
                                        for (final ins in inscritos)
                                          InputChip(
                                            label: Text('${ins['socio']}'),
                                            onDeleted: () => _salir(ins),
                                          ),
                                      ],
                                    ),
                                  if (!esSocio) ...[
                                    const SizedBox(height: 8),
                                    SizedBox(
                                      width: double.infinity,
                                      child: OutlinedButton.icon(
                                        onPressed: libres <= 0
                                            ? null
                                            : () => _inscribir(c),
                                        icon: const Icon(Icons.person_add_alt,
                                            size: 18),
                                        label: const Text('Inscribir socio'),
                                      ),
                                    ),
                                  ],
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
