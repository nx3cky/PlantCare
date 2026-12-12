import 'package:cloud_firestore/cloud_firestore.dart';

import '../../../features/auth/data/app_user.dart';
import '../models/user_profile.dart';
import 'firestore_commit.dart';

/// Профілі користувачів – колекція users, документ з id = UID Firebase Auth.
abstract interface class UserProfileRepository {
  Stream<UserProfile?> watch(String userId);

  /// Створює профіль під час першого входу (ФВ-1); true – профіль новий.
  Future<bool> ensureProfile(AppUser user);

  /// Оновлює лише передані поля профілю.
  Future<void> update(
    String userId, {
    String? displayName,
    String? photoUrl,
    bool? remindersEnabled,
    String? reminderTime,
  });
}

/// Реалізація [UserProfileRepository] на Cloud Firestore.
class FirestoreUserProfileRepository implements UserProfileRepository {
  final FirebaseFirestore _db;

  FirestoreUserProfileRepository([FirebaseFirestore? db]) : _db = db ?? FirebaseFirestore.instance;

  DocumentReference<Map<String, dynamic>> _doc(String userId) => _db.collection('users').doc(userId);

  @override
  Stream<UserProfile?> watch(String userId) =>
      _doc(userId).snapshots().map((doc) => doc.exists ? fromFirestore(doc.id, doc.data()!) : null);

  @override
  Future<bool> ensureProfile(AppUser user) async {
    final doc = await _doc(user.uid).get();
    if (doc.exists) return false;
    await commitWrite(_doc(user.uid).set({
      'email': user.email,
      'displayName': user.displayName,
      'photoUrl': user.photoUrl,
      'remindersEnabled': true,
      'reminderTime': '09:00',
      'createdAt': FieldValue.serverTimestamp(),
    }));
    return true;
  }

  @override
  Future<void> update(
    String userId, {
    String? displayName,
    String? photoUrl,
    bool? remindersEnabled,
    String? reminderTime,
  }) {
    final changes = <String, Object?>{
      'displayName': ?displayName,
      'photoUrl': ?photoUrl,
      'remindersEnabled': ?remindersEnabled,
      'reminderTime': ?reminderTime,
    };
    if (changes.isEmpty) return Future.value();
    return commitWrite(_doc(userId).update(changes));
  }

  static UserProfile fromFirestore(String id, Map<String, dynamic> data) => UserProfile(
        uid: id,
        email: data['email'] as String?,
        displayName: data['displayName'] as String?,
        photoUrl: data['photoUrl'] as String?,
        remindersEnabled: data['remindersEnabled'] as bool? ?? true,
        reminderTime: data['reminderTime'] as String? ?? '09:00',
        createdAt: (data['createdAt'] as Timestamp?)?.toDate(),
      );
}
