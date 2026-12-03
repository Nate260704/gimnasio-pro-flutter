import 'dart:math';

class DetectorRepeticiones {
  static const _umbralAceleracion = 1.8;
  static const _umbralGiro = 0.75;
  static const _rearmeAceleracion = 0.65;
  static const _rearmeGiro = 0.25;
  static const _debounce = Duration(milliseconds: 600);

  DateTime _ultimoConteo = DateTime.fromMillisecondsSinceEpoch(0);
  bool _armado = true;

  void reiniciar() {
    _ultimoConteo = DateTime.fromMillisecondsSinceEpoch(0);
    _armado = true;
  }

  bool actualizar({
    required double ax,
    required double ay,
    required double az,
    required double gx,
    required double gy,
    required double gz,
    required DateTime ahora,
  }) {
    final aceleracion = sqrt(ax * ax + ay * ay + az * az);
    final giro = sqrt(gx * gx + gy * gy + gz * gz);
    final intensidad = max(
      aceleracion / _umbralAceleracion,
      giro / _umbralGiro,
    );

    if (aceleracion < _rearmeAceleracion && giro < _rearmeGiro) {
      _armado = true;
    }
    if (!_armado || intensidad < 1) return false;

    _armado = false;
    if (ahora.difference(_ultimoConteo) < _debounce) return false;
    _ultimoConteo = ahora;
    return true;
  }
}
