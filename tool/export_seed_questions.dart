import 'dart:convert';
import 'dart:io';

import 'package:hirespeak/data/seed/question_seed.dart';

Future<void> main(List<String> args) async {
  final outputPath = args.isNotEmpty ? args.first : 'data/seed/questions.seed.json';
  final outFile = File(outputPath);

  if (!outFile.parent.existsSync()) {
    outFile.parent.createSync(recursive: true);
  }

  final payload = {
    'generatedAt': DateTime.now().toUtc().toIso8601String(),
    'source': 'lib/data/seed/question_seed.dart',
    'questions': QuestionSeed.questions.map((q) => q.toJson()).toList(),
  };

  final encoder = const JsonEncoder.withIndent('  ');
  await outFile.writeAsString('${encoder.convert(payload)}\n');

  stdout.writeln('Exported ${QuestionSeed.questions.length} questions to: ${outFile.path}');
}

