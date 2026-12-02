import 'dart:io';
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
  if (filePath == null || filePath.isEmpty) {
    throw ArgumentError('A local file path is required on native platforms.');
  }
  return CreatedVideoController(
    controller: VideoPlayerController.file(File(filePath)),
  );
}
