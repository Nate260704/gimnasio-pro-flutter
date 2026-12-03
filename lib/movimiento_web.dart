import 'dart:async';
import 'dart:js_interop';
import 'dart:math';

import 'package:web/web.dart' as web;

import 'movimiento_model.dart';

@JS('window.gimnasioPedirPermisoMovimiento')
external JSPromise<JSBoolean> _pedirPermiso();

@JS('window.gimnasioTieneDevicemotion')
external JSBoolean get _tieneDevicemotion;

bool? _permisoConcedido;

Future<bool> solicitarPermisoMovimiento() async {
  if (_permisoConcedido == true) return true;
  try {
    final permitido = (await _pedirPermiso().toDart).toDart;
    if (permitido) _permisoConcedido = true;
    return permitido;
  } catch (_) {
    return false;
  }
}

bool get disponibleDevicemotion => _tieneDevicemotion.toDart;

final StreamController<DatosMovimiento> _eventos =
    StreamController<DatosMovimiento>.broadcast(
  onListen: _escuchar,
  onCancel: _dejarDeEscuchar,
);

web.EventListener? _listener;

Stream<DatosMovimiento> eventosMovimiento() => _eventos.stream;

void _escuchar() {
  _listener = ((web.Event event) {
    final movimiento = event as web.DeviceMotionEvent;
    final aceleracionLineal = movimiento.acceleration;
    final incluyeGravedad = aceleracionLineal == null ||
        (aceleracionLineal.x == null &&
            aceleracionLineal.y == null &&
            aceleracionLineal.z == null);
    final aceleracion = incluyeGravedad
        ? movimiento.accelerationIncludingGravity
        : aceleracionLineal;
    final giro = movimiento.rotationRate;
    _eventos.add(DatosMovimiento(
      ax: aceleracion?.x ?? 0,
      ay: aceleracion?.y ?? 0,
      az: aceleracion?.z ?? 0,
      gx: _radianes(giro?.beta),
      gy: _radianes(giro?.gamma),
      gz: _radianes(giro?.alpha),
      aceleracionIncluyeGravedad: incluyeGravedad,
    ));
  }).toJS;
  web.window.addEventListener('devicemotion', _listener);
}

void _dejarDeEscuchar() {
  final listener = _listener;
  if (listener == null) return;
  web.window.removeEventListener('devicemotion', listener);
  _listener = null;
}

double _radianes(double? grados) => (grados ?? 0) * pi / 180;
