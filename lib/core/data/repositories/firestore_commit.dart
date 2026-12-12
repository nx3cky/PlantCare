import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';

import '../data_failure.dart';

/// Очікує завершення запису у Firestore.
///
/// Future запису завершується лише після підтвердження сервером, а зміна
/// вже на пристрої: вона в локальному кеші (offline persistence), і слухачі
/// snapshots() отримали її одразу. Тому без мережі не блокуємо інтерфейс:
/// після [timeout] запис лишається в черзі й синхронізується пізніше.
Future<void> commitWrite(Future<void> write, {Duration timeout = const Duration(seconds: 6)}) async {
  try {
    await write.timeout(timeout);
  } on TimeoutException {
    write.ignore();
  } on FirebaseException catch (e) {
    throw DataFailure.fromFirestore(e);
  }
}
