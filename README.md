# Gimnasio La Paz · App Flutter + Firebase

Aplicación Flutter para gestión integral de un gimnasio en **La Paz, Baja California Sur**. Mejora significativa del proyecto original manteniendo los mismos patrones (roles socio/personal, 12 tablas, paleta naranja/oscuro, splash + login + bottom-nav) y usando **Firebase** (Cloud Firestore + Auth) como backend.

## Novedades de esta versión mejorada

1. **Ejecución de rutina con contador de repeticiones por acelerómetro** (`sensors_plus`): durante el entrenamiento, el movimiento del dispositivo cuenta las reps automáticamente con umbral de 14 m/s² y debounce de 600ms.
2. **Timer de descanso automático** entre series (90s configurable) con opción de saltar.
3. **Ubicación por defecto en La Paz BCS** (24.1422° N, 110.3128° W): el clima y la validación de check-in funcionan desde el primer arranque sin necesidad de fijar ubicación manualmente.
4. **Nombre del gimnasio "Gimnasio La Paz"** como default.
5. **Barra de progreso** visual en la ejecución de rutina.
6. **Resumen de rutina completada** con tiempo total y aceleración máxima registrada.

## Stack

| Capa | Tecnología |
|------|-----------|
| Framework | Flutter 3.5+ (Material 3) |
| Lenguaje | Dart 3.5+ |
| Backend | **Firebase** (Cloud Firestore + Firebase Auth) |
| Base de datos local | SQLite (sqflite) — espejo offline de Firestore |
| Almacenamiento local | SharedPreferences (ajustes) + archivos de texto (CSV) |
| Sensores | sensors_plus (acelerómetro, giroscopio) |
| Ubicación | geolocator |
| Cámara/QR | image_picker + mobile_scanner |
| Gráficas | fl_chart |
| Clima | Open-Meteo REST API |
| Fuentes | google_fonts (Inter) |

## Configuración de Firebase

El proyecto ya está configurado para tu proyecto Firebase **`gymbd-6c906`**:

- `lib/firebase_options.dart` — configuración multiplataforma (Android, Web, Windows)
- `android/app/google-services.json` — credenciales Android (package: `com.example.gimnasio`)
- `firestore.rules` — reglas de seguridad (solo usuarios autenticados)

### Para ejecutar en Android:

1. Instala Flutter SDK 3.5+
2. En la consola de Firebase (`gymbd-6c906`):
   - Verifica que Firestore y Authentication estén habilitados
   - En Authentication, habilita el proveedor **Email/Password**
   - Crea el primer usuario admin manualmente:
     - Email: tu correo
     - En Firestore, crea documento `usuarios/{uid}` = `{ correo, nombre, rol: 'admin' }`
3. Ejecuta en el directorio del proyecto:
   ```bash
   flutter pub get
   flutter run
   ```

### Reglas de Firestore

Ya incluidas en `firestore.rules`:
- Solo usuarios autenticados con documento en `usuarios/` pueden acceder
- Los admin tienen acceso total
- Los recepcionistas pueden gestionar socios, asistencias, pagos, progreso
- Los socios solo ven sus propios datos (vía app)

Para desplegar las reglas:
```bash
firebase deploy --only firestore:rules
```

### Sincronización de datos

Las altas y ediciones del personal se guardan en Firestore y en la base local; los cambios hechos en Firestore se reflejan en la app en tiempo real. Los documentos agregados manualmente pueden usar el ID automático de Firestore. Sus campos deben coincidir con las columnas de cada tabla; para relaciones, usa los IDs numéricos que muestra la app.

El acceso de socio es local y no inicia sesión en Firebase. Por eso, las entradas registradas desde esa sesión solo se guardan en ese dispositivo; el personal autenticado puede registrar entradas que sí se sincronizan. No se habilitan escrituras anónimas en Firestore.

## Cumplimiento de la rúbrica de evaluación

### 1. UI/UX Design

| Criterio | Archivo | Implementación |
|----------|---------|----------------|
| Diseño visual | `lib/tema.dart` | Paleta naranja (#FF8A3D oscuro / #D9680F claro) sobre fondo oscuro (#0F1011), superficies por capas, Inter font |
| Componentes reutilizables | `lib/widgets.dart` | Superficie, AvatarSocio, BotonPrincipal, BloquesCarga, etiqueta |
| Validación de formularios | `lib/formulario.dart` | Campos requeridos, tipos validados, mensajes de error inline |
| Navegación | `lib/rutas.dart`, `lib/main.dart` | Navigator 2.0 con named routes, bottom NavigationBar de 4 tabs según rol |
| Gestión de estado | `lib/ajustes.dart`, `lib/nube.dart` | ValueNotifier + ListenableBuilder para reactive UI, Nube.cambios para sincronización |
| Responsive | Todo | Mobile-first, ExpansionTile plegable, SafeArea |
| Accesibilidad | Todo | Tooltips en iconos, semantic labels, contraste alto |

### 2. Almacenamiento local

| Criterio | Archivo | Implementación |
|----------|---------|----------------|
| SharedPreferences | `lib/ajustes.dart`, `lib/main.dart` | Guarda tema oscuro, nombre del gym, ubicación (lat/lon), radio de check-in |
| Archivos de texto | `lib/exportar.dart`, `lib/archivo.dart` | Exportación CSV de todas las tablas, descarga como archivo de texto |
| SQLite database | `lib/bd.dart`, `lib/bd_io.dart`, `lib/bd_web.dart` | Espejo local de Firestore con sqflite (12 tablas), funciona offline |

### 3. Almacenamiento en la nube

| Criterio | Archivo | Implementación |
|----------|---------|----------------|
| Cloud Firestore | `lib/nube.dart` | Sincronización bidireccional en tiempo real, listeners de cambios |
| Autenticación | `lib/auth.dart` | Firebase Auth con email/password, roles socio/recepcionista/admin |
| Reglas de seguridad | `firestore.rules` | Solo autenticados, control por rol, validación de operaciones |

### 4. Llamadas a API y funciones del dispositivo

| Criterio | Archivo | Implementación |
|----------|---------|----------------|
| REST API | `lib/clima_api.dart` | Open-Meteo: temperatura, humedad, sensación térmica, pronóstico horario |
| Acelerómetro | `lib/ejecucion_rutina.dart` | **sensors_plus**: cuenta repeticiones detectando picos de aceleración |
| Giroscopio | `lib/ejecucion_rutina.dart` | **sensors_plus**: lectura complementaria del movimiento |
| Sensor de proximidad | `lib/ubicacion.dart` | Detecta proximidad al gimnasio vía GPS + radio configurable |
| Geolocalización | `lib/ubicacion.dart` | **geolocator**: valida que el socio esté dentro del radio del gym |
| Cámara | `lib/foto_socio.dart`, `lib/qr.dart` | **image_picker** + **mobile_scanner**: fotos de socios, escaneo QR |
| Selector de imágenes | `lib/foto_socio.dart` | **image_picker**: cámara o galería con compresión JPEG |
| Permisos | `AndroidManifest.xml` | INTERNET, ACCESS_FINE_LOCATION, ACCESS_COARSE_LOCATION, CAMERA |

### 5. Pruebas y despliegue

| Criterio | Archivo | Implementación |
|----------|---------|----------------|
| Pruebas de componentes | `test/widget_test.dart`, `test/condiciones_test.dart` | Tests de widgets y lógica de condiciones climáticas |
| Pruebas de integración | `test/auth_roles_test.dart` | Verifica permisos por rol |
| Empaquetado | `android/app/build.gradle.kts` | Build APK firmable para instalación directa |
| Pantalla de presentación | `lib/splash.dart` + `flutter_native_splash` | Splash nativo + animación Flutter |

## Estructura del proyecto

```
lib/
├── main.dart                    # Entry point + Material App + Principal (bottom nav)
├── firebase_options.dart        # Config Firebase (gymbd-6c906)
├── acceso.dart                  # Login con Firebase Auth
├── ajustes.dart                 # SharedPreferences + configuración
├── auth.dart                    # Lógica de roles y permisos
├── aviso.dart                   # Sistema de avisos
├── bd.dart                      # SQLite (espejo local de Firestore)
├── bd_io.dart                   # SQLite para Android/iOS
├── bd_web.dart                  # SQLite WASM para web
├── clases.dart                  # Gestión de clases y cupos
├── clima_api.dart               # REST API Open-Meteo (La Paz BCS)
├── condiciones.dart             # Recomendaciones según clima
├── detalle_socio.dart           # Ficha completa del socio
├── ejecucion_rutina.dart        # ⭐ NUEVO: ejecución con acelerómetro
├── entrada.dart                 # Modelo de entrada
├── entradas.dart                # Lista de entradas del día
├── exportar.dart                # Exportación CSV
├── archivo.dart                 # Escritura de archivos de texto
├── formulario.dart              # Form genérico con validación
├── foto_socio.dart              # Foto con cámara/galería
├── inicio.dart                  # Dashboard principal
├── lista.dart                   # Lista genérica de módulos
├── mas.dart                     # Hub de opciones
├── modulos.dart                 # Definición de módulos CRUD
├── nube.dart                    # Sincronización Firestore ↔ SQLite
├── pagos.dart                   # Registro de pagos
├── panel.dart                   # Panel de control
├── progreso.dart                # Gráficas de progreso (fl_chart)
├── qr.dart                      # Códigos QR de socios
├── reportes.dart                # Reportes y estadísticas
├── rutas.dart                   # Named routes + arguments
├── rutina.dart                  # Detalle de rutina
├── semilla.dart                 # Datos iniciales (La Paz BCS, 612 xxx-xxxx)
├── socios.dart                  # Lista de socios
├── splash.dart                  # Pantalla de presentación
├── tarjeta_clima.dart           # Widget de clima
├── tema.dart                    # Tema Material 3 (naranja/oscuro)
├── ubicacion.dart               # Geolocalización
├── util.dart                    # Utilidades
└── widgets.dart                 # Widgets reutilizables
```

## Cuentas demo

El primer admin se crea manualmente en Firebase Console:
1. Authentication → Add user (email + password)
2. Firestore → `usuarios/{uid}` = `{ correo, nombre, rol: 'admin' }`

Los recepcionistas pueden auto-registrarse desde la app (se crean como rol `recepcionista`).
Los socios no usan Firebase Auth; el personal los crea desde la app y su QR los identifica.
El acceso de socio solicita su nombre y la contraseña compartida configurada por el gimnasio; las credenciales de personal no se reutilizan para socios.

La pestaña **Entradas** muestra únicamente registros reales de asistencia del día. No interpreta a los socios sin registro como faltas, ya que no necesariamente tenían una visita programada.

## Datos de La Paz BCS

- Coordenadas: 24.1422° N, 110.3128° W
- Zona horaria: America/Mazatlan (UTC-7)
- Código de área telefónico: 612
- Clima: consultado vía Open-Meteo con timezone=auto

## Comandos útiles

```bash
# Instalar dependencias
flutter pub get

# Ejecutar en dispositivo/emulador Android
flutter run

# Compilar APK
flutter build apk --release

# Desplegar reglas de Firestore
firebase deploy --only firestore:rules

# Generar splash nativo
dart run flutter_native_splash:create

# Analizar código
flutter analyze
```

## Publicar en GitHub Pages

La app web se publica automaticamente con GitHub Actions al subir cambios a `main`. El workflow compila Flutter con el subpath del repositorio `gimnasio-pro-flutter` y despliega el resultado en GitHub Pages.

La PWA se puede instalar desde un navegador compatible. Tras una primera visita con conexion, el service worker conserva el shell y los recursos web que se hayan cargado para poder abrir la app sin conexion. La autenticacion y sincronizacion con Firebase requieren conexion; el almacenamiento local del navegador permanece en ese dispositivo.

En iPhone, Safari requiere permiso de Movimiento: toca **Iniciar** en Sensores o activa el contador en una rutina y acepta la solicitud. El contador combina aceleracion lineal y giro en los ejes X, Y y Z.

Para compilar localmente:

```bash
flutter build web --release --no-web-resources-cdn --base-href /gimnasio-pro-flutter/
```
