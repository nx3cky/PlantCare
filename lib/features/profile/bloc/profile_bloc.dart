import 'dart:async';

import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/data/data_failure.dart';
import '../../../core/data/models/app_settings.dart';
import '../../../core/data/models/picked_photo.dart';
import '../../../core/data/models/user_profile.dart';
import '../../../core/data/repositories/file_storage_repository.dart';
import '../../../core/data/repositories/settings_repository.dart';
import '../../../core/data/repositories/user_profile_repository.dart';
import '../../auth/data/app_user.dart';
import '../../auth/data/auth_failure.dart';
import '../../auth/data/auth_repository.dart';

part 'profile_event.dart';
part 'profile_state.dart';

/// ФВ-4, ФВ-5. Профіль користувача: дані входу з [AuthRepository] (ім'я,
/// email, фото, способи входу) і документ users/{uid} у Firestore
/// ([UserProfileRepository]) з налаштуваннями нагадувань. Локальна копія
/// налаштувань у [SettingsRepository] потрібна для швидкого старту.
class ProfileBloc extends Bloc<ProfileEvent, ProfileState> {
  final AuthRepository _auth;
  final SettingsRepository _settings;
  final UserProfileRepository _profiles;
  final FileStorageRepository _storage;
  StreamSubscription<UserProfile?>? _profileSub;
  String? _profileUid;
  int _noticeId = 0;

  ProfileBloc({
    required AuthRepository auth,
    required SettingsRepository settings,
    required this._profiles,
    required this._storage,
  })  : _auth = auth,
        _settings = settings,
        super(ProfileState(user: auth.currentUser, settings: settings.load())) {
    on<ProfileSubscriptionRequested>(_onSubscriptionRequested);
    on<_ProfileDocumentChanged>(_onDocumentChanged);
    on<ProfileNameChanged>((e, emit) => _run(emit, ProfileAction.name, () async {
          await _auth.updateDisplayName(e.name);
          await _profiles.update(_uid, displayName: e.name.trim());
        }, 'Ім’я оновлено'));
    on<ProfilePhotoChanged>((e, emit) => _run(emit, ProfileAction.photo, () => _setPhoto(e.url),
        'Фото профілю оновлено'));
    on<ProfilePhotoUploaded>((e, emit) => _run(emit, ProfileAction.photo, () async {
          final url = await _storage.uploadImage(folder: 'users/$_uid/avatar', photo: e.photo);
          await _setPhoto(url);
        }, 'Фото завантажено у сховище'));
    on<ProfilePasswordChanged>((e, emit) => _run(
          emit,
          ProfileAction.password,
          () => _auth.changePassword(currentPassword: e.currentPassword, newPassword: e.newPassword),
          'Пароль успішно змінено',
        ));
    on<ProfilePasswordCreated>((e, emit) => _run(emit, ProfileAction.createPassword,
        () => _auth.linkPassword(e.password), 'Тепер можна входити і за email та паролем'));
    on<ProfileGoogleLinkRequested>((e, emit) => _run(emit, ProfileAction.google, _auth.linkGoogle,
        'Google прив’язано до акаунта'));
    on<ProfileRemindersToggled>(_onRemindersToggled);
    on<ProfileReminderTimeChanged>(_onReminderTimeChanged);
  }

  String get _uid => state.user?.uid ?? (throw const AuthFailure('Увійдіть в акаунт'));

  Future<void> _setPhoto(String url) async {
    await _auth.updatePhotoUrl(url);
    await _profiles.update(_uid, photoUrl: url);
  }

  Future<void> _onSubscriptionRequested(ProfileSubscriptionRequested event, Emitter<ProfileState> emit) {
    return emit.forEach<AppUser?>(
      _auth.user,
      onData: (user) {
        final changed = _watchDocument(user?.uid);
        return state.copyWith(user: () => user, profile: changed ? () => null : null);
      },
    );
  }

  /// Підписка на документ профілю поточного користувача у Firestore.
  bool _watchDocument(String? uid) {
    if (uid == _profileUid) return false;
    _profileUid = uid;
    _profileSub?.cancel();
    _profileSub = uid == null
        ? null
        : _profiles.watch(uid).listen((p) => add(_ProfileDocumentChanged(p)), onError: (_) {});
    return true;
  }

  Future<void> _onDocumentChanged(_ProfileDocumentChanged event, Emitter<ProfileState> emit) async {
    final profile = event.profile;
    if (profile == null) return;
    final settings = state.settings.copyWith(
      remindersEnabled: profile.remindersEnabled,
      reminderTime: profile.reminderTime,
    );
    emit(state.copyWith(profile: () => profile, settings: settings));
    await _settings.save(_settings.load().copyWith(
      remindersEnabled: profile.remindersEnabled,
      reminderTime: profile.reminderTime,
    ));
  }

  /// Виконує запит до репозиторію: поки він триває, [ProfileState.action]
  /// вказує, на якому елементі показати індикатор; результат – у [ProfileNotice].
  Future<void> _run(
    Emitter<ProfileState> emit,
    ProfileAction action,
    Future<void> Function() request,
    String success,
  ) async {
    if (state.action != null) return;
    emit(state.copyWith(action: () => action));
    try {
      await request();
      emit(state.copyWith(action: () => null, notice: ProfileNotice(++_noticeId, action, success)));
    } on AuthFailure catch (e) {
      emit(state.copyWith(
        action: () => null,
        notice: ProfileNotice(++_noticeId, action, e.message,
            isError: true, requiresRelogin: e.requiresRecentLogin),
      ));
    } on DataFailure catch (e) {
      emit(state.copyWith(action: () => null, notice: ProfileNotice(++_noticeId, action, e.message, isError: true)));
    }
  }

  Future<void> _onRemindersToggled(ProfileRemindersToggled event, Emitter<ProfileState> emit) async {
    final settings = _settings.load().copyWith(remindersEnabled: event.enabled);
    emit(state.copyWith(settings: settings));
    await _settings.save(settings);
    await _saveReminders(emit, settings);
  }

  /// Налаштування нагадувань – поля документа профілю у Firestore.
  Future<void> _saveReminders(Emitter<ProfileState> emit, AppSettings settings) async {
    final uid = state.user?.uid;
    if (uid == null) return;
    try {
      await _profiles.update(uid, remindersEnabled: settings.remindersEnabled, reminderTime: settings.reminderTime);
    } on DataFailure catch (e) {
      emit(state.copyWith(notice: ProfileNotice(++_noticeId, ProfileAction.reminders, e.message, isError: true)));
    }
  }

  @override
  Future<void> close() async {
    await _profileSub?.cancel();
    return super.close();
  }

  Future<void> _onReminderTimeChanged(ProfileReminderTimeChanged event, Emitter<ProfileState> emit) async {
    final settings = _settings.load().copyWith(reminderTime: event.time, remindersEnabled: true);
    emit(state.copyWith(
      settings: settings,
      notice: ProfileNotice(++_noticeId, ProfileAction.reminders, 'Нагадування щодня о ${event.time}'),
    ));
    await _settings.save(settings);
    await _saveReminders(emit, settings);
  }
}
