// Lista de entradas del dia.

import 'package:flutter/material.dart';

import 'archivo.dart';
import 'bd.dart';
import 'nube.dart';
import 'rutas.dart';
import 'tema.dart';
import 'util.dart';
import 'widgets.dart';

/// Control de entradas del personal: quién entró hoy y quién falta.
/// Es solo lectura; el registro lo hace el socio desde su propia pantalla.
class PantallaEntradas extends StatefulWidget {
  const PantallaEntradas({super.key});

  @override
  State<PantallaEntradas> createState() => _EstadoEntradas();
}

class _EstadoEntradas extends State<PantallaEntradas> {
  static const _todos = 0;
  static const _entraron = 1;
  static const _faltan = 2;

  // Registros de entrada que se presentan en pantalla.
  List<Map<String, Object?>> _filas = [];
  int _filtro = _todos;
  bool _cargando = true;
  bool _guardando = false;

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
    final filas = await db.rawQuery('''
      SELECT s.id, s.nombre, s.foto, MAX(sm.fin) AS fin,
        MAX(CASE WHEN a.fecha LIKE date('now','localtime') || '%' THEN 1 ELSE 0 END) AS entro,
        MAX(CASE WHEN a.fecha LIKE date('now','localtime') || '%' THEN a.fecha END) AS hora
      FROM socios s
      LEFT JOIN socio_membresias sm ON sm.socio_id = s.id
      LEFT JOIN asistencias a ON a.socio_id = s.id
      GROUP BY s.id
      ORDER BY entro ASC, s.nombre''');
    if (!mounted) return;
    setState(() {
      _filas = filas;
      _cargando = false;
    });
  }

  bool _entro(Map<String, Object?> f) => (f['entro'] as num?) == 1;

  String _hora(Object? valor) {
    final texto = '$valor';
    return texto.length >= 16 ? texto.substring(11, 16) : texto;
  }

  List<Map<String, Object?>> get _visibles => switch (_filtro) {
        _entraron => _filas.where(_entro).toList(),
        _faltan => _filas.where((f) => !_entro(f)).toList(),
        _ => _filas,
      };

  Future<void> _guardarBitacora() async {
    setState(() => _guardando = true);
    final hoy = DateTime.now();
    final lineas = <String>[
      'BITÁCORA DE ASISTENCIA',
      'Gimnasio — ${fmtFecha(hoy)}',
      'Generado: ${fmtFechaHora(hoy)}',
      ' Socios: ${_filas.length} | Entraron: ${_filas.where(_entro).length} | Faltan: ${_filas.where((f) => !_entro(f)).length}',
      '',
      'NOMBRE|ESTADO|HORA|VENCENCIA',
      for (final f in _filas)
        '${f['nombre']}|${_entro(f) ? 'ENTRÓ' : 'FALTA'}|${f['hora'] ?? '-'}|${f['fin'] ?? '-'}',
    ];
    try {
      final nombre = 'bitacora_${hoy.year}${dos(hoy.month)}${dos(hoy.day)}.txt';
      final ruta = await guardarArchivoTexto(nombre, lineas.join('\r\n'));
      if (mounted) aviso(context, 'Archivo de texto guardado: $ruta');
    } catch (e) {
      if (mounted) aviso(context, 'No se pudo guardar el archivo: $e');
    } finally {
      if (mounted) setState(() => _guardando = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    final entraron = _filas.where(_entro).length;
    final faltan = _filas.length - entraron;
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 24, 20, 32),
      children: [
        TituloPantalla(
          titulo: 'Entradas de hoy',
          subtitulo: 'El socio registra su entrada; aquí ves el resultado.',
        ),
        const SizedBox(height: 18),
        Row(
          children: [
            Expanded(
              child: Superficie(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('$entraron', style: t.textTheme.headlineMedium?.copyWith(color: exito)),
                    Text('Entraron', style: etiqueta(context)),
                  ],
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Superficie(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('$faltan', style: t.textTheme.headlineMedium?.copyWith(color: peligro)),
                    Text('Faltan', style: etiqueta(context)),
                  ],
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 18),
        Wrap(
          spacing: 8,
          children: [
            ChoiceChip(
              label: const Text('Todos'),
              selected: _filtro == _todos,
              onSelected: (_) => setState(() => _filtro = _todos),
            ),
            ChoiceChip(
              label: const Text('Entraron'),
              selected: _filtro == _entraron,
              onSelected: (_) => setState(() => _filtro = _entraron),
            ),
            ChoiceChip(
              label: const Text('Faltan'),
              selected: _filtro == _faltan,
              onSelected: (_) => setState(() => _filtro = _faltan),
            ),
          ],
        ),
        const SizedBox(height: 16),
        if (_cargando)
          const BloquesCarga(cantidad: 4)
        else if (_visibles.isEmpty)
          const EstadoVacio(
            icono: Icons.how_to_reg,
            titulo: 'Sin socios para mostrar',
            detalle: 'Da de alta socios para ver quién entra y quién falta.',
          )
        else
          Superficie(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
            child: Column(
              children: [
                for (final f in _visibles)
                  FilaSocio(
                    foto: f['foto'] as String?,
                    nombre: '${f['nombre']}',
                    subtitulo: _entro(f)
                        ? 'Entrada ${_hora(f['hora'])}'
                        : 'Sin entrada registrada hoy',
                    estado: _entro(f) ? 'ENTRÓ' : 'FALTA',
                    estadoOk: _entro(f),
                    onTap: () => Navigator.pushNamed(
                      context,
                      Rutas.socio,
                      arguments: ArgsSocio((f['id'] as num).toInt(), '${f['nombre']}'),
                    ),
                  ),
              ],
            ),
          ),
        const SizedBox(height: 24),
        OutlinedButton.icon(
          onPressed: _guardando ? null : _guardarBitacora,
          icon: const Icon(Icons.description_outlined),
          label: Text(_guardando ? 'Guardando…' : 'Guardar bitácora (.txt)'),
        ),
        const SizedBox(height: 10),
        Text(
          'Guarda un archivo de texto con la lista de entradas de hoy.',
          style: TextStyle(fontSize: 12, color: t.colorScheme.onSurfaceVariant),
        ),
      ],
    );
  }
}
