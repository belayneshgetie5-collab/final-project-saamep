import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../core/localization/app_localizations.dart';
import '../domain/learning_entities.dart';

class StudentBookReaderScreen extends StatefulWidget {
  const StudentBookReaderScreen({
    required this.initialMaterial,
    required this.loadBook,
    required this.isOffline,
    required this.saveOffline,
    required this.removeOffline,
    required this.saveProgress,
    this.offlineMode = false,
    this.openFileUrl,
    this.openAttachment,
    super.key,
  });

  final LearningMaterial initialMaterial;
  final Future<LearningMaterial> Function(String id) loadBook;
  final Future<bool> Function(String id) isOffline;
  final Future<void> Function(LearningMaterial material) saveOffline;
  final Future<void> Function(String id) removeOffline;
  final Future<void> Function(
      String id, int chapterIndex, double progressPercent) saveProgress;
  final bool offlineMode;
  final Future<bool> Function(String url)? openFileUrl;
  final Future<bool> Function(LearningMaterial material)? openAttachment;

  @override
  State<StudentBookReaderScreen> createState() =>
      _StudentBookReaderScreenState();
}

class _StudentBookReaderScreenState extends State<StudentBookReaderScreen> {
  late LearningMaterial _material = widget.initialMaterial;
  bool _loading = true;
  bool _savedOffline = false;
  bool _savingOffline = false;
  bool _highContrast = false;
  bool _darkTheme = false;
  bool _savingProgress = false;
  double _fontSize = 17;
  int _chapterIndex = 0;
  final Set<int> _bookmarkedChapters = {};
  String? _loadError;

  @override
  void initState() {
    super.initState();
    unawaited(_loadBook());
  }

  Future<void> _loadBook() async {
    try {
      final saved = await widget.isOffline(widget.initialMaterial.id);
      final material = await widget.loadBook(widget.initialMaterial.id);
      if (!mounted) return;
      final chapters = learningBookChapters(material);
      setState(() {
        _material = material;
        _savedOffline = saved;
        _chapterIndex = chapters.isEmpty
            ? 0
            : material.lastChapterIndex.clamp(0, chapters.length - 1).toInt();
        _loading = false;
      });
    } catch (error) {
      if (!mounted) return;
      final errorText = error.toString().toLowerCase();
      final connectionFailure = widget.offlineMode ||
          errorText.contains('offline') ||
          errorText.contains('network') ||
          errorText.contains('socket') ||
          errorText.contains('backend_unreachable') ||
          errorText.contains('timed out');
      setState(() {
        _loading = false;
        _loadError = connectionFailure
            ? context
                .tr('Offline - Connect to Internet to Read this uncached book.')
            : '${context.tr('Could not load this book:')} $error';
      });
    }
  }

  Future<void> _toggleOffline() async {
    setState(() => _savingOffline = true);
    try {
      if (_savedOffline) {
        await widget.removeOffline(_material.id);
      } else {
        await widget.saveOffline(_material);
      }
      if (!mounted) return;
      setState(() => _savedOffline = !_savedOffline);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            context.tr(
              _savedOffline ? 'Saved Offline' : 'Removed from Offline storage',
            ),
          ),
        ),
      );
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            '${context.tr('Could not update offline book:')} $error',
          ),
        ),
      );
    } finally {
      if (mounted) setState(() => _savingOffline = false);
    }
  }

  Future<void> _selectChapter(int index, int chapterCount) async {
    setState(() => _chapterIndex = index);
    if (chapterCount == 0) return;
    await _saveProgress(
      index,
      ((index + 1) / chapterCount * 100).clamp(0, 100).toDouble(),
    );
  }

  Future<void> _saveProgress([int? chapterIndex, double? progress]) async {
    if (_savingProgress) return;
    final chapters = learningBookChapters(_material);
    if (chapters.isEmpty) return;
    final selectedChapter = chapterIndex ?? _chapterIndex;
    final percent = progress ??
        math.max(
          _material.progressPercent,
          ((selectedChapter + 1) / chapters.length * 100)
              .clamp(0, 100)
              .toDouble(),
        );
    setState(() => _savingProgress = true);
    try {
      await widget.saveProgress(_material.id, selectedChapter, percent);
      if (!mounted) return;
      setState(() {
        _material = _copyWithProgress(_material, selectedChapter, percent);
      });
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            '${context.tr('Reading progress could not be saved:')} $error',
          ),
        ),
      );
    } finally {
      if (mounted) setState(() => _savingProgress = false);
    }
  }

  Future<void> _close() async {
    await _saveProgress();
    if (mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final scheme = ColorScheme.fromSeed(
      seedColor: const Color(0xFF176B4D),
      brightness: _highContrast || _darkTheme
          ? Brightness.dark
          : Theme.of(context).brightness,
      contrastLevel: _highContrast ? 1.0 : 0.0,
    );
    return Theme(
      data: Theme.of(context).copyWith(colorScheme: scheme),
      child: WillPopScope(
        onWillPop: () async {
          await _saveProgress();
          return true;
        },
        child: Scaffold(
          appBar: AppBar(
            leading: IconButton(
              tooltip: context.tr('Close reader'),
              onPressed: _close,
              icon: const Icon(Icons.arrow_back),
            ),
            title: Text(
              _material.title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
            actions: [
              if (learningBookChapters(_material).length > 1 &&
                  MediaQuery.sizeOf(context).width < 900)
                Builder(
                  builder: (context) => IconButton(
                    tooltip: context.tr('Open chapter list'),
                    onPressed: () => Scaffold.of(context).openDrawer(),
                    icon: const Icon(Icons.list_alt),
                  ),
                ),
            ],
          ),
          drawer: Drawer(
            width: 280,
            child: SafeArea(
              child: ListView(
                padding: const EdgeInsets.symmetric(vertical: 12),
                children: [
                  Padding(
                    padding: const EdgeInsets.all(16),
                    child: Text(
                      context.tr('Chapters'),
                      style: Theme.of(context).textTheme.titleLarge,
                    ),
                  ),
                  for (var index = 0;
                      index < learningBookChapters(_material).length;
                      index++)
                    ListTile(
                      selected: index == _chapterIndex,
                      leading: Icon(
                        _bookmarkedChapters.contains(index)
                            ? Icons.bookmark
                            : Icons.menu_book_outlined,
                      ),
                      title: Text(
                        learningBookChapters(_material)[index].title,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                      onTap: () {
                        Navigator.pop(context);
                        unawaited(_selectChapter(
                          index,
                          learningBookChapters(_material).length,
                        ));
                      },
                    ),
                ],
              ),
            ),
          ),
          body: SafeArea(
            child: _loading
                ? const Center(child: CircularProgressIndicator())
                : _loadError != null
                    ? _errorView(_loadError!)
                    : _readerBody(),
          ),
        ),
      ),
    );
  }

  Widget _readerBody() {
    final chapters = learningBookChapters(_material);
    final progress = _material.progressPercent.clamp(0, 100);
    return Column(
      children: [
        if (widget.offlineMode)
          MaterialBanner(
            content: Text(
              context
                  .tr('Offline Mode is active. Cached books remain available.'),
            ),
            leading: const Icon(Icons.cloud_off_outlined),
            actions: [
              TextButton(
                onPressed: () =>
                    ScaffoldMessenger.of(context).hideCurrentMaterialBanner(),
                child: Text(context.tr('Dismiss')),
              ),
            ],
          ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Wrap(
                spacing: 8,
                runSpacing: 8,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Chip(
                    avatar: Icon(
                      _savedOffline
                          ? Icons.offline_pin
                          : Icons.menu_book_outlined,
                      size: 18,
                    ),
                    label: Text(
                      _savedOffline
                          ? context.tr('Saved Offline')
                          : _material.fileFormat?.toUpperCase() ??
                              context.tr('Book'),
                    ),
                  ),
                  IconButton(
                    tooltip: context.tr('Decrease font size'),
                    onPressed: () =>
                        setState(() => _fontSize = math.max(13, _fontSize - 1)),
                    icon: const Icon(Icons.text_decrease),
                  ),
                  IconButton(
                    tooltip: context.tr('Increase font size'),
                    onPressed: () =>
                        setState(() => _fontSize = math.min(26, _fontSize + 1)),
                    icon: const Icon(Icons.text_increase),
                  ),
                  IconButton(
                    tooltip: _highContrast
                        ? context.tr('Use standard theme')
                        : context.tr('Use high contrast theme'),
                    onPressed: () =>
                        setState(() => _highContrast = !_highContrast),
                    icon: Icon(_highContrast
                        ? Icons.contrast
                        : Icons.contrast_outlined),
                  ),
                  IconButton(
                    tooltip: context.tr(
                      _darkTheme ? 'Use light theme' : 'Use dark theme',
                    ),
                    onPressed: () => setState(() => _darkTheme = !_darkTheme),
                    icon: Icon(
                      _darkTheme
                          ? Icons.light_mode_outlined
                          : Icons.dark_mode_outlined,
                    ),
                  ),
                  IconButton(
                    tooltip: _bookmarkedChapters.contains(_chapterIndex)
                        ? context.tr('Remove chapter bookmark')
                        : context.tr('Bookmark chapter'),
                    onPressed: chapters.isEmpty
                        ? null
                        : () => setState(() {
                              if (!_bookmarkedChapters.add(_chapterIndex)) {
                                _bookmarkedChapters.remove(_chapterIndex);
                              }
                            }),
                    icon: Icon(
                      _bookmarkedChapters.contains(_chapterIndex)
                          ? Icons.bookmark
                          : Icons.bookmark_border,
                    ),
                  ),
                  OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(
                      minimumSize: const Size(0, 40),
                    ),
                    onPressed: _savingOffline ? null : _toggleOffline,
                    icon: _savingOffline
                        ? const SizedBox(
                            width: 16,
                            height: 16,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : Icon(_savedOffline
                            ? Icons.delete_outline
                            : Icons.download_outlined),
                    label: Text(
                      context.tr(
                        _savedOffline ? 'Remove Offline' : 'Save Offline',
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              LinearProgressIndicator(value: progress / 100),
              const SizedBox(height: 4),
              Text('${progress.toStringAsFixed(0)}% ${context.tr('read')}'),
            ],
          ),
        ),
        Expanded(child: _chapterContent(chapters)),
        if (chapters.length > 1)
          SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
              child: Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      style: OutlinedButton.styleFrom(
                        minimumSize: const Size(0, 44),
                      ),
                      onPressed: _chapterIndex == 0
                          ? null
                          : () => unawaited(_selectChapter(
                              _chapterIndex - 1, chapters.length)),
                      icon: const Icon(Icons.chevron_left),
                      label: Text(context.tr('Previous Chapter')),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: FilledButton.icon(
                      style: FilledButton.styleFrom(
                        minimumSize: const Size(0, 44),
                      ),
                      onPressed: _chapterIndex >= chapters.length - 1
                          ? null
                          : () => unawaited(_selectChapter(
                              _chapterIndex + 1, chapters.length)),
                      icon: const Icon(Icons.chevron_right),
                      label: Text(context.tr('Next Chapter')),
                      iconAlignment: IconAlignment.end,
                    ),
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }

  Widget _chapterContent(List<LearningBookChapter> chapters) {
    if (chapters.isEmpty) return _emptyContent();
    return LayoutBuilder(
      builder: (context, constraints) {
        final chapter = chapters[_chapterIndex];
        final content = _chapterText(chapter);
        if (constraints.maxWidth >= 900) {
          return Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SizedBox(
                width: 250,
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(12, 8, 8, 16),
                  children: [
                    for (var index = 0; index < chapters.length; index++)
                      ListTile(
                        dense: true,
                        selected: index == _chapterIndex,
                        leading: Icon(
                          _bookmarkedChapters.contains(index)
                              ? Icons.bookmark
                              : Icons.menu_book_outlined,
                        ),
                        title: Text(
                          chapters[index].title,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                        ),
                        onTap: () => unawaited(
                          _selectChapter(index, chapters.length),
                        ),
                      ),
                  ],
                ),
              ),
              const VerticalDivider(width: 1),
              Expanded(child: content),
            ],
          );
        }
        return Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 780),
            child: content,
          ),
        );
      },
    );
  }

  Widget _chapterText(LearningBookChapter chapter) => ListView(
        key: const PageStorageKey<String>('student-book-reader-content'),
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
        children: [
          Text(
            chapter.title,
            style: Theme.of(context).textTheme.headlineSmall,
          ),
          const SizedBox(height: 16),
          for (final section in chapter.sections) ...[
            if (section.heading.isNotEmpty)
              Text(
                section.heading,
                style: Theme.of(context).textTheme.titleLarge,
              ),
            if (section.body.isNotEmpty) ...[
              const SizedBox(height: 8),
              SelectableText(
                section.body,
                style: TextStyle(fontSize: _fontSize, height: 1.55),
              ),
            ],
            if (section.examples.isNotEmpty) ...[
              const SizedBox(height: 12),
              Text(context.tr('Worked examples'),
                  style: Theme.of(context).textTheme.titleMedium),
              for (final example in section.examples)
                Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: SelectableText(
                    example,
                    style: TextStyle(fontSize: _fontSize, height: 1.5),
                  ),
                ),
            ],
            if (section.keyPoints.isNotEmpty) ...[
              const SizedBox(height: 12),
              Text(context.tr('Key takeaways'),
                  style: Theme.of(context).textTheme.titleMedium),
              for (final point in section.keyPoints)
                Padding(
                  padding: const EdgeInsets.only(top: 4),
                  child: Text(
                    '• $point',
                    style: TextStyle(fontSize: _fontSize, height: 1.45),
                  ),
                ),
            ],
            const SizedBox(height: 18),
          ],
          if ((_material.fileUrl != null &&
                  _material.fileUrl!.isNotEmpty &&
                  widget.openFileUrl != null) ||
              (_material.filePath != null && widget.openAttachment != null))
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton.icon(
                onPressed: () async {
                  if (_material.fileUrl != null && widget.openFileUrl != null) {
                    await widget.openFileUrl!(_material.fileUrl!);
                  } else if (widget.openAttachment != null) {
                    await widget.openAttachment!(_material);
                  }
                },
                icon: const Icon(Icons.open_in_new),
                label: Text(context.tr('Open attached file')),
              ),
            ),
        ],
      );

  Widget _emptyContent() => Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.menu_book_outlined, size: 40),
              const SizedBox(height: 12),
              Text(
                context.tr('This book has no structured chapter text yet.'),
              ),
              if ((_material.fileUrl != null && widget.openFileUrl != null) ||
                  (_material.filePath != null && widget.openAttachment != null))
                TextButton(
                  onPressed: () async {
                    if (_material.fileUrl != null &&
                        widget.openFileUrl != null) {
                      await widget.openFileUrl!(_material.fileUrl!);
                    } else if (widget.openAttachment != null) {
                      await widget.openAttachment!(_material);
                    }
                  },
                  child: Text(context.tr('Open attached file')),
                ),
            ],
          ),
        ),
      );

  Widget _errorView(String message) => Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.cloud_off_outlined, size: 42),
              const SizedBox(height: 12),
              Text(context.tr(message), textAlign: TextAlign.center),
              const SizedBox(height: 12),
              OutlinedButton.icon(
                style: OutlinedButton.styleFrom(
                  minimumSize: const Size(0, 44),
                ),
                onPressed: _loadBook,
                icon: const Icon(Icons.refresh),
                label: Text(context.tr('Retry')),
              ),
            ],
          ),
        ),
      );
}

LearningMaterial _copyWithProgress(
  LearningMaterial material,
  int chapterIndex,
  double percent,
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
      progressPercent: percent,
      lastChapterIndex: chapterIndex,
      isCompleted: percent >= 100,
      lastReadAt: DateTime.now(),
    );
