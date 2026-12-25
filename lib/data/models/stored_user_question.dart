/// A user question as stored and synced, including deleted ones.
class StoredUserQuestion {
  const StoredUserQuestion({
    required this.id,
    required this.json,
    required this.deleted,
    required this.updatedAtMs,
  });

  final String id;

  /// `Question.toJson()` of the question.
  final Map<String, Object?> json;

  final bool deleted;

  /// Last change on any device; the newest version wins when syncing.
  final int updatedAtMs;
}
