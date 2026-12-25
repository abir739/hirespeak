import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../data/models/practice_language.dart';
import '../../../data/models/question.dart';
import '../../practice/logic/question_bank_provider.dart';
import '../../practice/ui/practice_screen.dart';

class LibraryScreen extends ConsumerStatefulWidget {
  const LibraryScreen({super.key});

  @override
  ConsumerState<LibraryScreen> createState() => _LibraryScreenState();
}

class _LibraryScreenState extends ConsumerState<LibraryScreen> {
  PracticeLanguage? languageFilter;
  QuestionCategory? categoryFilter;

  @override
  Widget build(BuildContext context) {
    final bank = ref.watch(questionBankProvider);
    final questions = bank.filter(
      languages: languageFilter == null ? null : {languageFilter!},
      category: categoryFilter,
    );

    return Scaffold(
      appBar: AppBar(title: const Text('Library')),
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
            Row(
              children: [
                Expanded(
                  child: DropdownButtonFormField<PracticeLanguage?>(
                    initialValue: languageFilter,
                    decoration: const InputDecoration(labelText: 'Language'),
                    items: [
                      const DropdownMenuItem(value: null, child: Text('All languages')),
                      for (final l in PracticeLanguage.values) DropdownMenuItem(value: l, child: Text(l.label)),
                    ],
                    onChanged: (v) => setState(() => languageFilter = v),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: DropdownButtonFormField<QuestionCategory?>(
                    initialValue: categoryFilter,
                    decoration: const InputDecoration(labelText: 'Category'),
                    items: [
                      const DropdownMenuItem(value: null, child: Text('All categories')),
                      for (final c in QuestionCategory.values) DropdownMenuItem(value: c, child: Text(c.label)),
                    ],
                    onChanged: (v) => setState(() => categoryFilter = v),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Expanded(
              child: questions.isEmpty
                  ? const Center(child: Text('No questions match these filters.'))
                  : ListView.separated(
                      itemCount: questions.length,
                      separatorBuilder: (context, index) => const SizedBox(height: 10),
                      itemBuilder: (context, i) {
                        final q = questions[i];
                        return Card(
                          child: ListTile(
                            title: Text(q.text),
                            subtitle: Text('${q.language.label} • ${q.category.label}'),
                            trailing: const Icon(Icons.chevron_right),
                            onTap: () => PracticeScreen.openWithQuestion(context, q.id),
                          ),
                        );
                      },
                    ),
            ),
          ],
        ),
      ),
    );
  }
}
