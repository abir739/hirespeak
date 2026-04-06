import 'dart:convert';
import 'dart:io';

import 'package:googleapis_auth/auth_io.dart';

Future<void> main(List<String> args) async {
  final jsonPath = args.isNotEmpty ? args.first : 'data/seed/questions.seed.json';
  final serviceAccountPath = Platform.environment['FIREBASE_SERVICE_ACCOUNT'];
  final projectIdArg = args.length > 1 ? args[1] : null;
  final databaseIdArg = args.length > 2 ? args[2] : null;

  if (serviceAccountPath == null || serviceAccountPath.trim().isEmpty) {
    stderr.writeln('Missing env var FIREBASE_SERVICE_ACCOUNT.');
    stderr.writeln('Example: set FIREBASE_SERVICE_ACCOUNT=C:\\path\\service-account.json');
    exitCode = 2;
    return;
  }

  final inputFile = File(jsonPath);
  if (!inputFile.existsSync()) {
    stderr.writeln('Input JSON not found: $jsonPath');
    exitCode = 2;
    return;
  }

  final saFile = File(serviceAccountPath);
  if (!saFile.existsSync()) {
    stderr.writeln('Service account JSON not found: $serviceAccountPath');
    exitCode = 2;
    return;
  }

  final payload = jsonDecode(await inputFile.readAsString()) as Map<String, Object?>;
  final questions = (payload['questions'] as List?)?.cast<Map>() ?? const <Map>[];
  if (questions.isEmpty) {
    stderr.writeln('No questions found in $jsonPath');
    exitCode = 2;
    return;
  }

  final saJson = jsonDecode(await saFile.readAsString()) as Map<String, Object?>;
  final credentials = ServiceAccountCredentials.fromJson(saJson);

  final projectId = projectIdArg?.trim().isNotEmpty == true
      ? projectIdArg!.trim()
      : (saJson['project_id'] as String?);
  if (projectId == null || projectId.isEmpty) {
    stderr.writeln('Project ID not found. Pass it as arg #2.');
    stderr.writeln('Example: dart run tool/import_questions_firestore.dart data/seed/questions.seed.json hirespeak-app');
    exitCode = 2;
    return;
  }
  final databaseId = databaseIdArg?.trim().isNotEmpty == true ? databaseIdArg!.trim() : '(default)';

  const scopes = ['https://www.googleapis.com/auth/datastore'];
  final authClient = await clientViaServiceAccount(credentials, scopes);
  try {
    int successCount = 0;
    for (final raw in questions) {
      final map = raw.cast<String, Object?>();
      final id = (map['id'] as String?)?.trim();
      if (id == null || id.isEmpty) continue;

      final uri = Uri.parse(
        'https://firestore.googleapis.com/v1/projects/$projectId/databases/$databaseId/documents/questions/$id',
      );

      final document = {
        'fields': _toFirestoreFields(map),
      };

      final res = await authClient.patch(
        uri,
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode(document),
      );

      if (res.statusCode >= 200 && res.statusCode < 300) {
        successCount++;
      } else {
        stderr.writeln('Failed for $id: ${res.statusCode} ${res.body}');
      }
    }

    stdout.writeln(
      'Imported $successCount/${questions.length} questions into Firestore project "$projectId" (db: $databaseId).',
    );
  } finally {
    authClient.close();
  }
}

Map<String, Object?> _toFirestoreFields(Map<String, Object?> data) {
  final fields = <String, Object?>{};

  void putString(String key, String? value) {
    if (value == null) return;
    fields[key] = {'stringValue': value};
  }

  void putInt(String key, num? value) {
    if (value == null) return;
    fields[key] = {'integerValue': value.round().toString()};
  }

  void putStringList(String key, List<String> values) {
    fields[key] = {
      'arrayValue': {
        'values': values.map((v) => {'stringValue': v}).toList(),
      },
    };
  }

  putString('id', data['id'] as String?);
  putString('text', data['text'] as String?);
  putString('type', data['type'] as String?);
  putString('modelAnswer', data['modelAnswer'] as String?);
  putInt('difficulty', data['difficulty'] as num?);
  putStringList('roles', (data['roles'] as List?)?.cast<String>() ?? const []);
  putStringList('keywords', (data['keywords'] as List?)?.cast<String>() ?? const []);

  return fields;
}

