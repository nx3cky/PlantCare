import 'dart:typed_data';

/// Фото, обране з камери чи галереї й ще не завантажене у хмарне сховище.
/// Зберігаються байти, а не шлях до файлу, тож працює і у вебверсії.
class PickedPhoto {
  final Uint8List bytes;

  /// Розширення файлу без крапки: jpg, png, webp.
  final String extension;

  const PickedPhoto(this.bytes, {this.extension = 'jpg'});

  String get contentType => switch (extension) {
        'png' => 'image/png',
        'webp' => 'image/webp',
        'gif' => 'image/gif',
        _ => 'image/jpeg',
      };
}
