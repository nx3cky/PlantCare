import 'package:flutter_test/flutter_test.dart';

import 'package:plant_care/core/config/app_config.dart';

void main() {
  group('AppConfig', () {
    test('prod flavor: production settings', () {
      final config = AppConfig.fromFlavor('prod');
      expect(config.environment, AppEnvironment.prod);
      expect(config.appName, 'Plant Care');
      expect(config.enableLogging, isFalse);
      expect(config.crashReportsEnabled, isTrue);
      expect(config.showEnvironmentBanner, isFalse);
    });

    test('dev flavor: logging and banner, no crash reports', () {
      final config = AppConfig.fromFlavor('dev');
      expect(config.environment, AppEnvironment.dev);
      expect(config.appName, 'Plant Care Dev');
      expect(config.enableLogging, isTrue);
      expect(config.crashReportsEnabled, isFalse);
      expect(config.showEnvironmentBanner, isTrue);
    });

    test('no flavor (tests, web) falls back to dev', () {
      expect(AppConfig.fromFlavor(null).isDev, isTrue);
    });
  });
}
