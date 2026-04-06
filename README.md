# hirespeak

A new Flutter project.

## Getting Started

This project is a starting point for a Flutter application.

A few resources to get you started if this is your first Flutter project:

- [Learn Flutter](https://docs.flutter.dev/get-started/learn-flutter)
- [Write your first Flutter app](https://docs.flutter.dev/get-started/codelab)
- [Flutter learning resources](https://docs.flutter.dev/reference/learning-resources)

For help getting started with Flutter development, view the
[online documentation](https://docs.flutter.dev/), which offers tutorials,
samples, guidance on mobile development, and a full API reference.

## Seed Questions -> Firestore

Export local seed questions to JSON:

```bash
dart run tool/export_seed_questions.dart
```

Import that JSON into Firestore using a service account:

```bash
# PowerShell
$env:FIREBASE_SERVICE_ACCOUNT="C:\path\service-account.json"
dart run tool/import_questions_firestore.dart data/seed/questions.seed.json hirespeak-app
```

Notes:
- The 2nd argument (`hirespeak-app`) is your Firebase project ID.
- Optional 3rd argument is Firestore database ID (for Enterprise/non-default DBs):

```bash
dart run tool/import_questions_firestore.dart data/seed/questions.seed.json hirespeak-app hirespeak-db
```

- Collection target is `questions`.
- Existing question documents with the same IDs are updated.

If your Firestore database is not `(default)`, run the app with:

```bash
flutter run --dart-define=FIRESTORE_DATABASE_ID=hirespeak-db
```
