import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';

import '../../firebase_options.dart';
import 'app_config.dart';

/// Параметри Firebase для кожного flavor. Обидва застосунки зареєстровано
/// в одному Firebase-проєкті plantcare-f50f7: com.example.plant_care (prod)
/// і com.example.plant_care.dev (dev), тому відрізняється лише appId.
/// Дані (Auth, Firestore) спільні, а Analytics і Crashlytics ведуться окремо.
abstract final class FirebaseConfig {
  static const _androidDev = FirebaseOptions(
    apiKey: 'AIzaSyATACiYVgAFJvworA5R6dQT4owN23x6Ip4',
    appId: '1:460262904793:android:31caab364780d2c55b7fc8',
    messagingSenderId: '460262904793',
    projectId: 'plantcare-f50f7',
    storageBucket: 'plantcare-f50f7.firebasestorage.app',
  );

  static FirebaseOptions optionsFor(AppEnvironment environment) {
    final android = !kIsWeb && defaultTargetPlatform == TargetPlatform.android;
    if (android && environment == AppEnvironment.dev) return _androidDev;
    return DefaultFirebaseOptions.currentPlatform;
  }
}
