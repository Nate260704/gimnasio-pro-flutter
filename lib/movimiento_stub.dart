import 'movimiento_model.dart';

Future<bool> solicitarPermisoMovimiento() async => true;

bool get disponibleDevicemotion => false;

Stream<DatosMovimiento> eventosMovimiento() => const Stream.empty();
