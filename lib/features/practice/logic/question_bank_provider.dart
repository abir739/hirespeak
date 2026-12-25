import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../data/questions/question_bank.dart';

/// The question bank, loaded once at startup in `main()` and injected with
/// `questionBankProvider.overrideWithValue(...)`.
final questionBankProvider = Provider<QuestionBank>((ref) {
  throw StateError('questionBankProvider must be overridden at startup');
});
