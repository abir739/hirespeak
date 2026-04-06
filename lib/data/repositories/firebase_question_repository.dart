import 'package:cloud_firestore/cloud_firestore.dart';

import '../models/question.dart';

class FirebaseQuestionRepository {
  FirebaseQuestionRepository({required FirebaseFirestore firestore}) : _firestore = firestore;

  final FirebaseFirestore _firestore;

  Future<List<Question>> loadQuestions() async {
    final snap = await _firestore.collection('questions').get();
    return snap.docs
        .map((doc) {
          final data = doc.data();
          if (!data.containsKey('id')) {
            data['id'] = doc.id;
          }
          return Question.fromJson(data.cast<String, Object?>());
        })
        .toList()
      ..sort((a, b) => a.id.compareTo(b.id));
  }
}

