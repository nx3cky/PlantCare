import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/data/data_failure.dart';
import '../../../core/data/models/care_entry.dart';
import '../../../core/data/models/picked_photo.dart';
import '../../../core/data/repositories/file_storage_repository.dart';
import '../../../core/data/repositories/garden_repository.dart';

part 'care_entry_form_event.dart';
part 'care_entry_form_state.dart';

/// ФВ-5, ФВ-8 (Create, Update). Збереження запису журналу з формою в нижній
/// панелі: завантаження фото стану рослини у сховище та запис у Firestore.
/// Після збереження розклад рослини перераховують PlantsBloc і JournalBloc,
/// бо вони підписані на ту саму колекцію.
class CareEntryFormBloc extends Bloc<CareEntryFormEvent, CareEntryFormState> {
  final GardenRepository _garden;
  final FileStorageRepository _storage;

  CareEntryFormBloc({required this._garden, required this._storage, CareEntry? entry})
    : super(CareEntryFormState(initial: entry, photoUrl: entry?.photo)) {
    on<CareEntryPhotoPicked>(
      (e, emit) => emit(state.copyWith(newPhoto: () => e.photo, status: CareEntryFormStatus.editing)),
    );
    on<CareEntryLibraryPhotoChosen>(
      (e, emit) =>
          emit(state.copyWith(photoUrl: () => e.asset, newPhoto: () => null, status: CareEntryFormStatus.editing)),
    );
    on<CareEntryPhotoRemoved>(
      (e, emit) =>
          emit(state.copyWith(photoUrl: () => null, newPhoto: () => null, status: CareEntryFormStatus.editing)),
    );
    on<CareEntrySubmitted>(_onSubmitted);
  }

  Future<void> _onSubmitted(CareEntrySubmitted event, Emitter<CareEntryFormState> emit) async {
    if (state.isBusy) return;
    final userId = _garden.current.userId;
    if (userId == null) {
      return emit(state.copyWith(status: CareEntryFormStatus.failure, error: 'Увійдіть в акаунт, щоб зберегти запис'));
    }
    final id = state.isNew ? _garden.newId() : state.initial!.id;
    try {
      var photoUrl = state.photoUrl;
      if (state.newPhoto case final photo?) {
        emit(state.copyWith(status: CareEntryFormStatus.uploadingPhoto));
        photoUrl = await _storage.uploadImage(folder: 'users/$userId/entries/$id', photo: photo);
        emit(state.copyWith(photoUrl: () => photoUrl, newPhoto: () => null));
      }
      emit(state.copyWith(status: CareEntryFormStatus.saving));
      final draft = event.entry;
      final entry = CareEntry(
        id: id,
        plantId: draft.plantId,
        type: draft.type,
        performedAt: draft.performedAt,
        notes: draft.notes,
        photo: photoUrl,
      );
      await _garden.saveEntry(entry);
      emit(state.copyWith(status: CareEntryFormStatus.success, saved: entry));
    } on DataFailure catch (e) {
      emit(state.copyWith(status: CareEntryFormStatus.failure, error: e.message));
    }
  }
}
