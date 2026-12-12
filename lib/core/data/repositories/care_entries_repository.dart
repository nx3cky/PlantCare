import 'package:cloud_firestore/cloud_firestore.dart';

import '../models/care_entry.dart';
import 'firestore_commit.dart';

/// Робота з журналом догляду користувача users/{uid}/care_entries.
abstract interface class CareEntriesRepository {
  /// Записи від новіших до старіших; новий список після кожної зміни.
  Stream<List<CareEntry>> watchEntries(String userId);

  /// Записи однієї рослини (одноразовий запит).
  Future<List<CareEntry>> getEntriesOfPlant(String userId, String plantId);

  Future<void> addEntry(String userId, CareEntry entry);

  /// Оновлення існуючого запису або відновлення видаленого (з тим самим id).
  Future<void> updateEntry(String userId, CareEntry entry);

  Future<void> deleteEntry(String userId, String entryId);

  String newId(String userId);
}

/// Реалізація [CareEntriesRepository] на Cloud Firestore.
class FirestoreCareEntriesRepository implements CareEntriesRepository {
  final FirebaseFirestore _db;

  FirestoreCareEntriesRepository([FirebaseFirestore? db]) : _db = db ?? FirebaseFirestore.instance;

  CollectionReference<Map<String, dynamic>> _raw(String userId) =>
      _db.collection('users').doc(userId).collection('care_entries');

  CollectionReference<CareEntry> _entries(String userId) => _raw(userId).withConverter<CareEntry>(
        fromFirestore: (doc, _) => fromFirestore(doc.id, doc.data()!),
        toFirestore: (entry, _) => toFirestore(entry),
      );

  @override
  Stream<List<CareEntry>> watchEntries(String userId) => _entries(userId)
      .orderBy('performedAt', descending: true)
      .snapshots()
      .map((snapshot) => [for (final doc in snapshot.docs) doc.data()]);

  @override
  Future<List<CareEntry>> getEntriesOfPlant(String userId, String plantId) async {
    final snapshot = await _entries(userId).where('plantId', isEqualTo: plantId).get();
    return [for (final doc in snapshot.docs) doc.data()]
      ..sort((a, b) => b.performedAt.compareTo(a.performedAt));
  }

  @override
  Future<void> addEntry(String userId, CareEntry entry) => commitWrite(
      _raw(userId).doc(entry.id).set({...toFirestore(entry), 'createdAt': FieldValue.serverTimestamp()}));

  @override
  Future<void> updateEntry(String userId, CareEntry entry) =>
      commitWrite(_entries(userId).doc(entry.id).set(entry, SetOptions(merge: true)));

  @override
  Future<void> deleteEntry(String userId, String entryId) => commitWrite(_raw(userId).doc(entryId).delete());

  @override
  String newId(String userId) => _raw(userId).doc().id;

  static CareEntry fromFirestore(String id, Map<String, dynamic> data) => CareEntry(
        id: id,
        plantId: data['plantId'] as String,
        type: CareType.values.asNameMap()[data['type']] ?? CareType.other,
        performedAt: (data['performedAt'] as Timestamp).toDate(),
        notes: data['notes'] as String? ?? '',
        photo: data['photoUrl'] as String?,
      );

  static Map<String, Object?> toFirestore(CareEntry entry) => {
        'plantId': entry.plantId,
        'type': entry.type.name,
        'performedAt': Timestamp.fromDate(entry.performedAt),
        'notes': entry.notes,
        'photoUrl': entry.photo,
      };
}
