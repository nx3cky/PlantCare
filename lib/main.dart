import 'package:firebase_core/firebase_core.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'app/app.dart';
import 'core/config/app_config.dart';
import 'core/config/firebase_config.dart';
import 'core/config/supabase_config.dart';
import 'core/data/repositories/file_storage_repository.dart';
import 'core/data/repositories/firestore_garden_repository.dart';
import 'core/data/repositories/settings_repository.dart';
import 'core/data/repositories/user_profile_repository.dart';
import 'core/services/app_bloc_observer.dart';
import 'core/services/crash_reporting.dart';
import 'features/auth/data/firebase_auth_repository.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // Конфігурація середовища визначається flavor'ом запуску (--flavor dev|prod).
  final config = AppConfig.current;
  if (config.enableLogging) {
    Bloc.observer = const AppBlocObserver();
    debugPrint('[config] ${config.appName}: ${config.environment.label}');
  }
  // Кожен flavor – окремий Android-застосунок у тому самому Firebase-проєкті.
  await Firebase.initializeApp(options: FirebaseConfig.optionsFor(config.environment));
  await CrashReporting.init();
  // Хмарне файлове сховище (Supabase Storage) для фото.
  await Supabase.initialize(url: SupabaseConfig.url, publishableKey: SupabaseConfig.publishableKey);
  // Локальне key-value сховище налаштувань: значення завантажуються в пам'ять один раз.
  final prefs = await SharedPreferences.getInstance();

  runApp(PlantCareApp(
    authRepository: FirebaseAuthRepository(),
    gardenRepository: FirestoreGardenRepository(),
    settingsRepository: SettingsRepository(prefs),
    profileRepository: FirestoreUserProfileRepository(),
    fileStorage: SupabaseFileStorage(),
  ));
}
