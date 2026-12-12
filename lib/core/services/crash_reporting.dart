import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_crashlytics/firebase_crashlytics.dart';
import 'package:flutter/foundation.dart';

import '../config/app_config.dart';

/// Підключення Firebase Crashlytics. Плагін підтримує Android, iOS і macOS,
/// тому у веб-версії звіти не надсилаються, а помилки лише виводяться в консоль.
abstract final class CrashReporting {
  static bool get isSupported => !kIsWeb;

  /// Firebase ініціалізовано (у тестах – ні, тоді звіти лише в консоль).
  static bool get _enabled =>
      isSupported && Firebase.apps.isNotEmpty && AppConfig.current.crashReportsEnabled;

  static Future<void> init() async {
    if (!isSupported) return;
    final crashlytics = FirebaseCrashlytics.instance;
    // У dev (AppConfig.crashReportsEnabled == false) звіти не надсилаються.
    await crashlytics.setCrashlyticsCollectionEnabled(AppConfig.current.crashReportsEnabled);
    if (!AppConfig.current.crashReportsEnabled) return;

    // Помилки, перехоплені фреймворком Flutter (build, layout, paint).
    FlutterError.onError = crashlytics.recordFlutterFatalError;

    // Необроблені асинхронні помилки кореневого ізоляту поза Flutter.
    PlatformDispatcher.instance.onError = (error, stack) {
      crashlytics.recordError(error, stack, fatal: true);
      return true;
    };
  }

  /// Ідентифікатор користувача у звітах (uid Firebase Auth, без email і паролів).
  static Future<void> setUser(String? uid) async {
    if (!_enabled) return;
    await FirebaseCrashlytics.instance.setUserIdentifier(uid ?? '');
  }

  /// Нефатальна помилка: застосунок обробив її й продовжує роботу.
  static Future<void> recordError(Object error, StackTrace stack, {String? reason}) async {
    if (!_enabled) {
      debugPrint('Non-fatal: $error');
      return;
    }
    await FirebaseCrashlytics.instance.recordError(error, stack, reason: reason, fatal: false);
  }

  /// Чи надсилаються звіти в поточному середовищі.
  static bool get isSending => _enabled;

  /// Тестова помилка для перевірки інтеграції (кнопка на екрані «Профіль»).
  static Future<void> sendTestError() async {
    if (_enabled) {
      FirebaseCrashlytics.instance.log('Test error button pressed on profile screen');
    }
    try {
      throw StateError('PlantCare: тестова помилка для Crashlytics');
    } catch (error, stack) {
      await recordError(error, stack, reason: 'Перевірка інтеграції Crashlytics');
    }
  }
}
