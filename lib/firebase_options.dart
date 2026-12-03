// Config Firebase (generada por FlutterFire CLI).

import 'package:firebase_core/firebase_core.dart' show FirebaseOptions;
import 'package:flutter/foundation.dart'
    show defaultTargetPlatform, kIsWeb, TargetPlatform;

/// Default [FirebaseOptions] for use with your Firebase apps.
///
/// Example:
/// ```dart
/// import 'firebase_options.dart';
/// // ...
/// await Firebase.initializeApp(
///   options: DefaultFirebaseOptions.currentPlatform,
/// );
/// ```
class DefaultFirebaseOptions {
  static FirebaseOptions get currentPlatform {
    if (kIsWeb) {
      return web;
    }
    switch (defaultTargetPlatform) {
      case TargetPlatform.android:
        return android;
      case TargetPlatform.iOS:
        throw UnsupportedError(
          'DefaultFirebaseOptions have not been configured for ios - '
          'you can reconfigure this by running the FlutterFire CLI again.',
        );
      case TargetPlatform.macOS:
        throw UnsupportedError(
          'DefaultFirebaseOptions have not been configured for macos - '
          'you can reconfigure this by running the FlutterFire CLI again.',
        );
      case TargetPlatform.windows:
        return windows;
      case TargetPlatform.linux:
        throw UnsupportedError(
          'DefaultFirebaseOptions have not been configured for linux - '
          'you can reconfigure this by running the FlutterFire CLI again.',
        );
      default:
        throw UnsupportedError(
          'DefaultFirebaseOptions are not supported for this platform.',
        );
    }
  }

  static const FirebaseOptions web = FirebaseOptions(
    apiKey: 'AIzaSyAoB8d0eSzUK-Thkvpx1_0TtppoDaiuvKU',
    appId: '1:793790182846:web:cb7b454fd3c90c707035ef',
    messagingSenderId: '793790182846',
    projectId: 'gymbd-6c906',
    authDomain: 'gymbd-6c906.firebaseapp.com',
    storageBucket: 'gymbd-6c906.firebasestorage.app',
    measurementId: 'G-ZHLNRZK0G5',
  );

  static const FirebaseOptions android = FirebaseOptions(
    apiKey: 'AIzaSyCEWfEyEvMAI-K61dj_Bduu_INAVBkHj2U',
    appId: '1:793790182846:android:e944aff192fff2cd7035ef',
    messagingSenderId: '793790182846',
    projectId: 'gymbd-6c906',
    storageBucket: 'gymbd-6c906.firebasestorage.app',
  );

  static const FirebaseOptions windows = FirebaseOptions(
    apiKey: 'AIzaSyAoB8d0eSzUK-Thkvpx1_0TtppoDaiuvKU',
    appId: '1:793790182846:web:608a2947180af58a7035ef',
    messagingSenderId: '793790182846',
    projectId: 'gymbd-6c906',
    authDomain: 'gymbd-6c906.firebaseapp.com',
    storageBucket: 'gymbd-6c906.firebasestorage.app',
    measurementId: 'G-XSM7WBNSYQ',
  );
}
