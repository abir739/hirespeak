import 'dart:convert';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../data/data_providers.dart';
import '../../../data/models/practice_language.dart';
import '../../../data/models/question.dart';
import '../../../data/questions/personal_questions.dart';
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
  bool onlyMine = false;

  @override
  Widget build(BuildContext context) {
    final bank = ref.watch(questionBankProvider);
    final questions = bank
        .filter(
          languages: languageFilter == null ? null : {languageFilter!},
          category: categoryFilter,
        )
        .where((q) => !onlyMine || PersonalQuestions.isPersonal(q.id))
        .toList();
    final hasPersonal = bank.questions.any((q) => PersonalQuestions.isPersonal(q.id));

    return Scaffold(
      appBar: AppBar(
        title: const Text('Library'),
        actions: [
          PopupMenuButton<_LibraryAction>(
            onSelected: (action) => switch (action) {
              _LibraryAction.import => _import(),
              _LibraryAction.deleteMine => _confirmDeleteMine(),
            },
            itemBuilder: (context) => [
              const PopupMenuItem(
                value: _LibraryAction.import,
                child: ListTile(leading: Icon(Icons.file_upload_outlined), title: Text('Import my questions')),
              ),
              if (hasPersonal)
                const PopupMenuItem(
                  value: _LibraryAction.deleteMine,
                  child: ListTile(leading: Icon(Icons.delete_outline), title: Text('Remove my questions')),
                ),
            ],
          ),
        ],
      ),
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
            if (hasPersonal)
              Align(
                alignment: Alignment.centerLeft,
                child: FilterChip(
                  label: const Text('Only my questions'),
                  selected: onlyMine,
                  onSelected: (v) => setState(() => onlyMine = v),
                ),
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
                            subtitle: Text([
                              q.language.label,
                              q.category.label,
                              if (PersonalQuestions.isPersonal(q.id)) 'Mine',
                            ].join(' • ')),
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

  Future<void> _import() async {
    final messenger = ScaffoldMessenger.of(context);
    final file = await FilePicker.pickFile(type: FileType.custom, allowedExtensions: ['json']);
    if (file == null) return;

    try {
      final content = utf8.decode(await file.readAsBytes());
      final count = await ref.read(userQuestionActionsProvider).importFrom(content);
      messenger.showSnackBar(SnackBar(content: Text('Imported $count questions.')));
    } on FormatException catch (e) {
      messenger.showSnackBar(SnackBar(content: Text('Could not import: ${e.message}')));
    }
  }

  Future<void> _confirmDeleteMine() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Remove your questions?'),
        content: const Text(
          'Your imported questions are removed on every device. Your practice history is kept, '
          'and you can import the file again at any time.',
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('Remove')),
        ],
      ),
    );
    if (confirmed != true) return;
    await ref.read(userQuestionActionsProvider).deleteAll();
    if (mounted) setState(() => onlyMine = false);
  }
}

enum _LibraryAction { import, deleteMine }
