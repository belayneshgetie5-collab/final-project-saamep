import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

import '../../../../core/files/material_file_types.dart';
import '../../../../core/learning/grade8_subjects.dart';
import '../../../../core/video/youtube_video.dart';
import '../../../../core/network/socket_exception_stub.dart'
    if (dart.library.io) 'dart:io' show SocketException;
import '../../../admin/data/datasources/admin_remote_datasource.dart';
import '../datasources/learning_local_cache_datasource.dart';
import '../../domain/learning_entities.dart';
import '../../domain/learning_repository.dart';
import '../../domain/regional_results.dart';

class LearningRepositoryImpl
    implements
        LearningRepository,
        QuizLearningRepository,
        StudentExamPortalRepository,
        StudentRegionalResultsRepository,
        VideoLearningRepository,
        LearningSessionDataCleaner {
  LearningRepositoryImpl({
    required AdminRemoteDataSource remote,
    required LearningLocalCacheDataSource cache,
  })  : _remote = remote,
        _cache = cache;

  final AdminRemoteDataSource _remote;
  final LearningLocalCacheDataSource _cache;
  Future<void>? _syncFuture;

  @override
  Future<void> clearPrivateSessionData() => _cache.clearPrivateData();

  String get _offlineAttemptsKey =>
      'offline_quiz_attempts_v1_${_remote.currentUserId ?? 'unknown'}';
  String get _offlinePlansKey =>
      'offline_study_plans_v1_${_remote.currentUserId ?? 'unknown'}';
  String get _quizQueueKey =>
      'offline_quiz_queue_v1_${_remote.currentUserId ?? 'unknown'}';
  String get _quizModuleKey =>
      'learning_quiz_module_v1_${_remote.currentUserId ?? 'unknown'}';
  String get _videoModuleKey =>
      'learning_video_module_v1_${_remote.currentUserId ?? 'unknown'}';
  String get _studentBookQueueKey =>
      'offline_student_book_progress_v1_${_remote.currentUserId ?? 'unknown'}';
  String get _offlineBookIndexKey =>
      'offline_student_book_index_v1_${_remote.currentUserId ?? 'unknown'}';

  @override
  Future<List<LearningVideo>> loadVideos({String? subject, int? grade}) async {
    await _syncPendingVideos();
    final filterKey = _filterKey(subject, grade?.toString(), null, null);
    final cacheKey = 'videos_${_remote.currentUserId ?? 'unknown'}_$filterKey';
    List<Map<String, Object?>> remoteRows = const [];
    try {
      final response = await _remote.get('/learning/videos', query: {
        if (subject != null && subject.isNotEmpty) 'subject': subject,
        if (grade != null) 'grade': '$grade',
      });
      remoteRows = _list(response).map((item) => _map(item)).toList();
      await _cache.write(cacheKey, jsonEncode(remoteRows));
    } catch (error) {
      if (!_isOffline(error)) rethrow;
      final cached = await _cache.read(cacheKey);
      if (cached != null) {
        remoteRows =
            _list(jsonDecode(cached)).map((item) => _map(item)).toList();
      }
    }

    final module = await _readVideoModule();
    final deleted =
        _stringList(module['deletedVideoIds'], 'deletedVideoIds').toSet();
    final videos = <String, Map<String, Object?>>{
      for (final row in remoteRows) _requiredString(row['id'], 'id'): row,
      for (final row in _list(module['videos']).map(_map))
        _requiredString(row['id'], 'id'): row,
    };
    return videos.values
        .where((row) =>
            !deleted.contains(row['id']) &&
            (subject == null || row['subject'] == subject) &&
            (grade == null || _requiredInt(row['grade'], 'grade') == grade))
        .map(_learningVideoFromJson)
        .toList(growable: false);
  }

  @override
  Future<LearningVideo> saveVideo(
    LearningVideoDraft draft, {
    String? id,
  }) async {
    final thumbnail = youtubeThumbnailUrl(draft.videoUrl);
    if (thumbnail == null) throw const FormatException('Invalid URL Format');
    final body = _learningVideoDraftToJson(draft);
    try {
      final response = _map(id == null
          ? await _remote.post('/learning/videos', body)
          : await _remote.put('/learning/videos/$id', body));
      final video = _learningVideoFromJson(response);
      await _upsertLearningVideo(video);
      return video;
    } catch (error) {
      if (!_isOffline(error)) rethrow;
      final module = await _readVideoModule();
      final current = _list(module['videos'])
          .map(_map)
          .where((row) => row['id'] == id)
          .toList();
      final old = current.isEmpty ? null : current.first;
      final video = LearningVideo(
        id: id ?? 'offline-video-${DateTime.now().microsecondsSinceEpoch}',
        subject: draft.subject,
        grade: draft.grade,
        chapter: draft.chapter,
        title: draft.title,
        videoUrl: draft.videoUrl,
        thumbnailUrl: thumbnail,
        description: draft.description,
        durationSeconds: draft.durationSeconds,
        createdAt: old == null
            ? DateTime.now().toUtc()
            : _date(old['createdAt'], 'createdAt'),
      );
      final rows = _list(module['videos']).map(_map).toList()
        ..removeWhere((row) => row['id'] == video.id)
        ..add({..._learningVideoToJson(video), 'pending': true});
      await _writeVideoModule({
        ...module,
        'videos': rows,
        'deletedVideoIds':
            _stringList(module['deletedVideoIds'], 'deletedVideoIds')
                .where((item) => item != video.id)
                .toList(),
      });
      return video;
    }
  }

  @override
  Future<void> deleteVideo(String id) async {
    if (!id.startsWith('offline-video-')) {
      try {
        await _remote.delete('/learning/videos/$id');
      } catch (error) {
        if (!_isOffline(error)) rethrow;
      }
    }
    final module = await _readVideoModule();
    final deleted = _stringList(module['deletedVideoIds'], 'deletedVideoIds')
        .toSet()
      ..add(id);
    await _writeVideoModule({
      ...module,
      'deletedVideoIds': deleted.toList(),
      'videos': _list(module['videos'])
          .map(_map)
          .where((row) => row['id'] != id)
          .toList(),
    });
  }

  @override
  Future<int> loadAtRiskThreshold() async {
    final response = await _cachedResponse(
      'at_risk_threshold_v1',
      () => _remote.get('/learning/settings'),
    );
    final value = _map(response);
    return _requiredInt(value['atRiskThreshold'], 'atRiskThreshold');
  }

  @override
  Future<List<LearningMaterial>> loadMaterials({
    String? subject,
    String? grade,
    String? chapter,
    String? type,
  }) async {
    final key = 'materials_${_filterKey(subject, grade, chapter, type)}';
    final value = await _cachedResponse(
      key,
      () => _remote.get('/learning/materials', query: {
        if (subject != null && subject.isNotEmpty) 'subject': subject,
        if (grade != null && grade.isNotEmpty) 'grade': grade,
        if (chapter != null && chapter.isNotEmpty) 'chapter': chapter,
        if (type != null && type.isNotEmpty) 'type': type,
      }),
    );
    return _list(value)
        .map((item) => _materialFromJson(_map(item)))
        .toList(growable: false);
  }

  @override
  Future<List<LearningMaterial>> loadStudentBooks(
    String courseId, {
    String? type,
    String? chapterId,
    String? query,
  }) async {
    await syncPendingWrites();
    final filterKey = _filterKey(courseId, type, chapterId, query);
    final value = await _cachedResponse(
      'student_books_v1_${_remote.currentUserId ?? 'unknown'}_$filterKey',
      () => _remote.get(
        '/student/subjects/${Uri.encodeComponent(courseId)}/materials',
        query: {
          if (type != null && type.isNotEmpty) 'type': type,
          if (chapterId != null && chapterId.isNotEmpty) 'chapterId': chapterId,
          if (query != null && query.isNotEmpty) 'q': query,
        },
      ),
    );
    final listed = _list(value)
        .map((item) => _materialFromJson(_map(item)))
        .toList(growable: false);
    final books = <LearningMaterial>[];
    for (final listedBook in listed) {
      final cached = await _cache.read(_studentBookCacheKey(listedBook.id));
      books.add(cached == null
          ? listedBook
          : _materialFromJson(_map(jsonDecode(cached))));
    }
    return books;
  }

  @override
  Future<LearningMaterial> loadStudentBook(String materialId) async {
    final cached = await _cache.read(_studentBookCacheKey(materialId));
    if (cached != null) {
      return _materialFromJson(_map(jsonDecode(cached)));
    }
    await syncPendingWrites();
    final value = await _remote.get(
      '/student/materials/${Uri.encodeComponent(materialId)}',
    );
    return _materialFromJson(_map(value));
  }

  @override
  Future<bool> isStudentBookOffline(String materialId) async {
    final index = await _readOfflineBookIndex();
    return index.contains(materialId) &&
        await _cache.read(_studentBookCacheKey(materialId)) != null;
  }

  @override
  Future<void> saveStudentBookOffline(LearningMaterial material) async {
    await _cache.write(
      _studentBookCacheKey(material.id),
      jsonEncode(_materialToJson(material)),
    );
    final index = await _readOfflineBookIndex();
    if (!index.contains(material.id)) {
      index.add(material.id);
      await _writeOfflineBookIndex(index);
    }
    if (material.fileFormat == 'pdf' &&
        material.filePath != null &&
        material.filePath!.isNotEmpty) {
      try {
        await loadPdfBytes(material);
      } catch (error) {
        if (learningBookChapters(material).isEmpty) rethrow;
      }
    }
  }

  @override
  Future<void> removeStudentBookOffline(String materialId) async {
    final cached = await _cache.read(_studentBookCacheKey(materialId));
    await _cache.delete(_studentBookCacheKey(materialId));
    final index = await _readOfflineBookIndex()
      ..remove(materialId);
    await _writeOfflineBookIndex(index);
    if (cached != null) {
      final material = _materialFromJson(_map(jsonDecode(cached)));
      if (material.filePath != null) await _cache.deletePdf(material.filePath!);
    }
  }

  @override
  Future<void> updateStudentBookProgress({
    required String materialId,
    required int lastChapterIndex,
    required double progressPercent,
  }) async {
    final payload = {
      'lastChapterIndex': lastChapterIndex,
      'progressPercent': progressPercent,
    };
    final cached = await _cache.read(_studentBookCacheKey(materialId));
    if (cached != null) {
      final material = _materialFromJson(_map(jsonDecode(cached)));
      final updated = _materialWithProgress(
        material,
        lastChapterIndex,
        progressPercent,
      );
      await _cache.write(
        _studentBookCacheKey(materialId),
        jsonEncode(_materialToJson(updated)),
      );
    }
    try {
      await _remote.put(
        '/student/materials/${Uri.encodeComponent(materialId)}/progress',
        payload,
      );
    } catch (error) {
      if (!_isOffline(error)) rethrow;
      final queue = await _readStudentBookProgressQueue();
      queue.removeWhere((item) => item['materialId'] == materialId);
      queue.add({
        'ownerUid': _remote.currentUserId,
        'materialId': materialId,
        ...payload,
      });
      await _writeStudentBookProgressQueue(queue);
    }
  }

  @override
  Future<LearningMaterial> saveMaterial(MaterialDraft draft,
      {String? id}) async {
    final body = {
      'title': draft.title,
      'type': draft.type,
      'subject': draft.subject,
      'grade': draft.grade,
      'chapter': draft.chapter,
      if (draft.examYear != null) 'examYear': draft.examYear,
      if (draft.content != null && draft.content!.isNotEmpty)
        'content': draft.content,
      if (draft.filePath != null && draft.filePath!.isNotEmpty)
        'filePath': draft.filePath,
      if (draft.videoUrl != null && draft.videoUrl!.isNotEmpty)
        'videoUrl': draft.videoUrl,
    };
    final value = id == null
        ? await _remote.post('/learning/materials', body)
        : await _remote.put('/learning/materials/$id', body);
    return _materialFromJson(_map(value));
  }

  @override
  Future<LearningMaterial> uploadMaterial(
    MaterialDraft draft, {
    required String fileName,
    required List<int> bytes,
    String? id,
  }) async {
    if (materialFileMimeType(fileName) == null) {
      throw const FormatException('Unsupported Format');
    }
    final value = _map(await _remote.postMultipart(
      id == null ? '/api/materials/upload' : '/api/materials/$id',
      method: id == null ? 'POST' : 'PUT',
      fields: {
        'title': draft.title,
        'type': draft.type,
        'subject': draft.subject,
        'grade': draft.grade,
        'chapter': draft.chapter,
        if (draft.examYear != null || draft.type == 'Past Exam')
          'exam_year': draft.examYear ?? draft.chapter,
        'book_category': _bookCategory(draft.type),
        'source_type': 'upload',
        if (_remote.currentUserId != null) 'teacher_id': _remote.currentUserId!,
      },
      fileName: fileName,
      bytes: bytes,
    ));
    return _materialFromJson(_map(value['material']));
  }

  @override
  Future<LearningMaterial> saveMaterialLink(
    MaterialDraft draft, {
    required String url,
    String? id,
  }) async {
    final body = {
      'title': draft.title,
      'type': draft.type,
      'subject': draft.subject,
      'grade': draft.grade,
      'chapter': draft.chapter,
      if (draft.examYear != null || draft.type == 'Past Exam')
        'exam_year': draft.examYear ?? draft.chapter,
      'book_category': _bookCategory(draft.type),
      'source_type': 'link',
      'url': url,
    };
    final value = _map(id == null
        ? await _remote.post('/api/materials/link', body)
        : await _remote.put('/api/materials/$id', body));
    return _materialFromJson(_map(value['material']));
  }

  @override
  Future<void> deleteMaterial(String id) =>
      _remote.delete('/learning/materials/$id');

  @override
  Future<List<LearningQuestion>> loadQuestions({
    String? subject,
    String? grade,
    String? chapter,
    bool includeAnswerKey = false,
  }) async {
    final endpoint =
        includeAnswerKey ? '/learning/quiz-questions' : '/learning/questions';
    final key =
        'questions_${includeAnswerKey ? 'quiz_' : ''}${_filterKey(subject, grade, chapter, null)}';
    final value = await _cachedResponse(
      key,
      () => _remote.get(endpoint, query: {
        if (subject != null && subject.isNotEmpty) 'subject': subject,
        if (grade != null && grade.isNotEmpty) 'grade': grade,
        if (chapter != null && chapter.isNotEmpty) 'chapter': chapter,
      }),
    );
    return _list(value)
        .map((item) => _questionFromJson(_map(item)))
        .toList(growable: false);
  }

  @override
  Future<List<int>> loadPdfBytes(LearningMaterial material) async {
    final filePath = material.filePath;
    if (filePath == null || filePath.isEmpty) {
      throw StateError('This material has no downloadable PDF.');
    }
    final cached = await _cache.readPdf(filePath);
    if (cached != null) return cached;
    try {
      final url = await createPdfDownloadUrl(material.id);
      final bytes = await _remote.downloadFile(url);
      await _cache.writePdf(filePath, bytes);
      return bytes;
    } catch (error) {
      if (_isOffline(error)) {
        final fallback = await _cache.readPdf(filePath);
        if (fallback != null) return fallback;
      }
      rethrow;
    }
  }

  @override
  Future<LearningQuestion> saveQuestion(QuestionDraft draft,
      {String? id}) async {
    final body = {
      'subject': draft.subject,
      'grade': draft.grade,
      'chapter': draft.chapter,
      'prompt': draft.prompt,
      'options': draft.options,
      'correctIndex': draft.correctIndex,
      if (draft.explanation != null && draft.explanation!.isNotEmpty)
        'explanation': draft.explanation,
    };
    final value = id == null
        ? await _remote.post('/learning/questions', body)
        : await _remote.put('/learning/questions/$id', body);
    return _questionFromJson(_map(value));
  }

  @override
  Future<void> deleteQuestion(String id) =>
      _remote.delete('/learning/questions/$id');

  @override
  Future<List<LearningQuiz>> loadQuizzes({
    String? subject,
    int? grade,
    String examType = 'CHAPTER_QUIZ',
  }) async {
    final key =
        'learning_quizzes_${_filterKey(subject, grade?.toString(), examType, null)}';
    Object? response;
    try {
      response = await _remote.get('/learning/quizzes', query: {
        if (subject != null && subject.isNotEmpty) 'subject': subject,
        if (grade != null) 'grade': '$grade',
        'examType': examType,
      });
      await _cache.write(key, jsonEncode(response));
      await _mergeCachedQuizzes(_list(response).map(_map).toList());
    } catch (error) {
      if (!_isOffline(error)) rethrow;
      final raw = await _cache.read(key);
      if (raw != null) {
        response = jsonDecode(raw);
      } else {
        response = (await _readQuizModule())['quizzes'] ?? const [];
      }
    }

    final module = await _readQuizModule();
    final deleted =
        _stringList(module['deletedQuizIds'], 'deletedQuizIds').toSet();
    final local = _list(module['quizzes']).map((item) => _map(item)).toList();
    final byId = <String, Map<String, Object?>>{
      for (final item in _list(response)) ...{
        _requiredString(_map(item)['id'], 'id'): _map(item),
      },
      for (final item in local) _requiredString(item['id'], 'id'): item,
    };
    final cachedQuestions = _list(module['questions']).map(_map).toList();
    return byId.values
        .where((row) =>
            !deleted.contains(row['id']) &&
            (subject == null || row['subject'] == subject) &&
            (grade == null || _requiredInt(row['grade'], 'grade') == grade) &&
            (row['examType'] ?? 'CHAPTER_QUIZ') == examType)
        .map((row) {
          final quizId = _requiredString(row['id'], 'id');
          final questions = cachedQuestions
              .where((question) => question['quizId'] == quizId)
              .length;
          return questions == 0 && row['questionCount'] != null
              ? row
              : {...row, 'questionCount': questions};
        })
        .map(_learningQuizFromJson)
        .toList(growable: false);
  }

  @override
  Future<LearningQuiz> saveQuiz(LearningQuizDraft draft, {String? id}) async {
    final body = {
      'subject': draft.subject,
      'grade': draft.grade,
      'examType': draft.examType,
      if (draft.examYear != null) 'examYear': draft.examYear,
      'title': draft.title,
      'chapter': draft.chapter,
      'durationMinutes': draft.durationMinutes,
      'difficulty': draft.difficulty,
      'isPublished': draft.isPublished,
    };
    try {
      final value = _map(id == null
          ? await _remote.post('/learning/quizzes', body)
          : await _remote.put('/learning/quizzes/$id', body));
      final quiz = _learningQuizFromJson(value);
      await _upsertQuizModuleRecord('quizzes', _learningQuizToJson(quiz));
      return quiz;
    } catch (error) {
      if (!_isOffline(error)) rethrow;
      final module = await _readQuizModule();
      final currentRows = id == null
          ? <Map<String, Object?>>[]
          : _list(module['quizzes'])
              .map(_map)
              .where((row) => row['id'] == id)
              .toList();
      final current = currentRows.isEmpty ? null : currentRows.first;
      final quiz = LearningQuiz(
        id: id ?? 'offline-quiz-${DateTime.now().microsecondsSinceEpoch}',
        subject: draft.subject,
        grade: draft.grade,
        examType: draft.examType,
        examYear: draft.examYear,
        title: draft.title,
        chapter: draft.chapter,
        durationMinutes: draft.durationMinutes,
        difficulty: draft.difficulty,
        isPublished: draft.isPublished,
        createdAt: current == null
            ? DateTime.now().toUtc()
            : _date(current['createdAt'], 'createdAt'),
        questionCount:
            current == null ? 0 : _optionalInt(current['questionCount']) ?? 0,
      );
      await _upsertQuizModuleRecord('quizzes', _learningQuizToJson(quiz));
      return quiz;
    }
  }

  @override
  Future<void> deleteQuiz(String id) async {
    try {
      await _remote.delete('/learning/quizzes/$id');
    } catch (error) {
      if (!_isOffline(error)) rethrow;
      final raw = await _cache.read(_quizModuleKey);
      if (raw == null) rethrow;
    }
    final module = await _readQuizModule();
    final deleted = _stringList(module['deletedQuizIds'], 'deletedQuizIds')
        .toSet()
      ..add(id);
    module['deletedQuizIds'] = deleted.toList();
    module['quizzes'] = _list(module['quizzes'])
        .map(_map)
        .where((quiz) => quiz['id'] != id)
        .toList();
    module['questions'] = _list(module['questions'])
        .map(_map)
        .where((question) => question['quizId'] != id)
        .toList();
    await _writeQuizModule(module);
  }

  @override
  Future<List<LearningQuizQuestion>> loadQuizQuestions(
    String quizId, {
    bool includeAnswerKey = false,
  }) async {
    final module = await _readQuizModule();
    List<Map<String, Object?>> rows;
    try {
      final response =
          _map(await _remote.get('/learning/quizzes/$quizId/questions'));
      rows = _list(response['questions']).map(_map).toList();
      final current = _list(module['questions'])
          .map(_map)
          .where((question) => question['quizId'] != quizId)
          .toList();
      await _writeQuizModule({
        ...module,
        'questions': [...current, ...rows],
      });
      await _refreshCachedQuizQuestionCount(quizId);
    } catch (error) {
      if (!_isOffline(error)) rethrow;
      rows = _list(module['questions'])
          .map(_map)
          .where((question) => question['quizId'] == quizId)
          .toList();
      if (rows.isEmpty) rethrow;
    }
    return rows
        .map((row) => _learningQuizQuestionFromJson(
              includeAnswerKey
                  ? row
                  : {
                      ...row,
                      'correctIndex': null,
                      'correctAnswer': null,
                    },
            ))
        .toList(growable: false);
  }

  @override
  Future<LearningQuizQuestion> saveQuizQuestion(
    String quizId,
    LearningQuizQuestionDraft draft, {
    String? id,
  }) async {
    if (draft.options.length != 4 ||
        draft.correctIndex < 0 ||
        draft.correctIndex > 3 ||
        draft.prompt.trim().isEmpty ||
        draft.options.any((option) => option.trim().isEmpty)) {
      throw const FormatException('Please fill all required fields');
    }
    final body = {
      'questionText': draft.prompt,
      'options': draft.options,
      'correctAnswer': 'ABCD'[draft.correctIndex],
      if (draft.explanation != null) 'explanation': draft.explanation,
    };
    try {
      final value = _map(id == null
          ? await _remote.post('/learning/quizzes/$quizId/questions', body)
          : await _remote.put(
              '/learning/quizzes/$quizId/questions/$id',
              body,
            ));
      final question = _learningQuizQuestionFromJson(value);
      await _upsertQuizModuleRecord(
          'questions', _learningQuizQuestionToJson(question));
      await _refreshCachedQuizQuestionCount(quizId);
      return question;
    } catch (error) {
      if (!_isOffline(error)) rethrow;
      final question = LearningQuizQuestion(
        id: id ?? 'offline-question-${DateTime.now().microsecondsSinceEpoch}',
        quizId: quizId,
        prompt: draft.prompt,
        options: List.unmodifiable(draft.options),
        correctIndex: draft.correctIndex,
        explanation: draft.explanation,
      );
      await _upsertQuizModuleRecord(
          'questions', _learningQuizQuestionToJson(question));
      await _refreshCachedQuizQuestionCount(quizId);
      return question;
    }
  }

  @override
  Future<void> deleteQuizQuestion(String quizId, String questionId) async {
    try {
      await _remote.delete('/learning/quizzes/$quizId/questions/$questionId');
    } catch (error) {
      if (!_isOffline(error)) rethrow;
      final module = await _readQuizModule();
      if (!_list(module['questions']).map(_map).any((question) =>
          question['id'] == questionId && question['quizId'] == quizId)) {
        rethrow;
      }
    }
    final module = await _readQuizModule();
    final hadCachedQuizQuestions = _list(module['questions'])
        .map(_map)
        .any((question) => question['quizId'] == quizId);
    module['questions'] = _list(module['questions'])
        .map(_map)
        .where((question) => question['id'] != questionId)
        .toList();
    await _writeQuizModule(module);
    if (hadCachedQuizQuestions) {
      await _refreshCachedQuizQuestionCount(quizId);
    }
  }

  @override
  Future<LearningQuizResult> submitLearningQuiz(
    String quizId,
    List<LearningQuizAnswer> answers,
  ) async {
    try {
      final value = _map(await _remote.post(
        '/learning/quizzes/$quizId/submit',
        {
          'answers': answers
              .map((answer) => {
                    'questionId': answer.questionId,
                    'answer': answer.answerIndex == null
                        ? null
                        : 'ABCD'[answer.answerIndex!],
                  })
              .toList(),
        },
      ));
      final result = _learningQuizResultFromJson(value);
      final module = await _readQuizModule();
      final results = _list(module['results']).map(_map).toList()
        ..add(_learningQuizResultToJson(result));
      module['results'] = results;
      await _writeQuizModule(module);
      return result;
    } catch (error) {
      if (!_isOffline(error)) rethrow;
      final questions = await loadQuizQuestions(quizId, includeAnswerKey: true);
      final byId = {for (final question in questions) question.id: question};
      if (questions.isEmpty ||
          questions.any((question) => question.correctIndex == null) ||
          questions.length != answers.length ||
          answers.any((answer) => !byId.containsKey(answer.questionId))) {
        throw StateError(
            'Offline quiz data is incomplete. Connect once to download questions and answer keys.');
      }

      final review = answers.map((answer) {
        final question = byId[answer.questionId]!;
        return LearningQuizReviewItem(
          questionId: question.id,
          prompt: question.prompt,
          options: question.options,
          correctIndex: question.correctIndex!,
          answerIndex: answer.answerIndex,
          explanation: question.explanation,
        );
      }).toList(growable: false);
      final score =
          review.where((item) => item.answerIndex == item.correctIndex).length;
      final result = LearningQuizResult(
        id: 'offline-result-${DateTime.now().microsecondsSinceEpoch}',
        quizId: quizId,
        score: score,
        total: review.length,
        percentage: 100 * score / review.length,
        submittedAt: DateTime.now().toUtc(),
        review: review,
        isOffline: true,
      );
      final module = await _readQuizModule();
      final results = _list(module['results']).map(_map).toList()
        ..add(_learningQuizResultToJson(result));
      module['results'] = results;
      await _writeQuizModule(module);
      return result;
    }
  }

  @override
  Future<List<StudentExamPaper>> loadStudentExams({
    required String examMode,
    String? examYear,
  }) async {
    final response = await _remote.get(
      '/learning/student/exams',
      query: {
        'examMode': examMode,
        if (examYear != null) 'examYear': examYear,
      },
    );
    return _list(response).map((item) {
      final row = _map(item);
      return StudentExamPaper(
        id: _requiredString(row['id'], 'id'),
        title: _requiredString(row['title'], 'title'),
        titleAm: _optionalString(row['titleAm']),
        subject: _requiredString(row['subject'], 'subject'),
        examMode: _requiredString(row['examMode'], 'examMode'),
        examYear: _requiredString(row['examYear'], 'examYear'),
        durationMinutes:
            _requiredInt(row['durationMinutes'], 'durationMinutes'),
        questionCount: _requiredInt(row['questionCount'], 'questionCount'),
        isComprehensive: row['isComprehensive'] == true,
      );
    }).toList(growable: false);
  }

  @override
  Future<StudentExamSession> unlockStudentExam(
    String examId, {
    String? pin,
    bool ethicsCertified = false,
  }) async {
    final response = _map(await _remote.post(
      '/learning/student/exams/${Uri.encodeComponent(examId)}/unlock',
      {
        if (pin != null) 'pin': pin,
        'ethicsCertified': ethicsCertified,
      },
    ));
    final rawPaper = _map(response['paper']);
    return StudentExamSession(
      sessionToken: _requiredString(response['sessionToken'], 'sessionToken'),
      paper: StudentExamPaper(
        id: _requiredString(rawPaper['id'], 'id'),
        title: _requiredString(rawPaper['title'], 'title'),
        titleAm: _optionalString(rawPaper['titleAm']),
        subject: _requiredString(rawPaper['subject'], 'subject'),
        examMode: _requiredString(rawPaper['examMode'], 'examMode'),
        examYear: _requiredString(rawPaper['examYear'], 'examYear'),
        durationMinutes:
            _requiredInt(rawPaper['durationMinutes'], 'durationMinutes'),
        questionCount: _requiredInt(rawPaper['questionCount'], 'questionCount'),
        isComprehensive: rawPaper['isComprehensive'] == true,
      ),
      questions: _list(response['questions']).map((item) {
        final row = _map(item);
        return StudentExamQuestion(
          id: _requiredString(row['id'], 'id'),
          prompt: _requiredString(row['questionText'], 'questionText'),
          options: _stringList(row['options'], 'options'),
        );
      }).toList(growable: false),
    );
  }

  @override
  Future<LearningQuizResult> submitStudentExam(
    String examId,
    String sessionToken,
    List<LearningQuizAnswer> answers,
  ) async {
    final response = _map(await _remote.post(
      '/learning/student/exams/${Uri.encodeComponent(examId)}/submit',
      {
        'sessionToken': sessionToken,
        'answers': answers
            .map((answer) => {
                  'questionId': answer.questionId,
                  'answer': answer.answerIndex == null
                      ? null
                      : 'ABCD'[answer.answerIndex!],
                })
            .toList(growable: false),
      },
    ));
    final result = _learningQuizResultFromJson(response);
    final module = await _readQuizModule();
    module['results'] = [
      ..._list(module['results']).map(_map),
      _learningQuizResultToJson(result),
    ];
    await _writeQuizModule(module);
    return result;
  }

  @override
  Future<void> submitRegionalExam(
    String examId,
    String sessionToken,
    List<Map<String, Object?>> answers,
  ) async {
    final response = _map(await _remote.post(
      '/learning/student/exams/${Uri.encodeComponent(examId)}/submit',
      {
        'sessionToken': sessionToken,
        'answers': answers,
      },
    ));
    if (response['submitted'] != true || response['sealed'] != true) {
      throw StateError('The official exam submission could not be sealed.');
    }
  }

  @override
  Future<StudentRegionalResults> loadStudentRegionalResults() async =>
      _studentRegionalResults(
        _map(await _remote.get('/api/student/results')),
      );

  @override
  Future<StudentRegionalResults> loadParentRegionalResults(
    String studentId,
  ) async {
    final response = await _remote.get(
      '/api/parent/children/${Uri.encodeComponent(studentId)}/results',
    );
    return _studentRegionalResults(
      response is List ? {'publishedResults': response} : _map(response),
    );
  }

  @override
  Future<ExplanationResult> explainLearningQuizQuestion({
    required String questionId,
    required String resultId,
    required String studentChoice,
    bool offlineMode = false,
  }) =>
      _requestQuestionExplanation(
        questionId: questionId,
        studentChoice: studentChoice,
        body: {'resultId': resultId, 'studentChoice': studentChoice},
        offlineMode: offlineMode || resultId.startsWith('offline-'),
      );

  Future<ExplanationResult> _requestQuestionExplanation({
    required String questionId,
    required String studentChoice,
    required Map<String, Object?> body,
    required bool offlineMode,
  }) async {
    final cacheKey = _quizExplanationCacheKey(questionId, studentChoice);
    final cached = await _readCachedExplanation(cacheKey);
    if (cached != null) return cached;
    if (offlineMode) throw StateError('Check Internet Connection.');
    try {
      final value = _map(await _remote.post(
        '/student/questions/$questionId/explain',
        body,
      ));
      final result = ExplanationResult(
        explanation: _requiredString(value['explanation'], 'explanation'),
        source: _requiredString(value['source'], 'source'),
        modelUsed: _optionalString(value['modelUsed']),
        cached: value['cached'] == true,
        questionText: _optionalString(value['questionText']),
        correctAnswer: _optionalString(value['correctAnswer']),
        studentChoice: _optionalString(value['studentChoice']),
      );
      await _cache.write(
          cacheKey,
          jsonEncode({
            'explanation': result.explanation,
            'source': result.source,
            'modelUsed': result.modelUsed,
            'cached': true,
            'questionText': result.questionText,
            'correctAnswer': result.correctAnswer,
            'studentChoice': result.studentChoice,
          }));
      return result;
    } catch (error) {
      if (!_isOffline(error)) rethrow;
      final cached = await _readCachedExplanation(cacheKey);
      if (cached != null) return cached;
      throw StateError('Check Internet Connection.');
    }
  }

  String _quizExplanationCacheKey(String questionId, String studentChoice) =>
      'quiz_explanation_v2_${_remote.currentUserId ?? 'unknown'}_'
      '${Uri.encodeComponent(questionId)}_${Uri.encodeComponent(studentChoice)}';

  Future<ExplanationResult?> _readCachedExplanation(String key) async {
    final raw = await _cache.read(key);
    if (raw == null) return null;
    final value = _map(jsonDecode(raw));
    return ExplanationResult(
      explanation: _requiredString(value['explanation'], 'explanation'),
      source: 'cached',
      modelUsed: _optionalString(value['modelUsed']),
      cached: true,
      questionText: _optionalString(value['questionText']),
      correctAnswer: _optionalString(value['correctAnswer']),
      studentChoice: _optionalString(value['studentChoice']),
    );
  }

  @override
  Future<LearningResult> submitQuiz(QuizSubmission submission) async {
    final payload = _quizPayload(submission);
    try {
      final value =
          _map(await _remote.post('/learning/quiz-attempts', payload));
      return LearningResult(
        attempt: _attemptFromJson(_map(value['attempt'])),
        studyPlan: value['studyPlan'] == null
            ? null
            : _planFromJson(_map(value['studyPlan'])),
      );
    } catch (error) {
      if (!_isOffline(error)) rethrow;
      return _submitOffline(submission, payload);
    }
  }

  @override
  Future<List<QuizAttempt>> loadAttempts() async {
    await syncPendingWrites();
    final value = await _cachedResponse(
      'quiz_attempts_v1_${_remote.currentUserId ?? 'unknown'}',
      () => _remote.get('/learning/quiz-attempts'),
    );
    final remote =
        _list(value).map((item) => _attemptFromJson(_map(item))).toList();
    final local = await _readOfflineAttempts();
    return [...remote, ...local]..sort(
        (left, right) => right.completedAt.compareTo(left.completedAt),
      );
  }

  @override
  Future<List<LearningStudyPlan>> loadStudyPlans() async {
    await syncPendingWrites();
    final value = await _cachedResponse(
      'study_plans_v1_${_remote.currentUserId ?? 'unknown'}',
      () => _remote.get('/learning/study-plans'),
    );
    final remote =
        _list(value).map((item) => _planFromJson(_map(item))).toList();
    return [...remote, ...await _readOfflinePlans()];
  }

  @override
  Future<void> requestParentLink(String studentUsername) async {
    await _remote.post('/learning/parent/link-request', {
      'studentUsername': studentUsername,
    });
  }

  @override
  Future<ParentLearningDashboard> loadParentDashboard() async {
    final value = _map(await _remote.get('/learning/parent/children'));
    final children = _list(value['children']).map((item) {
      final row = _map(item);
      return ParentLinkedChild(
        studentId: _requiredString(row['studentId'], 'studentId'),
        username: _requiredString(row['username'], 'username'),
        fullName: _requiredString(row['fullName'], 'fullName'),
        school: _requiredString(row['school'], 'school'),
        gradeSection: _optionalString(row['gradeSection']),
        gender: _optionalString(row['gender']),
        atRiskCount: _requiredInt(row['atRiskCount'], 'atRiskCount'),
        overallAverage: _optionalNumber(row['overallAverage']),
        attemptsCount: _requiredInt(row['attemptsCount'], 'attemptsCount'),
      );
    }).toList(growable: false);
    final linkRequests = _list(value['linkRequests']).map((item) {
      final row = _map(item);
      return ParentLinkRequest(
        studentUsername:
            _requiredString(row['studentUsername'], 'studentUsername'),
        studentFullName:
            _requiredString(row['studentFullName'], 'studentFullName'),
        status: _requiredString(row['status'], 'status'),
        createdAt: _date(row['createdAt'], 'createdAt'),
      );
    }).toList(growable: false);
    final childData = <String, ParentChildLearningData>{};
    for (final child in children) {
      final details = _map(await _remote.get(
        '/learning/parent/children/${child.studentId}/progress',
      ));
      childData[child.studentId] = ParentChildLearningData(
        attempts: _list(details['attempts'])
            .map((item) => _attemptFromJson(_map(item)))
            .toList(growable: false),
        performance: _list(details['performance']).map((item) {
          final row = _map(item);
          return StudentChapterPerformance(
            subject: _requiredString(row['subject'], 'subject'),
            chapter: _requiredString(row['chapter'], 'chapter'),
            score: _requiredInt(row['score'], 'score'),
            percentage: _optionalNumber(row['percentage']) ?? 0,
            masteryLevel: _requiredString(row['masteryLevel'], 'masteryLevel'),
            attempts: _requiredInt(row['attempts'], 'attempts'),
            lastAttemptAt: _date(row['lastAttemptAt'], 'lastAttemptAt'),
            examType: _optionalString(row['examType']) ?? 'CHAPTER_QUIZ',
          );
        }).toList(growable: false),
        studyPlans: _list(details['studyPlans'])
            .map((item) => _planFromJson(_map(item)))
            .toList(growable: false),
        attachedResources: _list(details['attachedResources']).map((item) {
          final row = _map(item);
          return ParentStudyPlanResource(
            id: _requiredString(row['id'], 'id'),
            title: _requiredString(row['title'], 'title'),
            kind: _requiredString(row['kind'], 'kind'),
            subject: _requiredString(row['subject'], 'subject'),
            chapter: _requiredString(row['chapter'], 'chapter'),
          );
        }).toList(growable: false),
      );
    }
    return ParentLearningDashboard(
      children: children,
      linkRequests: linkRequests,
      childData: childData,
      atRiskThreshold:
          _requiredInt(value['atRiskThreshold'], 'atRiskThreshold'),
    );
  }

  @override
  Future<List<StudentPerformance>> loadTeacherPerformance() async =>
      _list(await _cachedResponse(
        'teacher_students_v1_${_remote.currentUserId ?? 'unknown'}',
        () => _remote.get('/learning/teacher/students'),
      ))
          .map((item) {
        final row = _map(item);
        return StudentPerformance(
          studentUserId: _requiredString(row['studentUserId'], 'studentUserId'),
          username: _requiredString(row['username'], 'username'),
          fullName: _requiredString(row['fullName'], 'fullName'),
          gradeSection: _optionalString(row['gradeSection']),
          averageScore: _optionalNumber(row['averageScore']),
          atRisk: row['atRisk'] == true,
          school: _optionalString(row['school']) ?? '',
          gender: _optionalString(row['gender']),
          attemptsCount: _optionalInt(row['attemptsCount']) ?? 0,
        );
      }).toList(growable: false);

  @override
  Future<List<TeacherStudyPlanQueueItem>> loadTeacherStudyPlanQueue() async =>
      _list(await _cachedResponse(
        'teacher_study_plan_queue_v1_${_remote.currentUserId ?? 'unknown'}',
        () => _remote.get('/learning/teacher/study-plan-queue'),
      ))
          .map((item) {
        final row = _map(item);
        return TeacherStudyPlanQueueItem(
          studentUserId: _requiredString(row['studentUserId'], 'studentUserId'),
          username: _requiredString(row['username'], 'username'),
          fullName: _requiredString(row['fullName'], 'fullName'),
          gradeSection: _requiredString(row['gradeSection'], 'gradeSection'),
          grade: _requiredInt(row['grade'], 'grade'),
          subject: _requiredString(row['subject'], 'subject'),
          assessment: _requiredString(row['assessment'], 'assessment'),
          examType: _requiredString(row['examType'], 'examType'),
          score: _requiredInt(row['score'], 'score'),
          total: _requiredInt(row['total'], 'total'),
          percentage: _optionalNumber(row['percentage']) ?? 0,
          weakChapter: _requiredString(row['weakChapter'], 'weakChapter'),
          studyPlanExists: row['studyPlanExists'] == true,
        );
      }).toList(growable: false);

  @override
  Future<TeacherContributionSummary> loadTeacherContributionSummary() async {
    final response = _map(await _cachedResponse(
      'teacher_contribution_summary_v1_${_remote.currentUserId ?? 'unknown'}',
      () => _remote.get('/learning/teacher/contribution-summary'),
    ));
    return TeacherContributionSummary(
      books: _requiredInt(response['books'], 'books'),
      quizzes: _requiredInt(response['quizzes'], 'quizzes'),
      pastExams: _requiredInt(response['pastExams'], 'pastExams'),
      videos: _requiredInt(response['videos'], 'videos'),
      studyPlans: _requiredInt(response['studyPlans'], 'studyPlans'),
    );
  }

  @override
  Future<TeacherAnalyticsReport> loadTeacherAnalytics({
    String? subject,
    int? grade,
    String? assessmentType,
  }) async {
    final parameters = <String, String>{
      if (subject != null) 'subject': subject,
      if (grade != null) 'grade': '$grade',
      if (assessmentType != null) 'assessmentType': assessmentType,
    };
    final query =
        parameters.isEmpty ? '' : '?${Uri(queryParameters: parameters).query}';
    final key = [
      'teacher_analytics_v1',
      _remote.currentUserId ?? 'unknown',
      subject ?? 'all',
      grade?.toString() ?? 'all',
      assessmentType ?? 'all',
    ].map((part) => Uri.encodeComponent(part)).join('_');
    final value = _map(await _cachedResponse(
      key,
      () => _remote.get('/learning/teacher/analytics$query'),
    ));
    final distribution = _map(value['masteryDistribution']);
    TeacherAnalyticsMasteryBucket bucket(String key) {
      final row = _map(distribution[key]);
      return TeacherAnalyticsMasteryBucket(
        count: _requiredInt(row['count'], '$key.count'),
        percentage: _optionalNumber(row['percentage']) ?? 0,
      );
    }

    return TeacherAnalyticsReport(
      classAverage: _optionalNumber(value['classAverage']),
      totalAttempts: _requiredInt(value['totalAttempts'], 'totalAttempts'),
      topPerformers: _list(value['topPerformers']).map((item) {
        final row = _map(item);
        return TeacherAnalyticsTopPerformer(
          studentUserId: _requiredString(row['studentUserId'], 'studentUserId'),
          username: _requiredString(row['username'], 'username'),
          fullName: _requiredString(row['fullName'], 'fullName'),
          gradeSection: _requiredString(row['gradeSection'], 'gradeSection'),
          averageScore: _optionalNumber(row['averageScore']) ?? 0,
          attemptsCount: _requiredInt(row['attemptsCount'], 'attemptsCount'),
        );
      }).toList(growable: false),
      atRiskStudents: _list(value['atRiskStudents']).map((item) {
        final row = _map(item);
        return TeacherAnalyticsAtRiskStudent(
          studentUserId: _requiredString(row['studentUserId'], 'studentUserId'),
          username: _requiredString(row['username'], 'username'),
          fullName: _requiredString(row['fullName'], 'fullName'),
          gradeSection: _requiredString(row['gradeSection'], 'gradeSection'),
          subject: _requiredString(row['subject'], 'subject'),
          assessment: _requiredString(row['assessment'], 'assessment'),
          examType: _requiredString(row['examType'], 'examType'),
          score: _requiredInt(row['score'], 'score'),
          total: _requiredInt(row['total'], 'total'),
          percentage: _optionalNumber(row['percentage']) ?? 0,
          weakChapter: _requiredString(row['weakChapter'], 'weakChapter'),
          studyPlanExists: row['studyPlanExists'] == true,
        );
      }).toList(growable: false),
      excellent: bucket('excellent'),
      good: bucket('good'),
      atRisk: bucket('atRisk'),
      chapterBreakdown: _list(value['chapterBreakdown']).map((item) {
        final row = _map(item);
        return TeacherAnalyticsChapter(
          subject: _requiredString(row['subject'], 'subject'),
          chapter: _requiredString(row['chapter'], 'chapter'),
          averagePercentage: _optionalNumber(row['averagePercentage']) ?? 0,
          attempts: _requiredInt(row['attempts'], 'attempts'),
        );
      }).toList(growable: false),
    );
  }

  @override
  Future<TeacherStudentDetail> loadTeacherStudentPerformance(
    String studentUserId,
  ) async {
    final value = _map(await _cachedResponse(
      _teacherStudentDetailKey(studentUserId),
      () =>
          _remote.get('/learning/teacher/students/$studentUserId/performance'),
    ));
    final student = _map(value['student']);
    return TeacherStudentDetail(
      student: StudentPerformance(
        studentUserId:
            _requiredString(student['studentUserId'], 'studentUserId'),
        username: _requiredString(student['username'], 'username'),
        fullName: _requiredString(student['fullName'], 'fullName'),
        gradeSection: _optionalString(student['gradeSection']),
        averageScore: _optionalNumber(student['averageScore']),
        atRisk: student['atRisk'] == true,
        school: _optionalString(student['school']) ?? '',
        gender: _optionalString(student['gender']),
        attemptsCount: _optionalInt(student['attemptsCount']) ?? 0,
      ),
      attempts: _list(value['attempts'])
          .map((item) => _attemptFromJson(_map(item)))
          .toList(growable: false),
      performance: _list(value['performance']).map((item) {
        final row = _map(item);
        return StudentChapterPerformance(
          subject: _requiredString(row['subject'], 'subject'),
          chapter: _requiredString(row['chapter'], 'chapter'),
          score: _requiredInt(row['score'], 'score'),
          percentage: _optionalNumber(row['percentage']) ?? 0,
          masteryLevel: _requiredString(row['masteryLevel'], 'masteryLevel'),
          attempts: _requiredInt(row['attempts'], 'attempts'),
          lastAttemptAt: _date(row['lastAttemptAt'], 'lastAttemptAt'),
          examType: _optionalString(row['examType']) ?? 'CHAPTER_QUIZ',
        );
      }).toList(growable: false),
      studyPlans: _list(value['studyPlans'])
          .map((item) => _planFromJson(_map(item)))
          .toList(growable: false),
    );
  }

  @override
  Future<LearningStudyPlan> assignStudyPlan({
    required String studentUserId,
    required String subject,
    required int durationDays,
    required List<String> weakChapters,
    int? grade,
    String? weakTopic,
    List<StudyPlanDay> roadmapContent = const [],
    List<String> attachedMaterialIds = const [],
    List<String> attachedVideoIds = const [],
    List<String> attachedQuizIds = const [],
    String guidance = '',
    double? triggerScore,
    String? triggerAssessment,
  }) async {
    final value = await _remote.post('/learning/study-plans', {
      'studentUserId': studentUserId,
      'subject': subject,
      'durationDays': durationDays,
      'weakChapters': weakChapters,
      if (grade != null) 'grade': grade,
      if (weakTopic != null) 'weakTopic': weakTopic,
      if (roadmapContent.isNotEmpty)
        'roadmapContent': roadmapContent.map(_studyPlanDayToJson).toList(),
      'attachedMaterialIds': attachedMaterialIds,
      'attachedVideoIds': attachedVideoIds,
      'attachedQuizIds': attachedQuizIds,
      'guidance': guidance,
      if (triggerScore != null) 'triggerScore': triggerScore,
      if (triggerAssessment != null) 'triggerAssessment': triggerAssessment,
    });
    await _cache.delete(_studyPlansCacheKey);
    await _cache.delete(_teacherStudentDetailKey(studentUserId));
    return _planFromJson(_map(value));
  }

  @override
  Future<LearningStudyPlan> updateStudyPlan({
    required String id,
    required String studentUserId,
    required String subject,
    required int durationDays,
    required List<String> weakChapters,
    required int grade,
    required String weakTopic,
    required List<StudyPlanDay> roadmapContent,
    required List<String> attachedMaterialIds,
    required List<String> attachedVideoIds,
    required List<String> attachedQuizIds,
    String guidance = '',
    double? triggerScore,
    String? triggerAssessment,
  }) async {
    final value = await _remote.put('/learning/study-plans/$id', {
      'studentUserId': studentUserId,
      'subject': subject,
      'durationDays': durationDays,
      'weakChapters': weakChapters,
      'grade': grade,
      'weakTopic': weakTopic,
      'roadmapContent': roadmapContent.map(_studyPlanDayToJson).toList(),
      'attachedMaterialIds': attachedMaterialIds,
      'attachedVideoIds': attachedVideoIds,
      'attachedQuizIds': attachedQuizIds,
      'guidance': guidance,
      if (triggerScore != null) 'triggerScore': triggerScore,
      if (triggerAssessment != null) 'triggerAssessment': triggerAssessment,
    });
    await _cache.delete(_studyPlansCacheKey);
    await _cache.delete(_teacherStudentDetailKey(studentUserId));
    return _planFromJson(_map(value));
  }

  @override
  Future<void> deleteStudyPlan(String id) async {
    await _remote.delete('/learning/study-plans/$id');
    await _cache.delete(_studyPlansCacheKey);
  }

  @override
  Future<LearningStudyPlan> updateStudyPlanProgress({
    required String id,
    required List<int> completedDays,
  }) async {
    final value = await _remote.patch('/learning/study-plans/$id/progress', {
      'completedDays': completedDays,
    });
    await _cache.delete(_studyPlansCacheKey);
    return _planFromJson(_map(value));
  }

  String get _studyPlansCacheKey =>
      'study_plans_v1_${_remote.currentUserId ?? 'unknown'}';

  String _teacherStudentDetailKey(String studentUserId) =>
      'teacher_student_detail_v1_${_remote.currentUserId ?? 'unknown'}_$studentUserId';

  @override
  Future<ExplanationResult> explainQuestion({
    required String questionId,
    required String attemptId,
    required String studentChoice,
    bool offlineMode = false,
  }) =>
      _requestQuestionExplanation(
        questionId: questionId,
        studentChoice: studentChoice,
        body: {'attemptId': attemptId, 'studentChoice': studentChoice},
        offlineMode: offlineMode || attemptId.startsWith('offline-'),
      );

  @override
  Future<SignedMaterialUpload> createPdfUpload({
    required String fileName,
    required String contentType,
  }) async {
    if (materialFileMimeType(fileName) != contentType) {
      throw const FormatException('Unsupported Format');
    }
    final value = _map(await _remote.post('/learning/materials/upload-url', {
      'fileName': fileName,
      'contentType': contentType,
    }));
    return SignedMaterialUpload(
      path: _requiredString(value['path'], 'path'),
      signedUrl: _requiredString(value['signedUrl'], 'signedUrl'),
      token: _requiredString(value['token'], 'token'),
    );
  }

  @override
  Future<void> uploadPdf({
    required SignedMaterialUpload upload,
    required List<int> bytes,
    String contentType = 'application/pdf',
  }) {
    if (!materialFileMimeTypes.values.contains(contentType)) {
      throw const FormatException('Unsupported Format');
    }
    return _remote.uploadSignedFile(
      signedUrl: upload.signedUrl,
      bytes: bytes,
      contentType: contentType,
    );
  }

  @override
  Future<String> createPdfDownloadUrl(String materialId) async {
    final value =
        _map(await _remote.get('/learning/materials/$materialId/download'));
    return _requiredString(value['url'], 'url');
  }

  @override
  Future<void> refresh() async {
    await syncPendingWrites();
    await Future.wait<Object>([
      loadMaterials(),
      loadQuestions(),
    ]);
  }

  @override
  Future<void> syncPendingWrites() {
    final activeSync = _syncFuture;
    if (activeSync != null) return activeSync;
    final sync = _syncPendingWrites();
    _syncFuture = sync;
    return sync.whenComplete(() {
      _syncFuture = null;
    });
  }

  Future<void> _syncPendingWrites() async {
    final raw = await _cache.read(_quizQueueKey);
    if (raw == null) {
      await _syncPendingVideos();
      await _syncPendingStudentBookProgress();
      return;
    }
    final queueValue = jsonDecode(raw);
    final queue = _list(queueValue).map(_map).toList(growable: true);
    if (queue.isEmpty) {
      await _syncPendingVideos();
      await _syncPendingStudentBookProgress();
      return;
    }

    var index = 0;
    while (index < queue.length) {
      final item = queue[index];
      if (item['ownerUid'] != _remote.currentUserId) {
        index++;
        continue;
      }
      try {
        await _remote.post(
          '/learning/quiz-attempts',
          _map(item['payload']),
        );
        queue.removeAt(index);
        if (queue.isEmpty) {
          await _cache.delete(_quizQueueKey);
        } else {
          await _cache.write(_quizQueueKey, jsonEncode(queue));
        }
        final attemptId =
            _requiredString(item['localAttemptId'], 'localAttemptId');
        final planId = _optionalString(item['localPlanId']);
        final attempts = await _readOfflineAttempts();
        await _writeOfflineAttempts(
          attempts.where((attempt) => attempt.id != attemptId).toList(),
        );
        if (planId != null) {
          final plans = await _readOfflinePlans();
          await _writeOfflinePlans(
            plans.where((plan) => plan.id != planId).toList(),
          );
        }
      } catch (error) {
        if (_isOffline(error)) {
          break;
        } else {
          await _cache.write(_quizQueueKey, jsonEncode(queue));
          rethrow;
        }
      }
      await _syncPendingVideos();
    }
    await _syncPendingStudentBookProgress();
  }

  Future<void> _syncPendingStudentBookProgress() async {
    final queue = await _readStudentBookProgressQueue();
    var index = 0;
    while (index < queue.length) {
      final item = queue[index];
      if (item['ownerUid'] != _remote.currentUserId) {
        index++;
        continue;
      }
      final materialId = _requiredString(item['materialId'], 'materialId');
      try {
        await _remote.put(
          '/student/materials/${Uri.encodeComponent(materialId)}/progress',
          {
            'lastChapterIndex':
                _requiredInt(item['lastChapterIndex'], 'lastChapterIndex'),
            'progressPercent': _optionalNumber(item['progressPercent']) ??
                (throw const FormatException(
                    'Invalid queued reading progress.')),
          },
        );
        queue.removeAt(index);
        await _writeStudentBookProgressQueue(queue);
      } catch (error) {
        if (_isOffline(error)) return;
        rethrow;
      }
    }
  }

  Future<List<Map<String, Object?>>> _readStudentBookProgressQueue() async {
    final raw = await _cache.read(_studentBookQueueKey);
    if (raw == null) return [];
    return _list(jsonDecode(raw)).map(_map).toList(growable: true);
  }

  Future<void> _writeStudentBookProgressQueue(
    List<Map<String, Object?>> queue,
  ) async {
    if (queue.isEmpty) {
      await _cache.delete(_studentBookQueueKey);
    } else {
      await _cache.write(_studentBookQueueKey, jsonEncode(queue));
    }
  }

  Future<List<String>> _readOfflineBookIndex() async {
    final raw = await _cache.read(_offlineBookIndexKey);
    if (raw == null) return [];
    return _stringList(jsonDecode(raw), 'offlineBookIndex');
  }

  Future<void> _writeOfflineBookIndex(List<String> ids) async {
    await _cache.write(_offlineBookIndexKey, jsonEncode(ids));
  }

  String _studentBookCacheKey(String id) =>
      'offline_student_book_v1_${_remote.currentUserId ?? 'unknown'}_$id';

  Future<Map<String, Object?>> _readQuizModule() async {
    final raw = await _cache.read(_quizModuleKey);
    if (raw == null) {
      return {
        'quizzes': <Object?>[],
        'questions': <Object?>[],
        'results': <Object?>[],
        'deletedQuizIds': <String>[],
      };
    }
    final module = _map(jsonDecode(raw));
    module.putIfAbsent('quizzes', () => <Object?>[]);
    module.putIfAbsent('questions', () => <Object?>[]);
    module.putIfAbsent('results', () => <Object?>[]);
    module.putIfAbsent('deletedQuizIds', () => <String>[]);
    return module;
  }

  Future<Map<String, Object?>> _readVideoModule() async {
    final raw = await _cache.read(_videoModuleKey);
    if (raw == null) {
      return {
        'videos': <Object?>[],
        'deletedVideoIds': <String>[],
      };
    }
    final module = _map(jsonDecode(raw));
    module.putIfAbsent('videos', () => <Object?>[]);
    module.putIfAbsent('deletedVideoIds', () => <String>[]);
    return module;
  }

  Future<void> _writeVideoModule(Map<String, Object?> module) =>
      _cache.write(_videoModuleKey, jsonEncode(module));

  Future<void> _upsertLearningVideo(LearningVideo video) async {
    final module = await _readVideoModule();
    final rows = _list(module['videos']).map(_map).toList();
    rows.removeWhere((row) => row['id'] == video.id);
    rows.add(_learningVideoToJson(video));
    final deleted = _stringList(module['deletedVideoIds'], 'deletedVideoIds')
        .where((id) => id != video.id)
        .toList();
    await _writeVideoModule({
      ...module,
      'videos': rows,
      'deletedVideoIds': deleted,
    });
  }

  Future<void> _syncPendingVideos() async {
    final module = await _readVideoModule();
    final videos = _list(module['videos']).map(_map).toList();
    final deletedIds =
        _stringList(module['deletedVideoIds'], 'deletedVideoIds').toList();
    for (final id in deletedIds.toList()) {
      if (id.startsWith('offline-video-')) {
        deletedIds.remove(id);
        continue;
      }
      try {
        await _remote.delete('/learning/videos/$id');
        deletedIds.remove(id);
      } catch (error) {
        if (error is AdminRemoteException && error.code == 'VIDEO_NOT_FOUND') {
          deletedIds.remove(id);
          continue;
        }
        if (_isOffline(error)) break;
        rethrow;
      }
    }
    final pendingVideos =
        videos.where((row) => row['pending'] == true).toList();
    for (final row in pendingVideos) {
      final id = _requiredString(row['id'], 'id');
      try {
        final response = _map(id.startsWith('offline-video-')
            ? await _remote.post(
                '/learning/videos', _learningVideoDraftFromJson(row))
            : await _remote.put(
                '/learning/videos/$id',
                _learningVideoDraftFromJson(row),
              ));
        final saved = _learningVideoFromJson(response);
        videos
          ..removeWhere((item) => item['id'] == id || item['id'] == saved.id)
          ..add(_learningVideoToJson(saved));
      } catch (error) {
        if (_isOffline(error)) break;
        rethrow;
      }
    }
    await _writeVideoModule({
      ...module,
      'videos': videos,
      'deletedVideoIds': deletedIds,
    });
  }

  Future<void> _writeQuizModule(Map<String, Object?> module) =>
      _cache.write(_quizModuleKey, jsonEncode(module));

  Future<void> _mergeCachedQuizzes(List<Map<String, Object?>> incoming) async {
    final module = await _readQuizModule();
    final merged = <String, Map<String, Object?>>{
      for (final item in _list(module['quizzes']).map(_map))
        _requiredString(item['id'], 'id'): item,
      for (final item in incoming) _requiredString(item['id'], 'id'): item,
    };
    module['quizzes'] = merged.values.toList(growable: false);
    await _writeQuizModule(module);
  }

  Future<void> _upsertQuizModuleRecord(
    String collection,
    Map<String, Object?> record,
  ) async {
    final module = await _readQuizModule();
    final records = _list(module[collection]).map(_map).toList();
    final index = records.indexWhere((item) => item['id'] == record['id']);
    if (index < 0) {
      records.add(record);
    } else {
      records[index] = record;
    }
    module[collection] = records;
    await _writeQuizModule(module);
  }

  Future<void> _refreshCachedQuizQuestionCount(String quizId) async {
    final module = await _readQuizModule();
    final count = _list(module['questions'])
        .map(_map)
        .where((question) => question['quizId'] == quizId)
        .length;
    final quizzes = _list(module['quizzes']).map(_map).map((quiz) {
      if (quiz['id'] != quizId) return quiz;
      return {
        ...quiz,
        'questionCount': count,
        if (count == 0) 'isPublished': false,
      };
    }).toList(growable: false);
    module['quizzes'] = quizzes;
    await _writeQuizModule(module);
  }

  Future<Object?> _cachedResponse(
    String key,
    Future<Object?> Function() load,
  ) async {
    try {
      final value = await load();
      await _cache.write(key, jsonEncode(value));
      return value;
    } catch (error) {
      if (!_isOffline(error)) rethrow;
      final raw = await _cache.read(key);
      if (raw == null) rethrow;
      return jsonDecode(raw);
    }
  }

  bool _isOffline(Object error) {
    if (error is AdminRemoteException) {
      return error.code == 'network_error' ||
          error.code == 'LEARNING_DATABASE_UNAVAILABLE';
    }
    return error is http.ClientException ||
        error is SocketException ||
        error is TimeoutException;
  }

  String _filterKey(
    String? subject,
    String? grade,
    String? chapter,
    String? type,
  ) =>
      [
        subject ?? '',
        grade ?? '',
        chapter ?? '',
        type ?? '',
      ].map(Uri.encodeComponent).join('|');

  Map<String, Object?> _quizPayload(QuizSubmission submission) => {
        'subject': submission.subject,
        'assessment': submission.assessment,
        'answers': submission.answers
            .map((answer) => {
                  'questionId': answer.questionId,
                  'answerIndex': answer.answerIndex,
                })
            .toList(growable: false),
      };

  Future<LearningResult> _submitOffline(
    QuizSubmission submission,
    Map<String, Object?> payload,
  ) async {
    if (submission.answers.isEmpty) {
      throw StateError('A quiz must contain at least one answered question.');
    }
    final questions = await loadQuestions(
      subject: submission.subject,
      includeAnswerKey: true,
    );
    final byId = {for (final question in questions) question.id: question};
    final review = <QuizReviewItem>[];
    for (final answer in submission.answers) {
      final question = byId[answer.questionId];
      final correctIndex = question?.correctIndex;
      if (question == null || correctIndex == null) {
        throw StateError(
          'Offline quiz data is incomplete. Connect once to download the answer key.',
        );
      }
      review.add(
        QuizReviewItem(
          questionId: question.id,
          subject: question.subject,
          chapter: question.chapter,
          prompt: question.prompt,
          options: question.options,
          correctIndex: correctIndex,
          answerIndex: answer.answerIndex,
          explanation: question.explanation,
        ),
      );
    }
    final score =
        review.where((item) => item.answerIndex == item.correctIndex).length;
    final now = DateTime.now().toUtc();
    final attemptId = 'offline-${now.microsecondsSinceEpoch}';
    final percentage = (score * 100 / review.length).round();
    final attempt = QuizAttempt(
      id: attemptId,
      studentUserId: 'offline',
      subject: submission.subject,
      assessment: submission.assessment,
      score: score,
      total: review.length,
      percentage: percentage,
      answers: submission.answers,
      review: review,
      completedAt: now,
    );

    LearningStudyPlan? plan;
    final threshold = await loadAtRiskThreshold();
    if (percentage < threshold) {
      final chapters = review
          .where((item) => item.answerIndex != item.correctIndex)
          .map((item) => item.chapter)
          .toSet()
          .toList();
      if (chapters.isNotEmpty) {
        plan = _offlinePlan(
          id: 'offline-plan-$attemptId',
          studentUserId: 'offline',
          subject: submission.subject,
          chapters: chapters,
          now: now,
        );
      }
    }

    final rawQueue = await _cache.read(_quizQueueKey);
    final queue = rawQueue == null
        ? <Map<String, Object?>>[]
        : _list(jsonDecode(rawQueue)).map(_map).toList();
    queue.add({
      'localAttemptId': attemptId,
      'localPlanId': plan?.id,
      'ownerUid': _remote.currentUserId,
      'payload': payload,
    });
    await _cache.write(_quizQueueKey, jsonEncode(queue));
    if (plan != null) {
      final plans = await _readOfflinePlans();
      plans.add(plan);
      await _writeOfflinePlans(plans);
    }
    final attempts = await _readOfflineAttempts();
    attempts.add(attempt);
    await _writeOfflineAttempts(attempts);
    return LearningResult(attempt: attempt, studyPlan: plan);
  }

  LearningStudyPlan _offlinePlan({
    required String id,
    required String studentUserId,
    required String subject,
    required List<String> chapters,
    required DateTime now,
  }) =>
      LearningStudyPlan(
        id: id,
        studentUserId: studentUserId,
        subject: subject,
        durationDays: 3,
        weakChapters: chapters,
        days: List.generate(
          3,
          (index) => StudyPlanDay(
            day: index + 1,
            chapter: chapters[index % chapters.length],
            tasks: const [
              'Review chapter notes and key examples',
              'Practice five questions and explain missed answers',
            ],
          ),
        ),
        createdAt: now,
      );

  Future<List<QuizAttempt>> _readOfflineAttempts() async {
    final raw = await _cache.read(_offlineAttemptsKey);
    if (raw == null) return [];
    return _list(jsonDecode(raw))
        .map((item) => _attemptFromJson(_map(item)))
        .toList();
  }

  Future<void> _writeOfflineAttempts(List<QuizAttempt> attempts) async {
    await _cache.write(
      _offlineAttemptsKey,
      jsonEncode(attempts.map(_attemptToJson).toList()),
    );
  }

  Future<List<LearningStudyPlan>> _readOfflinePlans() async {
    final raw = await _cache.read(_offlinePlansKey);
    if (raw == null) return [];
    return _list(jsonDecode(raw))
        .map((item) => _planFromJson(_map(item)))
        .toList();
  }

  Future<void> _writeOfflinePlans(List<LearningStudyPlan> plans) async {
    await _cache.write(
      _offlinePlansKey,
      jsonEncode(plans.map(_planToJson).toList()),
    );
  }
}

Map<String, Object?> _attemptToJson(QuizAttempt attempt) => {
      'id': attempt.id,
      'studentUserId': attempt.studentUserId,
      'subject': attempt.subject,
      'assessment': attempt.assessment,
      'score': attempt.score,
      'total': attempt.total,
      'percentage': attempt.percentage,
      'answers': attempt.answers
          .map((answer) => {
                'questionId': answer.questionId,
                'answerIndex': answer.answerIndex,
              })
          .toList(growable: false),
      'review': attempt.review
          .map((item) => {
                'questionId': item.questionId,
                'subject': item.subject,
                'chapter': item.chapter,
                'prompt': item.prompt,
                'options': item.options,
                'correctIndex': item.correctIndex,
                'answerIndex': item.answerIndex,
                'explanation': item.explanation,
              })
          .toList(growable: false),
      'completedAt': attempt.completedAt.toIso8601String(),
      'quizId': attempt.quizId,
      'chapter': attempt.chapter,
      'examType': attempt.examType,
      'examYear': attempt.examYear,
      'grade': attempt.grade,
    };

Map<String, Object?> _planToJson(LearningStudyPlan plan) => {
      'id': plan.id,
      'studentUserId': plan.studentUserId,
      'subject': plan.subject,
      'durationDays': plan.durationDays,
      'weakChapters': plan.weakChapters,
      'grade': plan.grade,
      'weakTopic': plan.weakTopic,
      'roadmapContent': plan.days.map(_studyPlanDayToJson).toList(),
      'days': plan.days.map(_studyPlanDayToJson).toList(),
      'attachedMaterialIds': plan.attachedMaterialIds,
      'attachedVideoIds': plan.attachedVideoIds,
      'attachedQuizIds': plan.attachedQuizIds,
      'completedDays': plan.completedDays,
      'teacherId': plan.teacherId,
      'assignedBy': plan.assignedBy,
      'guidance': plan.guidance,
      'triggerScore': plan.triggerScore,
      'triggerAssessment': plan.triggerAssessment,
      'createdAt': plan.createdAt.toIso8601String(),
    };

LearningMaterial _materialFromJson(Map<String, Object?> row) =>
    LearningMaterial(
      id: _requiredString(row['id'], 'id'),
      title: _requiredString(row['title'], 'title'),
      type: _requiredString(row['type'], 'type'),
      subject: _requiredString(row['subject'], 'subject'),
      grade: _requiredString(row['grade'], 'grade'),
      chapter: _requiredString(row['chapter'], 'chapter'),
      examYear: _optionalString(row['examYear']),
      content: _optionalString(row['content']),
      filePath: _optionalString(row['filePath']),
      fileUrl: _optionalString(row['fileUrl']),
      fileName: _optionalString(row['fileName']),
      fileSize: _optionalInt(row['fileSize']),
      mimeType: _optionalString(row['mimeType']),
      bookCategory: _optionalString(row['bookCategory']),
      sourceType: _optionalString(row['sourceType']),
      videoUrl: _optionalString(row['videoUrl']),
      createdBy: _requiredString(row['createdBy'], 'createdBy'),
      createdAt: _date(row['createdAt'], 'createdAt'),
      updatedAt: _date(row['updatedAt'], 'updatedAt'),
      materialId: _optionalString(row['materialId']),
      chapterId: _optionalString(row['chapterId']),
      gradeLevel: _optionalInt(row['gradeLevel']),
      authorOrSource: _optionalString(row['authorOrSource']),
      materialType: _optionalString(row['materialType']),
      fileFormat: _optionalString(row['fileFormat']),
      contentJson: row['contentJson'] == null ? null : _map(row['contentJson']),
      fileSizeLabel: _optionalString(row['fileSizeLabel']),
      isPublished: row['isPublished'] != false,
      progressPercent: _optionalNumber(row['progressPercent']) ?? 0,
      lastChapterIndex: _optionalInt(row['lastChapterIndex']) ?? 0,
      isCompleted: row['isCompleted'] == true,
      lastReadAt: _optionalString(row['lastReadAt']) == null
          ? null
          : DateTime.tryParse(_optionalString(row['lastReadAt'])!),
    );

Map<String, Object?> _materialToJson(LearningMaterial material) => {
      'id': material.id,
      'materialId': material.materialId,
      'title': material.title,
      'type': material.type,
      'subject': material.subject,
      'grade': material.grade,
      'chapter': material.chapter,
      'examYear': material.examYear,
      'content': material.content,
      'filePath': material.filePath,
      'fileUrl': material.fileUrl,
      'fileName': material.fileName,
      'fileSize': material.fileSize,
      'mimeType': material.mimeType,
      'bookCategory': material.bookCategory,
      'sourceType': material.sourceType,
      'videoUrl': material.videoUrl,
      'createdBy': material.createdBy,
      'createdAt': material.createdAt.toIso8601String(),
      'updatedAt': material.updatedAt.toIso8601String(),
      'chapterId': material.chapterId,
      'gradeLevel': material.gradeLevel,
      'authorOrSource': material.authorOrSource,
      'materialType': material.materialType,
      'fileFormat': material.fileFormat,
      'contentJson': material.contentJson,
      'fileSizeLabel': material.fileSizeLabel,
      'isPublished': material.isPublished,
      'progressPercent': material.progressPercent,
      'lastChapterIndex': material.lastChapterIndex,
      'isCompleted': material.isCompleted,
      'lastReadAt': material.lastReadAt?.toIso8601String(),
    };

LearningMaterial _materialWithProgress(
  LearningMaterial material,
  int lastChapterIndex,
  double progressPercent,
) =>
    LearningMaterial(
      id: material.id,
      title: material.title,
      type: material.type,
      subject: material.subject,
      grade: material.grade,
      chapter: material.chapter,
      examYear: material.examYear,
      content: material.content,
      filePath: material.filePath,
      fileUrl: material.fileUrl,
      fileName: material.fileName,
      fileSize: material.fileSize,
      mimeType: material.mimeType,
      bookCategory: material.bookCategory,
      sourceType: material.sourceType,
      videoUrl: material.videoUrl,
      createdBy: material.createdBy,
      createdAt: material.createdAt,
      updatedAt: material.updatedAt,
      materialId: material.materialId,
      chapterId: material.chapterId,
      gradeLevel: material.gradeLevel,
      authorOrSource: material.authorOrSource,
      materialType: material.materialType,
      fileFormat: material.fileFormat,
      contentJson: material.contentJson,
      fileSizeLabel: material.fileSizeLabel,
      isPublished: material.isPublished,
      progressPercent: progressPercent,
      lastChapterIndex: lastChapterIndex,
      isCompleted: progressPercent >= 100,
      lastReadAt: DateTime.now(),
    );

LearningQuestion _questionFromJson(Map<String, Object?> row) =>
    LearningQuestion(
      id: _requiredString(row['id'], 'id'),
      subject: _requiredString(row['subject'], 'subject'),
      grade: _requiredString(row['grade'], 'grade'),
      chapter: _requiredString(row['chapter'], 'chapter'),
      prompt: _requiredString(row['prompt'], 'prompt'),
      options: _stringList(row['options'], 'options'),
      correctIndex: _optionalInt(row['correctIndex']),
      explanation: _optionalString(row['explanation']),
      createdBy: _optionalString(row['createdBy']) ?? '',
    );

QuizAttempt _attemptFromJson(Map<String, Object?> row) => QuizAttempt(
      id: _requiredString(row['id'], 'id'),
      studentUserId: _requiredString(row['studentUserId'], 'studentUserId'),
      subject: _requiredString(row['subject'], 'subject'),
      assessment: _requiredString(row['assessment'], 'assessment'),
      assessmentAm: _optionalString(row['assessmentAm']),
      score: _requiredInt(row['score'], 'score'),
      total: _requiredInt(row['total'], 'total'),
      percentage: _requiredInt(row['percentage'], 'percentage'),
      answers: _list(row['answers']).map((item) {
        final answer = _map(item);
        return QuizAnswer(
          questionId: _requiredString(answer['questionId'], 'questionId'),
          answerIndex: _requiredInt(answer['answerIndex'], 'answerIndex'),
        );
      }).toList(growable: false),
      review: _list(row['review']).map((item) {
        final review = _map(item);
        return QuizReviewItem(
          questionId: _requiredString(review['questionId'], 'questionId'),
          subject: _requiredString(review['subject'], 'subject'),
          chapter: _requiredString(review['chapter'], 'chapter'),
          prompt: _requiredString(review['prompt'], 'prompt'),
          options: _stringList(review['options'], 'options'),
          correctIndex: _requiredInt(review['correctIndex'], 'correctIndex'),
          answerIndex: _requiredInt(review['answerIndex'], 'answerIndex'),
          explanation: _optionalString(review['explanation']),
        );
      }).toList(growable: false),
      completedAt: _date(row['completedAt'], 'completedAt'),
      quizId: _optionalString(row['quizId']),
      chapter: _optionalString(row['chapter']),
      chapterAm: _optionalString(row['chapterAm']),
      examType: _optionalString(row['examType']) ?? 'CHAPTER_QUIZ',
      examYear: _optionalString(row['examYear']),
      grade: _optionalInt(row['grade']),
    );

LearningStudyPlan _planFromJson(Map<String, Object?> row) => LearningStudyPlan(
      id: _requiredString(row['id'], 'id'),
      studentUserId: _requiredString(row['studentUserId'], 'studentUserId'),
      subject: _requiredString(row['subject'], 'subject'),
      durationDays: _requiredInt(row['durationDays'], 'durationDays'),
      weakChapters: _stringList(row['weakChapters'], 'weakChapters'),
      days: _list(row['roadmapContent'] ?? row['days']).map((item) {
        final day = _map(item);
        return _studyPlanDayFromJson(day);
      }).toList(growable: false),
      createdAt: _date(row['createdAt'], 'createdAt'),
      teacherId: _optionalString(row['teacherId']),
      courseId: _optionalString(row['courseId']),
      grade: _optionalInt(row['grade']),
      weakTopic: _optionalString(row['weakTopic']) ??
          _stringList(row['weakChapters'], 'weakChapters').join(', '),
      attachedMaterialIds: _stringList(
        row['attachedMaterialIds'],
        'attachedMaterialIds',
      ),
      attachedVideoIds:
          _stringList(row['attachedVideoIds'], 'attachedVideoIds'),
      attachedQuizIds: _stringList(row['attachedQuizIds'], 'attachedQuizIds'),
      completedDays: row['completedDays'] == null
          ? _list(row['days'])
              .map((item) => _map(item))
              .where((day) => day['completed'] == true)
              .map((day) => _requiredInt(day['day'], 'day'))
              .toList(growable: false)
          : _list(row['completedDays'])
              .map((item) => _requiredInt(item, 'completedDays'))
              .toList(growable: false),
      assignedBy: _optionalString(row['assignedBy']) ?? '',
      guidance: _optionalString(row['guidance']) ?? '',
      triggerScore: _optionalNumber(row['triggerScore']),
      triggerAssessment: _optionalString(row['triggerAssessment']),
    );

Map<String, Object?> _studyPlanDayToJson(StudyPlanDay day) => {
      'day': day.day,
      'chapter': day.chapter,
      'focus': day.focus,
      'tasks': day.tasks,
      'completed': day.completed,
    };

StudyPlanDay _studyPlanDayFromJson(Map<String, Object?> row) => StudyPlanDay(
      day: _requiredInt(row['day'], 'day'),
      chapter: _requiredString(row['chapter'], 'chapter'),
      focus: _optionalString(row['focus']) ??
          _requiredString(row['chapter'], 'chapter'),
      tasks: _stringList(row['tasks'], 'tasks'),
      completed: row['completed'] == true,
    );

LearningQuiz _learningQuizFromJson(Map<String, Object?> row) => LearningQuiz(
      id: _requiredString(row['id'], 'id'),
      subject: _requiredString(row['subject'], 'subject'),
      grade: _requiredInt(row['grade'], 'grade'),
      title: _requiredString(row['title'], 'title'),
      chapter: _requiredString(row['chapter'], 'chapter'),
      durationMinutes: _requiredInt(row['durationMinutes'], 'durationMinutes'),
      difficulty: row['difficulty'] as String? ?? 'Standard',
      isPublished: row['isPublished'] == true,
      createdAt: _date(row['createdAt'], 'createdAt'),
      examType: row['examType'] as String? ?? 'CHAPTER_QUIZ',
      examYear: _optionalString(row['examYear']),
      examMode: row['examMode'] as String? ?? 'practice',
      isComprehensive: row['isComprehensive'] == true,
      questionCount: _optionalInt(row['questionCount']) ??
          (_list(row['questions']).length),
      questions: row['questions'] == null
          ? const []
          : _list(row['questions'])
              .map((item) => _learningQuizQuestionFromJson(_map(item)))
              .toList(growable: false),
    );

Map<String, Object?> _learningQuizToJson(LearningQuiz quiz) => {
      'id': quiz.id,
      'subject': quiz.subject,
      'grade': quiz.grade,
      'examType': quiz.examType,
      'examYear': quiz.examYear,
      'examMode': quiz.examMode,
      'isComprehensive': quiz.isComprehensive,
      'title': quiz.title,
      'chapter': quiz.chapter,
      'durationMinutes': quiz.durationMinutes,
      'difficulty': quiz.difficulty,
      'isPublished': quiz.isPublished,
      'createdAt': quiz.createdAt.toIso8601String(),
      'questionCount': quiz.questionCount,
      'questions': quiz.questions
          .map(_learningQuizQuestionToJson)
          .toList(growable: false),
    };

LearningVideo _learningVideoFromJson(Map<String, Object?> row) => LearningVideo(
      id: _requiredString(row['id'], 'id'),
      subject: _requiredString(row['subject'], 'subject'),
      grade: _requiredInt(row['grade'], 'grade'),
      chapter: _requiredString(row['chapter'], 'chapter'),
      title: _requiredString(row['title'], 'title'),
      description: _optionalString(row['description']),
      videoUrl: _requiredString(row['videoUrl'], 'videoUrl'),
      thumbnailUrl: _requiredString(row['thumbnailUrl'], 'thumbnailUrl'),
      durationSeconds: _optionalInt(row['durationSeconds']),
      createdAt: _date(row['createdAt'], 'createdAt'),
    );

Map<String, Object?> _learningVideoToJson(LearningVideo video) => {
      'id': video.id,
      'subject': video.subject,
      'grade': video.grade,
      'chapter': video.chapter,
      'title': video.title,
      'description': video.description,
      'videoUrl': video.videoUrl,
      'thumbnailUrl': video.thumbnailUrl,
      'durationSeconds': video.durationSeconds,
      'createdAt': video.createdAt.toIso8601String(),
    };

Map<String, Object?> _learningVideoDraftToJson(LearningVideoDraft draft) => {
      'subject': draft.subject,
      'grade': draft.grade,
      'chapter': draft.chapter,
      'title': draft.title,
      'description': draft.description,
      'videoUrl': draft.videoUrl,
      'durationSeconds': draft.durationSeconds,
    };

Map<String, Object?> _learningVideoDraftFromJson(
  Map<String, Object?> row,
) =>
    {
      'subject': row['subject'],
      'grade': row['grade'],
      'chapter': row['chapter'],
      'title': row['title'],
      'description': row['description'],
      'videoUrl': row['videoUrl'],
      'durationSeconds': row['durationSeconds'],
    };

LearningQuizQuestion _learningQuizQuestionFromJson(
  Map<String, Object?> row,
) {
  final answer = row['correctAnswer'];
  final correctIndex = row['correctIndex'] is int
      ? row['correctIndex'] as int
      : answer is String
          ? 'ABCD'.indexOf(answer)
          : -1;
  return LearningQuizQuestion(
    id: _requiredString(row['id'], 'id'),
    quizId: _requiredString(row['quizId'], 'quizId'),
    prompt: _requiredString(row['questionText'], 'questionText'),
    options: _stringList(row['options'], 'options'),
    correctIndex: correctIndex < 0 ? null : correctIndex,
    explanation: _optionalString(row['explanation']),
  );
}

Map<String, Object?> _learningQuizQuestionToJson(
  LearningQuizQuestion question,
) =>
    {
      'id': question.id,
      'quizId': question.quizId,
      'questionText': question.prompt,
      'options': question.options,
      'correctIndex': question.correctIndex,
      if (question.correctIndex != null)
        'correctAnswer': 'ABCD'[question.correctIndex!],
      'explanation': question.explanation,
    };

LearningQuizResult _learningQuizResultFromJson(Map<String, Object?> row) =>
    LearningQuizResult(
      id: _requiredString(row['id'], 'id'),
      quizId: _requiredString(row['quizId'], 'quizId'),
      score: _requiredInt(row['score'], 'score'),
      total: _requiredInt(row['totalQuestions'], 'totalQuestions'),
      percentage: _optionalNumber(row['percentage']) ?? 0,
      submittedAt: _date(row['submittedAt'], 'submittedAt'),
      review: _list(row['review']).map((item) {
        final review = _map(item);
        final answer = review['answer'];
        final correct = review['correctAnswer'];
        return LearningQuizReviewItem(
          questionId: _requiredString(review['questionId'], 'questionId'),
          prompt: _requiredString(review['questionText'], 'questionText'),
          options: _stringList(review['options'], 'options'),
          correctIndex: correct is String ? 'ABCD'.indexOf(correct) : -1,
          answerIndex: answer == null
              ? null
              : answer is String
                  ? 'ABCD'.indexOf(answer)
                  : null,
          explanation: _optionalString(review['explanation']),
        );
      }).toList(growable: false),
      studyPlan: row['studyPlan'] == null
          ? null
          : _planFromJson(_map(row['studyPlan'])),
      isOffline: row['isOffline'] == true,
    );

Map<String, Object?> _learningQuizResultToJson(LearningQuizResult result) => {
      'id': result.id,
      'quizId': result.quizId,
      'score': result.score,
      'totalQuestions': result.total,
      'percentage': result.percentage,
      'submittedAt': result.submittedAt.toIso8601String(),
      'review': result.review
          .map((item) => {
                'questionId': item.questionId,
                'questionText': item.prompt,
                'options': item.options,
                'correctAnswer': 'ABCD'[item.correctIndex],
                'answer':
                    item.answerIndex == null ? null : 'ABCD'[item.answerIndex!],
                'explanation': item.explanation,
              })
          .toList(growable: false),
      'studyPlan':
          result.studyPlan == null ? null : _planToJson(result.studyPlan!),
      'isOffline': result.isOffline,
    };

StudentRegionalResults _studentRegionalResults(Map<String, Object?> root) {
  final identityValue = root['student'] ?? root['identity'];
  final identity = identityValue is Map ? _map(identityValue) : root;
  final published = <PublishedRegionalResult>[];
  final publishedValue = root['publishedByYear'] ??
      root['publishedResults'] ??
      root['published_results'] ??
      root['published'] ??
      root['results'];
  if (publishedValue is Map) {
    for (final entry in publishedValue.entries) {
      final year = _regionalYear(entry.key.toString());
      if (year == null || entry.value is! List) continue;
      for (final value in entry.value as List) {
        final row = _regionalMap(value);
        final result = _publishedRegionalResult(row, year);
        if (result != null) published.add(result);
      }
    }
  } else if (publishedValue is List) {
    for (final value in publishedValue) {
      final row = _regionalMap(value);
      final result = _publishedRegionalResult(
        row,
        _regionalYear(
            _regionalText(row, ['examYear', 'exam_year', 'year']) ?? ''),
      );
      if (result != null) published.add(result);
    }
  }
  final pending = <PendingRegionalResult>[];
  final pendingValue = root['pending'] ??
      root['pendingResults'] ??
      root['pending_results'] ??
      root['pendingSubmissions'] ??
      root['pending_submissions'];
  if (pendingValue is List) {
    for (final value in pendingValue) {
      final row = _regionalMap(value);
      final subject = _regionalSubject(
        _regionalText(row, ['subject', 'subjectName']) ?? '',
      );
      final year = _regionalYear(
        _regionalText(row, ['examYear', 'exam_year', 'year']) ?? '',
      );
      if (subject == null || year == null) continue;
      pending.add(PendingRegionalResult(
        subject: subject,
        examYear: year,
        submittedAt: _regionalDate(
          row['submittedAt'] ??
              row['submitted_at'] ??
              row['completedAt'] ??
              row['completed_at'] ??
              row['date'],
        ),
      ));
    }
  }
  return StudentRegionalResults(
    fullName: _regionalText(identity, ['fullName', 'full_name', 'name']) ?? '',
    username: _regionalText(identity, ['username', 'studentUsername']) ?? '',
    rollNo: _regionalText(identity, ['rollNo', 'roll_no', 'rollNumber']) ?? '',
    school: _regionalText(identity, ['school', 'schoolName']) ?? '',
    grade: _regionalInt(identity['grade']) ?? 8,
    section: _regionalText(
          identity,
          ['section', 'gradeSection', 'grade_section'],
        ) ??
        '',
    published: published,
    pending: pending,
  );
}

PublishedRegionalResult? _publishedRegionalResult(
  Map<String, Object?> row,
  String? year,
) {
  final subject = _regionalSubject(
    _regionalText(row, ['subject', 'subjectName']) ?? '',
  );
  if (subject == null || year == null) return null;
  final grade = _regionalInt(
        row['grade'] ?? row['studentGrade'] ?? row['student_grade'],
      ) ??
      8;
  if (grade != 8) return null;
  final status = (_regionalText(
            row,
            ['release_status', 'releaseStatus', 'status', 'resultStatus'],
          ) ??
          'published')
      .toLowerCase();
  if (status != 'published' && status != 'released') return null;
  final score = _regionalNumber(row['score']);
  final total = _regionalNumber(
    row['totalQuestions'] ?? row['total_questions'] ?? row['total'],
  );
  final percentage = _regionalNumber(row['percentage']) ??
      (score == null || total == null || total == 0
          ? null
          : score / total * 100);
  if (score == null || total == null || percentage == null) return null;
  return PublishedRegionalResult(
    subject: subject,
    examYear: year,
    grade: grade,
    score: score,
    totalQuestions: total,
    percentage: percentage,
    status: 'published',
    publishedAt: _regionalDate(
      row['publishedAt'] ?? row['published_at'] ?? row['releasedAt'],
    ),
  );
}

String? _regionalSubject(String value) {
  final canonical = canonicalSaamepSubject(value);
  return isCanonicalRegionalSubject(canonical) ? canonical : null;
}

String? _regionalYear(String value) {
  final normalized = value.trim().replaceAll('ዓ.ም.', 'E.C.');
  return saamepRegionalExamYears.contains(normalized) ? normalized : null;
}

Map<String, Object?> _regionalMap(Object? value) {
  if (value is! Map) return <String, Object?>{};
  return value.map((key, value) => MapEntry(key.toString(), value));
}

String? _regionalText(Map<String, Object?> row, List<String> keys) {
  for (final key in keys) {
    final value = row[key];
    if (value is String && value.trim().isNotEmpty) return value.trim();
  }
  return null;
}

double? _regionalNumber(Object? value) {
  final parsed = value is num ? value.toDouble() : double.tryParse('$value');
  return parsed != null && parsed.isFinite ? parsed : null;
}

int? _regionalInt(Object? value) => _regionalNumber(value)?.round();

DateTime? _regionalDate(Object? value) =>
    value is String ? DateTime.tryParse(value) : null;

Map<String, Object?> _map(Object? value) {
  if (value is Map<String, Object?>) return value;
  if (value is Map) return Map<String, Object?>.from(value);
  throw const FormatException(
      'The learning service returned an invalid object.');
}

List<Object?> _list(Object? value) {
  if (value is List) return value.cast<Object?>();
  throw const FormatException('The learning service returned an invalid list.');
}

String _requiredString(Object? value, String field) {
  if (value is String && value.isNotEmpty) return value;
  throw FormatException('Learning response is missing $field.');
}

String _bookCategory(String type) => switch (type) {
      'Textbook' => 'textbook',
      'Reference Book' => 'recommendation',
      'PDF Notes' => 'notes',
      'Past Exam' => 'past_exam',
      _ => throw ArgumentError.value(type, 'type', 'Not a book category'),
    };

String? _optionalString(Object? value) {
  if (value == null) return null;
  if (value is String) return value;
  throw const FormatException('The learning service returned invalid text.');
}

List<String> _stringList(Object? value, String field) {
  final values = _list(value);
  if (values.every((item) => item is String)) {
    return values.cast<String>();
  }
  throw FormatException('Learning response has invalid $field.');
}

int _requiredInt(Object? value, String field) {
  if (value is int) return value;
  if (value is num) return value.round();
  throw FormatException('Learning response is missing $field.');
}

int? _optionalInt(Object? value) {
  if (value == null) return null;
  if (value is int) return value;
  if (value is num) return value.round();
  throw const FormatException(
      'The learning service returned an invalid integer.');
}

double? _optionalNumber(Object? value) {
  if (value == null) return null;
  if (value is num) return value.toDouble();
  throw const FormatException(
      'The learning service returned an invalid number.');
}

DateTime _date(Object? value, String field) {
  if (value is String) {
    final date = DateTime.tryParse(value);
    if (date != null) return date;
  }
  throw FormatException('Learning response is missing $field.');
}
