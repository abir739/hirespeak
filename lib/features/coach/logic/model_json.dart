/// Checks for JSON written by an AI model. Each throws [FormatException]
/// with the field name, so a bad answer is retried or reported.
library;

/// [raw] as a JSON object.
Map<String, Object?> jsonObject(Object? raw, String field) {
  if (raw is! Map) throw FormatException('"$field" must be an object');
  return raw.cast<String, Object?>();
}

/// [raw] as a list of at most [max] items.
List<Object?> jsonList(Object? raw, String field, {required int max}) {
  if (raw is! List) throw FormatException('"$field" must be a list');
  // A few extra items are trimmed rather than rejected; a flood is a bad answer.
  if (raw.length > max * 2) throw FormatException('"$field" has ${raw.length} items');
  return raw.take(max).toList();
}

/// [raw] as a trimmed, non-empty string of at most [max] characters.
String jsonText(Object? raw, String field, {required int max}) {
  if (raw is! String || raw.trim().isEmpty) throw FormatException('"$field" must be a non-empty string');
  final text = raw.trim();
  if (text.length > max) throw FormatException('"$field" is longer than $max characters');
  return text;
}
