import 'dart:convert';

import 'package:bcrypt/bcrypt.dart';
import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart';

import '../../../core/constants/app_constants.dart';
import '../../../core/files/material_file_types.dart';
import '../../../core/learning/grade8_subjects.dart';
import '../../../core/video/youtube_video.dart';
import '../../auth/domain/entities/auth_user_entity.dart';
import '../../auth/domain/entities/registration_entity.dart';
import '../../auth/domain/failures/auth_failures.dart';
import '../../auth/domain/value_objects/username_rules.dart';
import '../domain/demo_entities.dart';
import '../domain/demo_repository.dart';
import 'demo_persistence.dart';

class InMemoryDemoRepository extends ChangeNotifier implements DemoRepository {
  InMemoryDemoRepository() {
    _seedAccounts();
    _seedLearningContent();
  }

  factory InMemoryDemoRepository.restore() {
    final repository = InMemoryDemoRepository();
    try {
      final snapshot = readDemoSnapshot(_snapshotKey);
      if (snapshot != null) repository._restoreSnapshot(snapshot);
    } catch (error, stackTrace) {
      debugPrint('Discarding invalid local demo snapshot: $error');
      debugPrintStack(stackTrace: stackTrace);
      try {
        deleteDemoSnapshot(_snapshotKey);
      } catch (clearError, clearStackTrace) {
        debugPrint('Could not clear invalid local demo snapshot: $clearError');
        debugPrintStack(stackTrace: clearStackTrace);
      }
      return InMemoryDemoRepository();
    }
    return repository;
  }

  Future<void> migrateLegacyMaterialFiles() async {
    var changed = false;
    for (var index = 0; index < _materials.length; index++) {
      final material = _materials[index];
      final encoded = material.fileDataBase64;
      if (encoded == null) continue;
      final key =
          'legacy-demo-book-${DateTime.now().microsecondsSinceEpoch}-$index';
      await writeDemoBookFile(key, base64Decode(encoded));
      _materials[index] = DemoMaterial(
        id: material.id,
        subject: material.subject,
        grade: material.grade,
        chapter: material.chapter,
        title: material.title,
        kind: material.kind,
        content: material.content,
        fileName: material.fileName,
        fileStorageKey: key,
        sourceType: material.sourceType,
        description: material.description,
        durationSeconds: material.durationSeconds,
        thumbnailUrl: material.thumbnailUrl,
        contentJson: material.contentJson,
        authorOrSource: material.authorOrSource,
        materialType: material.materialType,
        fileFormat: material.fileFormat,
        fileSizeLabel: material.fileSizeLabel,
        isPublished: material.isPublished,
        titleAm: material.titleAm,
        descriptionAm: material.descriptionAm,
        chapterAm: material.chapterAm,
        contentAm: material.contentAm,
      );
      changed = true;
    }
    if (changed) _persistSnapshot();
  }

  static const _snapshotKey = 'saamep_local_demo_state_v1';
  static const _password = 'password123';
  final List<DemoAccount> _accounts = [];
  final List<DemoMaterial> _materials = [];
  final List<DemoQuestion> _questions = [];
  final List<DemoQuiz> _quizzes = [];
  final List<DemoQuizResult> _results = [];
  final List<DemoParentLink> _parentLinks = [];
  final List<DemoStudyPlan> _studyPlans = [];
  final Map<String, String> _recoveryAnswers = {};
  final Map<String, String> _recoveryQuestions = {};
  final Map<String, DemoRegistrationDetails> _registrationDetails = {};
  final Map<String, DemoMaterialProgress> _materialProgress = {};
  final Map<String, Set<String>> _offlineMaterials = {};
  final Map<String, String> _aiExplanations = {};
  bool _approvalRequired = true;
  int _atRiskThreshold = 50;
  int _sessionCacheMinutes = 1440;
  int _nextMaterialId = 6;
  int _nextQuestionId = 7;
  int _nextQuizId = 1;
  int _nextPlanId = 1;

  set approvalRequired(bool value) {
    _approvalRequired = value;
    _persistSnapshot();
  }

  @override
  int get atRiskThreshold => _atRiskThreshold;

  @override
  DemoMaterialProgress? materialProgressFor(
          String username, String materialId) =>
      _materialProgress[_bookProgressKey(username, materialId)];

  @override
  bool isMaterialOfflineFor(String username, String materialId) =>
      _offlineMaterials[username.toLowerCase()]?.contains(materialId) ?? false;

  @override
  String? explanationFor(String username, String questionId, String choice) =>
      _aiExplanations[_explanationKey(username, questionId, choice)];

  @override
  void cacheExplanationFor(
    String username,
    String questionId,
    String choice,
    String explanation,
  ) {
    final trimmed = explanation.trim();
    if (trimmed.isEmpty) throw ArgumentError.value(explanation, 'explanation');
    _aiExplanations[_explanationKey(username, questionId, choice)] = trimmed;
    _persistSnapshot();
  }

  @override
  void saveMaterialOfflineFor(String username, String materialId) {
    if (!_materials.any((material) => material.id == materialId)) {
      throw StateError('The selected book is no longer available.');
    }
    _offlineMaterials.putIfAbsent(username.toLowerCase(), () => <String>{})
      ..add(materialId);
    _persistSnapshot();
  }

  @override
  void removeMaterialOfflineFor(String username, String materialId) {
    _offlineMaterials[username.toLowerCase()]?.remove(materialId);
    _persistSnapshot();
  }

  @override
  void updateMaterialProgressFor({
    required String username,
    required String materialId,
    required int lastChapterIndex,
    required double progressPercent,
  }) {
    if (lastChapterIndex < 0 ||
        !progressPercent.isFinite ||
        progressPercent < 0 ||
        progressPercent > 100) {
      throw ArgumentError('Invalid reading progress.');
    }
    _materialProgress[_bookProgressKey(username, materialId)] =
        DemoMaterialProgress(
      username: username.toLowerCase(),
      materialId: materialId,
      lastChapterIndex: lastChapterIndex,
      progressPercent: progressPercent,
      isCompleted: progressPercent >= 100,
      lastReadAt: DateTime.now(),
    );
    _persistSnapshot();
  }

  set atRiskThreshold(int value) {
    _atRiskThreshold = value;
    _persistSnapshot();
  }

  void updateSessionCacheMinutes(int value) {
    _sessionCacheMinutes = value;
    for (var index = 0; index < _accounts.length; index++) {
      final account = _accounts[index];
      final user = account.user;
      _accounts[index] = DemoAccount(
        user: AuthUserEntity(
          id: user.id,
          username: user.username,
          fullName: user.fullName,
          role: user.role,
          status: user.status,
          school: user.school,
          mustChangePassword: user.mustChangePassword,
          sessionCacheMinutes: value,
          specialization: user.specialization,
          relation: user.relation,
        ),
        passwordHash: account.passwordHash,
        linkedStudentUsername: account.linkedStudentUsername,
        gradeSection: account.gradeSection,
        gradeVerified: account.gradeVerified,
        gender: account.gender,
      );
    }
    _persistSnapshot();
  }

  @override
  List<DemoAccount> get accounts => List.unmodifiable(_accounts);
  DemoRegistrationDetails registrationDetailsFor(String username) =>
      _registrationDetails[username.toLowerCase()] ??
      DemoRegistrationDetails(
          email: '${username.toLowerCase()}@demo.saamep.invalid');
  @override
  List<DemoMaterial> get materials => List.unmodifiable(_materials);
  @override
  List<DemoQuestion> get questions => List.unmodifiable(_questions);
  @override
  List<DemoQuiz> get quizzes => List.unmodifiable(
        _quizzes.where((quiz) => quiz.examType == 'CHAPTER_QUIZ'),
      );
  @override
  List<DemoQuiz> get pastExams => List.unmodifiable(
        _quizzes.where((quiz) =>
            quiz.examType == 'PAST_EXAM' &&
            _supportedQuizGrade(quiz.grade) == 8 &&
            saamepPastExamYears.contains(quiz.examYear)),
      );
  @override
  List<DemoQuiz> get mockExams => List.unmodifiable(
        _quizzes.where((quiz) =>
            quiz.examMode == 'mock_exam' &&
            _supportedQuizGrade(quiz.grade) == 8 &&
            saamepPastExamYears.contains(quiz.examYear)),
      );
  @override
  List<DemoQuizResult> get quizResults => List.unmodifiable(_results);
  @override
  List<DemoParentLink> get parentLinks => List.unmodifiable(_parentLinks);
  @override
  List<DemoStudyPlan> get studyPlans => List.unmodifiable(_studyPlans);
  @override
  List<String> get subjects => saamepGrade8Subjects;

  void _seedAccounts() {
    _addAccount('seble', 'Seble Mekonnen', UserRole.student,
        gradeSection: 'Grade 8',
        gradeVerified: true,
        parentId: 'MAU-PARENT-001');
    _addAccount('teacher_abay', 'Abay Tadesse', UserRole.teacher);
    _addAccount('parent_mengstu', 'Mengistu Bekele', UserRole.parent,
        linkedStudentUsername: 'seble', parentIdCode: 'MAU-PARENT-001');
    _addAccount('admin_mau', 'MAU System Administrator', UserRole.admin);
  }

  void _addAccount(
    String username,
    String fullName,
    UserRole role, {
    AccountStatus status = AccountStatus.active,
    String? linkedStudentUsername,
    String? gradeSection,
    AccountStatus? parentLinkStatus,
    String password = _password,
    String securityQuestion = 'What was the name of your first school?',
    String securityAnswer = 'password123',
    String? specialization,
    String? relation,
    String? parentIdCode,
    String? parentId,
    bool gradeVerified = false,
    String? gender,
    bool mustChangePassword = false,
  }) {
    _accounts.add(
      DemoAccount(
        user: AuthUserEntity(
          id: 'demo-${username.toLowerCase()}',
          username: username,
          fullName: fullName,
          role: role,
          status: status,
          school: RegistrationEntity.school,
          mustChangePassword: mustChangePassword,
          sessionCacheMinutes: _sessionCacheMinutes,
          specialization: specialization ??
              (role == UserRole.teacher ? 'Mathematics' : null),
          relation: relation ?? (role == UserRole.parent ? 'Guardian' : null),
          parentIdCode: parentIdCode,
        ),
        passwordHash: _hashSecret(password),
        linkedStudentUsername: linkedStudentUsername,
        gradeSection: gradeSection,
        gradeVerified: gradeVerified,
        gender: gender,
      ),
    );
    _recoveryQuestions[username] = securityQuestion;
    _recoveryAnswers[username] = _hashSecret(securityAnswer.toLowerCase());
    _registrationDetails[username.toLowerCase()] = DemoRegistrationDetails(
      email: '${username.toLowerCase()}@demo.saamep.invalid',
      parentId: parentId,
      linkedStudentUsername: linkedStudentUsername,
    );
    if (role == UserRole.parent && linkedStudentUsername != null) {
      _parentLinks.add(
        DemoParentLink(
          id: 'demo-${username.toLowerCase()}-$linkedStudentUsername',
          parentUsername: username,
          studentUsername: linkedStudentUsername,
          status: parentLinkStatus ?? status,
          createdAt: DateTime.now(),
        ),
      );
    }
  }

  void _seedLearningContent() {
    _materials.addAll(const [
      DemoMaterial(
        id: 'material-1',
        subject: 'Mathematics',
        chapter: 'Chapter 1: Number Systems',
        title: 'Rational numbers — study notes',
        kind: 'PDF preview',
        content:
            'A rational number can be written as a/b where a and b are integers and b is not zero. To compare fractions, find a common denominator.',
        titleAm: 'የምክንያታዊ ቁጥሮች የጥናት ማስታወሻ',
        chapterAm: 'ምዕራፍ 1፡ የቁጥር ሥርዓቶች',
        contentAm:
            'ምክንያታዊ ቁጥር ሀ እና ለ ኢንቲጀር ቁጥሮች ሲሆኑ ለ ዜሮ ያልሆነ በሆነ መልኩ ሊጻፍ ይችላል። ክፍልፋዮችን ለማነጻጸር የጋራ መካፈያ ያግኙ።',
      ),
      DemoMaterial(
        id: 'material-2',
        subject: 'General Science',
        chapter: 'Chapter 2: Cells',
        title: 'Cell structure and function',
        kind: 'PDF preview',
        content:
            'The cell membrane controls movement in and out of a cell. The nucleus stores genetic information and directs cell activities.',
        titleAm: 'የሕዋስ አወቃቀርና ተግባር',
        chapterAm: 'ምዕራፍ 2፡ ሕዋሳት',
        contentAm:
            'የሕዋስ ሽፋን ወደ ሕዋስ የሚገቡና የሚወጡ ነገሮችን ይቆጣጠራል። ኒውክሊየሱ የዘር መረጃን ይይዛል፣ የሕዋስ ተግባራትንም ይመራል።',
      ),
      DemoMaterial(
        id: 'material-4',
        subject: 'ሕብረተሰብ',
        chapter: 'Chapter 1: Our community',
        title: 'Community and citizenship notes',
        kind: 'PDF preview',
        content:
            'Communities share resources, responsibilities, and institutions. Active citizens participate respectfully in solving common problems.',
        titleAm: 'ማህበረሰብና ዜግነት ማስታወሻዎች',
        chapterAm: 'ምዕራፍ 1፡ ማህበረሰባችን',
        contentAm:
            'ማህበረሰቦች ሀብቶችን፣ ኃላፊነቶችንና ተቋማትን ይጋራሉ። ንቁ ዜጎች የጋራ ችግሮችን በአክብሮት ለመፍታት ይሳተፋሉ።',
      ),
      DemoMaterial(
        id: 'material-5',
        subject: 'Citizenship',
        chapter: 'Chapter 2: Rights and responsibilities',
        title: 'Rights and responsibilities',
        kind: 'PDF preview',
        content:
            'Rights protect individual dignity. Responsibilities include respecting others, following fair rules, and contributing to the community.',
        titleAm: 'መብቶችና ኃላፊነቶች',
        chapterAm: 'ምዕራፍ 2፡ መብቶችና ኃላፊነቶች',
        contentAm:
            'መብቶች የግለሰብን ክብር ይጠብቃሉ። ኃላፊነቶች ሌሎችን ማክበር፣ ፍትሃዊ ደንቦችን መከተልና ለማህበረሰቡ አስተዋጽኦ ማድረግን ያካትታሉ።',
      ),
    ]);
    _seedBookMaterials();
    _seedDemoCurriculumVideos();
    _questions.addAll(const [
      DemoQuestion(
        id: 'question-1',
        subject: 'Mathematics',
        chapter: 'Chapter 1: Number Systems',
        prompt: 'What is 3/4 + 1/8?',
        options: ['4/12', '7/8', '1/2', '5/8'],
        correctIndex: 1,
        explanation:
            'Use a common denominator: 3/4 = 6/8. Then 6/8 + 1/8 = 7/8.',
        chapterAm: 'ምዕራፍ 1፡ የቁጥር ሥርዓቶች',
        promptAm: '3/4 + 1/8 ስንት ነው?',
        optionsAm: ['4/12', '7/8', '1/2', '5/8'],
        explanationAm: 'የጋራ መካፈያ ይጠቀሙ፦ 3/4 = 6/8። ከዚያ 6/8 + 1/8 = 7/8 ይሆናል።',
      ),
      DemoQuestion(
        id: 'question-2',
        subject: 'Mathematics',
        chapter: 'Chapter 1: Number Systems',
        prompt: 'Which number is irrational?',
        options: ['0.25', '7/3', '√2', '-4'],
        correctIndex: 2,
        explanation:
            '√2 cannot be expressed as a ratio of two integers, so its decimal never terminates or repeats.',
        chapterAm: 'ምዕራፍ 1፡ የቁጥር ሥርዓቶች',
        promptAm: 'ከሚከተሉት ውስጥ ምክንያታዊ ያልሆነው ቁጥር የትኛው ነው?',
        optionsAm: ['0.25', '7/3', '√2', '-4'],
        explanationAm: '√2 እንደ ሁለት ኢንቲጀር ቁጥሮች ጥምርታ ሊገለጽ አይችልም።',
      ),
      DemoQuestion(
        id: 'question-3',
        subject: 'General Science',
        chapter: 'Chapter 2: Cells',
        prompt: 'Which cell part controls most cell activities?',
        options: ['Cell wall', 'Nucleus', 'Vacuole', 'Cytoplasm'],
        correctIndex: 1,
        explanation:
            'The nucleus contains genetic material and coordinates many cell activities.',
        chapterAm: 'ምዕራፍ 2፡ ሕዋሳት',
        promptAm: 'አብዛኞቹን የሕዋስ ተግባራት የሚቆጣጠረው የሕዋስ ክፍል የትኛው ነው?',
        optionsAm: ['የሕዋስ ግድግዳ', 'ኒውክሊየስ', 'ቫኩዩል', 'ሳይቶፕላዝም'],
        explanationAm: 'ኒውክሊየሱ የዘር መረጃን ይይዛል፣ ብዙ የሕዋስ ተግባራትንም ያስተባብራል።',
      ),
      DemoQuestion(
        id: 'question-4',
        subject: 'English',
        chapter: 'Chapter 3: Reading skills',
        prompt: 'The main idea of a paragraph is its…',
        options: [
          'most important point',
          'last punctuation mark',
          'longest word',
          'first example only'
        ],
        correctIndex: 0,
        explanation:
            'The main idea is the central point supported by the paragraph’s details.',
        chapterAm: 'ምዕራፍ 3፡ የንባብ ክህሎቶች',
        promptAm: 'የአንቀጽ ዋና ሀሳብ ምንድን ነው?',
        optionsAm: [
          'በጣም አስፈላጊው ነጥብ',
          'የመጨረሻው ሥርዓተ ነጥብ',
          'ረጅሙ ቃል',
          'የመጀመሪያው ምሳሌ ብቻ',
        ],
        explanationAm: 'ዋና ሀሳብ በአንቀጹ ዝርዝሮች የሚደገፈው ማዕከላዊ ነጥብ ነው።',
      ),
      DemoQuestion(
        id: 'question-5',
        subject: 'ሕብረተሰብ',
        chapter: 'Chapter 1: Our community',
        prompt: 'Which action best shows community participation?',
        options: [
          'Ignoring a local concern',
          'Sharing rumors',
          'Joining a community clean-up',
          'Wasting shared resources'
        ],
        correctIndex: 2,
        explanation:
            'Participating in a community clean-up is a practical way to contribute to a shared need.',
        chapterAm: 'ምዕራፍ 1፡ ማህበረሰባችን',
        promptAm: 'የማህበረሰብ ተሳትፎን በተሻለ ሁኔታ የሚያሳየው ተግባር የትኛው ነው?',
        optionsAm: [
          'የአካባቢ ጉዳይን ችላ ማለት',
          'ወሬ ማሰራጨት',
          'በማህበረሰብ የጽዳት ሥራ መሳተፍ',
          'የጋራ ሀብትን ማባከን',
        ],
        explanationAm: 'በማህበረሰብ የጽዳት ሥራ መሳተፍ ለጋራ ፍላጎት የሚደረግ ተግባራዊ አስተዋጽኦ ነው።',
      ),
      DemoQuestion(
        id: 'question-6',
        subject: 'Citizenship',
        chapter: 'Chapter 2: Rights and responsibilities',
        prompt: 'Which is a responsible way to exercise a right?',
        options: [
          'Preventing others from speaking',
          'Respecting others while expressing an opinion',
          'Ignoring every rule',
          'Damaging public property'
        ],
        correctIndex: 1,
        explanation:
            'Rights are exercised fairly when we also respect the rights and dignity of others.',
        chapterAm: 'ምዕራፍ 2፡ መብቶችና ኃላፊነቶች',
        promptAm: 'መብትን በኃላፊነት የሚጠቀምበት መንገድ የትኛው ነው?',
        optionsAm: [
          'ሌሎች እንዳይናገሩ መከልከል',
          'አስተያየት ሲገልጹ ሌሎችን ማክበር',
          'ሁሉንም ደንቦች ችላ ማለት',
          'የሕዝብ ንብረትን ማበላሸት',
        ],
        explanationAm: 'መብቶችን በፍትሃዊነት መጠቀም የሌሎችን መብትና ክብር ማክበርን ይጠይቃል።',
      ),
    ]);
    _seedDemoCurriculumAssessments();
  }

  void _seedBookMaterials() {
    const subjects = [
      'Mathematics',
      'English',
      'General Science',
      'ሕብረተሰብ',
      'Citizenship',
      'አማርኛ',
    ];
    const ideas = {
      'Mathematics':
          'Rational numbers are numbers that can be written as a/b, where a and b are integers and b is not zero. Equivalent fractions name the same value.',
      'English':
          'A strong reader identifies a text purpose, finds its main idea, and uses details from the text as evidence.',
      'General Science':
          'A fair investigation changes one factor at a time, records observations, and uses evidence to explain a result.',
      'ሕብረተሰብ': 'ማህበረሰብ በጋራ የሚኖሩ ሰዎችን፣ ታሪክን፣ ባህልን እና ተቋማትን ያካትታል።',
      'Citizenship':
          'Rights protect dignity, while responsibilities help people respect one another and care for shared spaces.',
      'አማርኛ': 'የዓረፍተ ነገር ቃላት ትርጉም ይይዛሉ፤ ባለቤትና ግሳት የአረፍተ ነገሩን መሠረት ያበጃሉ።',
    };
    const examples = {
      'Mathematics':
          'To add 3/4 + 1/8, write 3/4 as 6/8. Then 6/8 + 1/8 = 7/8.',
      'English':
          'In a paragraph about school gardens, repeated details about vegetables and healthy meals support the main idea that gardens improve wellbeing.',
      'General Science':
          'To test how light affects seedlings, use the same seed type, soil, and water, and change only the amount of light.',
      'ሕብረተሰብ': 'በካርታ ላይ ትምህርት ቤትንና ወንዝን በተለያዩ ምልክቶች ማሳየት የቦታ ግንኙነትን ያብራራል።',
      'Citizenship':
          'During a class election, each learner can vote freely and accept the result respectfully.',
      'አማርኛ': '“ተማሪው መጽሐፉን አነበበ።” በሚለው ዓረፍተ ነገር “ተማሪው” ባለቤት፣ “አነበበ” ግሳት ነው።',
    };
    const exampleTranslations = {
      'Mathematics':
          '3/4 + 1/8 ለማከል 3/4ን ወደ 6/8 ይቀይሩ። ከዚያ 6/8 + 1/8 = 7/8 ይሆናል።',
      'English':
          'ስለ ትምህርት ቤት አትክልት ቦታ በሚናገር አንቀጽ ውስጥ ስለ አትክልቶችና ጤናማ ምግቦች የሚደጋገሙ ዝርዝሮች አትክልት ቦታዎች ደህንነትን ያሻሽላሉ የሚለውን ዋና ሀሳብ ይደግፋሉ።',
      'General Science':
          'ብርሃን በችግኞች ላይ ያለውን ተፅዕኖ ለመፈተሽ የዘር ዓይነቱን፣ አፈሩንና ውሃውን አንድ ዓይነት ያድርጉ፤ የብርሃን መጠኑን ብቻ ይቀይሩ።',
      'ሕብረተሰብ': 'በካርታ ላይ ትምህርት ቤትንና ወንዝን በተለያዩ ምልክቶች ማሳየት የቦታ ግንኙነትን ያብራራል።',
      'Citizenship':
          'በክፍል ምርጫ ወቅት እያንዳንዱ ተማሪ በነፃነት ድምፅ መስጠትና ውጤቱን በአክብሮት መቀበል ይችላል።',
      'አማርኛ': '“ተማሪው መጽሐፉን አነበበ።” በሚለው ዓረፍተ ነገር “ተማሪው” ባለቤት፣ “አነበበ” ግሳት ነው።',
    };
    const bookTypes = [
      ('textbook', 'Textbook', 'Student Textbook', 'text'),
      ('recommendation', 'Recommendation', 'Recommended Reading', 'text'),
      ('pdf_note', 'PDF Notes', 'Study Notes', 'pdf'),
    ];
    for (final grade in [8]) {
      for (final subject in subjects) {
        final idea = ideas[subject]!;
        final example = examples[subject]!;
        final ideaAm = _demoBookContentAmharic(subject);
        final exampleAm = exampleTranslations[subject]!;
        for (final bookType in bookTypes) {
          final type = bookType.$1;
          final titleSuffix = bookType.$3;
          final chapters = <Map<String, Object?>>[
            {
              'title': 'Chapter 1: Foundations',
              'title_am': 'ምዕራፍ 1፡ መሠረታዊ ጽንሰ ሀሳቦች',
              'sections': [
                {
                  'heading': 'Core idea',
                  'heading_am': 'ዋና ሀሳብ',
                  'body':
                      '$idea Grade $grade learners should explain the idea in their own words.',
                  'body_am': '$ideaAm 8ኛ ክፍል ተማሪዎች ሀሳቡን በራሳቸው ቃላት ማብራራት አለባቸው።',
                  'key_points': [
                    'Define the important terms.',
                    'Use evidence and show each reasoning step.',
                  ],
                  'key_points_am': [
                    'አስፈላጊ ቃላትን ይግለጹ።',
                    'ማስረጃ ይጠቀሙና እያንዳንዱን የምክንያት ደረጃ ያሳዩ።',
                  ],
                  'examples': [example],
                  'examples_am': [exampleAm],
                },
              ],
            },
            {
              'title': 'Chapter 2: Worked example',
              'title_am': 'ምዕራፍ 2፡ የተሠራ ምሳሌ',
              'sections': [
                {
                  'heading': 'Apply the concept',
                  'heading_am': 'ጽንሰ ሀሳቡን በተግባር ላይ ማዋል',
                  'body': example,
                  'body_am': exampleAm,
                  'key_points': [
                    'Identify what the question asks.',
                    'Connect the example to a real situation.',
                  ],
                  'key_points_am': [
                    'ጥያቄው ምን እንደሚጠይቅ ይለዩ።',
                    'ምሳሌውን ከእውነተኛ ሁኔታ ጋር ያገናኙ።',
                  ],
                  'examples': [example],
                  'examples_am': [exampleAm],
                },
              ],
            },
            {
              'title': 'Chapter 3: Review and reflection',
              'title_am': 'ምዕራፍ 3፡ ክለሳና ማሰላሰል',
              'sections': [
                {
                  'heading': 'Key takeaways',
                  'heading_am': 'ዋና ዋና ነጥቦች',
                  'body':
                      'Summarize the lesson, check your reasoning, and practise with a new example.',
                  'body_am': 'ትምህርቱን ያጠቃልሉ፣ አስተሳሰብዎን ያረጋግጡ፣ በአዲስ ምሳሌም ይለማመዱ።',
                  'key_points': [
                    'Explain the main idea clearly.',
                    'Review the example and correct any errors.',
                    'Share a respectful conclusion.',
                  ],
                  'key_points_am': [
                    'ዋና ሀሳቡን በግልጽ ያብራሩ።',
                    'ምሳሌውን ይከልሱና ስህተቶችን ያስተካክሉ።',
                    'በአክብሮት የተሞላ መደምደሚያ ያቅርቡ።',
                  ],
                  'examples': [example],
                  'examples_am': [exampleAm],
                },
              ],
            },
          ];
          _materials.add(DemoMaterial(
            id: 'mau-book-$grade-${_subjectKey(subject)}-$type',
            subject: subject,
            grade: 'Grade $grade',
            chapter: 'Chapters 1-3',
            title: 'Grade $grade $subject $titleSuffix',
            kind: bookType.$2,
            content: '$idea\n\n$example',
            contentAm: '$ideaAm\n\n$exampleAm',
            contentJson: {'chapters': chapters},
            authorOrSource: 'MAU Community School Curriculum Team',
            materialType: type,
            fileFormat: bookType.$4,
            fileSizeLabel:
                bookType.$4 == 'pdf' ? 'In-app PDF notes' : 'Available in app',
            titleAm:
                '8ኛ ክፍል ${_demoSubjectAmharic(subject)} ${_demoBookTypeAmharic(bookType.$1)}',
            chapterAm: 'ምዕራፍ 1–3',
          ));
        }
      }
    }
  }

  void _seedDemoCurriculumVideos() {
    const lessons = [
      (
        'Mathematics',
        8,
        'Unit 1: Rational numbers',
        'Grade 8 Mathematics: Rational Numbers',
        'QBl2LPRL9DE',
        8615,
      ),
      (
        'Mathematics',
        8,
        'Unit 1: Rational numbers',
        'Grade 8 Mathematics: The Concept of Rational Numbers',
        'VIzB57Eqez4',
        2151,
      ),
      (
        'English',
        8,
        'Unit 1: Economic activities',
        'English for Grade 8: Unit 1',
        '_ot_60yeClo',
        2616,
      ),
      (
        'English',
        8,
        'Unit 3: Reading and language',
        'English for Grade 8: Unit 3 Part 1',
        'VHcoAeYoT4I',
        1241,
      ),
      (
        'General Science',
        8,
        'Unit 1: General science',
        'Grade 8 General Science: Unit 1',
        'qzS97cjpvkU',
        2164,
      ),
      (
        'General Science',
        8,
        'Unit 2: Composition of matter',
        'Grade 8 General Science: Composition of Matter',
        'L5xrCtabQZY',
        2900,
      ),
      (
        'ሕብረተሰብ',
        8,
        'Unit 1: Forces shaping Earth',
        'Grade 8 Social Studies: Forces Shaping the Earth',
        'APsBzjh8wsQ',
        3445,
      ),
      (
        'ሕብረተሰብ',
        8,
        'Unit 2: Ethiopian new curriculum',
        'Grade 8 Social Studies: Unit 2',
        'lyzXljxekWQ',
        1108,
      ),
      (
        'Citizenship',
        8,
        'Unit 2: State and government',
        'Grade 8 Citizenship: State and Government',
        'DL9goK88woU',
        3495,
      ),
      (
        'Citizenship',
        8,
        'Unit 3: Democracy',
        'Grade 8 Citizenship: The Concept of Democracy',
        'TCsRZrOFQ9E',
        1988,
      ),
      (
        'አማርኛ',
        8,
        'ምዕራፍ 1: አማርኛ',
        '8ኛ ክፍል አማርኛ: ምዕራፍ 1',
        'kAbRXyxnkII',
        3103,
      ),
      (
        'አማርኛ',
        8,
        'ምዕራፍ 3: ቅኔ',
        '8ኛ ክፍል አማርኛ: ቅኔ እና የቅኔ አፈታት',
        'UphXkXBdf30',
        805,
      ),
    ];

    for (final lesson in lessons.where((lesson) => lesson.$2 == 8)) {
      final videoId = lesson.$5;
      _materials.add(DemoMaterial(
        id: 'mau-video-${lesson.$2}-${_subjectKey(lesson.$1)}-$videoId',
        subject: lesson.$1,
        grade: 'Grade ${lesson.$2}',
        chapter: lesson.$3,
        title: lesson.$4,
        kind: 'Video URL',
        content: 'https://www.youtube.com/watch?v=$videoId',
        sourceType: 'link',
        description: 'Curated Grade ${lesson.$2} curriculum lesson.',
        titleAm: _demoVideoTitleAmharic(lesson.$4),
        chapterAm: _demoChapterAm(lesson.$3),
        descriptionAm: 'የ8ኛ ክፍል የተመረጠ የሥርዓተ ትምህርት ትምህርት።',
        durationSeconds: lesson.$6,
        thumbnailUrl: 'https://i.ytimg.com/vi/$videoId/hqdefault.jpg',
      ));
    }
  }

  void _seedDemoCurriculumAssessments() {
    const subjects = {
      'Mathematics': [
        (
          'Which fraction is equivalent to 3/4?',
          ['6/8', '3/8', '4/3', '5/8'],
          0,
          'Multiply the numerator and denominator of 3/4 by 2 to get 6/8.',
        ),
        (
          'What is the perimeter of a rectangle that is 5 cm long and 3 cm wide?',
          ['8 cm', '15 cm', '16 cm', '30 cm'],
          2,
          'Perimeter is 2 × (length + width), so 2 × (5 + 3) = 16 cm.',
        ),
        (
          'What is 25% of 80?',
          ['15', '20', '25', '40'],
          1,
          '25% is one quarter; 80 ÷ 4 = 20.',
        ),
        (
          'Which fraction is equal to 0.6?',
          ['3/5', '6/100', '2/5', '5/6'],
          0,
          '0.6 is 6/10, which simplifies to 3/5.',
        ),
      ],
      'English': [
        (
          'Which sentence has correct subject-verb agreement?',
          [
            'The learners studies daily.',
            'The learner study daily.',
            'The learners study daily.',
            'The learner studying daily.'
          ],
          2,
          'The plural subject “learners” takes the verb “study.”',
        ),
        (
          'What is the main idea of a paragraph?',
          [
            'A minor detail',
            'The central point',
            'The final punctuation mark',
            'A list of difficult words'
          ],
          1,
          'The main idea is the central point supported by the paragraph details.',
        ),
        (
          'Which word is closest in meaning to “careful”?',
          ['Cautious', 'Careless', 'Noisy', 'Rapid'],
          0,
          '“Cautious” means taking care to avoid mistakes or danger.',
        ),
        (
          'Which punctuation mark usually ends a direct question?',
          ['Comma', 'Question mark', 'Full stop', 'Colon'],
          1,
          'A direct question ends with a question mark.',
        ),
      ],
      'General Science': [
        (
          'Which variable should change in a fair test of how light affects seedlings?',
          [
            'The seed type',
            'The amount of light',
            'The soil type',
            'The amount of water'
          ],
          1,
          'Change only the amount of light and keep the other conditions the same.',
        ),
        (
          'Which tool is best for measuring the temperature of water?',
          ['Thermometer', 'Balance', 'Ruler', 'Magnifying glass'],
          0,
          'A thermometer measures temperature.',
        ),
        (
          'What do green plants use as a source of energy for photosynthesis?',
          ['Sunlight', 'Sound', 'Soil alone', 'Wind'],
          0,
          'Plants capture light energy to make food during photosynthesis.',
        ),
        (
          'Which organ pumps blood through the human body?',
          ['Lung', 'Heart', 'Stomach', 'Kidney'],
          1,
          'The heart pumps blood through the circulatory system.',
        ),
      ],
      'ሕብረተሰብ': [
        (
          'በካርታ ላይ የሰሜን አቅጣጫን የሚያሳየው ምንድን ነው?',
          ['የአቅጣጫ ጠቋሚ', 'የመጠን መለኪያ', 'የምልክት ቁልፍ', 'የርዕስ ማውጫ'],
          0,
          'የአቅጣጫ ጠቋሚ በካርታ ላይ ሰሜንን ያሳያል።',
        ),
        (
          'የጋራ ባህል በማህበረሰብ ውስጥ ምን ይረዳል?',
          ['ሰዎችን ማለያየት', 'የታሪክና የልምድ ግንኙነትን ማጠናከር', 'መረጃን መደበቅ', 'ትብብርን ማቆም'],
          1,
          'የጋራ ባህል ታሪክንና የማህበረሰብ ግንኙነትን ያጠናክራል።',
        ),
        (
          'በታሪክ ጥናት ውስጥ የቀድሞ ሰነዶች ምን ይሰጣሉ?',
          ['የተረጋገጠ ማስረጃ', 'የወደፊት ትንበያ ብቻ', 'የአየር ሁኔታ', 'የሂሳብ መለኪያ'],
          0,
          'የቀድሞ ሰነዶች ስለ ታሪክ ምርምር ማስረጃ ይሰጣሉ።',
        ),
        (
          'በካርታ ላይ የመጠን መለኪያ ምን ያሳያል?',
          ['የቦታዎችን እውነተኛ ርቀት', 'የሰዎችን ቁጥር', 'የዓመቱን ወራት', 'የአየር ሙቀት'],
          0,
          'የመጠን መለኪያው በካርታ ላይ ያለውን ርቀት ከእውነተኛው ርቀት ጋር ያነጻጽራል።',
        ),
      ],
      'Citizenship': [
        (
          'Which action respects another learner’s right to speak?',
          [
            'Listening without interruption',
            'Shouting over them',
            'Taking their materials',
            'Sharing private information'
          ],
          0,
          'Listening respectfully allows others to exercise their right to express an opinion.',
        ),
        (
          'Which is a responsibility of a community member?',
          [
            'Protecting shared property',
            'Ignoring safety rules',
            'Damaging public spaces',
            'Preventing others from participating'
          ],
          0,
          'Caring for shared property supports the whole community.',
        ),
        (
          'Why are fair rules important?',
          [
            'They protect rights and guide responsible choices.',
            'They remove all responsibilities.',
            'They allow only one person to participate.',
            'They replace respectful discussion.'
          ],
          0,
          'Fair rules help protect people’s rights and set clear expectations.',
        ),
        (
          'Which practice supports a fair class decision?',
          [
            'Listening to different views before voting',
            'Preventing some learners from speaking',
            'Changing the result after voting',
            'Ignoring the agreed rules'
          ],
          0,
          'Listening to different views supports informed and fair participation.',
        ),
      ],
      'አማርኛ': [
        (
          'በ“ተማሪው መጽሐፉን አነበበ።” ዓረፍተ ነገር ውስጥ ግሱ የትኛው ነው?',
          ['ተማሪው', 'መጽሐፉን', 'አነበበ', 'ዓረፍተ ነገር'],
          2,
          '“አነበበ” የተሰራውን ተግባር የሚገልጽ ግስ ነው።',
        ),
        (
          'የ“ብዙ” ተቃራኒ ቃል የትኛው ነው?',
          ['ትልቅ', 'ጥቂት', 'ረጅም', 'ፈጣን'],
          1,
          '“ጥቂት” ከ“ብዙ” ጋር ተቃራኒ ትርጉም አለው።',
        ),
        (
          'በጽሑፍ ውስጥ ዋና ሀሳብን ለማግኘት ምን ይረዳል?',
          [
            'የአንቀጹን ዋና መልእክት መለየት',
            'ሁሉንም ምልክቶች ማስወገድ',
            'ርዕሱን ብቻ መተው',
            'ቃላትን በዘፈቀደ መቀየር'
          ],
          0,
          'ዋና ሀሳብ የጽሑፉን ማዕከላዊ መልእክት ይይዛል።',
        ),
        (
          '“ቤት” የሚለው ቃል በሰዋሰው የትኛው ዓይነት ነው?',
          ['ስም', 'ግስ', 'ቅጽል', 'ተውሳከ ግስ'],
          0,
          '“ቤት” ሰውን፣ ቦታን ወይም ነገርን የሚሰይም ስም ነው።',
        ),
      ],
    };
    final assessments = [
      (
        'chapter-1',
        'CHAPTER_QUIZ',
        'Chapter 1 Knowledge Check',
        'Chapter 1: Foundations',
        20,
        null,
        'Foundational',
        'practice',
        false,
      ),
      (
        'chapter-2',
        'CHAPTER_QUIZ',
        'Chapter 2 Application Quiz',
        'Chapter 2: Applications',
        25,
        null,
        'Standard',
        'practice',
        false,
      ),
      for (final year in saamepPastExamYears)
        (
          'regional-${year.substring(0, 4)}',
          'PAST_EXAM',
          'Grade 8 Regional Ministry Examination ($year)',
          'Regional examination',
          90,
          year,
          'Advanced',
          'regional_exam',
          false,
        ),
      for (final year in saamepPastExamYears)
        (
          'mock-${year.substring(0, 4)}',
          'MOCK_EXAM',
          'Official Regional Timed Mock Exam ($year)',
          'Regional mock examination',
          60,
          year,
          'Advanced',
          'mock_exam',
          false,
        ),
      for (final year in saamepPastExamYears)
        (
          'comprehensive-${year.substring(0, 4)}',
          'MOCK_EXAM',
          'All-Subject Comprehensive Model Exam ($year)',
          'Comprehensive examination',
          90,
          year,
          'Advanced',
          'mock_exam',
          true,
        ),
    ];

    for (final grade in [8]) {
      for (final entry in subjects.entries) {
        for (final assessment in assessments) {
          if (assessment.$9 && entry.key != 'Mathematics') continue;
          final id =
              'mau-assessment-g$grade-${_assessmentSubjectKey(entry.key)}-${assessment.$1}';
          if (!_quizzes.any((quiz) => quiz.id == id)) {
            _quizzes.add(DemoQuiz(
              id: id,
              subject: entry.key,
              grade: 'Grade $grade',
              title: assessment.$3,
              chapter: assessment.$4,
              isPublished: true,
              createdAt: DateTime.utc(2025, 1, 1),
              createdBy: 'teacher_abay',
              examType: assessment.$2,
              examYear: assessment.$6,
              difficulty: assessment.$7,
              durationMinutes: assessment.$9
                  ? 90
                  : entry.key == 'Mathematics'
                      ? 90
                      : entry.key == 'Citizenship'
                          ? 50
                          : 60,
              examMode: assessment.$8,
              isComprehensive: assessment.$9,
              titleAm: _demoQuizTitleAmharic(assessment.$3),
              chapterAm: _demoChapterAm(assessment.$4),
            ));
          }
          final questionSources = assessment.$9
              ? subjects.entries
                  .expand((subjectEntry) => subjectEntry.value
                      .map((question) => (subjectEntry.key, question)))
                  .toList(growable: false)
              : entry.value.map((question) => (entry.key, question)).toList();
          final questionCount = assessment.$9 ? 60 : questionSources.length;
          for (var index = 0; index < questionCount; index++) {
            final questionId = '$id-question-${index + 1}';
            if (_questions.any((question) => question.id == questionId)) {
              continue;
            }
            final source = questionSources[index % questionSources.length];
            final item = source.$2;
            final translation = _demoAmharicQuestions[item.$1];
            _questions.add(DemoQuestion(
              id: questionId,
              subject: source.$1,
              grade: 'Grade $grade',
              chapter: assessment.$4,
              prompt: item.$1,
              options: item.$2,
              correctIndex: item.$3,
              explanation: item.$4,
              promptAm: translation?.$1 ??
                  (source.$1 == 'አማርኛ' || source.$1 == 'ሕብረተሰብ'
                      ? item.$1
                      : null),
              optionsAm: translation?.$2 ??
                  (source.$1 == 'አማርኛ' || source.$1 == 'ሕብረተሰብ'
                      ? item.$2
                      : null),
              explanationAm: translation?.$3 ??
                  (source.$1 == 'አማርኛ' || source.$1 == 'ሕብረተሰብ'
                      ? item.$4
                      : null),
              chapterAm: _demoChapterAm(assessment.$4),
              assessmentType: assessment.$2 == 'PAST_EXAM'
                  ? 'Past Exam'
                  : assessment.$8 == 'mock_exam'
                      ? 'Mock Exam'
                      : 'Quiz',
              quizId: id,
            ));
          }
        }
      }
    }
  }

  String _subjectKey(String subject) => _assessmentSubjectKey(subject);

  String _assessmentSubjectKey(String subject) => switch (subject) {
        'Mathematics' => 'mathematics',
        'English' => 'english',
        'General Science' => 'general-science',
        'ሕብረተሰብ' => 'social-studies',
        'Citizenship' => 'citizenship',
        'አማርኛ' => 'amharic',
        _ => throw ArgumentError.value(subject, 'subject'),
      };

  @override
  Future<AuthUserEntity> login({
    required String username,
    required String password,
    required UserRole role,
  }) async {
    final canonical = UsernameRules.normalize(username);
    final account = _findAccount(canonical);
    if (account == null || !_verifySecret(password, account.passwordHash)) {
      throw const InvalidCredentialsFailure();
    }
    if (account.user.role != role) throw const RoleMismatchFailure();
    if (account.user.status == AccountStatus.pending) {
      throw const PendingApprovalFailure();
    }
    if (account.user.status != AccountStatus.active) {
      throw const AccountSuspendedFailure();
    }
    final user = account.user;
    return AuthUserEntity(
      id: user.id,
      username: user.username,
      fullName: user.fullName,
      role: user.role,
      status: user.status,
      school: user.school,
      mustChangePassword: user.mustChangePassword,
      sessionCacheMinutes: user.sessionCacheMinutes,
      specialization: user.specialization,
      relation: user.relation,
      securityQuestion: user.securityQuestion,
      gradeSection: account.gradeSection,
      gender: account.gender,
    );
  }

  @override
  RegistrationReceiptEntity register(RegistrationEntity registration) {
    final username = UsernameRules.normalize(registration.username);
    if (_findAccount(username) != null) throw const UsernameTakenFailure();
    if (registration.role == RegistrationRole.parent &&
        registration.linkedStudentUsername?.trim().isNotEmpty != true) {
      throw const ParentLinkFailure();
    }
    if (registration.role == RegistrationRole.student &&
        !AppConstants.isGradeSection(registration.gradeSection ?? '')) {
      throw const AuthServiceFailure();
    }
    final role = registration.role == RegistrationRole.student
        ? UserRole.student
        : UserRole.parent;
    final linkedStudent = registration.role == RegistrationRole.parent
        ? _accounts
            .where((account) =>
                account.user.username == registration.linkedStudentUsername &&
                account.user.role == UserRole.student)
            .firstOrNull
        : null;
    final linkedStudentParentId = linkedStudent == null
        ? null
        : _registrationDetails[linkedStudent.user.username]?.parentId;
    final autoApprovedParent = role == UserRole.parent &&
        linkedStudent != null &&
        linkedStudent.user.status == AccountStatus.active &&
        linkedStudent.user.school == RegistrationEntity.school &&
        linkedStudent.gradeVerified &&
        RegExp(r'\d+').firstMatch(linkedStudent.gradeSection ?? '')?.group(0) ==
            '8' &&
        linkedStudentParentId != null &&
        linkedStudentParentId.trim().toLowerCase() ==
            registration.parentId?.trim().toLowerCase();
    final needsAdminApproval = role == UserRole.student ||
        (role == UserRole.parent && !autoApprovedParent);
    _addAccount(
      username,
      registration.fullName,
      role,
      status: needsAdminApproval ? AccountStatus.pending : AccountStatus.active,
      linkedStudentUsername: registration.linkedStudentUsername,
      gradeSection: registration.gradeSection,
      gender: registration.gender,
      password: registration.password,
      securityQuestion: registration.securityQuestion,
      securityAnswer: registration.securityAnswer,
      parentIdCode: role == UserRole.parent ? registration.parentId : null,
      parentLinkStatus:
          needsAdminApproval ? AccountStatus.pending : AccountStatus.active,
    );
    _registrationDetails[username] = DemoRegistrationDetails(
      email: registration.email.trim().toLowerCase(),
      proofReference: registration.proofReference?.trim(),
      parentId: registration.parentId?.trim(),
      linkedStudentUsername: registration.linkedStudentUsername,
    );
    _persistSnapshot();
    return RegistrationReceiptEntity(
      registrationId: 'demo-registration-$username',
      username: username,
      role: registration.role,
      status: needsAdminApproval ? 'pending' : 'active',
      school: RegistrationEntity.school,
    );
  }

  @override
  RecoveryQuestionEntity recoveryQuestion(String username) {
    final account = _findAccount(UsernameRules.normalize(username));
    if (account == null) throw const AuthServiceFailure();
    return RecoveryQuestionEntity(
      username: account.user.username,
      question: _recoveryQuestions[account.user.username] ??
          'What was the name of your first school?',
    );
  }

  @override
  void recoverPassword({
    required String username,
    required String securityAnswer,
    required String newPassword,
  }) {
    final canonical = UsernameRules.normalize(username);
    final recoveryHash = _recoveryAnswers[canonical];
    if (recoveryHash == null ||
        !_verifySecret(securityAnswer.trim().toLowerCase(), recoveryHash)) {
      throw const InvalidRecoveryAnswerFailure();
    }
    final index = _accounts.indexWhere(
      (account) => account.user.username == canonical,
    );
    if (index < 0) throw const AuthServiceFailure();
    final old = _accounts[index];
    _accounts[index] = DemoAccount(
      user: old.user,
      passwordHash: _hashSecret(newPassword),
      linkedStudentUsername: old.linkedStudentUsername,
      gradeSection: old.gradeSection,
      gradeVerified: old.gradeVerified,
    );
    _persistSnapshot();
  }

  @override
  DemoQuizResult submitQuiz({
    required String username,
    required String subject,
    required List<int> answers,
    String assessmentType = 'Quiz',
    String? quizId,
  }) {
    final canonicalSubject = canonicalSaamepSubject(subject);
    final student = _findAccount(UsernameRules.normalize(username));
    if (student == null ||
        student.user.role != UserRole.student ||
        student.user.status != AccountStatus.active) {
      throw const AuthServiceFailure();
    }

    if (!student.gradeVerified) {
      throw StateError(
        'A System Admin must assign an official grade before starting a quiz.',
      );
    }
    final assignedGrade = _gradeFromSection(student.gradeSection);
    if (assignedGrade.isEmpty) {
      throw StateError(
        'A System Admin must assign an official grade before starting a quiz.',
      );
    }
    final selectedQuizzes = quizId == null
        ? const <DemoQuiz>[]
        : _quizzes.where((quiz) => quiz.id == quizId).toList();
    final selectedQuiz = selectedQuizzes.isEmpty ? null : selectedQuizzes.first;
    final isComprehensive = selectedQuiz?.isComprehensive == true;
    if (quizId != null &&
        (selectedQuiz == null ||
            !selectedQuiz.isPublished ||
            (!isComprehensive &&
                canonicalSaamepSubject(selectedQuiz.subject) !=
                    canonicalSubject) ||
            _normalizeGrade(selectedQuiz.grade) != assignedGrade)) {
      throw StateError('This quiz is unavailable for your assigned grade.');
    }
    final quizQuestions = _questions
        .where((question) =>
            question.assessmentType == assessmentType &&
            (quizId == null
                ? question.quizId == null
                : question.quizId == quizId) &&
            (isComprehensive ||
                canonicalSaamepSubject(question.subject) == canonicalSubject) &&
            _normalizeGrade(question.grade) == assignedGrade)
        .toList();
    if (quizId != null && quizQuestions.isEmpty) {
      throw StateError('This quiz does not have any questions yet.');
    }
    var score = 0;
    for (var index = 0; index < quizQuestions.length; index++) {
      if (index < answers.length &&
          answers[index] == quizQuestions[index].correctIndex) {
        score++;
      }
    }
    final result = DemoQuizResult(
      username: username,
      subject: isComprehensive ? 'All Subjects' : canonicalSubject,
      score: score,
      total: quizQuestions.length,
      completedAt: DateTime.now(),
      answers: List.unmodifiable(answers),
      assessmentType: assessmentType,
      quizId: quizId,
      quizTitle: selectedQuiz?.title,
      weakChapters: {
        for (var index = 0; index < quizQuestions.length; index++)
          if (index >= answers.length ||
              answers[index] != quizQuestions[index].correctIndex)
            quizQuestions[index].chapter,
      }.toList(),
    );
    _results.add(result);
    if (result.percentage >= 50) {
      final activePlans = plansFor(username).where((plan) =>
          (isComprehensive ||
              canonicalSaamepSubject(plan.subject) == canonicalSubject) &&
          plan.completedDayCount < plan.durationDays);
      final matchedPlans = activePlans.where((plan) =>
          (quizId != null && plan.quizIds.contains(quizId)) ||
          plan.weakChapters.any(result.weakChapters.contains));
      final plansToComplete = matchedPlans.isNotEmpty
          ? matchedPlans.toList()
          : quizId == null
              ? activePlans.toList()
              : const <DemoStudyPlan>[];
      for (final plan in plansToComplete) {
        for (var day = 1; day <= plan.durationDays; day++) {
          setStudyPlanDayCompleted(
            id: plan.id,
            day: day,
            completed: true,
          );
        }
      }
    } else {
      final weakBySubject = <String, Set<String>>{};
      for (var index = 0; index < quizQuestions.length; index++) {
        if (index >= answers.length ||
            answers[index] != quizQuestions[index].correctIndex) {
          weakBySubject
              .putIfAbsent(quizQuestions[index].subject, () => <String>{})
              .add(quizQuestions[index].chapter);
        }
      }
      final remediationGroups = isComprehensive
          ? weakBySubject
          : <String, Set<String>>{
              canonicalSubject: result.weakChapters.toSet(),
            };
      for (final entry in remediationGroups.entries) {
        if (entry.value.isEmpty) continue;
        createStudyPlan(
          username: username,
          subject: entry.key,
          durationDays: result.percentage < 35 ? 7 : 3,
          weakChapters: entry.value.toList(growable: false),
          guidance: 'Review missed answers, then retry a timed practice quiz.',
          guidanceAm: 'ያመለጡ መልሶችን ይከልሱ፣ ከዚያ በጊዜ ገደብ ያለውን የልምምድ ፈተና እንደገና ይሞክሩ።',
          weakChaptersAm: entry.value
              .map((chapter) => _demoChapterAm(chapter) ?? chapter)
              .toList(growable: false),
          weakTopicAm: entry.value
              .map((chapter) => _demoChapterAm(chapter) ?? chapter)
              .join(', '),
          resourceIds: _resourcesFor(entry.key, entry.value.toList()),
          quizIds: quizId == null ? const [] : [quizId],
          assignedByTeacher: false,
          triggerScore: result.percentage,
          triggerAssessment: selectedQuiz?.title ?? 'Practice assessment',
        );
      }
    }
    _persistSnapshot();
    return result;
  }

  @override
  bool verifyExamGateway({
    required String username,
    required String examId,
    String? pin,
    required bool ethicsCertified,
  }) {
    final student = _findAccount(UsernameRules.normalize(username));
    final quiz = _quizzes.where((item) => item.id == examId).firstOrNull;
    if (student == null ||
        student.user.role != UserRole.student ||
        student.user.status != AccountStatus.active ||
        student.user.school != 'MAU Community School' ||
        !student.gradeVerified ||
        _gradeFromSection(student.gradeSection) != 'grade 8' ||
        quiz == null ||
        !quiz.isPublished ||
        _supportedQuizGrade(quiz.grade) != 8 ||
        !saamepPastExamYears.contains(quiz.examYear)) {
      return false;
    }
    if (quiz.examMode == 'mock_exam') return true;
    if (quiz.examMode != 'regional_exam' || !ethicsCertified) return false;
    final code = switch (quiz.subject) {
      'Mathematics' => 'MATH',
      'English' => 'ENG',
      'General Science' => 'SCI',
      'ሕብረተሰብ' => 'SOC',
      'Citizenship' => 'CIV',
      'አማርኛ' => 'AMH',
      _ => '',
    };
    return pin?.trim() == '$code-${quiz.examYear!.substring(0, 4)}';
  }

  @override
  int masteryFor(String username, String subject) {
    final attempts = _results
        .where((result) =>
            result.username == username &&
            canonicalSaamepSubject(result.subject) ==
                canonicalSaamepSubject(subject))
        .toList();
    if (attempts.isEmpty) return 0;
    return (attempts
                .map((attempt) => attempt.percentage)
                .reduce((left, right) => left + right) /
            attempts.length)
        .round();
  }

  @override
  List<DemoQuizResult> resultsFor(String username) => _results
      .where((result) => result.username == username)
      .toList(growable: false);

  @override
  List<DemoStudyPlan> plansFor(String username) => _studyPlans
      .where((plan) => plan.username == username)
      .toList(growable: false);

  @override
  void addMaterial(DemoMaterial material) {
    _validateMaterialFile(material);
    _materials.add(_withMaterialId(material));
    _persistSnapshot();
  }

  @override
  void updateMaterial(DemoMaterial material) {
    _validateMaterialFile(material);
    final index = _materials.indexWhere((item) => item.id == material.id);
    if (index < 0) throw const AuthServiceFailure();
    _materials[index] = _withMaterialId(material);
    _persistSnapshot();
  }

  @override
  void deleteMaterial(String id) {
    final before = _materials.length;
    _materials.removeWhere((item) => item.id == id);
    if (_materials.length == before) throw const AuthServiceFailure();
    _materialProgress.removeWhere((key, value) => value.materialId == id);
    for (final savedBooks in _offlineMaterials.values) {
      savedBooks.remove(id);
    }
    _persistSnapshot();
  }

  void _validateMaterialFile(DemoMaterial material) {
    if (!AppConstants.isGradeSection(material.grade)) {
      throw const FormatException('Learning content is limited to Grade 8.');
    }
    if (['Past Exam', 'past_exam'].contains(material.kind) &&
        (material.grade != 'Grade 8' ||
            !saamepPastExamYears
                .contains(material.examYear ?? material.chapter))) {
      throw const FormatException(
          'Past Exams must be Grade 8 and use an exam year from 2015–2019 E.C.');
    }
    final isVideo = material.kind == 'Video URL' ||
        material.kind.toLowerCase().contains('youtube');
    if (isVideo) {
      if (extractYouTubeVideoId(material.content) == null) {
        throw const FormatException('Invalid URL Format');
      }
      if (!saamepGrade8Subjects
              .contains(canonicalSaamepSubject(material.subject)) ||
          material.grade != 'Grade 8' ||
          material.title.trim().isEmpty ||
          material.title.length > 160 ||
          material.chapter.trim().isEmpty ||
          material.chapter.length > 120 ||
          (material.description?.length ?? 0) > 2000 ||
          (material.durationSeconds != null &&
              (material.durationSeconds! < 1 ||
                  material.durationSeconds! > 86400))) {
        throw const FormatException('Invalid video details.');
      }
    }
    final fileName = material.fileName;
    if (fileName != null && materialFileMimeType(fileName) == null) {
      throw const FormatException('Unsupported Format');
    }
  }

  @override
  void addQuestion(DemoQuestion question) {
    if (!AppConstants.isGradeSection(question.grade)) {
      throw const FormatException('Learning content is limited to Grade 8.');
    }
    if (question.quizId != null) _validateDemoQuizQuestion(question);
    _questions.add(_withQuestionId(question));
    _persistSnapshot();
  }

  @override
  void updateQuestion(DemoQuestion question) {
    final index = _questions.indexWhere((item) => item.id == question.id);
    if (index < 0) throw const AuthServiceFailure();
    if (!AppConstants.isGradeSection(question.grade)) {
      throw const FormatException('Learning content is limited to Grade 8.');
    }
    if (question.quizId != null) _validateDemoQuizQuestion(question);
    _questions[index] = _withQuestionId(question);
    _persistSnapshot();
  }

  @override
  void deleteQuestion(String id) {
    final questionRows = _questions.where((item) => item.id == id).toList();
    if (questionRows.isEmpty) throw const AuthServiceFailure();
    final quizId = questionRows.first.quizId;
    if (quizId != null &&
        _questions.where((item) => item.quizId == quizId).length == 1) {
      final quizIndex = _quizzes.indexWhere((item) => item.id == quizId);
      if (quizIndex >= 0 && _quizzes[quizIndex].isPublished) {
        final quiz = _quizzes[quizIndex];
        _quizzes[quizIndex] = DemoQuiz(
          id: quiz.id,
          subject: quiz.subject,
          grade: quiz.grade,
          title: quiz.title,
          chapter: quiz.chapter,
          durationMinutes: quiz.durationMinutes,
          isPublished: false,
          createdAt: quiz.createdAt,
          createdBy: quiz.createdBy,
          examType: quiz.examType,
          examYear: quiz.examYear,
          examMode: quiz.examMode,
          isComprehensive: quiz.isComprehensive,
          titleAm: quiz.titleAm,
          chapterAm: quiz.chapterAm,
        );
      }
    }
    final before = _questions.length;
    _questions.removeWhere((item) => item.id == id);
    if (_questions.length == before) throw const AuthServiceFailure();
    _persistSnapshot();
  }

  void _validateDemoQuizQuestion(DemoQuestion question) {
    final quizRows =
        _quizzes.where((item) => item.id == question.quizId).toList();
    final questionGrade = _supportedQuizGrade(question.grade);
    if (quizRows.isEmpty ||
        canonicalSaamepSubject(question.subject) != quizRows.first.subject ||
        question.assessmentType !=
            (quizRows.first.examType == 'PAST_EXAM' ? 'Past Exam' : 'Quiz') ||
        questionGrade == null ||
        questionGrade != _supportedQuizGrade(quizRows.first.grade) ||
        question.prompt.trim().isEmpty ||
        question.options.length != 4 ||
        question.options.any((option) => option.trim().isEmpty) ||
        question.correctIndex < 0 ||
        question.correctIndex > 3) {
      throw const FormatException('Please fill all required fields');
    }
  }

  @override
  void addQuiz(DemoQuiz quiz) {
    _validateDemoQuiz(quiz);
    if (_quizzes.any((item) => item.id == quiz.id)) {
      throw const AuthServiceFailure();
    }
    _quizzes.add(_withQuizId(quiz));
    _persistSnapshot();
  }

  @override
  void updateQuiz(DemoQuiz quiz) {
    _validateDemoQuiz(quiz);
    final index = _quizzes.indexWhere((item) => item.id == quiz.id);
    if (index < 0) throw const AuthServiceFailure();
    _quizzes[index] = _withQuizId(quiz);
    _persistSnapshot();
  }

  @override
  void deleteQuiz(String id) {
    final before = _quizzes.length;
    _quizzes.removeWhere((quiz) => quiz.id == id);
    if (_quizzes.length == before) throw const AuthServiceFailure();
    _questions.removeWhere((question) => question.quizId == id);
    _results.removeWhere((result) => result.quizId == id);
    _persistSnapshot();
  }

  void _validateDemoQuiz(DemoQuiz quiz) {
    final grade = _supportedQuizGrade(quiz.grade);
    final creator = _findAccount(UsernameRules.normalize(quiz.createdBy));
    if (!subjects.contains(canonicalSaamepSubject(quiz.subject)) ||
        grade == null ||
        quiz.title.trim().isEmpty ||
        quiz.chapter.trim().isEmpty ||
        !const ['CHAPTER_QUIZ', 'PAST_EXAM'].contains(quiz.examType) ||
        (quiz.examType == 'PAST_EXAM' &&
            (grade != 8 ||
                quiz.examYear == null ||
                !saamepPastExamYears.contains(quiz.examYear))) ||
        quiz.durationMinutes < 1 ||
        quiz.durationMinutes > 180 ||
        (quiz.isPublished &&
            !_questions.any((question) => question.quizId == quiz.id)) ||
        creator == null ||
        (creator.user.role != UserRole.teacher &&
            creator.user.role != UserRole.admin)) {
      throw const FormatException('Please fill all required fields');
    }
  }

  int? _supportedQuizGrade(String? value) {
    final match = RegExp(
      r'^\s*(?:grade|year)\s*(\d+)\s*$',
      caseSensitive: false,
    ).firstMatch(value ?? '');
    final grade = int.tryParse(match?.group(1) ?? '');
    return grade == 8 ? grade : null;
  }

  DemoQuiz _withQuizId(DemoQuiz quiz) {
    final id = quiz.id.isEmpty ? 'demo-quiz-${_nextQuizId++}' : quiz.id;
    return DemoQuiz(
      id: id,
      subject: canonicalSaamepSubject(quiz.subject),
      grade: AppConstants.gradeLabel(AppConstants.gradeLevel(quiz.grade)),
      title: quiz.title.trim(),
      chapter: quiz.chapter.trim(),
      durationMinutes: quiz.durationMinutes,
      isPublished: quiz.isPublished,
      createdAt: quiz.createdAt,
      createdBy: UsernameRules.normalize(quiz.createdBy),
      examType: quiz.examType,
      examYear: quiz.examYear?.trim(),
      examMode: quiz.examMode,
      isComprehensive: quiz.isComprehensive,
      titleAm: quiz.titleAm ?? _demoQuizTitleAmharic(quiz.title),
      chapterAm: quiz.chapterAm ?? _demoChapterAm(quiz.chapter),
    );
  }

  @override
  DemoParentLink requestParentLink({
    required String parentUsername,
    required String studentUsername,
  }) {
    final parent = _findAccount(UsernameRules.normalize(parentUsername));
    final student = _findAccount(UsernameRules.normalize(studentUsername));
    if (parent == null ||
        student == null ||
        parent.user.role != UserRole.parent ||
        student.user.role != UserRole.student ||
        student.user.status != AccountStatus.active ||
        student.user.school != parent.user.school ||
        !student.gradeVerified ||
        RegExp(r'\d+').firstMatch(student.gradeSection ?? '')?.group(0) !=
            '8') {
      throw const ParentLinkFailure();
    }
    final existing = _parentLinks.where((link) =>
        link.parentUsername == parent.user.username &&
        link.studentUsername == student.user.username);
    if (existing.isNotEmpty) {
      final previous = existing.first;
      if (previous.status == AccountStatus.suspended) {
        setParentLinkStatus(previous.id, AccountStatus.pending);
        return _parentLinks.firstWhere((link) => link.id == previous.id);
      }
      return previous;
    }

    final link = DemoParentLink(
      id: '${parent.user.id}-${student.user.username}',
      parentUsername: parent.user.username,
      studentUsername: student.user.username,
      status: AccountStatus.pending,
      createdAt: DateTime.now(),
    );
    _parentLinks.add(link);
    _replaceLinkedStudent(parent, student.user.username);
    _persistSnapshot();
    return link;
  }

  @override
  void setParentLinkStatus(String id, AccountStatus status) {
    final index = _parentLinks.indexWhere((link) => link.id == id);
    if (index < 0) throw const AuthServiceFailure();
    final link = _parentLinks[index];
    _parentLinks[index] = DemoParentLink(
      id: link.id,
      parentUsername: link.parentUsername,
      studentUsername: link.studentUsername,
      status: status,
      createdAt: link.createdAt,
    );
    _persistSnapshot();
  }

  @override
  DemoStudyPlan createStudyPlan({
    required String username,
    required String subject,
    required int durationDays,
    required List<String> weakChapters,
    String guidance = '',
    List<String> resourceIds = const [],
    String? grade,
    String? weakTopic,
    String? title,
    String? titleAm,
    String? weakTopicAm,
    String? guidanceAm,
    List<String> dailyFocus = const [],
    List<String> dailyFocusAm = const [],
    List<String> weakChaptersAm = const [],
    List<String> videoIds = const [],
    List<String> quizIds = const [],
    bool assignedByTeacher = true,
    int? triggerScore,
    String? triggerAssessment,
    String? triggerAssessmentAm,
  }) {
    if ((durationDays != 3 && durationDays != 7) || weakChapters.isEmpty) {
      throw const AuthServiceFailure();
    }
    final account = _findAccount(UsernameRules.normalize(username));
    if (account == null ||
        account.user.role != UserRole.student ||
        account.user.school != 'MAU Community School' ||
        AppConstants.normalizeGrade(account.gradeSection) != 'Grade 8') {
      throw const AuthServiceFailure();
    }
    final plan = DemoStudyPlan(
      id: 'plan-${_nextPlanId++}',
      username: UsernameRules.normalize(username),
      subject: canonicalSaamepSubject(subject),
      durationDays: durationDays,
      weakChapters: List.unmodifiable(weakChapters),
      createdAt: DateTime.now(),
      title: title?.trim(),
      titleAm: titleAm?.trim(),
      guidance: guidance.trim(),
      guidanceAm: guidanceAm?.trim(),
      resourceIds: List.unmodifiable(resourceIds),
      grade: grade ?? AppConstants.normalizeGrade(account.gradeSection),
      weakTopic: weakTopic ?? weakChapters.join(', '),
      weakTopicAm: weakTopicAm,
      dailyFocus: List.unmodifiable(dailyFocus),
      dailyFocusAm: List.unmodifiable(dailyFocusAm),
      weakChaptersAm: List.unmodifiable(weakChaptersAm),
      videoIds: List.unmodifiable(videoIds),
      quizIds: List.unmodifiable(quizIds),
      assignedByTeacher: assignedByTeacher,
      triggerScore: triggerScore,
      triggerAssessment: triggerAssessment,
      triggerAssessmentAm: triggerAssessmentAm,
    );
    _studyPlans.add(plan);
    _persistSnapshot();
    return plan;
  }

  @override
  void updateStudyPlan({
    required String id,
    required int durationDays,
    required String guidance,
    List<String>? weakChapters,
    String? weakTopic,
    String? title,
    String? titleAm,
    String? weakTopicAm,
    String? guidanceAm,
    List<String>? dailyFocus,
    List<String>? dailyFocusAm,
    List<String>? weakChaptersAm,
    List<String>? resourceIds,
    List<String>? videoIds,
    List<String>? quizIds,
  }) {
    if (durationDays != 3 && durationDays != 7) {
      throw const AuthServiceFailure();
    }
    final index = _studyPlans.indexWhere((plan) => plan.id == id);
    if (index < 0) throw const AuthServiceFailure();
    final existing = _studyPlans[index];
    _studyPlans[index] = DemoStudyPlan(
      id: existing.id,
      username: existing.username,
      subject: existing.subject,
      durationDays: durationDays,
      weakChapters: List.unmodifiable(weakChapters ?? existing.weakChapters),
      createdAt: existing.createdAt,
      title: title?.trim() ?? existing.title,
      titleAm: titleAm?.trim() ?? existing.titleAm,
      guidance: guidance.trim(),
      guidanceAm: guidanceAm?.trim() ?? existing.guidanceAm,
      resourceIds: List.unmodifiable(resourceIds ?? existing.resourceIds),
      grade: existing.grade,
      weakTopic: weakTopic ?? existing.weakTopic,
      weakTopicAm: weakTopicAm ?? existing.weakTopicAm,
      dailyFocus: List.unmodifiable(dailyFocus ?? existing.dailyFocus),
      dailyFocusAm: List.unmodifiable(dailyFocusAm ?? existing.dailyFocusAm),
      weakChaptersAm:
          List.unmodifiable(weakChaptersAm ?? existing.weakChaptersAm),
      videoIds: List.unmodifiable(videoIds ?? existing.videoIds),
      quizIds: List.unmodifiable(quizIds ?? existing.quizIds),
      completedDays: existing.completedDays
          .where((day) => day <= durationDays)
          .toList(growable: false),
      assignedByTeacher: existing.assignedByTeacher,
      triggerScore: existing.triggerScore,
      triggerAssessment: existing.triggerAssessment,
      triggerAssessmentAm: existing.triggerAssessmentAm,
    );
    _persistSnapshot();
  }

  @override
  void setStudyPlanDayCompleted({
    required String id,
    required int day,
    required bool completed,
  }) {
    final index = _studyPlans.indexWhere((plan) => plan.id == id);
    if (index < 0 || day < 1 || day > _studyPlans[index].durationDays) {
      throw const AuthServiceFailure();
    }
    final existing = _studyPlans[index];
    final completedDays = {...existing.completedDays};
    if (completed) {
      completedDays.add(day);
    } else {
      completedDays.remove(day);
    }
    _studyPlans[index] = DemoStudyPlan(
      id: existing.id,
      username: existing.username,
      subject: existing.subject,
      durationDays: existing.durationDays,
      weakChapters: existing.weakChapters,
      createdAt: existing.createdAt,
      title: existing.title,
      titleAm: existing.titleAm,
      guidance: existing.guidance,
      guidanceAm: existing.guidanceAm,
      resourceIds: existing.resourceIds,
      grade: existing.grade,
      weakTopic: existing.weakTopic,
      weakTopicAm: existing.weakTopicAm,
      dailyFocus: existing.dailyFocus,
      dailyFocusAm: existing.dailyFocusAm,
      weakChaptersAm: existing.weakChaptersAm,
      videoIds: existing.videoIds,
      quizIds: existing.quizIds,
      completedDays: completedDays.toList()..sort(),
      assignedByTeacher: existing.assignedByTeacher,
      triggerScore: existing.triggerScore,
      triggerAssessment: existing.triggerAssessment,
      triggerAssessmentAm: existing.triggerAssessmentAm,
    );
    _persistSnapshot();
  }

  @override
  void deleteStudyPlan(String id) {
    _studyPlans.removeWhere((plan) => plan.id == id);
    _persistSnapshot();
  }

  @override
  void setAccountStatus(String username, AccountStatus status) {
    final index = _accounts.indexWhere(
      (account) => account.user.username == username,
    );
    if (index < 0) throw const AuthServiceFailure();
    final account = _accounts[index];
    if (status == AccountStatus.active &&
        account.user.role == UserRole.student &&
        (!account.gradeVerified ||
            !AppConstants.isGradeSection(account.gradeSection ?? ''))) {
      throw StateError(
        'A System Admin must assign an official grade before activating this student.',
      );
    }
    final user = account.user;
    _accounts[index] = DemoAccount(
      user: AuthUserEntity(
        id: user.id,
        username: user.username,
        fullName: user.fullName,
        role: user.role,
        status: status,
        school: user.school,
        mustChangePassword: user.mustChangePassword,
        sessionCacheMinutes: user.sessionCacheMinutes,
        specialization: user.specialization,
        relation: user.relation,
      ),
      passwordHash: account.passwordHash,
      linkedStudentUsername: account.linkedStudentUsername,
      gradeSection: account.gradeSection,
      gradeVerified: account.gradeVerified,
      gender: account.gender,
    );
    _persistSnapshot();
  }

  @override
  DemoAccount updateAccountProfile({
    required String username,
    required String fullName,
    String? gradeSection,
    String? specialization,
    String? relation,
    bool verifyGrade = false,
  }) {
    final index = _accounts.indexWhere(
      (account) => account.user.username == username,
    );
    if (index < 0) throw const AuthServiceFailure();
    final old = _accounts[index];
    final user = old.user;
    final updated = DemoAccount(
      user: AuthUserEntity(
        id: user.id,
        username: user.username,
        fullName: fullName.trim(),
        role: user.role,
        status: user.status,
        school: user.school,
        mustChangePassword: user.mustChangePassword,
        sessionCacheMinutes: user.sessionCacheMinutes,
        specialization: specialization ?? user.specialization,
        relation: relation ?? user.relation,
      ),
      passwordHash: old.passwordHash,
      linkedStudentUsername: old.linkedStudentUsername,
      gradeSection: gradeSection ?? old.gradeSection,
      gradeVerified: gradeSection == null ? old.gradeVerified : verifyGrade,
      gender: old.gender,
    );
    _accounts[index] = updated;
    _persistSnapshot();
    return updated;
  }

  @override
  void updateStudentSecurityQuestion({
    required String username,
    required String securityQuestion,
    required String securityAnswer,
  }) {
    final canonical = UsernameRules.normalize(username);
    final account = _findAccount(canonical);
    if (account == null || account.user.role != UserRole.student) {
      throw const AuthServiceFailure();
    }
    if (securityQuestion.trim().isEmpty || securityAnswer.trim().length < 2) {
      throw const AuthServiceFailure();
    }
    _recoveryQuestions[canonical] = securityQuestion.trim();
    _recoveryAnswers[canonical] =
        _hashSecret(securityAnswer.trim().toLowerCase());
    _persistSnapshot();
  }

  @override
  void updateParentSecurityQuestion({
    required String username,
    required String securityQuestion,
    required String securityAnswer,
  }) {
    final canonical = UsernameRules.normalize(username);
    final account = _findAccount(canonical);
    if (account == null || account.user.role != UserRole.parent) {
      throw const AuthServiceFailure();
    }
    if (securityQuestion.trim().isEmpty || securityAnswer.trim().length < 2) {
      throw const AuthServiceFailure();
    }
    _recoveryQuestions[canonical] = securityQuestion.trim();
    _recoveryAnswers[canonical] =
        _hashSecret(securityAnswer.trim().toLowerCase());
    _persistSnapshot();
  }

  @override
  AuthUserEntity changeParentPassword({
    required String username,
    required String currentPassword,
    required String newPassword,
  }) {
    final canonical = UsernameRules.normalize(username);
    final index = _accounts.indexWhere(
      (account) => account.user.username == canonical,
    );
    if (index < 0 ||
        _accounts[index].user.role != UserRole.parent ||
        !_verifySecret(currentPassword, _accounts[index].passwordHash)) {
      throw const InvalidCredentialsFailure();
    }
    if (newPassword.length < 12 || newPassword.length > 128) {
      throw const AuthServiceFailure();
    }
    final account = _accounts[index];
    final user = AuthUserEntity(
      id: account.user.id,
      username: account.user.username,
      fullName: account.user.fullName,
      role: account.user.role,
      status: account.user.status,
      school: account.user.school,
      mustChangePassword: false,
      sessionCacheMinutes: account.user.sessionCacheMinutes,
      relation: account.user.relation,
    );
    _accounts[index] = DemoAccount(
      user: user,
      passwordHash: _hashSecret(newPassword),
      linkedStudentUsername: account.linkedStudentUsername,
      gradeSection: account.gradeSection,
      gradeVerified: account.gradeVerified,
      gender: account.gender,
    );
    _persistSnapshot();
    return user;
  }

  @override
  AuthUserEntity changeStudentPassword({
    required String username,
    required String currentPassword,
    required String newPassword,
  }) {
    final canonical = UsernameRules.normalize(username);
    final index = _accounts.indexWhere(
      (account) => account.user.username == canonical,
    );
    if (index < 0 ||
        _accounts[index].user.role != UserRole.student ||
        !_verifySecret(currentPassword, _accounts[index].passwordHash)) {
      throw const InvalidCredentialsFailure();
    }
    if (newPassword.length < 12 || newPassword.length > 128) {
      throw const AuthServiceFailure();
    }
    final account = _accounts[index];
    final updatedUser = AuthUserEntity(
      id: account.user.id,
      username: account.user.username,
      fullName: account.user.fullName,
      role: account.user.role,
      status: account.user.status,
      school: account.user.school,
      mustChangePassword: false,
      sessionCacheMinutes: account.user.sessionCacheMinutes,
    );
    _accounts[index] = DemoAccount(
      user: updatedUser,
      passwordHash: _hashSecret(newPassword),
      linkedStudentUsername: account.linkedStudentUsername,
      gradeSection: account.gradeSection,
      gradeVerified: account.gradeVerified,
      gender: account.gender,
    );
    _persistSnapshot();
    return updatedUser;
  }

  @override
  void deleteAccount(String username) {
    final normalizedUsername = username.trim().toLowerCase();
    final previousLength = _accounts.length;
    _accounts.removeWhere(
      (account) => account.user.username.toLowerCase() == normalizedUsername,
    );
    if (_accounts.length == previousLength) {
      throw const AuthServiceFailure();
    }
    for (var index = 0; index < _accounts.length; index++) {
      final account = _accounts[index];
      if (account.linkedStudentUsername?.toLowerCase() == normalizedUsername) {
        _accounts[index] = DemoAccount(
          user: account.user,
          passwordHash: account.passwordHash,
          gradeSection: account.gradeSection,
          gradeVerified: account.gradeVerified,
        );
      }
    }
    _results.removeWhere(
      (result) => result.username.toLowerCase() == normalizedUsername,
    );
    _studyPlans.removeWhere(
      (plan) => plan.username.toLowerCase() == normalizedUsername,
    );
    _parentLinks.removeWhere(
      (link) =>
          link.parentUsername.toLowerCase() == normalizedUsername ||
          link.studentUsername.toLowerCase() == normalizedUsername,
    );
    _recoveryAnswers.remove(normalizedUsername);
    _recoveryQuestions.remove(normalizedUsername);
    _registrationDetails.remove(normalizedUsername);
    _persistSnapshot();
  }

  @override
  DemoAccount createTeacher({
    required String fullName,
    required String username,
    required String password,
    bool mustChangePassword = false,
    String securityQuestion = 'What was the name of your first school?',
    String securityAnswer = 'password123',
  }) {
    final canonical = UsernameRules.normalize(username);
    if (!UsernameRules.isValidCanonical(canonical)) {
      throw const AuthServiceFailure();
    }
    if (_findAccount(canonical) != null) throw const UsernameTakenFailure();
    _addAccount(
      canonical,
      fullName,
      UserRole.teacher,
      password: password,
      securityQuestion: securityQuestion,
      securityAnswer: securityAnswer,
      mustChangePassword: mustChangePassword,
    );
    _persistSnapshot();
    return _accounts.last;
  }

  @override
  void resetPassword(String username, String password) {
    final canonical = UsernameRules.normalize(username);
    final index =
        _accounts.indexWhere((account) => account.user.username == canonical);
    if (index < 0) throw const AuthServiceFailure();
    final old = _accounts[index];
    _accounts[index] = DemoAccount(
      user: AuthUserEntity(
        id: old.user.id,
        username: old.user.username,
        fullName: old.user.fullName,
        role: old.user.role,
        status: old.user.status,
        school: old.user.school,
        mustChangePassword: true,
        sessionCacheMinutes: old.user.sessionCacheMinutes,
        specialization: old.user.specialization,
      ),
      passwordHash: _hashSecret(password),
      linkedStudentUsername: old.linkedStudentUsername,
      gradeSection: old.gradeSection,
      gradeVerified: old.gradeVerified,
    );
    _persistSnapshot();
  }

  @override
  void completeCredentialSetup({
    required String username,
    required String newPassword,
    required String securityQuestion,
    required String securityAnswer,
  }) {
    final canonical = UsernameRules.normalize(username);
    final index = _accounts.indexWhere(
      (account) => account.user.username == canonical,
    );
    if (index < 0) throw const AuthServiceFailure();
    final old = _accounts[index];
    _accounts[index] = DemoAccount(
      user: AuthUserEntity(
        id: old.user.id,
        username: old.user.username,
        fullName: old.user.fullName,
        role: old.user.role,
        status: old.user.status,
        school: old.user.school,
        mustChangePassword: false,
        sessionCacheMinutes: old.user.sessionCacheMinutes,
        specialization: old.user.specialization,
      ),
      passwordHash: _hashSecret(newPassword),
      linkedStudentUsername: old.linkedStudentUsername,
      gradeSection: old.gradeSection,
      gradeVerified: old.gradeVerified,
    );
    _recoveryQuestions[canonical] = securityQuestion;
    _recoveryAnswers[canonical] = _hashSecret(securityAnswer.toLowerCase());
    _persistSnapshot();
  }

  @override
  AuthUserEntity updateTeacherProfile({
    required String username,
    required String fullName,
    required String specialization,
  }) {
    final account = _findAccount(UsernameRules.normalize(username));
    if (account == null || account.user.role != UserRole.teacher) {
      throw const AuthServiceFailure();
    }
    return updateAccountProfile(
      username: account.user.username,
      fullName: fullName,
      specialization: specialization,
    ).user;
  }

  @override
  void updateTeacherSecurityQuestion({
    required String username,
    required String securityQuestion,
    required String securityAnswer,
  }) {
    final account = _findAccount(UsernameRules.normalize(username));
    if (account == null || account.user.role != UserRole.teacher) {
      throw const AuthServiceFailure();
    }
    _recoveryQuestions[account.user.username] = securityQuestion.trim();
    _recoveryAnswers[account.user.username] =
        _hashSecret(securityAnswer.trim().toLowerCase());
    _persistSnapshot();
  }

  @override
  AuthUserEntity changeTeacherPassword({
    required String username,
    required String currentPassword,
    required String newPassword,
  }) {
    final canonical = UsernameRules.normalize(username);
    final index = _accounts.indexWhere(
      (account) => account.user.username == canonical,
    );
    if (index < 0 ||
        _accounts[index].user.role != UserRole.teacher ||
        !_verifySecret(currentPassword, _accounts[index].passwordHash)) {
      throw const InvalidCredentialsFailure();
    }
    final account = _accounts[index];
    _accounts[index] = DemoAccount(
      user: AuthUserEntity(
        id: account.user.id,
        username: account.user.username,
        fullName: account.user.fullName,
        role: account.user.role,
        status: account.user.status,
        school: account.user.school,
        mustChangePassword: false,
        sessionCacheMinutes: account.user.sessionCacheMinutes,
        specialization: account.user.specialization,
      ),
      passwordHash: _hashSecret(newPassword),
      linkedStudentUsername: account.linkedStudentUsername,
      gradeSection: account.gradeSection,
      gradeVerified: account.gradeVerified,
    );
    _persistSnapshot();
    return _accounts[index].user;
  }

  DemoAccount? _findAccount(String username) {
    for (final account in _accounts) {
      if (account.user.username == username) return account;
    }
    return null;
  }

  DemoMaterial _withMaterialId(DemoMaterial material) {
    final id =
        material.id.isEmpty ? 'material-${_nextMaterialId++}' : material.id;
    return DemoMaterial(
      id: id,
      subject: canonicalSaamepSubject(material.subject),
      grade: material.grade,
      examYear: material.examYear,
      chapter: material.chapter,
      title: material.title,
      kind: material.kind,
      content: material.content,
      fileName: material.fileName,
      fileDataBase64: material.fileDataBase64,
      fileStorageKey: material.fileStorageKey,
      sourceType: material.sourceType,
      description: material.description,
      durationSeconds: material.durationSeconds,
      thumbnailUrl: material.kind == 'Video URL' ||
              material.kind.toLowerCase().contains('youtube')
          ? youtubeThumbnailUrl(material.content)
          : material.thumbnailUrl,
      contentJson: material.contentJson,
      authorOrSource: material.authorOrSource,
      materialType: material.materialType,
      fileFormat: material.fileFormat,
      fileSizeLabel: material.fileSizeLabel,
      isPublished: material.isPublished,
      titleAm: material.titleAm,
      descriptionAm: material.descriptionAm,
      chapterAm: material.chapterAm,
      contentAm: material.contentAm,
    );
  }

  DemoQuestion _withQuestionId(DemoQuestion question) {
    final id =
        question.id.isEmpty ? 'question-${_nextQuestionId++}' : question.id;
    return DemoQuestion(
      id: id,
      subject: canonicalSaamepSubject(question.subject),
      grade: question.grade,
      chapter: question.chapter,
      prompt: question.prompt,
      options: List.unmodifiable(question.options),
      correctIndex: question.correctIndex,
      explanation: question.explanation,
      assessmentType: question.assessmentType,
      quizId: question.quizId,
      chapterAm: question.chapterAm ?? _demoChapterAm(question.chapter),
      promptAm: question.promptAm,
      optionsAm: question.optionsAm == null
          ? null
          : List.unmodifiable(question.optionsAm!),
      explanationAm: question.explanationAm,
    );
  }

  List<String> _resourcesFor(String subject, List<String> chapters) =>
      _materials
          .where((material) =>
              canonicalSaamepSubject(material.subject) ==
                  canonicalSaamepSubject(subject) &&
              chapters.contains(material.chapter))
          .map((material) => material.id)
          .toList(growable: false);

  void _replaceLinkedStudent(DemoAccount parent, String studentUsername) {
    final index =
        _accounts.indexWhere((item) => item.user.id == parent.user.id);
    if (index < 0) return;
    _accounts[index] = DemoAccount(
      user: parent.user,
      passwordHash: parent.passwordHash,
      linkedStudentUsername: studentUsername,
      gradeSection: parent.gradeSection,
      gradeVerified: parent.gradeVerified,
    );
  }

  String _gradeFromSection(String? gradeSection) {
    return _normalizeGrade(gradeSection ?? '');
  }

  String _normalizeGrade(String grade) {
    if (!AppConstants.isGradeSection(grade)) return '';
    return AppConstants.normalizeGrade(grade).toLowerCase();
  }

  String _bookProgressKey(String username, String materialId) =>
      '${username.toLowerCase()}|$materialId';

  String _explanationKey(String username, String questionId, String choice) =>
      '${username.toLowerCase()}|$questionId|$choice';

  String _hashSecret(String value) => BCrypt.hashpw(
        sha256.convert(utf8.encode(value.trim().toLowerCase())).toString(),
        BCrypt.gensalt(logRounds: 12),
      );

  bool _verifySecret(String value, String hash) => BCrypt.checkpw(
        sha256.convert(utf8.encode(value.trim().toLowerCase())).toString(),
        hash,
      );

  bool _isBcryptHash(String value) =>
      RegExp(r'^\$2[aby]\$\d\d\$').hasMatch(value);

  void _persistSnapshot() {
    writeDemoSnapshot(
      _snapshotKey,
      jsonEncode({
        'version': 2,
        'approvalRequired': _approvalRequired,
        'atRiskThreshold': _atRiskThreshold,
        'sessionCacheMinutes': _sessionCacheMinutes,
        'nextMaterialId': _nextMaterialId,
        'nextQuestionId': _nextQuestionId,
        'nextQuizId': _nextQuizId,
        'nextPlanId': _nextPlanId,
        'accounts': _accounts.map((account) {
          final user = account.user;
          return {
            'id': user.id,
            'username': user.username,
            'fullName': user.fullName,
            'role': user.role.name,
            'status': user.status.name,
            'school': user.school,
            'mustChangePassword': user.mustChangePassword,
            'sessionCacheMinutes': user.sessionCacheMinutes,
            'specialization': user.specialization,
            'relation': user.relation,
            'parentIdCode': user.parentIdCode,
            'passwordHash': account.passwordHash,
            'linkedStudentUsername': account.linkedStudentUsername,
            'gradeSection': account.gradeSection,
            'gradeVerified': account.gradeVerified,
            'gender': account.gender,
            'email': registrationDetailsFor(user.username).email,
            'proofReference':
                registrationDetailsFor(user.username).proofReference,
            'parentId': registrationDetailsFor(user.username).parentId,
            'requestedLinkedStudentUsername': registrationDetailsFor(
              user.username,
            ).linkedStudentUsername,
          };
        }).toList(),
        'materials': _materials
            .map((item) => {
                  'id': item.id,
                  'subject': item.subject,
                  'grade': item.grade,
                  'examYear': item.examYear,
                  'chapter': item.chapter,
                  'title': item.title,
                  'kind': item.kind,
                  'content': item.content,
                  'fileName': item.fileName,
                  'fileDataBase64': item.fileDataBase64,
                  'fileStorageKey': item.fileStorageKey,
                  'sourceType': item.sourceType,
                  'description': item.description,
                  'durationSeconds': item.durationSeconds,
                  'thumbnailUrl': item.thumbnailUrl,
                  'contentJson': item.contentJson,
                  'authorOrSource': item.authorOrSource,
                  'materialType': item.materialType,
                  'fileFormat': item.fileFormat,
                  'fileSizeLabel': item.fileSizeLabel,
                  'isPublished': item.isPublished,
                  'titleAm': item.titleAm,
                  'descriptionAm': item.descriptionAm,
                  'chapterAm': item.chapterAm,
                  'contentAm': item.contentAm,
                })
            .toList(),
        'materialProgress': _materialProgress.values
            .map((item) => {
                  'username': item.username,
                  'materialId': item.materialId,
                  'lastChapterIndex': item.lastChapterIndex,
                  'progressPercent': item.progressPercent,
                  'isCompleted': item.isCompleted,
                  'lastReadAt': item.lastReadAt.toIso8601String(),
                })
            .toList(),
        'offlineMaterials': _offlineMaterials.entries
            .map((entry) => {
                  'username': entry.key,
                  'materialIds': entry.value.toList(),
                })
            .toList(),
        'aiExplanations': _aiExplanations,
        'questions': _questions
            .map((item) => {
                  'id': item.id,
                  'subject': item.subject,
                  'grade': item.grade,
                  'chapter': item.chapter,
                  'prompt': item.prompt,
                  'options': item.options,
                  'correctIndex': item.correctIndex,
                  'explanation': item.explanation,
                  'chapterAm': item.chapterAm,
                  'promptAm': item.promptAm,
                  'optionsAm': item.optionsAm,
                  'explanationAm': item.explanationAm,
                  'assessmentType': item.assessmentType,
                  'quizId': item.quizId,
                })
            .toList(),
        'quizzes': _quizzes
            .map((item) => {
                  'id': item.id,
                  'subject': item.subject,
                  'grade': item.grade,
                  'title': item.title,
                  'titleAm': item.titleAm,
                  'chapter': item.chapter,
                  'chapterAm': item.chapterAm,
                  'durationMinutes': item.durationMinutes,
                  'isPublished': item.isPublished,
                  'createdAt': item.createdAt.toIso8601String(),
                  'createdBy': item.createdBy,
                  'examType': item.examType,
                  'examYear': item.examYear,
                  'difficulty': item.difficulty,
                  'examMode': item.examMode,
                  'isComprehensive': item.isComprehensive,
                })
            .toList(),
        'results': _results
            .map((item) => {
                  'username': item.username,
                  'subject': item.subject,
                  'score': item.score,
                  'total': item.total,
                  'completedAt': item.completedAt.toIso8601String(),
                  'weakChapters': item.weakChapters,
                  'answers': item.answers,
                  'assessmentType': item.assessmentType,
                  'quizId': item.quizId,
                  'quizTitle': item.quizTitle,
                })
            .toList(),
        'parentLinks': _parentLinks
            .map((item) => {
                  'id': item.id,
                  'parentUsername': item.parentUsername,
                  'studentUsername': item.studentUsername,
                  'status': item.status.name,
                  'createdAt': item.createdAt.toIso8601String(),
                })
            .toList(),
        'studyPlans': _studyPlans
            .map((item) => {
                  'id': item.id,
                  'username': item.username,
                  'subject': item.subject,
                  'durationDays': item.durationDays,
                  'weakChapters': item.weakChapters,
                  'createdAt': item.createdAt.toIso8601String(),
                  'title': item.title,
                  'titleAm': item.titleAm,
                  'guidance': item.guidance,
                  'guidanceAm': item.guidanceAm,
                  'resourceIds': item.resourceIds,
                  'grade': item.grade,
                  'weakTopic': item.weakTopic,
                  'weakTopicAm': item.weakTopicAm,
                  'dailyFocus': item.dailyFocus,
                  'dailyFocusAm': item.dailyFocusAm,
                  'weakChaptersAm': item.weakChaptersAm,
                  'videoIds': item.videoIds,
                  'quizIds': item.quizIds,
                  'completedDays': item.completedDays,
                  'assignedByTeacher': item.assignedByTeacher,
                  'triggerScore': item.triggerScore,
                  'triggerAssessment': item.triggerAssessment,
                  'triggerAssessmentAm': item.triggerAssessmentAm,
                })
            .toList(),
        'recoveryQuestions': _recoveryQuestions,
        'recoveryAnswerHashes': _recoveryAnswers,
      }),
    );
    notifyListeners();
  }

  void _restoreSnapshot(String raw) {
    final snapshot = _snapshotMap(jsonDecode(raw));
    final version = snapshot['version'];
    if (version != 1 && version != 2) {
      throw const FormatException(
          'The local demo snapshot version is unsupported.');
    }
    var credentialsMigrated = version == 1;
    _approvalRequired = _snapshotBool(
      snapshot['approvalRequired'],
      defaultValue: true,
    );
    _atRiskThreshold = _snapshotInt(
      snapshot['atRiskThreshold'],
      defaultValue: 50,
    );
    _sessionCacheMinutes = snapshot['sessionCacheMinutes'] == null
        ? 1440
        : _snapshotInt(snapshot['sessionCacheMinutes']);
    _nextMaterialId = _snapshotInt(snapshot['nextMaterialId'], defaultValue: 6);
    _nextQuestionId = _snapshotInt(snapshot['nextQuestionId'], defaultValue: 7);
    _nextQuizId = snapshot['nextQuizId'] == null
        ? 1
        : _snapshotInt(snapshot['nextQuizId']);
    _nextPlanId = _snapshotInt(snapshot['nextPlanId'], defaultValue: 1);

    _accounts
      ..clear()
      ..addAll(_snapshotList(snapshot['accounts']).map((item) {
        final row = _snapshotMap(item);
        final role = UserRole.values.firstWhere(
          (value) => value.name == _snapshotString(row['role']),
        );
        final statusName = _snapshotString(row['status']);
        final status = statusName == 'blocked'
            ? AccountStatus.suspended
            : AccountStatus.values.firstWhere(
                (value) => value.name == statusName,
              );
        final storedPasswordHash = _snapshotString(
          row['passwordHash'] ?? row['password'],
        );
        final passwordHash = _isBcryptHash(storedPasswordHash)
            ? storedPasswordHash
            : _hashSecret(storedPasswordHash);
        if (!_isBcryptHash(storedPasswordHash)) credentialsMigrated = true;
        final username = _snapshotString(row['username']);
        _registrationDetails[username.toLowerCase()] = DemoRegistrationDetails(
          email: _snapshotNullableString(row['email']) ??
              '$username@demo.saamep.invalid',
          proofReference: _snapshotNullableString(row['proofReference']),
          parentId: _snapshotNullableString(row['parentId']),
          linkedStudentUsername: _snapshotNullableString(
            row['requestedLinkedStudentUsername'],
          ),
        );
        return DemoAccount(
          user: AuthUserEntity(
            id: _snapshotString(row['id']),
            username: _snapshotString(row['username']),
            fullName: _snapshotString(row['fullName']),
            role: role,
            status: status,
            school: _snapshotString(row['school']),
            mustChangePassword: _snapshotBool(
              row['mustChangePassword'],
              defaultValue: false,
            ),
            sessionCacheMinutes: _snapshotInt(row['sessionCacheMinutes']),
            specialization: _snapshotNullableString(row['specialization']),
            relation: _snapshotNullableString(row['relation']),
            parentIdCode: _snapshotNullableString(row['parentIdCode']) ??
                (role == UserRole.parent &&
                        _snapshotString(row['username']) == 'parent_mengstu'
                    ? 'MAU-PARENT-001'
                    : null),
          ),
          passwordHash: passwordHash,
          linkedStudentUsername: _snapshotNullableString(
            row['linkedStudentUsername'],
          ),
          gradeSection: _snapshotNullableString(row['gradeSection']),
          gradeVerified: row['gradeVerified'] is bool
              ? row['gradeVerified'] as bool
              : role == UserRole.student &&
                  row['username'] == 'seble' &&
                  status == AccountStatus.active,
          gender: _snapshotNullableString(row['gender']),
        );
      }));

    _materials
      ..clear()
      ..addAll(_snapshotList(snapshot['materials']).map((item) {
        final row = _snapshotMap(item);
        final subject = canonicalSaamepSubject(_snapshotString(row['subject']));
        final chapter = _snapshotString(row['chapter']);
        final title = _snapshotString(row['title']);
        final materialType = _snapshotNullableString(row['materialType']);
        return DemoMaterial(
          id: _snapshotString(row['id']),
          subject: subject,
          grade: _snapshotString(row['grade']),
          examYear: _snapshotNullableString(row['examYear']),
          chapter: chapter,
          title: title,
          kind: _snapshotString(row['kind']),
          content: _snapshotString(row['content']),
          fileName: _snapshotNullableString(row['fileName']),
          fileDataBase64: _snapshotNullableString(row['fileDataBase64']),
          fileStorageKey: _snapshotNullableString(row['fileStorageKey']),
          sourceType: row['sourceType'] == null
              ? 'upload'
              : _snapshotString(row['sourceType']),
          description: _snapshotNullableString(row['description']),
          durationSeconds: row['durationSeconds'] == null
              ? null
              : _snapshotInt(row['durationSeconds']),
          thumbnailUrl: _snapshotNullableString(row['thumbnailUrl']),
          contentJson: row['contentJson'] == null
              ? null
              : _snapshotMap(row['contentJson']),
          authorOrSource: _snapshotNullableString(row['authorOrSource']),
          materialType: materialType,
          fileFormat: _snapshotNullableString(row['fileFormat']),
          fileSizeLabel: _snapshotNullableString(row['fileSizeLabel']),
          isPublished: row['isPublished'] == null
              ? true
              : _snapshotBool(row['isPublished'], defaultValue: true),
          titleAm: _snapshotNullableString(row['titleAm']) ??
              _demoMaterialTitleAmharic(
                title,
                subject: subject,
                materialType: materialType,
              ),
          descriptionAm: _snapshotNullableString(row['descriptionAm']),
          chapterAm: _snapshotNullableString(row['chapterAm']) ??
              _demoChapterAm(chapter),
          contentAm: _snapshotNullableString(row['contentAm']),
        );
      }));

    _materialProgress
      ..clear()
      ..addEntries(
        _snapshotList(snapshot['materialProgress'] ?? const []).map((item) {
          final row = _snapshotMap(item);
          final progress = DemoMaterialProgress(
            username: _snapshotString(row['username']),
            materialId: _snapshotString(row['materialId']),
            lastChapterIndex: _snapshotInt(row['lastChapterIndex']),
            progressPercent: (row['progressPercent'] as num).toDouble(),
            isCompleted: _snapshotBool(
              row['isCompleted'],
              defaultValue: false,
            ),
            lastReadAt: _snapshotDate(row['lastReadAt']),
          );
          return MapEntry(
            _bookProgressKey(progress.username, progress.materialId),
            progress,
          );
        }),
      );
    _offlineMaterials
      ..clear()
      ..addEntries(
        _snapshotList(snapshot['offlineMaterials'] ?? const []).map((item) {
          final row = _snapshotMap(item);
          return MapEntry(
            _snapshotString(row['username']).toLowerCase(),
            _snapshotStringList(row['materialIds']).toSet(),
          );
        }),
      );
    _aiExplanations
      ..clear()
      ..addEntries(
        _snapshotMap(snapshot['aiExplanations'] ?? const {}).entries.map(
              (entry) => MapEntry(entry.key, _snapshotString(entry.value)),
            ),
      );

    _questions
      ..clear()
      ..addAll(_snapshotList(snapshot['questions']).map((item) {
        final row = _snapshotMap(item);
        final prompt = _snapshotString(row['prompt']);
        final questionTranslation = _demoAmharicQuestions[prompt];
        return DemoQuestion(
          id: _snapshotString(row['id']),
          subject: canonicalSaamepSubject(_snapshotString(row['subject'])),
          grade: _snapshotString(row['grade']),
          chapter: _snapshotString(row['chapter']),
          prompt: prompt,
          options: _snapshotStringList(row['options']),
          correctIndex: _snapshotInt(row['correctIndex']),
          explanation: _snapshotString(row['explanation']),
          assessmentType: row['assessmentType'] == null
              ? 'Quiz'
              : _snapshotString(row['assessmentType']),
          quizId: _snapshotNullableString(row['quizId']),
          chapterAm: _snapshotNullableString(row['chapterAm']) ??
              _demoChapterAm(_snapshotString(row['chapter'])),
          promptAm: _snapshotNullableString(row['promptAm']) ??
              questionTranslation?.$1,
          optionsAm: row['optionsAm'] == null
              ? questionTranslation?.$2
              : _snapshotStringList(row['optionsAm']),
          explanationAm: _snapshotNullableString(row['explanationAm']) ??
              questionTranslation?.$3,
        );
      }));

    _quizzes
      ..clear()
      ..addAll(_snapshotList(snapshot['quizzes'] ?? const []).map((item) {
        final row = _snapshotMap(item);
        final title = _snapshotString(row['title']);
        final chapter = _snapshotString(row['chapter']);
        return DemoQuiz(
          id: _snapshotString(row['id']),
          subject: canonicalSaamepSubject(_snapshotString(row['subject'])),
          grade: _snapshotString(row['grade']),
          title: title,
          chapter: chapter,
          durationMinutes: _snapshotInt(row['durationMinutes']),
          isPublished: _snapshotBool(row['isPublished'], defaultValue: true),
          createdAt: _snapshotDate(row['createdAt']),
          createdBy: _snapshotString(row['createdBy']),
          examType: row['examType'] == null
              ? 'CHAPTER_QUIZ'
              : _snapshotString(row['examType']),
          examYear: _snapshotNullableString(row['examYear']),
          difficulty: row['difficulty'] == null
              ? 'Standard'
              : _snapshotString(row['difficulty']),
          examMode: row['examMode'] == null
              ? 'practice'
              : _snapshotString(row['examMode']),
          isComprehensive: _snapshotBool(
            row['isComprehensive'],
            defaultValue: false,
          ),
          titleAm: _snapshotNullableString(row['titleAm']) ??
              _demoQuizTitleAmharic(title),
          chapterAm: _snapshotNullableString(row['chapterAm']) ??
              _demoChapterAm(chapter),
        );
      }));

    _results
      ..clear()
      ..addAll(_snapshotList(snapshot['results']).map((item) {
        final row = _snapshotMap(item);
        return DemoQuizResult(
          username: _snapshotString(row['username']),
          subject: canonicalSaamepSubject(_snapshotString(row['subject'])),
          score: _snapshotInt(row['score']),
          total: _snapshotInt(row['total']),
          completedAt: _snapshotDate(row['completedAt']),
          weakChapters: row['weakChapters'] == null
              ? const []
              : _snapshotStringList(row['weakChapters']),
          answers: row['answers'] == null
              ? const []
              : _snapshotIntList(row['answers']),
          assessmentType: row['assessmentType'] == null
              ? 'Quiz'
              : _snapshotString(row['assessmentType']),
          quizId: _snapshotNullableString(row['quizId']),
          quizTitle: _snapshotNullableString(row['quizTitle']),
        );
      }));

    _parentLinks
      ..clear()
      ..addAll(_snapshotList(snapshot['parentLinks']).map((item) {
        final row = _snapshotMap(item);
        final statusName = _snapshotString(row['status']);
        return DemoParentLink(
          id: _snapshotString(row['id']),
          parentUsername: _snapshotString(row['parentUsername']),
          studentUsername: _snapshotString(row['studentUsername']),
          status: statusName == 'blocked'
              ? AccountStatus.suspended
              : AccountStatus.values.firstWhere(
                  (value) => value.name == statusName,
                ),
          createdAt: _snapshotDate(row['createdAt']),
        );
      }));

    _studyPlans
      ..clear()
      ..addAll(_snapshotList(snapshot['studyPlans']).map((item) {
        final row = _snapshotMap(item);
        return DemoStudyPlan(
          id: _snapshotString(row['id']),
          username: _snapshotString(row['username']),
          subject: canonicalSaamepSubject(_snapshotString(row['subject'])),
          durationDays: _snapshotInt(row['durationDays']),
          weakChapters: _snapshotStringList(row['weakChapters']),
          createdAt: _snapshotDate(row['createdAt']),
          title: _snapshotNullableString(row['title']),
          titleAm: _snapshotNullableString(row['titleAm']),
          guidance:
              row['guidance'] == null ? '' : _snapshotString(row['guidance']),
          guidanceAm: _snapshotNullableString(row['guidanceAm']),
          resourceIds: row['resourceIds'] == null
              ? const []
              : _snapshotStringList(row['resourceIds']),
          grade:
              row['grade'] == null ? 'Grade 8' : _snapshotString(row['grade']),
          weakTopic: row['weakTopic'] == null
              ? null
              : _snapshotString(row['weakTopic']),
          weakTopicAm: _snapshotNullableString(row['weakTopicAm']),
          dailyFocus: row['dailyFocus'] == null
              ? const []
              : _snapshotStringList(row['dailyFocus']),
          dailyFocusAm: row['dailyFocusAm'] == null
              ? const []
              : _snapshotStringList(row['dailyFocusAm']),
          weakChaptersAm: row['weakChaptersAm'] == null
              ? const []
              : _snapshotStringList(row['weakChaptersAm']),
          videoIds: row['videoIds'] == null
              ? const []
              : _snapshotStringList(row['videoIds']),
          quizIds: row['quizIds'] == null
              ? const []
              : _snapshotStringList(row['quizIds']),
          completedDays: row['completedDays'] == null
              ? const []
              : _snapshotList(row['completedDays'])
                  .map(_snapshotInt)
                  .toList(growable: false),
          assignedByTeacher: row['assignedByTeacher'] == null
              ? true
              : row['assignedByTeacher'] == true,
          triggerScore: row['triggerScore'] == null
              ? null
              : _snapshotInt(row['triggerScore']),
          triggerAssessment: row['triggerAssessment'] == null
              ? null
              : _snapshotString(row['triggerAssessment']),
          triggerAssessmentAm:
              _snapshotNullableString(row['triggerAssessmentAm']),
        );
      }));

    _recoveryQuestions
      ..clear()
      ..addAll(_snapshotStringMap(snapshot['recoveryQuestions']));
    final storedRecoveryAnswers = _snapshotStringMap(
      snapshot['recoveryAnswerHashes'] ?? snapshot['recoveryAnswers'],
    );
    _recoveryAnswers
      ..clear()
      ..addAll(storedRecoveryAnswers.map((username, answer) => MapEntry(
            username,
            _isBcryptHash(answer) ? answer : _hashSecret(answer),
          )));
    if (storedRecoveryAnswers.values.any((answer) => !_isBcryptHash(answer))) {
      credentialsMigrated = true;
    }
    _seedDemoCurriculumAssessments();
    if (credentialsMigrated) _persistSnapshot();
  }

  Map<String, String> _snapshotStringMap(Object? value) {
    final map = _snapshotMap(value);
    return map.map(
      (key, item) => MapEntry(key, _snapshotString(item)),
    );
  }

  Map<String, Object?> _snapshotMap(Object? value) {
    if (value is Map<String, Object?>) return value;
    if (value is Map) return Map<String, Object?>.from(value);
    throw const FormatException(
        'The local demo snapshot contains an invalid object.');
  }

  List<Object?> _snapshotList(Object? value) {
    if (value is List) return value.cast<Object?>();
    throw const FormatException(
        'The local demo snapshot contains an invalid list.');
  }

  List<String> _snapshotStringList(Object? value) =>
      _snapshotList(value).map(_snapshotString).toList(growable: false);

  List<int> _snapshotIntList(Object? value) =>
      _snapshotList(value).map(_snapshotInt).toList(growable: false);

  String _snapshotString(Object? value) {
    if (value is String) return value;
    throw const FormatException(
        'The local demo snapshot contains invalid text.');
  }

  String? _snapshotNullableString(Object? value) {
    if (value == null) return null;
    return _snapshotString(value);
  }

  int _snapshotInt(Object? value, {int defaultValue = 0}) {
    if (value is int) return value;
    if (value == null) return defaultValue;
    throw const FormatException(
        'The local demo snapshot contains an invalid integer.');
  }

  bool _snapshotBool(Object? value, {bool defaultValue = false}) {
    if (value is bool) return value;
    if (value == null) return defaultValue;
    throw const FormatException(
        'The local demo snapshot contains an invalid flag.');
  }

  DateTime _snapshotDate(Object? value) {
    if (value is String) {
      final date = DateTime.tryParse(value);
      if (date != null) return date;
    }
    throw const FormatException(
        'The local demo snapshot contains an invalid date.');
  }
}

String _demoSubjectAmharic(String subject) => switch (subject) {
      'Mathematics' => 'ሒሳብ',
      'English' => 'እንግሊዝኛ',
      'General Science' => 'አጠቃላይ ሳይንስ',
      'ሕብረተሰብ' || 'Social Studies' => 'ሕብረተሰብ',
      'Citizenship' => 'ዜግነት',
      'Amharic' || 'አማርኛ' => 'አማርኛ',
      _ => subject,
    };

String _demoBookTypeAmharic(String type) => switch (type) {
      'textbook' => 'የተማሪ መጽሐፍ',
      'recommendation' => 'የሚመከር ንባብ',
      'pdf_note' => 'የጥናት ማስታወሻዎች',
      _ => type,
    };

String _demoBookContentAmharic(String subject) => switch (subject) {
      'Mathematics' =>
        'ምክንያታዊ ቁጥሮች በa/b መልክ ሊጻፉ ይችላሉ፤ a እና b ኢንቲጀር ቁጥሮች ሲሆኑ b ዜሮ አይደለም። እኩል ክፍልፋዮች ተመሳሳይ እሴትን ይወክላሉ።',
      'English' =>
        'ጥሩ አንባቢ የጽሑፉን ዓላማ ይለያል፣ ዋና ሀሳቡን ያገኛል፣ ዝርዝሮችንም እንደ ማስረጃ ይጠቀማል።',
      'General Science' =>
        'ትክክለኛ ሙከራ አንድን ሁኔታ ብቻ ይቀይራል፣ ምልከታዎችን ይመዘግባል፣ ውጤቱንም በማስረጃ ያብራራል።',
      'ሕብረተሰብ' => 'ማህበረሰብ በጋራ የሚኖሩ ሰዎችን፣ ታሪክን፣ ባህልን እና ተቋማትን ያካትታል።',
      'Citizenship' =>
        'መብቶች ክብርን ይጠብቃሉ፤ ኃላፊነቶች ሰዎች እርስ በርስ እንዲከባበሩና የጋራ ቦታዎችን እንዲጠብቁ ያግዛሉ።',
      'አማርኛ' => 'የዓረፍተ ነገር ቃላት ትርጉም ይይዛሉ፤ ባለቤትና ግሳት የአረፍተ ነገሩን መሠረት ያበጃሉ።',
      _ => '',
    };

String? _demoMaterialTitleAmharic(
  String title, {
  required String subject,
  required String? materialType,
}) {
  if (materialType != null) {
    final titleSuffix = switch (materialType) {
      'textbook' => 'Student Textbook',
      'recommendation' => 'Recommended Reading',
      'pdf_note' => 'Study Notes',
      _ => null,
    };
    if (titleSuffix != null) {
      return '8ኛ ክፍል ${_demoSubjectAmharic(subject)} ${_demoBookTypeAmharic(materialType)}';
    }
  }
  const initialMaterials = {
    'Rational numbers — study notes': 'የምክንያታዊ ቁጥሮች የጥናት ማስታወሻ',
    'Cell structure and function': 'የሕዋስ አወቃቀርና ተግባር',
    'Community and citizenship notes': 'ማህበረሰብና ዜግነት ማስታወሻዎች',
    'Rights and responsibilities': 'መብቶችና ኃላፊነቶች',
  };
  return initialMaterials[title] ?? _demoVideoTitleAmharic(title);
}

String? _demoVideoTitleAmharic(String title) => switch (title) {
      'Grade 8 Mathematics: Rational Numbers' => '8ኛ ክፍል ሒሳብ፡ ምክንያታዊ ቁጥሮች',
      'Grade 8 Mathematics: The Concept of Rational Numbers' =>
        '8ኛ ክፍል ሒሳብ፡ የምክንያታዊ ቁጥሮች ጽንሰ ሀሳብ',
      'English for Grade 8: Unit 1' => '8ኛ ክፍል እንግሊዝኛ፡ ምዕራፍ 1',
      'English for Grade 8: Unit 3 Part 1' => '8ኛ ክፍል እንግሊዝኛ፡ ምዕራፍ 3 ክፍል 1',
      'Grade 8 General Science: Unit 1' => '8ኛ ክፍል አጠቃላይ ሳይንስ፡ ምዕራፍ 1',
      'Grade 8 General Science: Composition of Matter' =>
        '8ኛ ክፍል አጠቃላይ ሳይንስ፡ የቁስ አካል አወቃቀር',
      'Grade 8 Social Studies: Forces Shaping the Earth' =>
        '8ኛ ክፍል ሕብረተሰብ፡ ምድርን የሚቀርጹ ኃይሎች',
      'Grade 8 Social Studies: Unit 2' => '8ኛ ክፍል ሕብረተሰብ፡ ምዕራፍ 2',
      'Grade 8 Citizenship: State and Government' =>
        '8ኛ ክፍል ዜግነት፡ መንግሥትና አስተዳደር',
      'Grade 8 Citizenship: The Concept of Democracy' =>
        '8ኛ ክፍል ዜግነት፡ የዴሞክራሲ ጽንሰ ሀሳብ',
      '8ኛ ክፍል አማርኛ: ምዕራፍ 1' => '8ኛ ክፍል አማርኛ፡ ምዕራፍ 1',
      '8ኛ ክፍል አማርኛ: ቅኔ እና የቅኔ አፈታት' => '8ኛ ክፍል አማርኛ፡ ቅኔና የቅኔ አፈታት',
      _ => _containsEthiopic(title) ? title : null,
    };

String? _demoQuizTitleAmharic(String title) {
  if (title == 'Chapter 1 Knowledge Check') {
    return 'የምዕራፍ 1 የእውቀት ፈተና';
  }
  if (title == 'Chapter 2 Application Quiz') {
    return 'የምዕራፍ 2 የተግባር ፈተና';
  }
  final yearMatch = RegExp(r'\((\d{4}) E\.C\.\)').firstMatch(title);
  if (yearMatch == null) return null;
  final year = yearMatch.group(1)!;
  if (title.startsWith('Grade 8 Regional Ministry Examination')) {
    return '8ኛ ክፍል የክልል ሚኒስቴር ፈተና ($year ዓ.ም.)';
  }
  if (title.startsWith('Grade Practice Exam') ||
      title.startsWith('Grade 8 Practice Exam')) {
    return 'የ8ኛ ክፍል ልምምድ ፈተና ($year ዓ.ም.)';
  }
  if (title.startsWith('Official Regional Timed Mock Exam')) {
    return '8ኛ ክፍል ይፋዊ የክልል የጊዜ ገደብ ያለው የልምምድ ፈተና ($year ዓ.ም.)';
  }
  if (title.startsWith('All-Subject Comprehensive Model Exam')) {
    return 'የሁሉም ትምህርቶች አጠቃላይ የሞዴል ፈተና ($year ዓ.ም.)';
  }
  return null;
}

String? _demoChapterAm(String chapter) => switch (chapter) {
      'Chapter 1' => 'ምዕራፍ 1',
      'Chapter 2' => 'ምዕራፍ 2',
      'Chapter 1: Foundations' ||
      'Chapter 1 Foundations' =>
        'ምዕራፍ 1፡ መሠረታዊ ጽንሰ ሀሳቦች',
      'Chapter 2: Applications' ||
      'Chapter 2 Applications' =>
        'ምዕራፍ 2፡ ተግባራዊ አተገባበር',
      'Regional examination' => 'የክልል ፈተና',
      'Regional mock examination' => 'የክልል ልምምድ ፈተና',
      'Comprehensive examination' => 'አጠቃላይ ፈተና',
      'Unit 1: Rational numbers' => 'ምዕራፍ 1፡ ምክንያታዊ ቁጥሮች',
      'Unit 1: Economic activities' => 'ምዕራፍ 1፡ የኢኮኖሚ እንቅስቃሴዎች',
      'Unit 3: Reading and language' => 'ምዕራፍ 3፡ ንባብና ቋንቋ',
      'Unit 1: General science' => 'ምዕራፍ 1፡ አጠቃላይ ሳይንስ',
      'Unit 2: Composition of matter' => 'ምዕራፍ 2፡ የቁስ አካል አወቃቀር',
      'Unit 1: Forces shaping Earth' => 'ምዕራፍ 1፡ ምድርን የሚቀርጹ ኃይሎች',
      'Unit 2: Ethiopian new curriculum' => 'ምዕራፍ 2፡ አዲሱ የኢትዮጵያ ሥርዓተ ትምህርት',
      'Unit 2: State and government' => 'ምዕራፍ 2፡ መንግሥትና አስተዳደር',
      'Unit 3: Democracy' => 'ምዕራፍ 3፡ ዴሞክራሲ',
      'Chapters 1-3' => 'ምዕራፍ 1–3',
      _ => _containsEthiopic(chapter) ? chapter : null,
    };

bool _containsEthiopic(String value) =>
    RegExp(r'[\u1200-\u137F]').hasMatch(value);

const Map<String, (String, List<String>, String)> _demoAmharicQuestions = {
  'Which action respects another learner’s right to speak?': (
    'የሌላ ተማሪን የመናገር መብት የሚያከብረው የትኛው ተግባር ነው?',
    [
      'ሳያቋርጡ ማዳመጥ',
      'ከእሱ በላይ መጮህ',
      'የእሱን ዕቃዎች መውሰድ',
      'የግል መረጃ ማጋራት',
    ],
    'በአክብሮት ማዳመጥ ሌሎች አስተያየታቸውን የመግለጽ መብታቸውን እንዲጠቀሙ ያስችላል።',
  ),
  'What is 3/4 + 1/8?': (
    '3/4 + 1/8 ስንት ነው?',
    ['4/12', '7/8', '1/2', '5/8'],
    'የጋራ መካፈያ ይጠቀሙ፦ 3/4 = 6/8። ከዚያ 6/8 + 1/8 = 7/8 ይሆናል።',
  ),
  'Which number is irrational?': (
    'ምክንያታዊ ያልሆነው ቁጥር የትኛው ነው?',
    ['0.25', '7/3', '√2', '-4'],
    '√2 እንደ ሁለት ኢንቲጀር ቁጥሮች ጥምርታ ሊገለጽ አይችልም፤ አስርዮሽ አጻጻፉም አያበቃም ወይም አይደጋገምም።',
  ),
  'Which cell part controls most cell activities?': (
    'አብዛኞቹን የሕዋስ ተግባራት የሚቆጣጠረው የሕዋስ ክፍል የትኛው ነው?',
    ['የሕዋስ ግድግዳ', 'ኒውክሊየስ', 'ቫኩዩል', 'ሳይቶፕላዝም'],
    'ኒውክሊየሱ የዘር መረጃን ይይዛል፣ ብዙ የሕዋስ ተግባራትንም ያስተባብራል።',
  ),
  'The main idea of a paragraph is its…': (
    'የአንቀጽ ዋና ሀሳብ ምንድን ነው?',
    ['በጣም አስፈላጊው ነጥብ', 'የመጨረሻው ሥርዓተ ነጥብ', 'ረጅሙ ቃል', 'የመጀመሪያው ምሳሌ ብቻ'],
    'ዋና ሀሳብ በአንቀጹ ዝርዝሮች የሚደገፈው ማዕከላዊ ነጥብ ነው።',
  ),
  'Which action best shows community participation?': (
    'የማህበረሰብ ተሳትፎን በተሻለ ሁኔታ የሚያሳየው ተግባር የትኛው ነው?',
    ['የአካባቢ ጉዳይን ችላ ማለት', 'ወሬ ማሰራጨት', 'በማህበረሰብ የጽዳት ሥራ መሳተፍ', 'የጋራ ሀብትን ማባከን'],
    'በማህበረሰብ የጽዳት ሥራ መሳተፍ ለጋራ ፍላጎት የሚደረግ ተግባራዊ አስተዋጽኦ ነው።',
  ),
  'Which is a responsible way to exercise a right?': (
    'መብትን በኃላፊነት የሚጠቀምበት መንገድ የትኛው ነው?',
    [
      'ሌሎች እንዳይናገሩ መከልከል',
      'አስተያየት ሲገልጹ ሌሎችን ማክበር',
      'ሁሉንም ደንቦች ችላ ማለት',
      'የሕዝብ ንብረትን ማበላሸት'
    ],
    'መብቶችን በፍትሃዊነት መጠቀም የሌሎችን መብትና ክብር ማክበርን ይጠይቃል።',
  ),
  'Which fraction is equivalent to 3/4?': (
    'ከ3/4 ጋር እኩል የሆነው ክፍልፋይ የትኛው ነው?',
    ['6/8', '3/8', '4/3', '5/8'],
    'የ3/4 ቁጥር አናትና ታችን በ2 ሲያባዙ 6/8 ይሆናል።',
  ),
  'What is the perimeter of a rectangle that is 5 cm long and 3 cm wide?': (
    'ርዝመቱ 5 ሴ.ሜ እና ወርዱ 3 ሴ.ሜ የሆነ አራት ማዕዘን ዙሪያ ስንት ነው?',
    ['8 ሴ.ሜ', '15 ሴ.ሜ', '16 ሴ.ሜ', '30 ሴ.ሜ'],
    'ዙሪያ = 2 × (ርዝመት + ወርድ)፤ 2 × (5 + 3) = 16 ሴ.ሜ።',
  ),
  'What is 25% of 80?': (
    'የ80 25% ስንት ነው?',
    ['15', '20', '25', '40'],
    '25% አንድ አራተኛ ነው፤ 80 ÷ 4 = 20።',
  ),
  'Which fraction is equal to 0.6?': (
    'ከ0.6 ጋር እኩል የሆነው ክፍልፋይ የትኛው ነው?',
    ['3/5', '6/100', '2/5', '5/6'],
    '0.6 = 6/10 ሲሆን በማቃለል 3/5 ይሆናል።',
  ),
  'Which sentence has correct subject-verb agreement?': (
    'የትኛው ዓረፍተ ነገር ትክክለኛ የባለቤትና ግስ ስምምነት አለው?',
    [
      'ተማሪዎቹ በየቀኑ ያጠናል።',
      'ተማሪው በየቀኑ ያጠናሉ።',
      'ተማሪዎቹ በየቀኑ ያጠናሉ።',
      'ተማሪው በየቀኑ እያጠና።',
    ],
    'ብዙ ቁጥር ያለው “ተማሪዎቹ” ከብዙ ቁጥር ግስ ጋር ይጣጣማል።',
  ),
  'What is the main idea of a paragraph?': (
    'የአንቀጽ ዋና ሀሳብ ምንድን ነው?',
    ['ትንሽ ዝርዝር', 'ዋናው ነጥብ', 'የመጨረሻው ሥርዓተ ነጥብ', 'አስቸጋሪ ቃላት ዝርዝር'],
    'ዋና ሀሳብ በአንቀጹ ዝርዝሮች የሚደገፈው ማዕከላዊ ነጥብ ነው።',
  ),
  'Which word is closest in meaning to “careful”?': (
    'ከ“ጥንቃቄ ያለው” ጋር በትርጉም የሚቀራረበው ቃል የትኛው ነው?',
    ['ተጠንቃቂ', 'ግዴለሽ', 'ጫጫታ የሚያደርግ', 'ፈጣን'],
    '“ተጠንቃቂ” ማለት ስህተትን ወይም አደጋን ለመከላከል በጥንቃቄ መሥራት ማለት ነው።',
  ),
  'Which punctuation mark usually ends a direct question?': (
    'ቀጥተኛ ጥያቄን ብዙ ጊዜ የሚያበቃው የትኛው ሥርዓተ ነጥብ ነው?',
    ['ነጠላ ሰረዝ', 'የጥያቄ ምልክት', 'ነጥብ', 'ሁለት ነጥብ'],
    'ቀጥተኛ ጥያቄ በጥያቄ ምልክት ያበቃል።',
  ),
  'Which variable should change in a fair test of how light affects seedlings?':
      (
    'ብርሃን በችግኞች ላይ ያለውን ተፅዕኖ በትክክል ለመፈተሽ የትኛው ተለዋዋጭ መቀየር አለበት?',
    ['የዘሩ ዓይነት', 'የብርሃን መጠን', 'የአፈሩ ዓይነት', 'የውሃ መጠን'],
    'ሌሎችን ሁኔታዎች እንዳሉ በመተው የብርሃን መጠንን ብቻ ይቀይሩ።',
  ),
  'Which tool is best for measuring the temperature of water?': (
    'የውሃን ሙቀት ለመለካት የትኛው መሣሪያ ተስማሚ ነው?',
    ['ቴርሞሜትር', 'ሚዛን', 'ማስመሪያ', 'ማጉያ መነጽር'],
    'ቴርሞሜትር ሙቀትን ይለካል።',
  ),
  'What do green plants use as a source of energy for photosynthesis?': (
    'አረንጓዴ ተክሎች ለፎቶሲንተሲስ ኃይልን ከየት ያገኛሉ?',
    ['የፀሐይ ብርሃን', 'ድምፅ', 'አፈር ብቻ', 'ነፋስ'],
    'ተክሎች ምግብ ለማዘጋጀት የብርሃን ኃይልን ይጠቀማሉ።',
  ),
  'Which organ pumps blood through the human body?': (
    'ደምን በሰውነት ውስጥ የሚያስተላልፈው የትኛው አካል ነው?',
    ['ሳንባ', 'ልብ', 'ሆድ', 'ኩላሊት'],
    'ልብ ደምን በደም ዝውውር ሥርዓት ውስጥ ያስተላልፋል።',
  ),
  'Which is a responsibility of a community member?': (
    'የማህበረሰብ አባል ኃላፊነት የትኛው ነው?',
    [
      'የጋራ ንብረትን መጠበቅ',
      'የደህንነት ደንቦችን መተው',
      'የሕዝብ ቦታዎችን ማበላሸት',
      'ሌሎች እንዳይሳተፉ መከልከል'
    ],
    'የጋራ ንብረትን መጠበቅ ለመላው ማህበረሰብ ይጠቅማል።',
  ),
  'Why are fair rules important?': (
    'ፍትሃዊ ደንቦች ለምን አስፈላጊ ናቸው?',
    [
      'መብቶችን ይጠብቃሉ እና ኃላፊነት ያለው ምርጫን ይመራሉ።',
      'ሁሉንም ኃላፊነቶች ያስወግዳሉ።',
      'አንድ ሰው ብቻ እንዲሳተፍ ያደርጋሉ።',
      'አክብሮታዊ ውይይትን ይተካሉ።'
    ],
    'ፍትሃዊ ደንቦች ሰዎችን ይጠብቃሉ እና ግልጽ የባህሪ መመሪያዎችን ያስቀምጣሉ።',
  ),
  'Which practice supports a fair class decision?': (
    'ፍትሃዊ የክፍል ውሳኔን የሚደግፈው የትኛው ልምድ ነው?',
    [
      'ድምፅ ከመስጠት በፊት የተለያዩ አስተያየቶችን ማዳመጥ',
      'አንዳንድ ተማሪዎች እንዳይናገሩ መከልከል',
      'ከድምፅ በኋላ ውጤቱን መቀየር',
      'የተስማማንባቸውን ደንቦች ችላ ማለት'
    ],
    'ከድምፅ መስጠት በፊት የተለያዩ አስተያየቶችን ማዳመጥ ፍትሃዊ ውሳኔን ይደግፋል።',
  ),
};
