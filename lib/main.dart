import 'package:firebase_core/firebase_core.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'app/app.dart';
import 'core/config/supabase_config.dart';
import 'core/data/repositories/file_storage_repository.dart';
import 'core/data/repositories/firestore_garden_repository.dart';
import 'core/data/repositories/settings_repository.dart';
import 'core/data/repositories/user_profile_repository.dart';
import 'core/services/crash_reporting.dart';
import 'features/auth/data/firebase_auth_repository.dart';
import 'firebase_options.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);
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
