// Selecciona SQLite segun plataforma.

export 'bd_io.dart' if (dart.library.js_interop) 'bd_web.dart';
