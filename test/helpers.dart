import 'dart:async';

import 'package:plant_care/core/data/data_failure.dart';
import 'package:plant_care/core/data/demo/demo_garden.dart';
import 'package:plant_care/core/data/models/care_entry.dart';
import 'package:plant_care/core/data/models/picked_photo.dart';
import 'package:plant_care/core/data/models/plant.dart';
import 'package:plant_care/core/data/models/user_profile.dart';
import 'package:plant_care/core/data/repositories/file_storage_repository.dart';
import 'package:plant_care/core/data/repositories/garden_repository.dart';
import 'package:plant_care/core/data/repositories/user_profile_repository.dart';
import 'package:plant_care/features/auth/data/app_user.dart';
import 'package:plant_care/features/auth/data/auth_failure.dart';
import 'package:plant_care/features/auth/data/auth_repository.dart';

/// Фейкова реалізація [AuthRepository] для тестів без Firebase:
/// вхід успішний лише для test@example.com / password123.
class FakeAuthRepository implements AuthRepository {
  final _controller = StreamController<AppUser?>.broadcast();
  AppUser? _user;
  int signInCalls = 0;

  FakeAuthRepository([this._user]);

  @override
  Stream<AppUser?> get user async* {
    yield _user;
    yield* _controller.stream;
  }

  @override
  AppUser? get currentUser => _user;

  void _set(AppUser? user) {
    _user = user;
    _controller.add(user);
  }

  @override
  Future<void> signIn({required String email, required String password}) async {
    signInCalls++;
    await Future<void>.delayed(const Duration(milliseconds: 10));
    if (email != 'test@example.com' || password != 'password123') {
      throw const AuthFailure('Невірний email або пароль.');
    }
    _set(AppUser(uid: 'u1', email: email, displayName: 'Тест Тестович', providers: {AppUser.passwordProvider}));
  }

  @override
  Future<void> signUp({required String name, required String email, required String password}) async {
    if (email == 'used@example.com') {
      throw const AuthFailure('Акаунт з таким email уже існує. Увійдіть або відновіть пароль.');
    }
    _set(AppUser(uid: 'u2', email: email, displayName: name, providers: {AppUser.passwordProvider}));
  }

  @override
  Future<void> updateDisplayName(String name) async {
    final u = _user!;
    _set(AppUser(uid: u.uid, email: u.email, displayName: name, photoUrl: u.photoUrl, providers: u.providers));
  }

  @override
  Future<void> changePassword({required String currentPassword, required String newPassword}) async {
    if (currentPassword != 'password123') throw const AuthFailure('Поточний пароль неправильний.');
  }

  @override
  Future<void> signOut() async => _set(null);

  @override
  Future<void> signInWithGoogle() async => throw const AuthFailure('Вхід через Google скасовано.');

  @override
  Future<void> sendPasswordReset(String email) async {}

  @override
  Future<void> linkPassword(String password) async {}

  @override
  Future<void> linkGoogle() async {}

  @override
  Future<void> updatePhotoUrl(String url) async {}
}

/// Репозиторій рослин і журналу в пам'яті замість Cloud Firestore.
/// Під час першого відкриття користувача колекція заповнюється демо-даними,
/// як це робить застосунок після створення профілю.
class InMemoryGardenRepository implements GardenRepository {
  final DateTime Function() _now;
  final _changes = StreamController<Garden>.broadcast();
  final _store = <String, Garden>{};
  Garden _garden = Garden.empty;
  int _ids = 0;

  /// Скільки разів зберігали рослину чи запис (для перевірки форм).
  int writes = 0;

  InMemoryGardenRepository({DateTime Function()? now}) : _now = now ?? DateTime.now;

  @override
  Garden get current => _garden;

  @override
  Stream<Garden> watch() async* {
    yield _garden;
    yield* _changes.stream;
  }

  @override
  Future<void> open(String? userId) async {
    if (userId == null) return _emit(Garden.empty);
    _emit(_store.putIfAbsent(userId, () => DemoGarden.build(userId, _now())));
  }

  @override
  Future<void> seed(String userId, Garden garden) async => _store[userId] = garden;

  @override
  Future<void> savePlant(Plant plant) async {
    writes++;
    final plants = [..._garden.plants];
    final i = plants.indexWhere((p) => p.id == plant.id);
    i < 0 ? plants.add(plant) : plants[i] = plant;
    _update(Garden(userId: _garden.userId, plants: plants, entries: _garden.entries));
  }

  @override
  Future<void> deletePlant(String plantId) async => _update(Garden(
        userId: _garden.userId,
        plants: _garden.plants.where((p) => p.id != plantId).toList(),
        entries: _garden.entries.where((e) => e.plantId != plantId).toList(),
      ));

  @override
  Future<void> saveEntry(CareEntry entry) async {
    writes++;
    final entries = [..._garden.entries];
    final i = entries.indexWhere((e) => e.id == entry.id);
    i < 0 ? entries.add(entry) : entries[i] = entry;
    entries.sort((a, b) => b.performedAt.compareTo(a.performedAt));
    _update(Garden(userId: _garden.userId, plants: _garden.plants, entries: entries));
  }

  @override
  Future<void> deleteEntry(String entryId) async => _update(Garden(
        userId: _garden.userId,
        plants: _garden.plants,
        entries: _garden.entries.where((e) => e.id != entryId).toList(),
      ));

  @override
  String newId() => 'id${++_ids}';

  void _update(Garden garden) {
    _store[garden.userId!] = garden;
    _emit(garden);
  }

  void _emit(Garden garden) {
    _garden = garden;
    _changes.add(garden);
  }
}

/// Профілі в пам'яті замість колекції users у Firestore.
class FakeUserProfileRepository implements UserProfileRepository {
  final profiles = <String, UserProfile>{};
  final _changes = StreamController<UserProfile>.broadcast();

  @override
  Stream<UserProfile?> watch(String userId) async* {
    yield profiles[userId];
    yield* _changes.stream.where((p) => p.uid == userId);
  }

  @override
  Future<bool> ensureProfile(AppUser user) async {
    if (profiles.containsKey(user.uid)) return false;
    profiles[user.uid] = UserProfile(uid: user.uid, email: user.email, displayName: user.displayName);
    return true;
  }

  @override
  Future<void> update(String userId,
      {String? displayName, String? photoUrl, bool? remindersEnabled, String? reminderTime}) async {
    final p = profiles[userId] ?? UserProfile(uid: userId);
    final updated = UserProfile(
      uid: userId,
      email: p.email,
      displayName: displayName ?? p.displayName,
      photoUrl: photoUrl ?? p.photoUrl,
      remindersEnabled: remindersEnabled ?? p.remindersEnabled,
      reminderTime: reminderTime ?? p.reminderTime,
    );
    profiles[userId] = updated;
    _changes.add(updated);
  }
}

/// Сховище файлів без мережі: повертає вигадане посилання або помилку.
class FakeFileStorage implements FileStorageRepository {
  final bool fail;
  final uploaded = <String>[];

  FakeFileStorage({this.fail = false});

  @override
  Future<String> uploadImage({required String folder, required PickedPhoto photo}) async {
    await Future<void>.delayed(const Duration(milliseconds: 5));
    if (fail) throw const DataFailure('Не вдалося завантажити фото. Перевірте з’єднання з інтернетом.');
    final url = 'https://storage.test/$folder/photo.${photo.extension}';
    uploaded.add(url);
    return url;
  }
}
