import 'package:flutter/services.dart' show appFlavor;

/// Середовище виконання застосунку.
enum AppEnvironment {
  dev('development'),
  prod('production');

  final String label;
  const AppEnvironment(this.label);
}

/// Конфігурація середовища, що залежить від Flutter Flavor.
///
/// Flavor задається під час запуску чи збирання (`flutter run --flavor dev`,
/// `flutter build apk --flavor prod`): Gradle підставляє свій applicationId,
/// назву та іконку, а Flutter передає назву flavor у константу [appFlavor].
/// За нею тут вибирається набір параметрів коду – без ручного редагування
/// програми. Якщо flavor не задано (тести, веб), використовується dev.
class AppConfig {
  final AppEnvironment environment;

  /// Назва застосунку (заголовок MaterialApp, блок «Про застосунок»).
  final String appName;

  /// Розширене логування: переходи станів усіх BLoC виводяться в консоль.
  final bool enableLogging;

  /// Надсилати звіти про помилки в Firebase Crashlytics.
  /// У dev помилки лише виводяться в консоль, щоб не засмічувати звіти.
  final bool crashReportsEnabled;

  /// Стрічка «DEV» у куті екрана.
  final bool showEnvironmentBanner;

  const AppConfig._({
    required this.environment,
    required this.appName,
    required this.enableLogging,
    required this.crashReportsEnabled,
    required this.showEnvironmentBanner,
  });

  static const dev = AppConfig._(
    environment: AppEnvironment.dev,
    appName: 'Plant Care Dev',
    enableLogging: true,
    crashReportsEnabled: false,
    showEnvironmentBanner: true,
  );

  static const prod = AppConfig._(
    environment: AppEnvironment.prod,
    appName: 'Plant Care',
    enableLogging: false,
    crashReportsEnabled: true,
    showEnvironmentBanner: false,
  );

  static AppConfig fromFlavor(String? flavor) => switch (flavor) {
        'prod' => prod,
        _ => dev,
      };

  /// Конфігурація поточного запуску.
  static AppConfig current = fromFlavor(appFlavor);

  bool get isDev => environment == AppEnvironment.dev;
}
