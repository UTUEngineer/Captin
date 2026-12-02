import 'dart:typed_data';

import 'package:video_player/video_player.dart';

class CreatedVideoController {
  const CreatedVideoController({
    required this.controller,
    this.cleanup,
  });

  final VideoPlayerController controller;
  final void Function()? cleanup;
}

CreatedVideoController createVideoPlayerController({
  String? filePath,
  Uint8List? bytes,
  String? mimeType,
}) {
  throw UnsupportedError('Video playback is not supported on this platform.');
}
