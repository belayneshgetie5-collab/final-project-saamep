String? extractYouTubeVideoId(String value) {
  final uri = Uri.tryParse(value.trim());
  if (uri == null ||
      uri.scheme != 'https' ||
      uri.userInfo.isNotEmpty ||
      uri.hasPort) {
    return null;
  }
  const hosts = {
    'youtube.com',
    'www.youtube.com',
    'm.youtube.com',
    'youtu.be',
    'www.youtu.be',
  };
  final host = uri.host.toLowerCase();
  if (!hosts.contains(host)) return null;

  String videoId;
  if (host.endsWith('youtu.be')) {
    videoId = uri.pathSegments.isEmpty ? '' : uri.pathSegments.first;
  } else if (uri.path == '/watch') {
    videoId = uri.queryParameters['v'] ?? '';
  } else if (uri.pathSegments.length == 2 &&
      const {'embed', 'shorts'}.contains(uri.pathSegments.first)) {
    videoId = uri.pathSegments[1];
  } else {
    return null;
  }
  return RegExp(r'^[A-Za-z0-9_-]{11}$').hasMatch(videoId) ? videoId : null;
}

String? youtubeThumbnailUrl(String value) {
  final id = extractYouTubeVideoId(value);
  return id == null ? null : 'https://img.youtube.com/vi/$id/hqdefault.jpg';
}
