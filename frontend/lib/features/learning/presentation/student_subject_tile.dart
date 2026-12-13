import 'package:flutter/material.dart';

import '../../../core/localization/app_localizations.dart';

class StudentSubjectTile extends StatelessWidget {
  const StudentSubjectTile({
    super.key,
    required this.subject,
    required this.quizCount,
    this.bookCount = 0,
    this.videoCount = 0,
    required this.onTap,
  });

  final String subject;
  final int quizCount;
  final int bookCount;
  final int videoCount;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = _colorsFor(subject);
    return Card(
      margin: EdgeInsets.zero,
      elevation: 4,
      shadowColor: const Color(0x260F172A),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Ink(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: colors,
            ),
          ),
          child: SizedBox.expand(
            child: Column(
              children: [
                Align(
                  alignment: Alignment.topRight,
                  child: Container(
                    margin: const EdgeInsets.only(top: 8, right: 8),
                    padding:
                        const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Text(
                      '$quizCount ${context.tr('Quizzes')}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: colors.first,
                        fontSize: 10,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ),
                Expanded(
                  child: Center(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 8),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(_iconFor(subject),
                              color: Colors.white, size: 42),
                          const SizedBox(height: 8),
                          Text(
                            context.localizedSubject(subject),
                            textAlign: TextAlign.center,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 14,
                              fontWeight: FontWeight.w700,
                              fontFamilyFallback: [
                                'Noto Sans Ethiopic',
                                'Nyala',
                              ],
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            '$bookCount ${context.tr('Books')} • '
                            '$videoCount ${context.tr('Videos')}',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 11,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  static List<Color> _colorsFor(String subject) {
    switch (subject) {
      case 'Mathematics':
        return const [Color(0xFF2196F3), Color(0xFF1976D2)];
      case 'English':
        return const [Color(0xFF4CAF50), Color(0xFF388E3C)];
      case 'General Science':
        return const [Color(0xFFFF9800), Color(0xFFF57C00)];
      case 'ሕብረተሰብ':
      case 'Social Studies':
        return const [Color(0xFF9C27B0), Color(0xFF7B1FA2)];
      case 'Citizenship':
        return const [Color(0xFFF44336), Color(0xFFD32F2F)];
      case 'አማርኛ':
      case 'Amharic':
        return const [Color(0xFF009688), Color(0xFF00796B)];
      default:
        return const [Color(0xFF334155), Color(0xFF475569)];
    }
  }

  static IconData _iconFor(String subject) {
    switch (subject) {
      case 'Mathematics':
        return Icons.calculate_outlined;
      case 'English':
        return Icons.language;
      case 'General Science':
        return Icons.science_outlined;
      case 'ሕብረተሰብ':
      case 'Social Studies':
        return Icons.public;
      case 'Citizenship':
        return Icons.people_alt_outlined;
      case 'አማርኛ':
      case 'Amharic':
        return Icons.translate;
      default:
        return Icons.menu_book_outlined;
    }
  }
}
