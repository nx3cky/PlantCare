import 'package:supabase_flutter/supabase_flutter.dart';

import '../data_failure.dart';
import '../models/picked_photo.dart';

/// Хмарне файлове сховище для фото рослин, записів журналу й аватарів.
abstract interface class FileStorageRepository {
  /// Завантажує зображення в папку [folder] і повертає його публічне посилання.
  Future<String> uploadImage({required String folder, required PickedPhoto photo});
}

/// Реалізація [FileStorageRepository] на Supabase Storage: публічний bucket
/// `plant-photos`, файли розкладено за користувачами й об'єктами:
/// `users/{uid}/plants/{plantId}/…`, `users/{uid}/entries/{entryId}/…`, `users/{uid}/avatar/…`.
class SupabaseFileStorage implements FileStorageRepository {
  static const bucket = 'plant-photos';

  final SupabaseClient _client;

  SupabaseFileStorage([SupabaseClient? client]) : _client = client ?? Supabase.instance.client;

  @override
  Future<String> uploadImage({required String folder, required PickedPhoto photo}) async {
    // Унікальна назва: файли не перезаписуються, а старе посилання лишається дійсним.
    final path = '$folder/${DateTime.now().millisecondsSinceEpoch}.${photo.extension}';
    final storage = _client.storage.from(bucket);
    try {
      await storage.uploadBinary(
        path,
        photo.bytes,
        fileOptions: FileOptions(contentType: photo.contentType, cacheControl: '31536000'),
      );
    } on StorageException catch (e) {
      throw DataFailure(switch (e.statusCode) {
        '413' => 'Фото завелике – максимум 5 МБ.',
        '403' || '401' => 'Сховище відхилило файл: немає дозволу на завантаження.',
        _ => 'Не вдалося завантажити фото: ${e.message}',
      });
    } catch (_) {
      throw const DataFailure('Не вдалося завантажити фото. Перевірте з’єднання з інтернетом.');
    }
    return storage.getPublicUrl(path);
  }
}
