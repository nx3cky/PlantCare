import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';

import '../models/care_entry.dart';
import '../models/plant.dart';
import 'care_entries_repository.dart';
import 'firestore_commit.dart';
import 'garden_repository.dart';
import 'plants_repository.dart';

/// [GardenRepository] на Cloud Firestore: поєднує колекції рослин і журналу
/// поточного користувача в один знімок [Garden] для PlantsBloc і JournalBloc.
///
/// Обидві колекції читаються через snapshots(), тож зміна з будь-якого
/// екрана (або з іншого пристрою) одразу оновлює всі BLoC, а завдяки
/// офлайн-кешу Firestore дані доступні й без мережі.
class FirestoreGardenRepository implements GardenRepository {
  final FirebaseFirestore _db;
  final PlantsRepository _plants;
  final CareEntriesRepository _entries;

  final _changes = StreamController<Garden>.broadcast();
  Garden _garden = Garden.empty;
  String? _userId;
  List<Plant>? _lastPlants;
  List<CareEntry>? _lastEntries;
  StreamSubscription<List<Plant>>? _plantsSub;
  StreamSubscription<List<CareEntry>>? _entriesSub;

  FirestoreGardenRepository({
    FirebaseFirestore? db,
    PlantsRepository? plants,
    CareEntriesRepository? entries,
  })  : _db = db ?? FirebaseFirestore.instance,
        _plants = plants ?? FirestorePlantsRepository(db),
        _entries = entries ?? FirestoreCareEntriesRepository(db);

  @override
  Garden get current => _garden;

  @override
  Stream<Garden> watch() {
    // Кожен підписник спершу отримує поточний знімок, потім – зміни.
    late final StreamController<Garden> controller;
    StreamSubscription<Garden>? subscription;
    controller = StreamController<Garden>(
      onListen: () {
        controller.add(_garden);
        subscription = _changes.stream.listen(controller.add, onError: controller.addError);
      },
      onCancel: () => subscription?.cancel(),
    );
    return controller.stream;
  }

  @override
  Future<void> open(String? userId) async {
    if (userId == _userId) return;
    await _plantsSub?.cancel();
    await _entriesSub?.cancel();
    _userId = userId;
    _lastPlants = null;
    _lastEntries = null;
    if (userId == null) return _emit(Garden.empty);

    _plantsSub = _plants.watchPlants(userId).listen((plants) {
      _lastPlants = plants;
      _emitIfReady(userId);
    }, onError: _changes.addError);
    _entriesSub = _entries.watchEntries(userId).listen((entries) {
      _lastEntries = entries;
      _emitIfReady(userId);
    }, onError: _changes.addError);
  }

  /// Знімок публікується, коли прийшли обидві колекції.
  void _emitIfReady(String userId) {
    final plants = _lastPlants, entries = _lastEntries;
    if (plants == null || entries == null || userId != _userId) return;
    _emit(Garden(userId: userId, plants: plants, entries: entries));
  }

  void _emit(Garden garden) {
    _garden = garden;
    _changes.add(garden);
  }

  String get _uid => _userId ?? (throw StateError('Немає активного користувача'));

  @override
  Future<void> savePlant(Plant plant) => _garden.plants.any((p) => p.id == plant.id)
      ? _plants.updatePlant(_uid, plant)
      : _plants.addPlant(_uid, plant);

  @override
  Future<void> deletePlant(String plantId) => _plants.deletePlant(_uid, plantId);

  @override
  Future<void> saveEntry(CareEntry entry) => _garden.entries.any((e) => e.id == entry.id)
      ? _entries.updateEntry(_uid, entry)
      : _entries.addEntry(_uid, entry);

  @override
  Future<void> deleteEntry(String entryId) => _entries.deleteEntry(_uid, entryId);

  @override
  Future<void> seed(String userId, Garden garden) {
    final user = _db.collection('users').doc(userId);
    final batch = _db.batch();
    for (final plant in garden.plants) {
      batch.set(user.collection('plants').doc(plant.id),
          {...FirestorePlantsRepository.toFirestore(plant), 'createdAt': FieldValue.serverTimestamp()});
    }
    for (final entry in garden.entries) {
      batch.set(user.collection('care_entries').doc(entry.id),
          {...FirestoreCareEntriesRepository.toFirestore(entry), 'createdAt': FieldValue.serverTimestamp()});
    }
    return commitWrite(batch.commit());
  }

  @override
  String newId() => _plants.newId(_uid);
}
