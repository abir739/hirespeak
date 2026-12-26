import '../../../core/text/text_normalizer.dart';

/// How well one STAR part (Situation, Task, Action, Result) is covered.
enum StarLevel {
  clear,
  weak,
  missing;

  static StarLevel fromName(Object? name) {
    return StarLevel.values.firstWhere(
      (l) => l.name == name,
      orElse: () => throw FormatException('Unknown STAR level "$name"'),
    );
  }
}

/// STAR coverage of a behavioural answer.
class StarCheck {
  const StarCheck({required this.situation, required this.task, required this.action, required this.result});

  final StarLevel situation;
  final StarLevel task;
  final StarLevel action;
  final StarLevel result;

  Map<String, StarLevel> get parts => {'Situation': situation, 'Task': task, 'Action': action, 'Result': result};

  Map<String, Object?> toJson() =>
      {'situation': situation.name, 'task': task.name, 'action': action.name, 'result': result.name};

  static StarCheck fromJson(Object? raw) {
    final json = _map(raw, 'star');
    return StarCheck(
      situation: StarLevel.fromName(json['situation']),
      task: StarLevel.fromName(json['task']),
      action: StarLevel.fromName(json['action']),
      result: StarLevel.fromName(json['result']),
    );
  }
}

enum CorrectionKind {
  grammar,
  vocabulary,
  wording;

  String get label => switch (this) {
        grammar => 'Grammar',
        vocabulary => 'Vocabulary',
        wording => 'More natural',
      };

  static CorrectionKind fromName(Object? name) {
    return CorrectionKind.values.firstWhere(
      (k) => k.name == name,
      orElse: () => throw FormatException('Unknown correction kind "$name"'),
    );
  }
}

/// One phrase from the answer, corrected and explained.
class LanguageCorrection {
  const LanguageCorrection({
    required this.original,
    required this.corrected,
    required this.explanation,
    required this.kind,
  });

  /// The words as the user said them.
  final String original;
  final String corrected;

  /// Why, in simple words.
  final String explanation;
  final CorrectionKind kind;

  Map<String, Object?> toJson() =>
      {'original': original, 'corrected': corrected, 'explanation': explanation, 'kind': kind.name};

  static LanguageCorrection fromJson(Object? raw) {
    final json = _map(raw, 'correction');
    return LanguageCorrection(
      original: _text(json['original'], 'original', max: 300),
      corrected: _text(json['corrected'], 'corrected', max: 300),
      explanation: _text(json['explanation'], 'explanation', max: 400),
      kind: CorrectionKind.fromName(json['kind']),
    );
  }
}

/// The AI coach's review of one answer.
///
/// [CoachReview.fromModel] is strict: the model's JSON is checked field by
/// field, and anything that doesn't fit is rejected rather than shown.
class CoachReview {
  const CoachReview({
    required this.summary,
    required this.strengths,
    required this.improvements,
    required this.corrections,
    required this.improvedAnswer,
    this.star,
  });

  static const maxListItems = 3;
  static const maxCorrections = 8;

  /// One or two sentences on the answer as a whole.
  final String summary;

  /// Only for behavioural questions.
  final StarCheck? star;
  final List<String> strengths;
  final List<String> improvements;
  final List<LanguageCorrection> corrections;

  /// The user's own answer rewritten at C1 level, with the same facts.
  final String improvedAnswer;

  Map<String, Object?> toJson() => {
        'summary': summary,
        if (star != null) 'star': star!.toJson(),
        'strengths': strengths,
        'improvements': improvements,
        'corrections': [for (final c in corrections) c.toJson()],
        'improvedAnswer': improvedAnswer,
      };

  /// Reads a review saved by [toJson].
  static CoachReview fromJson(Map<String, Object?> json) => _parse(json, transcript: null);

  /// Validates the model's answer about [transcript].
  ///
  /// Corrections whose original words are not in the transcript are dropped:
  /// the model must not correct something the user never said.
  static CoachReview fromModel(Object? raw, {required String transcript}) {
    return _parse(_map(raw, 'review'), transcript: transcript);
  }

  static CoachReview _parse(Map<String, Object?> json, {required String? transcript}) {
    final corrections = _list(json['corrections'], 'corrections', max: maxCorrections)
        .map(LanguageCorrection.fromJson)
        .where((c) => TextNormalizer.normalize(c.original) != TextNormalizer.normalize(c.corrected))
        .toList();

    final normalizedTranscript = transcript == null ? null : TextNormalizer.normalize(transcript);
    return CoachReview(
      summary: _text(json['summary'], 'summary', max: 600),
      star: json['star'] == null ? null : StarCheck.fromJson(json['star']),
      strengths: _strings(json['strengths'], 'strengths'),
      improvements: _strings(json['improvements'], 'improvements'),
      corrections: normalizedTranscript == null
          ? corrections
          : corrections.where((c) => normalizedTranscript.contains(TextNormalizer.normalize(c.original))).toList(),
      improvedAnswer: _text(json['improvedAnswer'], 'improvedAnswer', max: 4000),
    );
  }

  static List<String> _strings(Object? raw, String field) {
    return [for (final item in _list(raw, field, max: maxListItems)) _text(item, field, max: 300)];
  }
}

Map<String, Object?> _map(Object? raw, String field) {
  if (raw is! Map) throw FormatException('"$field" must be an object');
  return raw.cast<String, Object?>();
}

List<Object?> _list(Object? raw, String field, {required int max}) {
  if (raw is! List) throw FormatException('"$field" must be a list');
  // A few extra items are trimmed rather than rejected; a flood is a bad answer.
  if (raw.length > max * 2) throw FormatException('"$field" has ${raw.length} items');
  return raw.take(max).toList();
}

String _text(Object? raw, String field, {required int max}) {
  if (raw is! String || raw.trim().isEmpty) throw FormatException('"$field" must be a non-empty string');
  final text = raw.trim();
  if (text.length > max) throw FormatException('"$field" is longer than $max characters');
  return text;
}
