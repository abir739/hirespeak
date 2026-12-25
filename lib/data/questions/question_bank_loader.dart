import 'package:flutter/services.dart';

import 'question_bank.dart';

/// Loads the built-in question bank bundled under `assets/questions/`.
///
/// Every `.json` file in that folder is merged, so new question sets can be
/// added without code changes. Personal questions never live here: assets
/// end up in every APK and web build.
class QuestionBankLoader {
  const QuestionBankLoader(this._bundle);

  static const assetFolder = 'assets/questions/';

  final AssetBundle _bundle;

  Future<QuestionBank> load() async {
    final manifest = await AssetManifest.loadFromAssetBundle(_bundle);
    final paths = manifest
        .listAssets()
        .where((p) => p.startsWith(assetFolder) && p.endsWith('.json'))
        .toList()
      ..sort();

    final documents = <String>[];
    for (final path in paths) {
      documents.add(await _bundle.loadString(path));
    }
    return QuestionBank.fromJsonDocuments(documents);
  }
}
