import 'movimiento_model.dart';
import 'movimiento_stub.dart' if (dart.library.js_interop) 'movimiento_web.dart'
    as plataforma;

export 'movimiento_model.dart';

Future<bool> solicitarPermisoMovimiento() =>
    plataforma.solicitarPermisoMovimiento();

bool get disponibleDevicemotion => plataforma.disponibleDevicemotion;

Stream<DatosMovimiento> eventosMovimiento() => plataforma.eventosMovimiento();
