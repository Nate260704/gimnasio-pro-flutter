// Lista de entradas del dia.

import 'package:flutter/material.dart';

import 'archivo.dart';
import 'bd.dart';
import 'nube.dart';
import 'rutas.dart';
import 'tema.dart';
import 'util.dart';
import 'widgets.dart';

/// Bitácora de entradas registradas; no interpreta a nadie como ausente.
/// El registro lo hace el socio desde su propia pantalla.
class PantallaEntradas extends StatefulWidget {
  const PantallaEntradas({super.key});

  @override
  State<PantallaEntradas> createState() => _EstadoEntradas();
}

class _EstadoEntradas extends State<PantallaEntradas> {
  List<Map<String, Object?>> _filas = [];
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
      SELECT a.id, s.id AS socio_id, s.nombre, s.foto, a.fecha, a.metodo,
        c.nombre AS clase
      FROM asistencias a
      INNER JOIN socios s ON s.id = a.socio_id
      LEFT JOIN clases c ON c.id = a.clase_id
      WHERE a.fecha LIKE date('now','localtime') || '%'
      ORDER BY a.fecha DESC''');
    if (!mounted) return;
    setState(() {
      _filas = filas;
      _cargando = false;
    });
  }

  String _hora(Object? valor) {
    final texto = '$valor';
    return texto.length >= 16 ? texto.substring(11, 16) : texto;
  }

  int get _personasUnicas =>
      _filas.map((f) => (f['socio_id'] as num).toInt()).toSet().length;

  String _tipo(Map<String, Object?> fila) =>
      fila['clase'] == null ? 'Gimnasio' : 'Clase: ${fila['clase']}';

  String _metodo(Map<String, Object?> fila) {
    final metodo = '${fila['metodo'] ?? ''}'.trim();
    return metodo.isEmpty ? 'No especificado' : metodo;
  }

  Future<void> _guardarBitacora() async {
    setState(() => _guardando = true);
    final hoy = DateTime.now();
    final lineas = <String>[
      'BITÁCORA DE ASISTENCIA',
      'Gimnasio — ${fmtFecha(hoy)}',
      'Generado: ${fmtFechaHora(hoy)}',
      ' Registros de entrada: ${_filas.length} | Socios únicos: $_personasUnicas',
      '',
      'HORA|NOMBRE|TIPO|MÉTODO',
      for (final f in _filas)
        '${_hora(f['fecha'])}|${f['nombre']}|${_tipo(f)}|${_metodo(f)}',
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
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 24, 20, 32),
      children: [
        TituloPantalla(
          titulo: 'Entradas registradas hoy',
          subtitulo:
              'Solo se muestran visitas registradas; no se presume quién debería asistir.',
        ),
        const SizedBox(height: 18),
        Row(
          children: [
            Expanded(
              child: Superficie(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '${_filas.length}',
                      style: t.textTheme.headlineMedium?.copyWith(color: exito),
                    ),
                    Text('Registros de entrada', style: etiqueta(context)),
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
                    Text(
                      '$_personasUnicas',
                      style: t.textTheme.headlineMedium
                          ?.copyWith(color: t.colorScheme.primary),
                    ),
                    Text('Socios únicos', style: etiqueta(context)),
                  ],
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 18),
        const SizedBox(height: 16),
        if (_cargando)
          const BloquesCarga(cantidad: 4)
        else if (_filas.isEmpty)
          const EstadoVacio(
            icono: Icons.how_to_reg,
            titulo: 'Aún no hay entradas',
            detalle:
                'Aquí aparecerán las visitas cuando se registren. No se marcan como ausentes los socios que no tenían una asistencia programada.',
          )
        else
          Superficie(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
            child: Column(
              children: [
                for (final f in _filas)
                  FilaSocio(
                    foto: f['foto'] as String?,
                    nombre: '${f['nombre']}',
                    subtitulo:
                        '${_hora(f['fecha'])} · ${_tipo(f)} · ${_metodo(f)}',
                    estado: f['clase'] == null ? 'ENTRADA' : 'CLASE',
                    estadoOk: true,
                    onTap: () => Navigator.pushNamed(
                      context,
                      Rutas.socio,
                      arguments: ArgsSocio(
                        (f['socio_id'] as num).toInt(),
                        '${f['nombre']}',
                      ),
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
          'Exporta solo las entradas reales registradas hoy, no una lista de ausencias.',
          style: TextStyle(fontSize: 12, color: t.colorScheme.onSurfaceVariant),
        ),
      ],
    );
  }
}
