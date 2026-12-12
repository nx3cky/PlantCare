import 'dart:typed_data';

import 'package:bloc_test/bloc_test.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:plant_care/core/data/models/app_settings.dart';
import 'package:plant_care/core/data/models/care_entry.dart';
import 'package:plant_care/core/data/models/plant.dart';
import 'package:plant_care/core/data/models/picked_photo.dart';
import 'package:plant_care/core/data/repositories/care_entries_repository.dart';
import 'package:plant_care/core/data/repositories/plants_repository.dart';
import 'package:plant_care/core/data/repositories/settings_repository.dart';
import 'package:plant_care/features/auth/bloc/login_bloc.dart';
import 'package:plant_care/features/journal/bloc/care_entry_form_bloc.dart';
import 'package:plant_care/features/journal/bloc/journal_bloc.dart';
import 'package:plant_care/features/plants/bloc/plant_form_bloc.dart';
import 'package:plant_care/features/plants/bloc/plants_bloc.dart';

import 'helpers.dart';

/// Фіксована дата, щоб розклад догляду в тестах не залежав від дня запуску.
final _now = DateTime(2026, 10, 4, 12);
DateTime _clock() => _now;

void main() {
  late SharedPreferences prefs;
  late InMemoryGardenRepository garden;
  late SettingsRepository settings;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    prefs = await SharedPreferences.getInstance();
    garden = InMemoryGardenRepository(now: _clock);
    settings = SettingsRepository(prefs);
    await garden.open('u1');
  });

  group('LoginBloc', () {
    blocTest<LoginBloc, LoginState>(
      'emits [Loading, Success] for valid credentials',
      build: () => LoginBloc(FakeAuthRepository()),
      wait: const Duration(milliseconds: 50),
      act: (bloc) => bloc.add(const LoginSubmitted('test@example.com', 'password123')),
      expect: () => [const LoginLoading(LoginMethod.email), const LoginSuccess()],
    );

    blocTest<LoginBloc, LoginState>(
      'emits [Loading, Failure] for a wrong password',
      build: () => LoginBloc(FakeAuthRepository()),
      wait: const Duration(milliseconds: 50),
      act: (bloc) => bloc.add(const LoginSubmitted('test@example.com', '123')),
      expect: () => [const LoginLoading(LoginMethod.email), const LoginFailure('Невірний email або пароль.')],
    );
  });

  group('PlantsBloc', () {
    PlantsBloc build() => PlantsBloc(garden: garden, settings: settings, now: _clock);

    test('loads demo plants and computes today tasks', () async {
      final bloc = build()..add(const PlantsSubscriptionRequested());
      await Future<void>.delayed(Duration.zero);
      expect(bloc.state.status, PlantsStatus.ready);
      expect(bloc.state.plants, hasLength(7));
      // Прострочений полив хлорофітуму – першим у списку.
      expect(bloc.state.todayTasks.first.plant.name, 'Хлорофітум');
      expect(bloc.state.overdueCount, 1);
      await bloc.close();
    });

    test('filters, sorts and persists the sort order', () async {
      final bloc = build()..add(const PlantsSubscriptionRequested());
      await Future<void>.delayed(Duration.zero);
      bloc
        ..add(const PlantsLocationFilterChanged('Вітальня'))
        ..add(const PlantsSortChanged(PlantSort.nextWatering));
      await Future<void>.delayed(Duration.zero);
      expect(bloc.state.visiblePlants.map((p) => p.name), ['Монстера', 'Спатифілум']);
      expect(settings.load().plantSort, PlantSort.nextWatering);
      await bloc.close();
    });

    test('deletes a plant with its journal', () async {
      final bloc = build()..add(const PlantsSubscriptionRequested());
      await Future<void>.delayed(Duration.zero);
      bloc.add(const PlantDeleted('monstera'));
      await Future<void>.delayed(Duration.zero);
      expect(bloc.state.byId('monstera'), isNull);
      expect(bloc.state.entries.where((e) => e.plantId == 'monstera'), isEmpty);
      await bloc.close();
    });
  });

  group('PlantFormBloc', () {
    final photo = PickedPhoto(Uint8List.fromList([1, 2, 3]));

    blocTest<PlantFormBloc, PlantFormState>(
      'creates a plant: uploads the photo, then saves the document',
      build: () => PlantFormBloc(garden: garden, storage: FakeFileStorage()),
      act: (bloc) => bloc
        ..add(PlantFormPhotoPicked(photo))
        ..add(PlantFormSubmitted(Plant(id: '', name: 'Алое', acquiredAt: DateTime(2026, 10, 1)))),
      wait: const Duration(milliseconds: 30),
      expect: () => [
        isA<PlantFormState>().having((s) => s.newPhoto, 'newPhoto', photo),
        isA<PlantFormState>().having((s) => s.status, 'status', PlantFormStatus.uploadingPhoto),
        isA<PlantFormState>().having((s) => s.photoUrl, 'photoUrl', 'https://storage.test/users/u1/plants/id1/photo.jpg'),
        isA<PlantFormState>().having((s) => s.status, 'status', PlantFormStatus.saving),
        isA<PlantFormState>()
            .having((s) => s.status, 'status', PlantFormStatus.success)
            .having((s) => s.saved?.id, 'saved.id', 'id1'),
      ],
      verify: (_) {
        final aloe = garden.current.plants.singleWhere((p) => p.name == 'Алое');
        expect(aloe.image, 'https://storage.test/users/u1/plants/id1/photo.jpg');
      },
    );

    blocTest<PlantFormBloc, PlantFormState>(
      'updates an existing plant without a new photo',
      build: () => PlantFormBloc(garden: garden, storage: FakeFileStorage(), plant: garden.current.plants.first),
      act: (bloc) => bloc.add(PlantFormSubmitted(garden.current.plants.first.copyWith(wateringIntervalDays: 14))),
      expect: () => [
        isA<PlantFormState>().having((s) => s.status, 'status', PlantFormStatus.saving),
        isA<PlantFormState>().having((s) => s.status, 'status', PlantFormStatus.success),
      ],
      verify: (_) => expect(garden.current.plants.first.wateringIntervalDays, 14),
    );

    blocTest<PlantFormBloc, PlantFormState>(
      'upload error keeps the form open and saves nothing',
      build: () => PlantFormBloc(garden: garden, storage: FakeFileStorage(fail: true)),
      act: (bloc) => bloc
        ..add(PlantFormPhotoPicked(photo))
        ..add(PlantFormSubmitted(Plant(id: '', name: 'Алое', acquiredAt: DateTime(2026, 10, 1)))),
      wait: const Duration(milliseconds: 30),
      skip: 2,
      expect: () => [
        isA<PlantFormState>()
            .having((s) => s.status, 'status', PlantFormStatus.failure)
            .having((s) => s.error, 'error', contains('фото'))
            .having((s) => s.newPhoto, 'newPhoto kept', photo),
      ],
      verify: (_) => expect(garden.writes, 0),
    );
  });

  group('CareEntryFormBloc', () {
    blocTest<CareEntryFormBloc, CareEntryFormState>(
      'creates a journal entry with a photo',
      build: () => CareEntryFormBloc(garden: garden, storage: FakeFileStorage()),
      act: (bloc) => bloc
        ..add(CareEntryPhotoPicked(PickedPhoto(Uint8List(4), extension: 'png')))
        ..add(CareEntrySubmitted(CareEntry(id: '', plantId: 'ficus', type: CareType.spraying, performedAt: _now))),
      wait: const Duration(milliseconds: 30),
      skip: 1,
      expect: () => [
        isA<CareEntryFormState>().having((s) => s.status, 'status', CareEntryFormStatus.uploadingPhoto),
        isA<CareEntryFormState>().having((s) => s.photoUrl, 'photoUrl', endsWith('/entries/id1/photo.png')),
        isA<CareEntryFormState>().having((s) => s.status, 'status', CareEntryFormStatus.saving),
        isA<CareEntryFormState>().having((s) => s.status, 'status', CareEntryFormStatus.success),
      ],
      verify: (_) => expect(garden.current.entries.first.photo, endsWith('photo.png')),
    );
  });

  group('JournalBloc', () {
    test('groups entries by day and filters by type', () async {
      final bloc = JournalBloc(garden: garden, now: _clock)..add(const JournalSubscriptionRequested());
      await Future<void>.delayed(Duration.zero);
      expect(bloc.state.days.first.day, DateTime(2026, 10, 4));
      bloc.add(const JournalTypeFilterChanged(CareType.repotting));
      await Future<void>.delayed(Duration.zero);
      expect(bloc.state.visibleEntries.every((e) => e.type == CareType.repotting), isTrue);
      await bloc.close();
    });

    test('watering entry moves the next watering date; undo restores it', () async {
      final plants = PlantsBloc(garden: garden, settings: settings, now: _clock)
        ..add(const PlantsSubscriptionRequested());
      final journal = JournalBloc(garden: garden, now: _clock)..add(const JournalSubscriptionRequested());
      await Future<void>.delayed(Duration.zero);
      final chloro = plants.state.byId('chloro')!;
      expect(plants.state.scheduleOf(chloro).daysToWatering, -1);

      final entry = CareEntry(id: 'w1', plantId: 'chloro', type: CareType.watering, performedAt: _now);
      journal.add(JournalEntrySaved(entry));
      await Future<void>.delayed(Duration.zero);
      expect(plants.state.scheduleOf(chloro).daysToWatering, 5);

      journal.add(JournalEntryDeleted(entry));
      await Future<void>.delayed(Duration.zero);
      expect(plants.state.scheduleOf(chloro).daysToWatering, -1);
      await plants.close();
      await journal.close();
    });
  });

  group('Firestore mapping', () {
    test('Plant round-trips through a Firestore document', () {
      final plant = Plant(
        id: 'p1',
        name: 'Монстера',
        species: 'Monstera deliciosa',
        image: 'https://example.com/m.jpg',
        acquiredAt: DateTime(2026, 3, 12),
        fertilizingIntervalDays: 30,
        light: LightLevel.direct,
      );
      final data = FirestorePlantsRepository.toFirestore(plant);
      expect(data['acquiredAt'], isA<Timestamp>());
      expect(data['light'], 'direct');
      expect(data.containsKey('id'), isFalse);
      expect(FirestorePlantsRepository.fromFirestore('p1', {...data}), plant);
    });

    test('CareEntry round-trips through a Firestore document', () {
      final entry = CareEntry(id: 'e1', plantId: 'p1', type: CareType.watering, performedAt: _now, notes: '500 мл');
      final data = FirestoreCareEntriesRepository.toFirestore(entry);
      expect(data['type'], 'watering');
      expect(FirestoreCareEntriesRepository.fromFirestore('e1', data), entry);
    });
  });
}
