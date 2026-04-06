import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../logic/question_library_provider.dart';

class PracticeScreen extends ConsumerWidget {
  const PracticeScreen({super.key});

  static void openWithQuestion(BuildContext context, String questionId) {
    context.push('/practice/session/$questionId');
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final library = ref.watch(questionLibraryProvider);
    return Scaffold(
      appBar: AppBar(title: const Text('Practice')),
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Pick a question', style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: 12),
            Expanded(
              child: ListView.separated(
                itemCount: library.questions.length,
                separatorBuilder: (context, index) => const SizedBox(height: 10),
                itemBuilder: (context, i) {
                  final q = library.questions[i];
                  return Card(
                    child: ListTile(
                      title: Text(q.text),
                      subtitle: Text('${q.type.name} • ${q.roles.join(", ")}'),
                      trailing: const Icon(Icons.mic),
                      onTap: () => openWithQuestion(context, q.id),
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
