part of 'care_entry_form_bloc.dart';

enum CareEntryFormStatus { editing, uploadingPhoto, saving, success, failure }

final class CareEntryFormState extends Equatable {
  /// Запис, що редагується; null – новий запис.
  final CareEntry? initial;
  final String? photoUrl;
  final PickedPhoto? newPhoto;
  final CareEntryFormStatus status;
  final String? error;
  final CareEntry? saved;

  const CareEntryFormState({
    this.initial,
    this.photoUrl,
    this.newPhoto,
    this.status = CareEntryFormStatus.editing,
    this.error,
    this.saved,
  });

  bool get isNew => initial == null;

  bool get isBusy => status == CareEntryFormStatus.uploadingPhoto || status == CareEntryFormStatus.saving;

  bool get hasPhoto => newPhoto != null || photoUrl != null;

  CareEntryFormState copyWith({
    String? Function()? photoUrl,
    PickedPhoto? Function()? newPhoto,
    CareEntryFormStatus? status,
    String? error,
    CareEntry? saved,
  }) {
    return CareEntryFormState(
      initial: initial,
      photoUrl: photoUrl != null ? photoUrl() : this.photoUrl,
      newPhoto: newPhoto != null ? newPhoto() : this.newPhoto,
      status: status ?? this.status,
      error: status == CareEntryFormStatus.failure ? error : null,
      saved: saved ?? this.saved,
    );
  }

  @override
  List<Object?> get props => [initial, photoUrl, newPhoto, status, error, saved];
}
