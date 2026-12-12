/// Підключення до проєкту Supabase (хмарне файлове сховище для фото).
/// Publishable-ключ призначений для клієнтських застосунків: доступ до
/// файлів обмежують політики bucket'а (Storage Policies), а не секретність ключа.
abstract final class SupabaseConfig {
  static const url = 'https://zfzypsgdkklshmrpeouh.supabase.co';
  static const publishableKey = 'sb_publishable_zLSg5Dj6N6iGTaHLeAhaUg_ekQx8BNp';
}
