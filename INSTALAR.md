# Cómo ejecutar el proyecto

El proyecto funciona en **navegador** (Chrome/Edge) y en **Android** (emulador o
teléfono).

## Datos en la nube (Firebase)

Los datos viven en **Cloud Firestore** (proyecto `gymbd`) y se sincronizan en
tiempo real: si cambias algo en un dispositivo, el otro se actualiza solo.
Sin conexión la app sigue funcionando y envía los cambios al reconectar.

La base local (`sqflite`) es solo un espejo de la nube para poder hacer las
consultas con SQL; las pantallas se refrescan cuando la nube cambia.

| Plataforma | Espejo local | Dónde se guarda |
|---|---|---|
| Android / iOS / escritorio | `sqflite` (SQLite nativo) | Almacenamiento de la app |
| Navegador | `sqflite_common_ffi_web` (SQLite WASM) | IndexedDB del navegador |

### Configurar Firebase (una sola vez)

1. Con Node.js instalado, en una terminal:

   ```bash
   npm install -g firebase-tools
   firebase login
   dart pub global activate flutterfire_cli
   ```

   En Windows, si `flutterfire` no se reconoce, agrega
   `%LOCALAPPDATA%\Pub\Cache\bin` al PATH y abre otra terminal.

2. En la carpeta del proyecto:

   ```bash
   flutterfire configure
   ```

   Elige el proyecto **gymbd** y las plataformas **android** y **web**. Esto
   reemplaza `lib/firebase_options.dart` con las llaves reales (en este equipo
   ya están cargadas, así que normalmente puedes saltarte este paso).

3. En la [consola de Firebase](https://console.firebase.google.com/) → proyecto
   gymbd → **Build → Authentication → Sign-in method** y habilita
   **Correo electrónico / Contraseña**.

4. En **Build → Firestore Database → Crear base de datos**. Después, en la
   pestaña **Reglas**, pega el contenido de `firestore.rules` y publica.
   Ahora las reglas **no son abiertas**: exigen sesión iniciada y el rol
   guardado en `usuarios/{uid}`.

5. Crea el primer administrador (una sola vez):

   a. En **Authentication → Users → Add user**, crea el usuario con correo y
      contraseña. Copia su **UID**.

   b. En **Firestore Database → iniciar colección**, crea la colección
      `usuarios`, un documento con **ID = el UID copiado** y estos campos:

      | Campo | Tipo | Valor |
      |---|---|---|
      | `correo` | string | el correo del usuario |
      | `nombre` | string | tu nombre |
      | `rol` | string | `admin` |

   Sin ese documento la app no deja entrar: las reglas lo exigen. Los usuarios
   creados desde la propia app se guardan como `recepcionista`.

6. Ejecuta la app:

   ```bash
   flutter pub get
   flutter run -d chrome --web-port=5000
   ```

   En el primer arranque con la nube vacía, la app sube los datos: los de la
   versión anterior de la app si existen en ese equipo (`gimnasio.db`) y, si no,
   los datos de ejemplo. Aparecen en la consola como colecciones (`socios`,
   `membresias`, `clases`, etc.). Mientras tanto, el Inicio muestra el estado
   de la conexión.

   La app abre primero en **Iniciar sesión**. Escribe el correo y la contraseña
   del paso 5; las escuchas de Firestore arrancan recién después de entrar.
   La base local pasó a la **versión 3**: agrega `qr_token` en `socios` y las
   tablas `pagos`, `progreso` y `clase_inscripciones`. Si vienes de una versión
   anterior se migran solas; si algo falla, borra los datos de la app
   *(Configuración → Aplicaciones → Gimnasio → Borrar datos)* y vuelve a abrir.

### Permiso de cámara para el QR

En Android el lector de QR necesita cámara. Ya está declarado en
`android/app/src/main/AndroidManifest.xml`:

```xml
<uses-permission android:name="android.permission.CAMERA"/>
```

La primera vez que abras **Escanear QR** en Asistencia, Android pedirá el
permiso. En web, el navegador pedirá permiso de cámara (solo funciona en
`localhost` o HTTPS). El QR de cada socio se genera con `GYM|id|token`; el
token se crea automáticamente la primera vez que abres su QR.

### Avisos por WhatsApp

Los avisos abren `wa.me` con el mensaje ya escrito. En Android/iOS se declara
HTTPS para WhatsApp en el `<queries>` del manifest. Si WhatsApp no está
instalado (o se abre desde navegador), el mensaje se copia al portapapeles y
aparece un aviso para pegarlo.

### Primera vez en un equipo nuevo

1. Instala Flutter.
2. `lib/firebase_options.dart` ya trae las llaves de Android, web y Windows del proyecto
   gymbd-6c906, así que no hace falta `flutterfire configure` ni Node.
3. `flutter pub get`
4. `dart run flutter_native_splash:create` (una sola vez; genera la pantalla de
   inicio nativa con el logo).
5. `flutter run -d chrome --web-port=5000`. Siempre desde la carpeta que contiene `pubspec.yaml`.

### Fotos de socios

Cada socio puede tener foto (cámara o galería). Se guarda dentro de su documento
en Firestore, reducida y comprimida, y se muestra en la lista de socios y en
Asistencia para verificar quién es antes de registrar la entrada.

### Pantalla de presentación

`lib/splash.dart` muestra el logo y el nombre del gimnasio, reproduce
`assets/sonidos/bienvenida.mp3` y conecta con Firebase antes de abrir el inicio de sesión.
Algunos navegadores bloquean el sonido hasta que el usuario toca la página; en
Android y Windows suena siempre.

### Probar el tiempo real

Abre la app en dos ventanas de Chrome (o Chrome y el teléfono), entra a
**Socios** en las dos y agrega o edita uno en la primera: aparece en la otra
sin recargar. También puedes editar un documento directo en la consola de Firebase.

La geolocalización usa `geolocator`, que ya incluye soporte para Android y web.

## 0. Requisitos

- Flutter 3.47 o superior (Dart 3.13 o superior).
- Android Studio con el SDK de Android instalado (para el emulador).
- Para web: Chrome o Edge.

## 1. Instalar dependencias

```bash
flutter pub get
```

## Ejecutar con el botón Run (sin usar la terminal)

### En VS Code

1. Abre la carpeta raíz del proyecto en VS Code.
2. En la barra inferior, asegúrate de que el dispositivo sea **Chrome**.
3. En la lista de configuración de Run/Debug elige
   **Gimnasio La Paz (Chrome/PWA)**.
4. Pulsa el botón **Run** (o `F5`).

La configuración de `.vscode/launch.json` fija el puerto en `5000` para que
Visual Studio Code y Chrome usen la misma base local del navegador.
La ejecución Flutter y la PWA se generan desde el mismo código (`lib/`), así
que comparten pantallas, tema y flujos.

Para Android, elige **Gimnasio (Android)** y asegúrate de tener un emulador
encendido y seleccionado en la barra inferior.

### En Android Studio

Android Studio **no tiene instalado el plugin de Flutter/Dart** en este equipo,
por eso su botón Run no reconoce el proyecto. Instálalo una sola vez:

1. **File → Settings → Plugins**.
2. Busca **Flutter** e instálalo (también instalará **Dart**).
3. Reinicia Android Studio.
4. Abre la carpeta raíz del proyecto y selecciona el dispositivo **Chrome**.
5. Pulsa **Run**.

Para usar el emulador de Android desde Android Studio necesitas completar la
sección 3 (crear el emulador) y además habilitar la virtualización, que en este
equipo está desactivada en la BIOS.

## 2. Ejecutar en el navegador

```bash
flutter run -d chrome --web-port=5000
```

Notas importantes para web:

- La base de datos se guarda en el **IndexedDB** del navegador. Está ligada al
  puerto: si cambias de puerto, verás otra base de datos vacía. Por eso se
  recomienda fijar `--web-port=5000`.
- La ubicación del navegador solo funciona en `http://localhost` o en HTTPS. El
  navegador mostrará un cuadro pidiendo permiso; si se niega, la entrada se
  registra igual pero sin coordenadas.
- El proyecto necesita estos dos archivos en `web/`:
  - `sqlite3.wasm`
  - `sqflite_sw.js`

  Ya están incluidos. Si algún día faltan o actualizas la dependencia, regéneralos con:

  ```bash
  dart run sqflite_common_ffi_web:setup
  ```

Para probar la versión de producción:

```bash
flutter build web --release
flutter run -d chrome --release --web-port=5000
```

`flutter build web --release` genera los archivos de la PWA en `build/web/`.
Después de publicar una nueva versión, recarga la PWA; si el navegador conserva
la anterior, haz una recarga forzada (Ctrl+Shift+R) o borra los datos del sitio
y vuelve a instalarla.

## 3. Ejecutar en el emulador de Android Studio

### Crear el emulador (solo la primera vez)

1. Abre **Android Studio**.
2. Entra en **Device Manager** (icono de teléfono) → **Create Virtual Device**.
3. Elige un teléfono, por ejemplo **Pixel 7**.
4. Elige una imagen de sistema, por ejemplo **API 35** o **API 36** con
   *Google APIs*. Si no está descargada, pulsa el botón de descarga.
5. Finaliza y pulsa **Play** para iniciar el emulador.

### Ejecutar la app

```bash
flutter devices
flutter run -d emulator-5554
```

Sustituye `emulator-5554` por el identificador que muestre `flutter devices`.

### Probar la ubicación en el emulador

1. Con el emulador abierto, pulsa los tres puntos **⋯ (Extended Controls)**.
2. Ve a **Location**.
3. Escribe una latitud y longitud, por ejemplo `19.4326`, `-99.1332`
   (Ciudad de México) y pulsa **Save**.
4. En la app entra a **Asistencia**, elige un socio y pulsa **Registrar entrada**.
   Acepta el permiso de ubicación cuando Android lo pida.

Los permisos de ubicación ya están declarados en
`android/app/src/main/AndroidManifest.xml`:

```xml
<uses-permission android:name="android.permission.ACCESS_FINE_LOCATION"/>
<uses-permission android:name="android.permission.ACCESS_COARSE_LOCATION"/>
```

### Si el emulador no arranca

El emulador necesita aceleración por hardware. En **este equipo la
virtualización está desactivada en la BIOS/UEFI** (el procesador es AMD Ryzen 5
2600 y el firmware reporta `VirtualizationFirmwareEnabled = False`), así que el
emulador no podrá iniciarse hasta hacer esto:

1. Reinicia y entra a la BIOS/UEFI (normalmente con `Supr`, `F2` o `F10`).
2. Busca **SVM Mode** (AMD) o **VT-x / Intel Virtualization Technology** (Intel).
3. Ponlo en **Enabled** y guarda los cambios.
4. En Windows, instala **Android Emulator Hypervisor Driver** desde
   **Android Studio → SDK Manager → SDK Tools**.
   - Alternativa: activa **Windows Hypervisor Platform** en las características
     de Windows y reinicia.
5. Vuelve a crear/iniciar el emulador.

Mientras tanto, el botón **Run** sí funciona con **Chrome** sin necesidad de
emulador.

También puedes compilar el APK sin emulador:

```bash
flutter build apk --debug
```

El archivo generado queda en `build/app/outputs/flutter-apk/app-debug.apk`.

## 4. Pruebas y análisis

```bash
flutter test
flutter analyze
```

## Nota sobre la carpeta `gimnasio/`

Dentro del proyecto hay una carpeta llamada `gimnasio/` que contiene otro
proyecto Flutter vacío (el contador de ejemplo). **No se usa** para ejecutar esta
aplicación. Puedes eliminarla si quieres dejar limpio el proyecto; el proyecto
real es la carpeta raíz.
