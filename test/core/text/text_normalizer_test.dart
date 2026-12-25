import 'package:flutter_test/flutter_test.dart';
import 'package:hirespeak/core/text/text_normalizer.dart';

void main() {
  group('TextNormalizer.normalize', () {
    test('lowercases and collapses whitespace', () {
      expect(TextNormalizer.normalize('  Hello   WORLD \n'), 'hello world');
    });

    test('removes French diacritics instead of dropping the letters', () {
      expect(TextNormalizer.normalize('Équipe réalisée à Sousse'), 'equipe realisee a sousse');
      expect(TextNormalizer.normalize('ça, où, garçon, Noël'), 'ca ou garcon noel');
    });

    test('expands ligatures', () {
      expect(TextNormalizer.normalize('cœur et Æther'), 'coeur et aether');
    });

    test('splits on straight and curly apostrophes', () {
      expect(TextNormalizer.normalize("l'équipe"), 'l equipe');
      expect(TextNormalizer.normalize('l’équipe'), 'l equipe');
      expect(TextNormalizer.normalize('I’m sure'), 'i m sure');
    });

    test('turns punctuation and hyphens into word breaks', () {
      expect(TextNormalizer.normalize('end-to-end, (fast)!'), 'end to end fast');
    });

    test('returns empty for punctuation-only input', () {
      expect(TextNormalizer.normalize(' ... !? '), '');
    });
  });

  group('TextNormalizer.wordCount', () {
    test('counts words of normalized text', () {
      expect(TextNormalizer.wordCount(''), 0);
      expect(TextNormalizer.wordCount('one two three'), 3);
    });
  });

  group('TextNormalizer.containsAtWordStart', () {
    test('matches a word prefix so inflections count', () {
      expect(TextNormalizer.containsAtWordStart('i improved the app', 'improve'), isTrue);
    });

    test('does not match inside another word', () {
      expect(TextNormalizer.containsAtWordStart('a good relationship', 'ship'), isFalse);
    });

    test('matches multi-word phrases', () {
      expect(TextNormalizer.containsAtWordStart('we shipped it end to end', 'end to end'), isTrue);
    });

    test('never matches an empty needle', () {
      expect(TextNormalizer.containsAtWordStart('anything', ''), isFalse);
    });
  });
}
