// File generated from google-services.json. Do not edit manually.
// Project: khetala-hisab-kitab (Firebase project ID)
// Package: com.khetala.digital_khetala_hisab_kitab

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
      throw UnsupportedError(
        'DefaultFirebaseOptions have not been configured for web — '
        'this app targets Android only.',
      );
    }
    switch (defaultTargetPlatform) {
      case TargetPlatform.android:
        return android;
      case TargetPlatform.iOS:
        throw UnsupportedError(
          'DefaultFirebaseOptions have not been configured for iOS — '
          'this app targets Android only.',
        );
      default:
        // Allow desktop/test runners to proceed without throwing;
        // Firebase calls will fail gracefully in unit tests.
        return android;
    }
  }

  static const FirebaseOptions android = FirebaseOptions(
    apiKey: 'AIzaSyAH1MuAF8gcC-LPluue5Q9DAU6PvZM5nIg',
    appId: '1:578460108779:android:a7c51bb819616a0a8ebbae',
    messagingSenderId: '578460108779',
    projectId: 'khetala-hisab-kitab',
    storageBucket: 'khetala-hisab-kitab.firebasestorage.app',
  );
}
