part of 'care_entry_form_bloc.dart';

sealed class CareEntryFormEvent {
  const CareEntryFormEvent();
}

final class CareEntryPhotoPicked extends CareEntryFormEvent {
  final PickedPhoto photo;

  const CareEntryPhotoPicked(this.photo);
}

final class CareEntryLibraryPhotoChosen extends CareEntryFormEvent {
  final String asset;

  const CareEntryLibraryPhotoChosen(this.asset);
}

final class CareEntryPhotoRemoved extends CareEntryFormEvent {
  const CareEntryPhotoRemoved();
}

/// «Зберегти»: [entry] – значення полів форми (id і фото підставляє BLoC).
final class CareEntrySubmitted extends CareEntryFormEvent {
  final CareEntry entry;

  const CareEntrySubmitted(this.entry);
}
