import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Set with:
/// flutter run --dart-define=FIRESTORE_DATABASE_ID=your-db-id
const _firestoreDatabaseId = String.fromEnvironment('FIRESTORE_DATABASE_ID', defaultValue: '(default)');

final firestoreInstanceProvider = Provider<FirebaseFirestore>((ref) {
  final dbId = _firestoreDatabaseId.trim();
  if (dbId.isEmpty || dbId == '(default)') {
    return FirebaseFirestore.instance;
  }
  return FirebaseFirestore.instanceFor(
    app: Firebase.app(),
    databaseId: dbId,
  );
});

