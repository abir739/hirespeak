/// A language the user practises interviews in.
enum PracticeLanguage {
  en(code: 'en', label: 'English', speechLocaleId: 'en_US'),
  fr(code: 'fr', label: 'Français', speechLocaleId: 'fr_FR');

  const PracticeLanguage({
    required this.code,
    required this.label,
    required this.speechLocaleId,
  });

  /// ISO 639-1 code used in JSON and storage.
  final String code;

  /// Name shown in the UI, written in the language itself.
  final String label;

  /// Locale passed to the speech recognizer (France French, US English).
  final String speechLocaleId;

  static PracticeLanguage fromCode(String code) {
    return PracticeLanguage.values.firstWhere(
      (l) => l.code == code.trim().toLowerCase(),
      orElse: () => throw FormatException('Unknown language code "$code"'),
    );
  }
}
