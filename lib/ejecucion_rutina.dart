// Ejecucion de rutina con contador de reps por acelerometro.

import 'dart:async';
import 'dart:math' show sqrt;

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:sensors_plus/sensors_plus.dart';

import 'bd.dart';
import 'detector_repeticiones.dart';
import 'movimiento.dart';
import 'tema.dart';

/// Pantalla de ejecución de rutina.
class PantallaEjecucionRutina extends StatefulWidget {
  final int rutinaId;
  final String nombre;

  const PantallaEjecucionRutina({
    super.key,
    required this.rutinaId,
    required this.nombre,
  });

  @override
  State<PantallaEjecucionRutina> createState() => _EstadoEjecucion();
}

class _EstadoEjecucion extends State<PantallaEjecucionRutina> {
  // Ejercicios de la rutina que se está ejecutando.
  List<Map<String, Object?>> _items = [];
  int _ejActual = 0;
  int _serieActual = 1;
  int _reps = 0;
  bool _sensorActivo = false;
  bool _descansando = false;
  int _descansoSeg = 0;
  Timer? _timerDescanso;
  StreamSubscription<UserAccelerometerEvent>? _subAcel;
  StreamSubscription<GyroscopeEvent>? _subGiro;
  StreamSubscription<DatosMovimiento>? _subWeb;
  Timer? _timerSensor;
  double _ax = 0, _ay = 0, _az = 0;
  double _gx = 0, _gy = 0, _gz = 0;
  double? _gravedadX, _gravedadY, _gravedadZ;
  final _detector = DetectorRepeticiones();
  bool _lecturaRecibida = false;
  String? _errorSensor;
  final _completados = <int, bool>{};
  DateTime _inicioRutina = DateTime.now();
  double _aceleracionMax = 0;

  @override
  void initState() {
    super.initState();
    _cargar();
  }

  @override
  void dispose() {
    _detenerSensor();
    _timerDescanso?.cancel();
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

  Future<void> _iniciarSensor() async {
    if (_sensorActivo) return;
    final permitido = await solicitarPermisoMovimiento();
    if (!mounted) return;
    if (!permitido) {
      setState(() => _errorSensor =
          'Permite el acceso a Movimiento en el navegador para contar repeticiones.');
      return;
    }

    setState(() {
      _sensorActivo = true;
      _errorSensor = null;
      _lecturaRecibida = false;
      _gravedadX = null;
      _gravedadY = null;
      _gravedadZ = null;
      _detector.reiniciar();
    });

    if (kIsWeb && disponibleDevicemotion) {
      _subWeb = eventosMovimiento().listen(
        (e) {
          _actualizarAceleracion(
            e.ax,
            e.ay,
            e.az,
            incluyeGravedad: e.aceleracionIncluyeGravedad,
          );
          _gx = e.gx;
          _gy = e.gy;
          _gz = e.gz;
          _registrarLectura();
        },
        onError: _falloSensor,
      );
    } else {
      _subAcel = userAccelerometerEventStream(
        samplingPeriod: const Duration(milliseconds: 50),
      ).listen(
        (event) {
          _actualizarAceleracion(event.x, event.y, event.z);
          _registrarLectura();
        },
        onError: _falloSensor,
      );
      _subGiro = gyroscopeEventStream(
        samplingPeriod: const Duration(milliseconds: 50),
      ).listen(
        (event) {
          _gx = event.x;
          _gy = event.y;
          _gz = event.z;
          _registrarLectura();
        },
        onError: _falloSensor,
      );
    }

    _timerSensor = Timer(const Duration(seconds: 3), () {
      if (mounted && _sensorActivo && !_lecturaRecibida) {
        _falloSensor(StateError('Sin lecturas'));
      }
    });
  }

  void _actualizarAceleracion(
    double x,
    double y,
    double z, {
    bool incluyeGravedad = false,
  }) {
    if (!incluyeGravedad) {
      _ax = x;
      _ay = y;
      _az = z;
      return;
    }

    if (_gravedadX == null || _gravedadY == null || _gravedadZ == null) {
      _gravedadX = x;
      _gravedadY = y;
      _gravedadZ = z;
      _ax = 0;
      _ay = 0;
      _az = 0;
      return;
    }

    const ajusteGravedad = 0.05;
    _gravedadX = _gravedadX! + (x - _gravedadX!) * ajusteGravedad;
    _gravedadY = _gravedadY! + (y - _gravedadY!) * ajusteGravedad;
    _gravedadZ = _gravedadZ! + (z - _gravedadZ!) * ajusteGravedad;
    _ax = x - _gravedadX!;
    _ay = y - _gravedadY!;
    _az = z - _gravedadZ!;
  }

  void _registrarLectura() {
    _lecturaRecibida = true;
    _timerSensor?.cancel();
    final aceleracion = _ax * _ax + _ay * _ay + _az * _az;
    final aceleracionActual = sqrt(aceleracion);
    if (aceleracionActual > _aceleracionMax) {
      _aceleracionMax = aceleracionActual;
    }

    if (_detector.actualizar(
      ax: _ax,
      ay: _ay,
      az: _az,
      gx: _gx,
      gy: _gy,
      gz: _gz,
      ahora: DateTime.now(),
    )) {
      _contarRep();
    }

    if (mounted) setState(() {});
  }

  void _falloSensor(Object _) {
    _detenerSensor();
    if (!mounted) return;
    setState(() => _errorSensor =
        'No llegan datos del movimiento. Revisa el permiso del navegador y vuelve a iniciar.');
  }

  void _detenerSensor() {
    _subAcel?.cancel();
    _subGiro?.cancel();
    _subWeb?.cancel();
    _timerSensor?.cancel();
    _subAcel = null;
    _subGiro = null;
    _subWeb = null;
    _sensorActivo = false;
    if (mounted) setState(() {});
  }

  void _contarRep() {
    if (_descansando || _items.isEmpty) return;
    final ej = _items[_ejActual];
    final totalReps = (ej['repeticiones'] as num?)?.toInt() ?? 10;

    setState(() {
      _reps++;
      if (_reps >= totalReps) {
        // Serie completada
        final totalSeries = (ej['series'] as num?)?.toInt() ?? 3;
        if (_serieActual < totalSeries) {
          // Iniciar descanso
          _iniciarDescanso(90); // 90 segundos de descanso por defecto
        } else {
          // Ejercicio completado
          _completados[ej['id'] as int] = true;
          _siguienteEjercicio();
        }
      }
    });
  }

  void _iniciarDescanso(int segundos) {
    setState(() {
      _descansando = true;
      _descansoSeg = segundos;
    });
    _timerDescanso?.cancel();
    _timerDescanso = Timer.periodic(const Duration(seconds: 1), (t) {
      setState(() {
        _descansoSeg--;
        if (_descansoSeg <= 0) {
          t.cancel();
          _descansando = false;
          _reps = 0;
          _serieActual++;
        }
      });
    });
  }

  void _saltarDescanso() {
    _timerDescanso?.cancel();
    setState(() {
      _descansando = false;
      _descansoSeg = 0;
      _reps = 0;
      _serieActual++;
    });
  }

  void _siguienteEjercicio() {
    setState(() {
      if (_ejActual < _items.length - 1) {
        _ejActual++;
        _serieActual = 1;
        _reps = 0;
      } else {
        // Rutina completada
        _mostrarResumen();
      }
    });
  }

  void _saltarEjercicio() {
    if (_items.isEmpty) return;
    final ej = _items[_ejActual];
    _completados[ej['id'] as int] = true;
    if (_ejActual < _items.length - 1) {
      setState(() {
        _ejActual++;
        _serieActual = 1;
        _reps = 0;
      });
    } else {
      _mostrarResumen();
    }
  }

  void _reiniciar() {
    setState(() {
      _ejActual = 0;
      _serieActual = 1;
      _reps = 0;
      _completados.clear();
      _descansando = false;
      _timerDescanso?.cancel();
      _inicioRutina = DateTime.now();
      _aceleracionMax = 0;
    });
  }

  void _mostrarResumen() {
    final duracion = DateTime.now().difference(_inicioRutina);
    final minutos = duracion.inMinutes;
    final segundos = duracion.inSeconds % 60;
    _detenerSensor();

    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (_) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        title: const Row(
          children: [
            Icon(Icons.emoji_events, color: exito, size: 28),
            SizedBox(width: 8),
            Text('¡Rutina completada!'),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Tiempo: ${minutos}m ${segundos}s'),
            Text('Ejercicios: ${_completados.length} de ${_items.length}'),
            Text(
                'Aceleración máxima: ${_aceleracionMax.toStringAsFixed(1)} m/s²'),
            const SizedBox(height: 12),
            const Text(
              'Gran trabajo. Recuerda hidratarte y estirar.',
              style: TextStyle(fontSize: 13),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () {
              Navigator.of(context).pop();
              Navigator.of(context).pop();
            },
            child: const Text('Volver'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    if (_items.isEmpty) {
      return Scaffold(
        appBar: AppBar(title: Text(widget.nombre)),
        body: const Center(child: CircularProgressIndicator()),
      );
    }

    final ej = _items[_ejActual];
    final nombreEj = '${ej['nombre']}';
    final grupo = '${ej['grupo_muscular'] ?? ''}';
    final totalSeries = (ej['series'] as num?)?.toInt() ?? 3;
    final totalReps = (ej['repeticiones'] as num?)?.toInt() ?? 10;
    final progreso = (_ejActual / _items.length) * 100;

    return Scaffold(
      appBar: AppBar(
        title: Text(widget.nombre),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            tooltip: 'Reiniciar',
            onPressed: _reiniciar,
          ),
        ],
      ),
      body: Column(
        children: [
          // Barra de progreso
          LinearProgressIndicator(
            value: progreso / 100,
            minHeight: 4,
            backgroundColor: t.colorScheme.outline.withAlpha(50),
          ),

          Expanded(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(20, 20, 20, 32),
              children: [
                // Cabecera del ejercicio actual
                Text(
                  'Ejercicio ${_ejActual + 1} de ${_items.length}',
                  style: TextStyle(
                      fontSize: 12, color: t.colorScheme.onSurfaceVariant),
                ),
                const SizedBox(height: 4),
                Text(nombreEj, style: t.textTheme.headlineSmall),
                const SizedBox(height: 2),
                Text(grupo,
                    style: TextStyle(
                        fontSize: 14, color: t.colorScheme.onSurfaceVariant)),

                const SizedBox(height: 24),

                // Tarjeta de serie/rep
                if (_descansando) ...[
                  // Descanso
                  Container(
                    padding: const EdgeInsets.all(32),
                    decoration: BoxDecoration(
                      color: t.colorScheme.primary.withAlpha(15),
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(
                          color: t.colorScheme.primary.withAlpha(40)),
                    ),
                    child: Column(
                      children: [
                        Icon(Icons.timer,
                            size: 48, color: t.colorScheme.primary),
                        const SizedBox(height: 8),
                        Text(
                          'Descanso',
                          style: TextStyle(
                              fontSize: 16,
                              color: t.colorScheme.onSurfaceVariant),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          '${_descansoSeg}s',
                          style: TextStyle(
                            fontSize: 56,
                            fontWeight: FontWeight.w800,
                            color: t.colorScheme.primary,
                            fontFeatures: const [FontFeature.tabularFigures()],
                          ),
                        ),
                        const SizedBox(height: 16),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            TextButton.icon(
                              onPressed: _saltarDescanso,
                              icon: const Icon(Icons.skip_next, size: 18),
                              label: const Text('Saltar descanso'),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ] else ...[
                  // Serie y reps actuales
                  Row(
                    children: [
                      Expanded(
                        child: _tarjetaCifra(
                          'Serie',
                          '$_serieActual/$totalSeries',
                          t.colorScheme.primary,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: _tarjetaCifra(
                          'Reps',
                          '$_reps/$totalReps',
                          exito,
                        ),
                      ),
                    ],
                  ),

                  const SizedBox(height: 20),

                  // Contador grande
                  Container(
                    padding: const EdgeInsets.symmetric(vertical: 32),
                    decoration: BoxDecoration(
                      color: t.colorScheme.primary.withAlpha(8),
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(
                          color: t.colorScheme.primary.withAlpha(30)),
                    ),
                    child: Column(
                      children: [
                        Text(
                          '$_reps',
                          style: TextStyle(
                            fontSize: 80,
                            fontWeight: FontWeight.w800,
                            color: t.colorScheme.primary,
                            fontFeatures: const [FontFeature.tabularFigures()],
                            height: 1,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'de $totalReps repeticiones',
                          style: TextStyle(
                              fontSize: 13,
                              color: t.colorScheme.onSurfaceVariant),
                        ),
                      ],
                    ),
                  ),

                  const SizedBox(height: 16),

                  // Estado del sensor
                  Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: _sensorActivo
                          ? exito.withAlpha(10)
                          : t.colorScheme.outline.withAlpha(20),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Row(
                      children: [
                        Icon(
                          _sensorActivo ? Icons.sensors : Icons.sensors_off,
                          size: 20,
                          color: _sensorActivo
                              ? exito
                              : t.colorScheme.onSurfaceVariant,
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                _sensorActivo
                                    ? 'Sensores de movimiento activos'
                                    : 'Conteo manual',
                                style: const TextStyle(
                                    fontSize: 13, fontWeight: FontWeight.w600),
                              ),
                              if (_sensorActivo)
                                Text(
                                  'Reps por aceleración o giro en X, Y o Z. '
                                  'Acel.: ${_ax.toStringAsFixed(1)}, ${_ay.toStringAsFixed(1)}, ${_az.toStringAsFixed(1)} m/s² · '
                                  'Giro: ${_gx.toStringAsFixed(1)}, ${_gy.toStringAsFixed(1)}, ${_gz.toStringAsFixed(1)} rad/s',
                                  style: TextStyle(
                                      fontSize: 11,
                                      color: t.colorScheme.onSurfaceVariant),
                                ),
                              if (_errorSensor != null)
                                Text(
                                  _errorSensor!,
                                  style: const TextStyle(
                                      fontSize: 11, color: peligro),
                                ),
                            ],
                          ),
                        ),
                        Switch(
                          value: _sensorActivo,
                          onChanged: (v) =>
                              v ? _iniciarSensor() : _detenerSensor(),
                        ),
                      ],
                    ),
                  ),

                  const SizedBox(height: 16),

                  // Controles
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: () => setState(
                              () => _reps = (_reps - 1).clamp(0, totalReps)),
                          icon: const Icon(Icons.remove, size: 18),
                          label: const Text('−1'),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: FilledButton.icon(
                          onPressed: () => setState(() {
                            _reps++;
                            if (_reps >= totalReps) {
                              if (_serieActual < totalSeries) {
                                _iniciarDescanso(90);
                              } else {
                                _completados[ej['id'] as int] = true;
                                _siguienteEjercicio();
                              }
                            }
                          }),
                          icon: const Icon(Icons.add, size: 18),
                          label: const Text('+1 rep'),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  SizedBox(
                    width: double.infinity,
                    child: TextButton.icon(
                      onPressed: _saltarEjercicio,
                      icon: const Icon(Icons.skip_next, size: 18),
                      label: const Text('Saltar ejercicio'),
                    ),
                  ),
                ],

                const SizedBox(height: 24),

                // Lista de ejercicios
                Text('Ejercicios de la rutina', style: t.textTheme.titleMedium),
                const SizedBox(height: 8),
                ...List.generate(_items.length, (i) {
                  final e = _items[i];
                  final completado = _completados[e['id'] as int] == true;
                  final esActual = i == _ejActual && !_descansando;
                  return Container(
                    margin: const EdgeInsets.only(bottom: 6),
                    padding: const EdgeInsets.symmetric(
                        horizontal: 12, vertical: 10),
                    decoration: BoxDecoration(
                      color: esActual
                          ? t.colorScheme.primary.withAlpha(15)
                          : t.colorScheme.surface,
                      borderRadius: BorderRadius.circular(10),
                      border: esActual
                          ? Border.all(
                              color: t.colorScheme.primary.withAlpha(50))
                          : null,
                    ),
                    child: Row(
                      children: [
                        Icon(
                          completado
                              ? Icons.check_circle
                              : (esActual
                                  ? Icons.play_circle
                                  : Icons.circle_outlined),
                          size: 20,
                          color: completado
                              ? exito
                              : (esActual
                                  ? t.colorScheme.primary
                                  : t.colorScheme.onSurfaceVariant),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            '${e['nombre']}',
                            style: TextStyle(
                              fontSize: 14,
                              decoration: completado
                                  ? TextDecoration.lineThrough
                                  : null,
                              color: completado
                                  ? t.colorScheme.onSurfaceVariant
                                  : null,
                            ),
                          ),
                        ),
                        Text(
                          '${e['series']}×${e['repeticiones']}',
                          style: TextStyle(
                            fontSize: 13,
                            color: t.colorScheme.onSurfaceVariant,
                            fontFeatures: const [FontFeature.tabularFigures()],
                          ),
                        ),
                      ],
                    ),
                  );
                }),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _tarjetaCifra(String label, String valor, Color color) {
    final t = Theme.of(context);
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: t.colorScheme.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: t.colorScheme.outline.withAlpha(40)),
      ),
      child: Column(
        children: [
          Text(label,
              style: TextStyle(
                  fontSize: 11, color: t.colorScheme.onSurfaceVariant)),
          const SizedBox(height: 4),
          Text(
            valor,
            style: TextStyle(
              fontSize: 28,
              fontWeight: FontWeight.w800,
              color: color,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
        ],
      ),
    );
  }
}
