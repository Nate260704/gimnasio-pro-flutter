// Sensores del dispositivo: acelerometro, giroscopio, GPS y camara.

import 'dart:async';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import 'package:image_picker/image_picker.dart';
import 'package:sensors_plus/sensors_plus.dart';

import 'ajustes.dart';
import 'condiciones.dart';
import 'movimiento.dart';
import 'tema.dart';
import 'ubicacion.dart';
import 'widgets.dart';

class PantallaSensores extends StatefulWidget {
  const PantallaSensores({super.key});

  @override
  State<PantallaSensores> createState() => _EstadoSensores();
}

class _EstadoSensores extends State<PantallaSensores> {
  // Acelerómetro (m/s²)
  StreamSubscription<AccelerometerEvent>? _subAcel;
  StreamSubscription<DatosMovimiento>? _subWebAcel;
  Timer? _timerAcel;
  bool _recibioAcel = false;
  double _ax = 0, _ay = 0, _az = 0;
  bool _acelActivo = false;
  String? _errorAcel;

  // Giroscopio (rad/s)
  StreamSubscription<GyroscopeEvent>? _subGiro;
  StreamSubscription<DatosMovimiento>? _subWebGiro;
  Timer? _timerGiro;
  bool _recibioGiro = false;
  double _gx = 0, _gy = 0, _gz = 0;
  bool _giroActivo = false;
  String? _errorGiro;
  String _permisoMovimiento = kIsWeb ? 'Se pide al iniciar' : 'Disponible';

  // GPS
  Position? _posicion;
  bool _buscandoGps = false;
  String? _errorGps;
  LocationPermission? _permisoGps;

  // Cámara
  final _selector = ImagePicker();
  Uint8List? _foto;
  String? _errorCamara;
  bool _abriendoCamara = false;

  @override
  void initState() {
    super.initState();
    _leerPermisoGps();
  }

  @override
  void dispose() {
    _subAcel?.cancel();
    _subGiro?.cancel();
    _subWebAcel?.cancel();
    _subWebGiro?.cancel();
    _timerAcel?.cancel();
    _timerGiro?.cancel();
    super.dispose();
  }

  // ---------- Acelerómetro ----------
  Future<void> _alternarAcel() async {
    if (_acelActivo) {
      _subAcel?.cancel();
      _subWebAcel?.cancel();
      _subAcel = null;
      _subWebAcel = null;
      _timerAcel?.cancel();
      setState(() => _acelActivo = false);
      return;
    }
    if (!await _pedirPermisoMovimiento()) {
      if (mounted) {
        setState(() => _errorAcel =
            'Permite el acceso a Movimiento en el navegador y vuelve a iniciar.');
      }
      return;
    }
    if (!mounted) return;
    setState(() {
      _errorAcel = null;
      _acelActivo = true;
      _recibioAcel = false;
    });
    if (kIsWeb && disponibleDevicemotion) {
      _subWebAcel = eventosMovimiento().listen(
        (e) {
          if (!mounted) return;
          _timerAcel?.cancel();
          setState(() {
            _recibioAcel = true;
            _ax = e.ax;
            _ay = e.ay;
            _az = e.az;
          });
        },
        onError: _falloAcelerometro,
      );
    } else {
      _subAcel = accelerometerEventStream(
        samplingPeriod: const Duration(milliseconds: 100),
      ).listen(
        (e) {
          if (!mounted) return;
          _timerAcel?.cancel();
          setState(() {
            _recibioAcel = true;
            _ax = e.x;
            _ay = e.y;
            _az = e.z;
          });
        },
        onError: _falloAcelerometro,
      );
    }
    _timerAcel = Timer(const Duration(seconds: 3), () {
      if (mounted && _acelActivo && !_recibioAcel) {
        _falloAcelerometro(StateError('Sin lecturas'));
      }
    });
  }

  // ---------- Giroscopio ----------
  Future<void> _alternarGiro() async {
    if (_giroActivo) {
      _subGiro?.cancel();
      _subWebGiro?.cancel();
      _subGiro = null;
      _subWebGiro = null;
      _timerGiro?.cancel();
      setState(() => _giroActivo = false);
      return;
    }
    if (!await _pedirPermisoMovimiento()) {
      if (mounted) {
        setState(() => _errorGiro =
            'Permite el acceso a Movimiento en el navegador y vuelve a iniciar.');
      }
      return;
    }
    if (!mounted) return;
    setState(() {
      _errorGiro = null;
      _giroActivo = true;
      _recibioGiro = false;
    });
    if (kIsWeb && disponibleDevicemotion) {
      _subWebGiro = eventosMovimiento().listen(
        (e) {
          if (!mounted) return;
          _timerGiro?.cancel();
          setState(() {
            _recibioGiro = true;
            _gx = e.gx;
            _gy = e.gy;
            _gz = e.gz;
          });
        },
        onError: _falloGiroscopio,
      );
    } else {
      _subGiro = gyroscopeEventStream(
        samplingPeriod: const Duration(milliseconds: 100),
      ).listen(
        (e) {
          if (!mounted) return;
          _timerGiro?.cancel();
          setState(() {
            _recibioGiro = true;
            _gx = e.x;
            _gy = e.y;
            _gz = e.z;
          });
        },
        onError: _falloGiroscopio,
      );
    }
    _timerGiro = Timer(const Duration(seconds: 3), () {
      if (mounted && _giroActivo && !_recibioGiro) {
        _falloGiroscopio(StateError('Sin lecturas'));
      }
    });
  }

  Future<bool> _pedirPermisoMovimiento() async {
    if (!kIsWeb) return true;
    if (mounted) setState(() => _permisoMovimiento = 'Solicitando');
    final permitido = await solicitarPermisoMovimiento();
    if (mounted) {
      setState(() => _permisoMovimiento = permitido ? 'Permitido' : 'Denegado');
    }
    return permitido;
  }

  void _falloAcelerometro(Object _) {
    _subAcel?.cancel();
    _subWebAcel?.cancel();
    _timerAcel?.cancel();
    if (!mounted) return;
    setState(() {
      _acelActivo = false;
      _errorAcel =
          'No llegan datos del acelerómetro. Revisa el permiso de Movimiento del navegador.';
    });
  }

  void _falloGiroscopio(Object _) {
    _subGiro?.cancel();
    _subWebGiro?.cancel();
    _timerGiro?.cancel();
    if (!mounted) return;
    setState(() {
      _giroActivo = false;
      _errorGiro =
          'No llegan datos del giroscopio. Revisa el permiso de Movimiento del navegador.';
    });
  }

  // ---------- GPS ----------
  Future<void> _leerPermisoGps() async {
    try {
      final p = await Geolocator.checkPermission();
      if (mounted) setState(() => _permisoGps = p);
    } catch (_) {
      // Sin soporte: se deja como "no disponible".
    }
  }

  Future<void> _obtenerGps() async {
    setState(() {
      _buscandoGps = true;
      _errorGps = null;
    });
    try {
      final p = await obtenerUbicacion();
      if (!mounted) return;
      setState(() => _posicion = p);
    } catch (e) {
      if (!mounted) return;
      setState(() => _errorGps = motivoUbicacion(e));
    }
    await _leerPermisoGps();
    if (mounted) setState(() => _buscandoGps = false);
  }

  // ---------- Cámara ----------
  Future<void> _probarCamara() async {
    setState(() {
      _abriendoCamara = true;
      _errorCamara = null;
    });
    try {
      final x = await _selector.pickImage(
        source: ImageSource.camera,
        maxWidth: 640,
        imageQuality: 70,
      );
      if (x != null) {
        final bytes = await x.readAsBytes();
        if (mounted) setState(() => _foto = bytes);
      }
    } catch (_) {
      if (mounted) {
        setState(() => _errorCamara =
            'No se pudo abrir la cámara. Revisa el permiso del dispositivo o del navegador.');
      }
    }
    if (mounted) setState(() => _abriendoCamara = false);
  }

  // ---------- Interfaz ----------
  String _textoPermiso(LocationPermission? p) => switch (p) {
        LocationPermission.always ||
        LocationPermission.whileInUse =>
          'Permitido',
        LocationPermission.denied => 'Pendiente',
        LocationPermission.deniedForever => 'Denegado',
        _ => 'N/D',
      };

  Color _colorPermiso(BuildContext context, LocationPermission? p) =>
      switch (p) {
        LocationPermission.always || LocationPermission.whileInUse => exito,
        LocationPermission.deniedForever => peligro,
        _ => Theme.of(context).colorScheme.onSurfaceVariant,
      };

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    final suave = t.colorScheme.onSurfaceVariant;
    final magnitud = sqrt(_ax * _ax + _ay * _ay + _az * _az);

    double? distancia;
    final p = _posicion;
    if (p != null && Ajustes.hayUbicacion) {
      distancia = distanciaMetros(p.latitude, p.longitude,
          Ajustes.gimLat.value!, Ajustes.gimLon.value!);
    }

    return Scaffold(
      appBar: AppBar(title: const Text('Sensores')),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 32),
          children: [
            const TituloPantalla(
              titulo: 'Sensores del dispositivo',
              subtitulo: 'Prueba lo que usa la app',
            ),
            const SizedBox(height: 20),

            // Permisos
            Superficie(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(children: [
                    Icon(Icons.shield_outlined,
                        size: 18, color: t.colorScheme.primary),
                    const SizedBox(width: 8),
                    const Text('Estado de permisos',
                        style: TextStyle(fontWeight: FontWeight.w800)),
                  ]),
                  const SizedBox(height: 12),
                  _FilaPermiso(
                    nombre: 'Ubicación',
                    texto: _textoPermiso(_permisoGps),
                    color: _colorPermiso(context, _permisoGps),
                  ),
                  _FilaPermiso(
                    nombre: 'Cámara',
                    texto: 'Se pide al usarla',
                    color: suave,
                  ),
                  _FilaPermiso(
                    nombre: 'Movimiento',
                    texto: _permisoMovimiento,
                    color: switch (_permisoMovimiento) {
                      'Permitido' => exito,
                      'Denegado' => peligro,
                      _ => suave,
                    },
                  ),
                  const SizedBox(height: 4),
                  Text(
                    kIsWeb
                        ? 'En iPhone, toca Iniciar y acepta el permiso de movimiento. '
                            'Mantén la página en primer plano mientras se leen los sensores.'
                        : 'El acceso a movimiento se usa al iniciar el sensor.',
                    style: TextStyle(fontSize: 12, color: suave),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),

            // Acelerómetro
            _TarjetaSensor(
              icono: Icons.speed,
              titulo: 'Acelerómetro',
              descripcion:
                  'Mide la aceleración en X, Y y Z (m/s²). La rutina lo usa para contar repeticiones.',
              activo: _acelActivo,
              onAlternar: () => _alternarAcel(),
              error: _errorAcel,
              hijo: Column(
                children: [
                  Row(children: [
                    Expanded(
                        child: _Lectura(
                            etiqueta: 'X', valor: _ax, unidad: 'm/s²')),
                    const SizedBox(width: 8),
                    Expanded(
                        child: _Lectura(
                            etiqueta: 'Y', valor: _ay, unidad: 'm/s²')),
                    const SizedBox(width: 8),
                    Expanded(
                        child: _Lectura(
                            etiqueta: 'Z', valor: _az, unidad: 'm/s²')),
                  ]),
                  const SizedBox(height: 12),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text('Magnitud total',
                          style: TextStyle(fontSize: 12, color: suave)),
                      Text(magnitud.toStringAsFixed(2),
                          style: const TextStyle(
                              fontFamily: 'monospace', fontSize: 12)),
                    ],
                  ),
                  const SizedBox(height: 6),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(6),
                    child: LinearProgressIndicator(
                      value: (magnitud / 20).clamp(0.0, 1.0),
                      minHeight: 8,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),

            // Giroscopio
            _TarjetaSensor(
              icono: Icons.explore_outlined,
              titulo: 'Giroscopio',
              descripcion:
                  'Velocidad de giro del dispositivo en cada eje (rad/s).',
              activo: _giroActivo,
              onAlternar: () => _alternarGiro(),
              error: _errorGiro,
              hijo: Row(children: [
                Expanded(
                    child:
                        _Lectura(etiqueta: 'X', valor: _gx, unidad: 'rad/s')),
                const SizedBox(width: 8),
                Expanded(
                    child:
                        _Lectura(etiqueta: 'Y', valor: _gy, unidad: 'rad/s')),
                const SizedBox(width: 8),
                Expanded(
                    child:
                        _Lectura(etiqueta: 'Z', valor: _gz, unidad: 'rad/s')),
              ]),
            ),
            const SizedBox(height: 14),

            // GPS
            Superficie(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(children: [
                    Icon(Icons.place_outlined,
                        size: 18, color: t.colorScheme.primary),
                    const SizedBox(width: 8),
                    const Text('Geolocalización',
                        style: TextStyle(fontWeight: FontWeight.w800)),
                  ]),
                  const SizedBox(height: 12),
                  if (p != null) ...[
                    Row(children: [
                      Expanded(
                          child: _Dato(
                              etiqueta: 'Latitud',
                              valor: p.latitude.toStringAsFixed(6))),
                      const SizedBox(width: 8),
                      Expanded(
                          child: _Dato(
                              etiqueta: 'Longitud',
                              valor: p.longitude.toStringAsFixed(6))),
                    ]),
                    const SizedBox(height: 8),
                    Row(children: [
                      Expanded(
                          child: _Dato(
                              etiqueta: 'Precisión',
                              valor: '±${p.accuracy.round()} m')),
                      const SizedBox(width: 8),
                      Expanded(
                          child: _Dato(
                              etiqueta: 'Distancia al gym',
                              valor: distancia == null
                                  ? 'Sin definir'
                                  : '${distancia.round()} m')),
                    ]),
                    const SizedBox(height: 12),
                  ],
                  if (_errorGps != null) ...[
                    Text(_errorGps!,
                        style: const TextStyle(fontSize: 12, color: peligro)),
                    const SizedBox(height: 8),
                  ],
                  SizedBox(
                    width: double.infinity,
                    child: OutlinedButton.icon(
                      onPressed: _buscandoGps ? null : _obtenerGps,
                      icon: const Icon(Icons.my_location, size: 18),
                      label: Text(_buscandoGps
                          ? 'Obteniendo…'
                          : p == null
                              ? 'Obtener ubicación'
                              : 'Actualizar ubicación'),
                      style: OutlinedButton.styleFrom(
                          minimumSize: const Size(0, 48)),
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Se usa para comprobar que el socio está dentro del radio al registrar su entrada.',
                    style: TextStyle(fontSize: 12, color: suave),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),

            // Cámara
            Superficie(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(children: [
                    Icon(Icons.photo_camera_outlined,
                        size: 18, color: t.colorScheme.primary),
                    const SizedBox(width: 8),
                    const Text('Cámara',
                        style: TextStyle(fontWeight: FontWeight.w800)),
                  ]),
                  const SizedBox(height: 12),
                  if (_foto != null) ...[
                    ClipRRect(
                      borderRadius: BorderRadius.circular(12),
                      child: Image.memory(_foto!,
                          height: 180,
                          width: double.infinity,
                          fit: BoxFit.cover),
                    ),
                    const SizedBox(height: 12),
                  ],
                  if (_errorCamara != null) ...[
                    Text(_errorCamara!,
                        style: const TextStyle(fontSize: 12, color: peligro)),
                    const SizedBox(height: 8),
                  ],
                  SizedBox(
                    width: double.infinity,
                    child: OutlinedButton.icon(
                      onPressed: _abriendoCamara ? null : _probarCamara,
                      icon: const Icon(Icons.photo_camera, size: 18),
                      label:
                          Text(_abriendoCamara ? 'Abriendo…' : 'Probar cámara'),
                      style: OutlinedButton.styleFrom(
                          minimumSize: const Size(0, 48)),
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Se usa para la foto del socio y para escanear el QR.',
                    style: TextStyle(fontSize: 12, color: suave),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _FilaPermiso extends StatelessWidget {
  final String nombre;
  final String texto;
  final Color color;
  const _FilaPermiso(
      {required this.nombre, required this.texto, required this.color});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(nombre),
          PillEstado(texto: texto, color: color),
        ],
      ),
    );
  }
}

class _TarjetaSensor extends StatelessWidget {
  final IconData icono;
  final String titulo;
  final String descripcion;
  final bool activo;
  final VoidCallback onAlternar;
  final String? error;
  final Widget hijo;

  const _TarjetaSensor({
    required this.icono,
    required this.titulo,
    required this.descripcion,
    required this.activo,
    required this.onAlternar,
    required this.hijo,
    this.error,
  });

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    return Superficie(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(children: [
            Icon(icono, size: 18, color: t.colorScheme.primary),
            const SizedBox(width: 8),
            Expanded(
                child: Text(titulo,
                    style: const TextStyle(fontWeight: FontWeight.w800))),
            if (activo) const PillEstado(texto: 'ACTIVO', color: exito),
          ]),
          const SizedBox(height: 12),
          hijo,
          if (error != null) ...[
            const SizedBox(height: 10),
            Text(error!, style: const TextStyle(fontSize: 12, color: peligro)),
          ],
          const SizedBox(height: 12),
          SizedBox(
            width: double.infinity,
            child: activo
                ? OutlinedButton.icon(
                    onPressed: onAlternar,
                    icon: const Icon(Icons.stop, size: 18),
                    label: const Text('Detener'),
                    style: OutlinedButton.styleFrom(
                        minimumSize: const Size(0, 48)),
                  )
                : FilledButton.icon(
                    onPressed: onAlternar,
                    icon: const Icon(Icons.play_arrow, size: 18),
                    label: const Text('Iniciar'),
                    style:
                        FilledButton.styleFrom(minimumSize: const Size(0, 48)),
                  ),
          ),
          const SizedBox(height: 8),
          Text(descripcion,
              style: TextStyle(
                  fontSize: 12, color: t.colorScheme.onSurfaceVariant)),
        ],
      ),
    );
  }
}

class _Lectura extends StatelessWidget {
  final String etiqueta;
  final double valor;
  final String unidad;
  const _Lectura(
      {required this.etiqueta, required this.valor, required this.unidad});

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    final suave = t.colorScheme.onSurfaceVariant;
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 10),
      decoration: BoxDecoration(
        color: t.colorScheme.onSurface.withAlpha(12),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        children: [
          Text(etiqueta, style: TextStyle(fontSize: 11, color: suave)),
          const SizedBox(height: 2),
          Text(valor.toStringAsFixed(2),
              style: const TextStyle(
                  fontFamily: 'monospace',
                  fontSize: 15,
                  fontWeight: FontWeight.w800)),
          Text(unidad, style: TextStyle(fontSize: 10, color: suave)),
        ],
      ),
    );
  }
}

class _Dato extends StatelessWidget {
  final String etiqueta;
  final String valor;
  const _Dato({required this.etiqueta, required this.valor});

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: t.colorScheme.onSurface.withAlpha(12),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(etiqueta,
              style: TextStyle(
                  fontSize: 11, color: t.colorScheme.onSurfaceVariant)),
          const SizedBox(height: 2),
          Text(valor,
              style: const TextStyle(
                  fontFamily: 'monospace',
                  fontSize: 13,
                  fontWeight: FontWeight.w700)),
        ],
      ),
    );
  }
}
