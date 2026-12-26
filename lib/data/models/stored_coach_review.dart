/// A saved AI coach review: its JSON, kept as-is, and where it came from.
class StoredCoachReview {
  const StoredCoachReview({required this.json, required this.model, required this.createdAtMs});

  final Map<String, Object?> json;
  final String model;
  final int createdAtMs;
}
