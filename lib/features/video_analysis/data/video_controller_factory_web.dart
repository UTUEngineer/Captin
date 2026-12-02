import 'dart:js_interop';
import 'dart:typed_data';

import 'package:video_player/video_player.dart';
import 'package:web/web.dart' as web;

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
  if (bytes == null || bytes.isEmpty) {
    throw ArgumentError('File bytes are required to play a picked video on Web.');
  }
  final blob = web.Blob(
    <JSAny>[bytes.toJS].toJS,
    web.BlobPropertyBag(type: mimeType ?? 'video/mp4'),
  );
  final blobUrl = web.URL.createObjectURL(blob);
  return CreatedVideoController(
    controller: VideoPlayerController.networkUrl(Uri.parse(blobUrl)),
    cleanup: () => web.URL.revokeObjectURL(blobUrl),
  );
}
