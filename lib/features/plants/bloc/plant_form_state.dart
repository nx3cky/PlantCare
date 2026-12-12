part of 'plant_form_bloc.dart';

/// editing – користувач заповнює форму; uploadingPhoto і saving – триває
/// збереження; success – рослину збережено; failure – помилка в [PlantFormState.error].
enum PlantFormStatus { editing, uploadingPhoto, saving, success, failure }

final class PlantFormState extends Equatable {
  /// Рослина, що редагується; null – створення нової.
  final Plant? initial;

  /// Поточне фото: HTTPS-посилання на файл у сховищі або asset.
  final String? photoUrl;

  /// Нове фото з пристрою, ще не завантажене.
  final PickedPhoto? newPhoto;
  final PlantFormStatus status;
  final String? error;

  /// Збережена рослина (у стані success).
  final Plant? saved;

  const PlantFormState({
    this.initial,
    this.photoUrl,
    this.newPhoto,
    this.status = PlantFormStatus.editing,
    this.error,
    this.saved,
  });

  bool get isNew => initial == null;

  bool get isBusy => status == PlantFormStatus.uploadingPhoto || status == PlantFormStatus.saving;

  /// Фото змінено порівняно з рослиною, що редагується.
  bool get photoChanged => newPhoto != null || photoUrl != initial?.image;

  PlantFormState copyWith({
    String? Function()? photoUrl,
    PickedPhoto? Function()? newPhoto,
    PlantFormStatus? status,
    String? error,
    Plant? saved,
  }) {
    return PlantFormState(
      initial: initial,
      photoUrl: photoUrl != null ? photoUrl() : this.photoUrl,
      newPhoto: newPhoto != null ? newPhoto() : this.newPhoto,
      status: status ?? this.status,
      error: status == PlantFormStatus.failure ? error : null,
      saved: saved ?? this.saved,
    );
  }

  @override
  List<Object?> get props => [initial, photoUrl, newPhoto, status, error, saved];
}
