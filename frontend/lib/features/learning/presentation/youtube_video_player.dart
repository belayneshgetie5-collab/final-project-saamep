import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter/material.dart';
import 'package:youtube_player_iframe/youtube_player_iframe.dart';

import '../../../core/localization/app_localizations.dart';
import '../../../core/video/youtube_video.dart';

Future<void> showYoutubeVideoPlayer(
  BuildContext context, {
  required String videoUrl,
  required String title,
}) async {
  final connections = await Connectivity().checkConnectivity();
  if (!context.mounted) return;
  if (!connections.any((connection) => connection != ConnectivityResult.none)) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          context.tr('Internet Connection Required for Video Streaming.'),
        ),
      ),
    );
    return;
  }
  await showDialog<void>(
    context: context,
    builder: (context) => AlertDialog(
      content: SizedBox(
        width: 720,
        child: YoutubeVideoPlayer(videoUrl: videoUrl, title: title),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(context.tr('Close')),
        ),
      ],
    ),
  );
}

class YoutubeVideoPlayer extends StatefulWidget {
  const YoutubeVideoPlayer({
    super.key,
    required this.videoUrl,
    required this.title,
  });

  final String videoUrl;
  final String title;

  @override
  State<YoutubeVideoPlayer> createState() => _YoutubeVideoPlayerState();
}

class _YoutubeVideoPlayerState extends State<YoutubeVideoPlayer> {
  YoutubePlayerController? _controller;

  @override
  void initState() {
    super.initState();
    final videoId = extractYouTubeVideoId(widget.videoUrl);
    if (videoId != null) {
      _controller = YoutubePlayerController.fromVideoId(
        videoId: videoId,
        autoPlay: true,
        params: const YoutubePlayerParams(
          showControls: true,
          showFullscreenButton: true,
        ),
      );
    }
  }

  @override
  void dispose() {
    _controller?.close();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final controller = _controller;
    if (controller == null) {
      return Center(child: Text(context.tr('Invalid URL Format')));
    }
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(widget.title, style: Theme.of(context).textTheme.titleLarge),
        const SizedBox(height: 12),
        YoutubePlayer(controller: controller, aspectRatio: 16 / 9),
        const SizedBox(height: 8),
        Text(
          context.tr(
            'If playback cannot connect, Internet Connection Required for Video Streaming.',
          ),
        ),
      ],
    );
  }
}
