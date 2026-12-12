import 'package:cloud_firestore/cloud_firestore.dart';

/// Помилка роботи з хмарними даними (Firestore, файлове сховище)
/// з повідомленням, зрозумілим користувачу.
class DataFailure implements Exception {
  final String message;

  const DataFailure(this.message);

  /// Перетворення коду FirebaseException (Cloud Firestore) на текст українською.
  factory DataFailure.fromFirestore(FirebaseException e) => switch (e.code) {
        'permission-denied' => const DataFailure('Немає доступу до цих даних. Увійдіть у свій акаунт.'),
        'unavailable' || 'deadline-exceeded' =>
          const DataFailure('Сервер недоступний. Зміни буде збережено після відновлення з’єднання.'),
        'not-found' => const DataFailure('Запис не знайдено – можливо, його вже видалено.'),
        'invalid-argument' || 'failed-precondition' => const DataFailure('Дані заповнено некоректно.'),
        _ => DataFailure('Не вдалося зберегти дані (${e.code}).'),
      };

  @override
  String toString() => 'DataFailure: $message';
}
