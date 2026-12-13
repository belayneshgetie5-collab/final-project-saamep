import 'package:flutter_test/flutter_test.dart';
import 'package:saamep_frontend/core/video/youtube_video.dart';

void main() {
  test('extracts IDs from supported YouTube URL formats', () {
    const urls = [
      'https://www.youtube.com/watch?v=abcdefghijk',
      'https://youtu.be/abcdefghijk',
      'https://youtube.com/embed/abcdefghijk',
      'https://www.youtube.com/shorts/abcdefghijk',
    ];

    for (final url in urls) {
      expect(extractYouTubeVideoId(url), 'abcdefghijk');
      expect(
        youtubeThumbnailUrl(url),
        'https://img.youtube.com/vi/abcdefghijk/hqdefault.jpg',
      );
    }
  });

  test('rejects malformed, insecure, and non-YouTube URLs', () {
    const urls = [
      'http://www.youtube.com/watch?v=abcdefghijk',
      'https://youtube.com/watch?v=abcdefghij',
      'https://youtube.com/live/abcdefghijk',
      'https://youtube.com.evil.example/watch?v=abcdefghijk',
      'https://user@youtube.com/watch?v=abcdefghijk',
    ];

    for (final url in urls) {
      expect(extractYouTubeVideoId(url), isNull);
      expect(youtubeThumbnailUrl(url), isNull);
    }
  });
}
