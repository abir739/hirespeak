import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:riverpod/legacy.dart';

import '../../../core/services/firebase/auth_providers.dart';
import '../../../core/services/firebase/firestore_instance.dart';
import '../../../data/models/question.dart';
import '../../../data/repositories/firebase_question_repository.dart';
import '../../../data/seed/question_seed.dart';

final firebaseQuestionRepositoryProvider = Provider<FirebaseQuestionRepository>((ref) {
  return FirebaseQuestionRepository(firestore: ref.read(firestoreInstanceProvider));
});

final questionLibraryProvider = StateNotifierProvider<QuestionLibraryNotifier, QuestionLibrary>((ref) {
  return QuestionLibraryNotifier(ref);
});

class QuestionLibrary {
  QuestionLibrary(this.questions);

  final List<Question> questions;

  Set<String> get allRoles => questions.expand((q) => q.roles).toSet();
  Set<String> get allTypes => questions.map((q) => q.type.name).toSet();

  Question byId(String id) => questions.firstWhere((q) => q.id == id);
}

class QuestionLibraryNotifier extends StateNotifier<QuestionLibrary> {
  QuestionLibraryNotifier(this.ref)
      : super(QuestionLibrary(List<Question>.from(QuestionSeed.questions))) {
    ref.listen<bool>(firebaseReadyProvider, (previous, next) {
      _loadFromFirestore();
    });
    _loadFromFirestore();
  }

  final Ref ref;

  Future<void> _loadFromFirestore() async {
    if (!ref.read(firebaseReadyProvider)) return;
    try {
      final questions = await ref.read(firebaseQuestionRepositoryProvider).loadQuestions();
      if (questions.isNotEmpty) {
        state = QuestionLibrary(questions);
      }
    } catch (_) {
      // Keep seed questions when Firestore is unavailable or not seeded yet.
    }
  }
}

