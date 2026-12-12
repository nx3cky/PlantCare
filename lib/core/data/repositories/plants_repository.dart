import 'package:cloud_firestore/cloud_firestore.dart';

import '../models/plant.dart';
import 'firestore_commit.dart';

/// Робота з колекцією рослин користувача users/{uid}/plants.
abstract interface class PlantsRepository {
  /// Рослини користувача; новий список після кожної зміни в колекції.
  Stream<List<Plant>> watchPlants(String userId);

  /// Одноразове завантаження сторінки каталогу, відсортованого за назвою;
  /// [after] – остання рослина попередньої сторінки (курсорна пагінація).
  Future<List<Plant>> getPlants(String userId, {int perPage = 20, Plant? after});

  Future<void> addPlant(String userId, Plant plant);

  Future<void> updatePlant(String userId, Plant plant);

  /// Видаляє рослину разом з її записами журналу (каскадно, одним пакетом).
  Future<void> deletePlant(String userId, String plantId);

  /// Ідентифікатор нового документа (генерується на пристрої, без запиту).
  String newId(String userId);
}

/// Реалізація [PlantsRepository] на Cloud Firestore.
class FirestorePlantsRepository implements PlantsRepository {
  final FirebaseFirestore _db;

  FirestorePlantsRepository([FirebaseFirestore? db]) : _db = db ?? FirebaseFirestore.instance;

  /// Типізована колекція: документи одразу перетворюються на [Plant].
  CollectionReference<Plant> _plants(String userId) => _db
      .collection('users')
      .doc(userId)
      .collection('plants')
      .withConverter<Plant>(
        fromFirestore: (doc, _) => fromFirestore(doc.id, doc.data()!),
        toFirestore: (plant, _) => toFirestore(plant),
      );

  @override
  Stream<List<Plant>> watchPlants(String userId) => _plants(userId)
      .orderBy('name')
      .snapshots()
      .map((snapshot) => [for (final doc in snapshot.docs) doc.data()]);

  @override
  Future<List<Plant>> getPlants(String userId, {int perPage = 20, Plant? after}) async {
    // Назви можуть повторюватися, тож другий ключ сортування – id документа.
    Query<Plant> query = _plants(userId).orderBy('name').orderBy(FieldPath.documentId).limit(perPage);
    if (after != null) query = query.startAfter([after.name, after.id]);
    final snapshot = await query.get();
    return [for (final doc in snapshot.docs) doc.data()];
  }

  @override
  Future<void> addPlant(String userId, Plant plant) => commitWrite(_db
      .collection('users')
      .doc(userId)
      .collection('plants')
      .doc(plant.id)
      .set({...toFirestore(plant), 'createdAt': FieldValue.serverTimestamp()}));

  @override
  Future<void> updatePlant(String userId, Plant plant) =>
      commitWrite(_plants(userId).doc(plant.id).set(plant, SetOptions(merge: true)));

  @override
  Future<void> deletePlant(String userId, String plantId) async {
    final userDoc = _db.collection('users').doc(userId);
    final entries = await userDoc.collection('care_entries').where('plantId', isEqualTo: plantId).get();
    final batch = _db.batch();
    for (final entry in entries.docs) {
      batch.delete(entry.reference);
    }
    batch.delete(userDoc.collection('plants').doc(plantId));
    await commitWrite(batch.commit());
  }

  @override
  String newId(String userId) => _plants(userId).doc().id;

  /// Документ Firestore → модель. Дати зберігаються як Timestamp.
  static Plant fromFirestore(String id, Map<String, dynamic> data) => Plant(
        id: id,
        name: data['name'] as String,
        species: data['species'] as String? ?? '',
        location: data['location'] as String? ?? 'Інше',
        image: data['photoUrl'] as String?,
        acquiredAt: (data['acquiredAt'] as Timestamp).toDate(),
        wateringIntervalDays: data['wateringIntervalDays'] as int,
        fertilizingIntervalDays: data['fertilizingIntervalDays'] as int?,
        light: LightLevel.values.asNameMap()[data['light']] ?? LightLevel.diffused,
        temperatureMin: data['temperatureMin'] as int? ?? 18,
        temperatureMax: data['temperatureMax'] as int? ?? 26,
        notes: data['notes'] as String? ?? '',
      );

  /// Модель → поля документа (id – це ідентифікатор документа, не поле).
  static Map<String, Object?> toFirestore(Plant plant) => {
        'name': plant.name,
        'species': plant.species,
        'location': plant.location,
        'photoUrl': plant.image,
        'acquiredAt': Timestamp.fromDate(plant.acquiredAt),
        'wateringIntervalDays': plant.wateringIntervalDays,
        'fertilizingIntervalDays': plant.fertilizingIntervalDays,
        'light': plant.light.name,
        'temperatureMin': plant.temperatureMin,
        'temperatureMax': plant.temperatureMax,
        'notes': plant.notes,
        'updatedAt': FieldValue.serverTimestamp(),
      };
}
