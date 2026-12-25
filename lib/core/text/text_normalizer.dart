/// Language-aware text normalization used to compare spoken answers with
/// expected keywords.
///
/// Speech-to-text output and hand-written keywords rarely agree on case,
/// accents, apostrophes or punctuation, especially in French
/// ("l’équipe" vs "equipe"). Everything is folded to lowercase ASCII-like
/// tokens separated by single spaces before comparing.
class TextNormalizer {
  const TextNormalizer._();

  static final RegExp _nonWord = RegExp(r'[^\p{L}\p{N}\s]', unicode: true);
  static final RegExp _spaces = RegExp(r'\s+');

  static const Map<String, String> _folds = {
    'à': 'a', 'á': 'a', 'â': 'a', 'ä': 'a', 'ã': 'a', 'å': 'a',
    'ç': 'c',
    'è': 'e', 'é': 'e', 'ê': 'e', 'ë': 'e',
    'ì': 'i', 'í': 'i', 'î': 'i', 'ï': 'i',
    'ñ': 'n',
    'ò': 'o', 'ó': 'o', 'ô': 'o', 'ö': 'o', 'õ': 'o',
    'ù': 'u', 'ú': 'u', 'û': 'u', 'ü': 'u',
    'ý': 'y', 'ÿ': 'y',
    'œ': 'oe', 'æ': 'ae',
  };

  /// Lowercases, removes diacritics and punctuation, and collapses spaces.
  static String normalize(String input) {
    final lower = input.toLowerCase();
    final buffer = StringBuffer();
    for (final rune in lower.runes) {
      final char = String.fromCharCode(rune);
      buffer.write(_folds[char] ?? char);
    }
    return buffer
        .toString()
        .replaceAll(_nonWord, ' ')
        .replaceAll(_spaces, ' ')
        .trim();
  }

  /// Number of words in an already normalized string.
  static int wordCount(String normalized) {
    if (normalized.isEmpty) return 0;
    return normalized.split(' ').length;
  }

  /// Whether [normalizedNeedle] appears in [normalizedHaystack] starting at a
  /// word boundary.
  ///
  /// Matching at the start of a word lets "improve" match "improved" while
  /// keeping "ship" from matching "relationship".
  static bool containsAtWordStart(String normalizedHaystack, String normalizedNeedle) {
    if (normalizedNeedle.isEmpty) return false;
    return ' $normalizedHaystack'.contains(' $normalizedNeedle');
  }
}
