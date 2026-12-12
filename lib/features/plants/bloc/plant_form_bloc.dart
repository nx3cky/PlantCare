import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/data/data_failure.dart';
import '../../../core/data/models/picked_photo.dart';
import '../../../core/data/models/plant.dart';
import '../../../core/data/repositories/file_storage_repository.dart';
import '../../../core/data/repositories/garden_repository.dart';

part 'plant_form_event.dart';
part 'plant_form_state.dart';

/// ФВ-5, ФВ-7 (Create, Update). Збереження форми рослини: за потреби спершу
/// завантажує нове фото у хмарне сховище, потім створює або оновлює
/// документ рослини у Firestore. Поля форми – ефемерний стан віджета,
/// а фото й процес збереження – стан цього BLoC.
class PlantFormBloc extends Bloc<PlantFormEvent, PlantFormState> {
  final GardenRepository _garden;
  final FileStorageRepository _storage;

  PlantFormBloc({required this._garden, required this._storage, Plant? plant})
      : super(PlantFormState(initial: plant, photoUrl: plant?.image)) {
    on<PlantFormPhotoPicked>((e, emit) => emit(state.copyWith(newPhoto: () => e.photo, status: PlantFormStatus.editing)));
    on<PlantFormLibraryPhotoChosen>(
        (e, emit) => emit(state.copyWith(photoUrl: () => e.asset, newPhoto: () => null, status: PlantFormStatus.editing)));
    on<PlantFormPhotoRemoved>(
        (e, emit) => emit(state.copyWith(photoUrl: () => null, newPhoto: () => null, status: PlantFormStatus.editing)));
    on<PlantFormSubmitted>(_onSubmitted);
  }

  Future<void> _onSubmitted(PlantFormSubmitted event, Emitter<PlantFormState> emit) async {
    if (state.isBusy) return;
    final userId = _garden.current.userId;
    if (userId == null) {
      return emit(state.copyWith(status: PlantFormStatus.failure, error: 'Увійдіть в акаунт, щоб зберегти рослину'));
    }
    // Нова рослина отримує id ще до завантаження фото – він входить у шлях файлу.
    final id = state.isNew ? _garden.newId() : state.initial!.id;
    try {
      var photoUrl = state.photoUrl;
      if (state.newPhoto case final photo?) {
        emit(state.copyWith(status: PlantFormStatus.uploadingPhoto));
        photoUrl = await _storage.uploadImage(folder: 'users/$userId/plants/$id', photo: photo);
        emit(state.copyWith(photoUrl: () => photoUrl, newPhoto: () => null));
      }
      emit(state.copyWith(status: PlantFormStatus.saving));
      final plant = event.plant.withId(id).copyWith(image: () => photoUrl);
      await _garden.savePlant(plant);
      emit(state.copyWith(status: PlantFormStatus.success, saved: plant));
    } on DataFailure catch (e) {
      emit(state.copyWith(status: PlantFormStatus.failure, error: e.message));
    }
  }
}
