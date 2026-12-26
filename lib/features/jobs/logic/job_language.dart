import '../../../data/models/practice_language.dart';

/// Guesses whether a job description is in French or English, from common
/// short words. Null when the text is too short to tell.
PracticeLanguage? guessJobLanguage(String text) {
  final words = RegExp(r"[a-zàâçéèêëîïôûùüÿœ]+").allMatches(text.toLowerCase()).map((m) => m.group(0)!);
  var fr = 0;
  var en = 0;
  for (final w in words) {
    if (_french.contains(w)) fr++;
    if (_english.contains(w)) en++;
  }
  if (fr + en < 5) return null;
  return fr > en ? PracticeLanguage.fr : PracticeLanguage.en;
}

const _french = {
  'le', 'la', 'les', 'des', 'du', 'et', 'est', 'une', 'un', 'pour', 'dans', 'avec', 'sur', 'vous', 'nous',
  'au', 'aux', 'ou', 'en', 'qui', 'que', 'votre', 'nos', 'notre', 'vos', 'être', 'sera', 'poste', 'équipe',
};

const _english = {
  'the', 'and', 'is', 'are', 'a', 'an', 'for', 'in', 'with', 'on', 'you', 'we', 'our', 'your', 'to', 'of',
  'or', 'who', 'that', 'will', 'be', 'team', 'role', 'experience', 'skills',
};
