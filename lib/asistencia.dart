// Registro de entradas al gym con GPS y QR.

import 'package:flutter/material.dart';
import 'ajustes.dart';
import 'bd.dart';
import 'condiciones.dart';
import 'entrada.dart';
import 'foto_socio.dart';
import 'nube.dart';
import 'tema.dart';
import 'util.dart';
import 'widgets.dart';

class PantallaAsistencia extends StatefulWidget {
  /// Si viene de una sesión de socio, solo puede registrar su propia entrada.
  final int? socioId;

  const PantallaAsistencia({super.key, this.socioId});

  @override
  State<PantallaAsistencia> createState() => _EstadoAsistencia();
}

class _EstadoAsistencia extends State<PantallaAsistencia> {
  // Datos que alimentan los selectores y el registro de asistencia.
  List<Map<String, Object?>> _socios = [];
  List<Map<String, Object?>> _clases = [];
  List<Map<String, Object?>> _historial = [];
  final _vence = <int, String>{};
  int? _socio;
  int? _clase;
  bool _registrando = false;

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
    final socios = await db.query('socios', orderBy: 'nombre');
    final clases = await db.query('clases', orderBy: 'nombre');
    final socioId = widget.socioId;
    final hist = socioId == null
        ? await db.rawQuery('''
            SELECT a.id, a.socio_id, a.fecha, a.latitud, a.longitud, s.nombre AS socio, c.nombre AS clase
            FROM asistencias a
            JOIN socios s ON s.id = a.socio_id
            LEFT JOIN clases c ON c.id = a.clase_id
            ORDER BY a.fecha DESC, a.id DESC LIMIT 100''')
        : await db.rawQuery('''
            SELECT a.id, a.socio_id, a.fecha, a.latitud, a.longitud, s.nombre AS socio, c.nombre AS clase
            FROM asistencias a
            JOIN socios s ON s.id = a.socio_id
            LEFT JOIN clases c ON c.id = a.clase_id
            WHERE a.socio_id = ?
            ORDER BY a.fecha DESC, a.id DESC LIMIT 100''', [socioId]);
    final planes = await db.rawQuery(
        'SELECT socio_id, MAX(fin) AS fin FROM socio_membresias GROUP BY socio_id');
    if (!mounted) return;
    setState(() {
      _vence
        ..clear()
        ..addEntries([
          for (final r in planes)
            if (r['fin'] != null) MapEntry((r['socio_id'] as num).toInt(), '${r['fin']}'),
        ]);
      _socios = socios;
      _clases = clases;
      _historial = hist;
      if (socioId != null && _socios.any((s) => s['id'] == socioId)) {
        _socio = socioId;
      } else if (!_socios.any((s) => s['id'] == _socio)) {
        _socio = null;
      }
      if (!_clases.any((c) => c['id'] == _clase)) _clase = null;
    });
  }

  Future<void> _registrar() async {
    final socio = _socio;
    if (socio == null) {
      aviso(context, 'Elige un socio primero');
      return;
    }
    setState(() => _registrando = true);
    final r = await registrarEntrada(context, socioId: socio, claseId: _clase, metodo: 'app');
    if (mounted) setState(() => _registrando = false);
    if (!mounted) return;
    if (r.registrada || r.mensaje != 'Acción cancelada') aviso(context, r.mensaje);
    if (r.registrada) _cargar();
  }

  Future<void> _borrar(Map<String, Object?> a) async {
    final ok = await confirmar(context, 'Eliminar asistencia',
        'Se borrará la entrada de ${a['socio']} del ${a['fecha']}.');
    if (!ok) return;
    await Nube.eliminar('asistencias', a['id'] as int);
    _cargar();
  }

  /// Selector con búsqueda: con cientos de socios un Dropdown es inútil.
  Future<void> _elegirSocio() async {
    final control = TextEditingController();
    final elegido = await showModalBottomSheet<int>(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setStateSheet) {
          final q = control.text.toLowerCase().trim();
          final visibles = _socios
              .where((s) => '${s['nombre']}'.toLowerCase().contains(q) ||
                  '${s['telefono'] ?? ''}'.contains(q))
              .toList();
          return Padding(
            padding: EdgeInsets.only(
              left: 20,
              right: 20,
              top: 20,
              bottom: MediaQuery.of(ctx).viewInsets.bottom + 20,
            ),
            child: SizedBox(
              height: MediaQuery.of(ctx).size.height * 0.72,
              child: Column(
                children: [
                  Text('Elige un socio', style: Theme.of(ctx).textTheme.titleLarge),
                  const SizedBox(height: 14),
                  BarraBusqueda(
                    control: control,
                    onChanged: (_) => setStateSheet(() {}),
                  ),
                  const SizedBox(height: 10),
                  Expanded(
                    child: visibles.isEmpty
                        ? const EstadoVacio(icono: Icons.person_search, titulo: 'Sin socios')
                        : ListView.builder(
                            itemCount: visibles.length,
                            itemBuilder: (_, i) {
                              final s = visibles[i];
                              return FilaSocio(
                                foto: s['foto'] as String?,
                                nombre: '${s['nombre']}',
                                subtitulo: '${s['telefono'] ?? 'Sin teléfono'}',
                                trailing: _socio == s['id']
                                    ? const Icon(Icons.check_circle, color: exito)
                                    : null,
                                onTap: () => Navigator.pop(ctx, s['id'] as int),
                              );
                            },
                          ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
    if (elegido != null && mounted) setState(() => _socio = elegido);
  }

  Widget _estadoUbicacion(Map<String, Object?> a, ThemeData t) {
    final suave = t.colorScheme.onSurfaceVariant;
    final lat = (a['latitud'] as num?)?.toDouble();
    final lon = (a['longitud'] as num?)?.toDouble();
    if (lat == null || lon == null) {
      return Text('Sin ubicación', style: TextStyle(fontSize: 12, color: suave));
    }
    final coordenadas = Text(
      '${lat.toStringAsFixed(5)}, ${lon.toStringAsFixed(5)}',
      style: TextStyle(fontSize: 12, color: suave, fontFamily: 'monospace'),
    );
    if (!Ajustes.hayUbicacion) return coordenadas;

    final d = distanciaMetros(lat, lon, Ajustes.gimLat.value!, Ajustes.gimLon.value!);
    final dentro = d <= Ajustes.radio.value;
    final color = dentro ? exito : peligro;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Icon(dentro ? Icons.check_circle_outline : Icons.warning_amber_rounded,
                size: 14, color: color),
            const SizedBox(width: 5),
            Text(
              '${dentro ? 'En el gimnasio' : 'Fuera del gimnasio'} · ${fmtDistancia(d)}',
              style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: color),
            ),
          ],
        ),
        const SizedBox(height: 2),
        coordenadas,
      ],
    );
  }

  String? _fotoDe(Object? socioId) {
    for (final s in _socios) {
      if (s['id'] == socioId) return s['foto'] as String?;
    }
    return null;
  }

  /// Foto grande + franja de color a todo el ancho para decidir en un segundo.
  Widget _verificacion(ThemeData t) {
    final s = _socios.firstWhere((s) => s['id'] == _socio);
    final nombre = '${s['nombre']}';
    final fin = _vence[_socio];
    final hoy = fmtFecha(DateTime.now());
    final vigente = fin != null && fin.compareTo(hoy) >= 0;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Superficie(
          child: Row(
            children: [
              AvatarSocio(foto: s['foto'] as String?, nombre: nombre, tamano: 90, ampliable: true),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(nombre, style: t.textTheme.titleLarge),
                    const SizedBox(height: 6),
                    Text('${s['telefono'] ?? 'Sin teléfono'}', style: etiqueta(context)),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 10),
        FranjaEstado(
          ok: vigente,
          texto: fin == null
              ? 'Sin membresía'
              : vigente
                  ? 'Membresía vigente'
                  : 'Membresía vencida',
          detalle: fin == null
              ? 'Registra un pago antes de dar el acceso'
              : '${vigente ? 'Vence' : 'Venció'} el ${fechaCorta(fin)}',
        ),
        if ((s['foto'] as String?).isEmptyOrNull) ...[
          const SizedBox(height: 8),
          Text('Sin foto: no se puede verificar su identidad. Agrégala en Socios.',
              style: TextStyle(fontSize: 12, color: t.colorScheme.primary)),
        ],
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    final suave = t.colorScheme.onSurfaceVariant;
    final socio = _socios.isEmpty
        ? null
        : _socios.firstWhere((s) => s['id'] == _socio, orElse: () => _socios.first);

    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 24, 20, 32),
      children: [
        TituloPantalla(
          titulo: widget.socioId == null ? 'Asistencia' : 'Mi entrada',
          subtitulo: widget.socioId == null
              ? (_socios.isEmpty ? 'Cargando socios…' : '${_socios.length} socios registrados')
              : 'Registra tu entrada de hoy',
        ),
        const SizedBox(height: 24),
        Text(widget.socioId == null ? 'Socio' : 'Tu nombre', style: etiqueta(context)),
        const SizedBox(height: 8),
        InkWell(
          onTap: widget.socioId == null ? _elegirSocio : null,
          child: Superficie(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            child: Row(
              children: [
                if (socio != null)
                  AvatarSocio(foto: socio['foto'] as String?, nombre: '${socio['nombre']}', tamano: 40),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    socio == null ? 'Toca para elegir un socio' : '${socio['nombre']}',
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                      color: socio == null ? suave : null,
                    ),
                  ),
                ),
                if (widget.socioId == null) const Icon(Icons.chevron_right),
              ],
            ),
          ),
        ),
        if (_socio != null && _socios.any((s) => s['id'] == _socio)) ...[
          const SizedBox(height: 14),
          _verificacion(t),
        ],
        const SizedBox(height: 18),
        Text('Clase (opcional)', style: etiqueta(context)),
        const SizedBox(height: 8),
        DropdownButtonFormField<int?>(
          initialValue: _clase,
          isExpanded: true,
          decoration: const InputDecoration(hintText: 'Acceso libre'),
          items: [
            const DropdownMenuItem<int?>(value: null, child: Text('Acceso libre')),
            for (final c in _clases)
              DropdownMenuItem<int?>(
                value: c['id'] as int,
                child: Text('${c['nombre']} · ${c['dia']} ${c['hora']}', overflow: TextOverflow.ellipsis),
              ),
          ],
          onChanged: (v) => setState(() => _clase = v),
        ),
        const SizedBox(height: 22),
        BotonPrincipal(
          texto: _registrando ? 'Registrando…' : 'Registrar entrada',
          icono: Icons.fingerprint,
          cargando: _registrando,
          onPressed: _registrar,
        ),
        const SizedBox(height: 10),
        Text(
          Ajustes.hayUbicacion
              ? 'Validación por ubicación activa · radio de ${Ajustes.radio.value.round()} m'
              : 'Validación por ubicación desactivada. Fíjala en Ajustes.',
          style: TextStyle(fontSize: 12, color: suave),
        ),
        const SizedBox(height: 32),
        TituloPantalla(titulo: 'Entradas de hoy', subtitulo: 'Últimos ${_historial.length} registros'),
        const SizedBox(height: 10),
        if (_historial.isEmpty)
          const EstadoVacio(
            icono: Icons.history,
            titulo: 'Todavía no hay entradas',
            detalle: 'Las entradas aparecerán aquí al registrarlas.',
          ),
        for (final a in _historial)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: Superficie(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  AvatarSocio(
                    foto: _fotoDe(a['socio_id']),
                    nombre: '${a['socio']}',
                    tamano: 44,
                    ampliable: true,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('${a['socio']}',
                            style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
                        const SizedBox(height: 3),
                        Text('${a['fecha']} · ${a['clase'] ?? 'Acceso libre'}',
                            style: TextStyle(fontSize: 13, color: suave)),
                        const SizedBox(height: 6),
                        _estadoUbicacion(a, t),
                      ],
                    ),
                  ),
                  if (widget.socioId == null)
                    IconButton(
                      tooltip: 'Eliminar',
                      icon: const Icon(Icons.delete_outline, size: 20),
                      onPressed: () => _borrar(a),
                    ),
                ],
              ),
            ),
          ),
      ],
    );
  }
}

extension on String? {
  bool get isEmptyOrNull => this == null || this!.isEmpty;
}
