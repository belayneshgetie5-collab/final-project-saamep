import 'package:flutter_test/flutter_test.dart';
import 'package:saamep_frontend/features/learning/domain/learning_entities.dart';
import 'package:saamep_frontend/features/learning/domain/learning_repository.dart';
import 'package:saamep_frontend/features/learning/presentation/providers/learning_provider.dart';

void main() {
  test('uncached offline Explain This reports the exact connection prompt',
      () async {
    final provider = LearningProvider(repository: _UnusedLearningRepository());
    addTearDown(provider.dispose);

    await expectLater(
      provider.explainLearningQuizQuestion(
        questionId: 'question-id',
        resultId: 'offline-result-id',
        studentChoice: 'A',
        offlineMode: true,
      ),
      throwsA(
        isA<StateError>().having(
          (error) => error.message,
          'message',
          'Check Internet Connection.',
        ),
      ),
    );
  });
}

class _UnusedLearningRepository
    implements LearningRepository, QuizLearningRepository {
  @override
  Future<ExplanationResult> explainLearningQuizQuestion({
    required String questionId,
    required String resultId,
    required String studentChoice,
    bool offlineMode = false,
  }) async {
    throw StateError('Check Internet Connection.');
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
