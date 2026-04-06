import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../practice/logic/question_library_provider.dart';
import '../../practice/ui/practice_screen.dart';

class LibraryScreen extends ConsumerStatefulWidget {
  const LibraryScreen({super.key});

  @override
  ConsumerState<LibraryScreen> createState() => _LibraryScreenState();
}

class _LibraryScreenState extends ConsumerState<LibraryScreen> {
  String? roleFilter;
  String? typeFilter;

  @override
  Widget build(BuildContext context) {
    final library = ref.watch(questionLibraryProvider);
    final roles = library.allRoles.toList()..sort();
    final types = library.allTypes.toList()..sort();

    final questions = library.questions.where((q) {
      if (roleFilter != null && !q.roles.contains(roleFilter)) return false;
      if (typeFilter != null && q.type.name != typeFilter) return false;
      return true;
    }).toList();

    return Scaffold(
      appBar: AppBar(title: const Text('Library')),
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
            Row(
              children: [
                Expanded(
                  child: DropdownButtonFormField<String>(
                    initialValue: roleFilter,
                    decoration: const InputDecoration(labelText: 'Role'),
                    items: [
                      const DropdownMenuItem(value: null, child: Text('All roles')),
                      for (final r in roles) DropdownMenuItem(value: r, child: Text(r)),
                    ],
                    onChanged: (v) => setState(() => roleFilter = v),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: DropdownButtonFormField<String>(
                    initialValue: typeFilter,
                    decoration: const InputDecoration(labelText: 'Type'),
                    items: [
                      const DropdownMenuItem(value: null, child: Text('All types')),
                      for (final t in types) DropdownMenuItem(value: t, child: Text(t)),
                    ],
                    onChanged: (v) => setState(() => typeFilter = v),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Expanded(
              child: ListView.separated(
                itemCount: questions.length,
                separatorBuilder: (context, index) => const SizedBox(height: 10),
                itemBuilder: (context, i) {
                  final q = questions[i];
                  return Card(
                    child: ListTile(
                      title: Text(q.text),
                      subtitle: Text('${q.type.name} • ${q.roles.join(", ")}'),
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

