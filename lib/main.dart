import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'core/router/app_router.dart';
import 'core/services/firebase/firebase_init.dart';
import 'core/theme/app_theme.dart';
import 'data/questions/question_bank_loader.dart';
import 'features/practice/logic/question_bank_provider.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await FirebaseInit.init();
  final questionBank = await QuestionBankLoader(rootBundle).load();

  runApp(
    ProviderScope(
      overrides: [questionBankProvider.overrideWithValue(questionBank)],
      child: const HireSpeakApp(),
    ),
  );
}

class HireSpeakApp extends ConsumerWidget {
  const HireSpeakApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return MaterialApp.router(
      debugShowCheckedModeBanner: false,
      title: 'HireSpeak',
      theme: ref.watch(appThemeProvider),
      routerConfig: ref.watch(routerProvider),
    );
  }
}
