import 'package:material_ui/material_ui.dart';
import 'package:package_info_plus/package_info_plus.dart';

import '../config/app_config.dart';
import '../theme/app_colors.dart';
import 'settings_tile.dart';

/// Блок «Про застосунок» у профілі: показує, з якою конфігурацією (flavor)
/// запущено застосунок – середовище, ідентифікатор пакета й версію.
/// Ідентифікатор і версія беруться з платформи, тож для dev вони містять
/// суфікси `.dev` і `-dev`, задані в Gradle.
class AppInfoTile extends StatelessWidget {
  const AppInfoTile({super.key});

  @override
  Widget build(BuildContext context) {
    final config = AppConfig.current;
    return SettingsCard(
      child: FutureBuilder<PackageInfo>(
        future: PackageInfo.fromPlatform(),
        builder: (context, snapshot) {
          final info = snapshot.data;
          final lines = [
            'Середовище: ${config.environment.label}',
            if (info != null) ...[
              'Версія: ${info.version} (${info.buildNumber})',
              info.packageName,
            ],
            'Логування: ${config.enableLogging ? 'розширене' : 'вимкнено'} · '
                'Crashlytics: ${config.crashReportsEnabled ? 'увімкнено' : 'вимкнено'}',
          ];
          return ListTile(
            contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
            leading: const Icon(Icons.info_outline, color: AppColors.primary),
            title: Text(config.appName, style: const TextStyle(fontSize: 16, color: AppColors.text)),
            subtitle: Text(lines.join('\n'), style: const TextStyle(fontSize: 13, color: AppColors.muted, height: 1.4)),
            trailing: _EnvChip(config.environment),
          );
        },
      ),
    );
  }
}

class _EnvChip extends StatelessWidget {
  final AppEnvironment environment;
  const _EnvChip(this.environment);

  @override
  Widget build(BuildContext context) {
    final dev = environment == AppEnvironment.dev;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: dev ? const Color(0xFFFFE0CC) : AppColors.primaryContainer,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Text(
        environment.name.toUpperCase(),
        style: TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.w600,
          color: dev ? const Color(0xFFE65100) : AppColors.onPrimaryContainer,
        ),
      ),
    );
  }
}
