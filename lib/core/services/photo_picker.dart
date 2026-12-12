import 'package:image_picker/image_picker.dart';

import '../data/models/picked_photo.dart';

/// Вибір фото з камери або галереї пристрою (пакет image_picker).
/// Зображення одразу зменшується й стискається, щоб не завантажувати
/// у сховище багатомегабайтні знімки камери.
abstract final class PhotoPicker {
  static final _picker = ImagePicker();

  /// null – користувач скасував вибір.
  static Future<PickedPhoto?> pick(ImageSource source, {double maxSize = 1600}) async {
    final file = await _picker.pickImage(
      source: source,
      maxWidth: maxSize,
      maxHeight: maxSize,
      imageQuality: 85,
    );
    if (file == null) return null;
    final name = file.name.toLowerCase();
    final extension = name.contains('.') ? name.split('.').last : 'jpg';
    return PickedPhoto(await file.readAsBytes(), extension: extension == 'jpeg' ? 'jpg' : extension);
  }
}
