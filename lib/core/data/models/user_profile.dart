import 'package:equatable/equatable.dart';

/// Профіль користувача у Firestore (об'єкт даних 3.1 з ЛР2), документ users/{uid}.
/// Дані входу (пароль, провайдери) зберігає Firebase Auth, а тут – те,
/// що потрібно застосунку: ім'я, фото та налаштування нагадувань.
class UserProfile extends Equatable {
  final String uid;
  final String? email;
  final String? displayName;
  final String? photoUrl;
  final bool remindersEnabled;

  /// Час щоденного нагадування, «09:00».
  final String reminderTime;
  final DateTime? createdAt;

  const UserProfile({
    required this.uid,
    this.email,
    this.displayName,
    this.photoUrl,
    this.remindersEnabled = true,
    this.reminderTime = '09:00',
    this.createdAt,
  });

  @override
  List<Object?> get props => [uid, email, displayName, photoUrl, remindersEnabled, reminderTime, createdAt];
}
