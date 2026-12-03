import 'package:flutter_test/flutter_test.dart';
import 'package:gimnasio/detector_repeticiones.dart';

void main() {
  final ejes = {
    'X': (1.9, 0.0, 0.0),
    'Y': (0.0, 1.9, 0.0),
    'Z': (0.0, 0.0, 1.9),
  };
  final giros = {
    'X': (0.8, 0.0, 0.0),
    'Y': (0.0, 0.8, 0.0),
    'Z': (0.0, 0.0, 0.8),
  };

  for (final entry in ejes.entries) {
    test('cuenta aceleración en eje ${entry.key} y espera el siguiente ciclo',
        () {
      _verificarCiclo(entry.value, (0, 0, 0));
    });
  }

  for (final entry in giros.entries) {
    test('cuenta rotación en eje ${entry.key} y espera el siguiente ciclo', () {
      _verificarCiclo((0, 0, 0), entry.value);
    });
  }
}

void _verificarCiclo(
  (double, double, double) aceleracion,
  (double, double, double) giro,
) {
  final detector = DetectorRepeticiones();
  final inicio = DateTime(2026, 1, 1);

  bool actualizar(int segundo, {bool reposo = false}) {
    return detector.actualizar(
      ax: reposo ? 0 : aceleracion.$1,
      ay: reposo ? 0 : aceleracion.$2,
      az: reposo ? 0 : aceleracion.$3,
      gx: reposo ? 0 : giro.$1,
      gy: reposo ? 0 : giro.$2,
      gz: reposo ? 0 : giro.$3,
      ahora: inicio.add(Duration(seconds: segundo)),
    );
  }

  expect(actualizar(0), isTrue);
  expect(actualizar(1), isFalse);
  expect(actualizar(2, reposo: true), isFalse);
  expect(actualizar(3), isTrue);
}
