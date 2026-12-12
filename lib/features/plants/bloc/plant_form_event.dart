part of 'plant_form_bloc.dart';

sealed class PlantFormEvent {
  const PlantFormEvent();
}

/// Фото з камери чи галереї – буде завантажене у сховище під час збереження.
final class PlantFormPhotoPicked extends PlantFormEvent {
  final PickedPhoto photo;

  const PlantFormPhotoPicked(this.photo);
}

/// Зображення з бібліотеки, вбудованої в застосунок (asset).
final class PlantFormLibraryPhotoChosen extends PlantFormEvent {
  final String asset;

  const PlantFormLibraryPhotoChosen(this.asset);
}

final class PlantFormPhotoRemoved extends PlantFormEvent {
  const PlantFormPhotoRemoved();
}

/// «Зберегти»: [plant] – значення полів форми (id і фото підставляє BLoC).
final class PlantFormSubmitted extends PlantFormEvent {
  final Plant plant;

  const PlantFormSubmitted(this.plant);
}
