import 'dart:js_interop';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui';

import 'package:web/web.dart' as web;

/// Real-time client-side visual player tracker for Flutter Web.
///
/// Captures a foreground-weighted RGB template around each spotlighted player
/// directly from the active HTML5 `<video>` element on a downscaled offscreen
/// canvas (`320x180`), and runs a fast coarse-to-fine template match on every
/// frame so spotlights & player tags automatically follow running players!
class LiveVideoPlayerTracker {
  static const int _canvasW = 320;
  static const int _canvasH = 180;
  static const int _patchHalfW = 6; // 13px wide
  static const int _patchHalfH = 9; // 19px tall (torso + legs)
  static const int _footOffsetY = 5; // patch center sits slightly above feet
  static const int _searchRadius = 14;

  web.HTMLCanvasElement? _canvas;
  web.CanvasRenderingContext2D? _ctx;
  final Map<String, _TrackedPatch> _targets = {};
  double _lastVideoTime = -1;

  bool get isSupported => true;

  web.HTMLVideoElement? _findActiveVideo() {
    final nodes = web.document.querySelectorAll('video');
    web.HTMLVideoElement? fallback;
    for (var i = 0; i < nodes.length; i++) {
      final node = nodes.item(i);
      if (node == null) continue;
      final video = node as web.HTMLVideoElement;
      if (video.readyState >= 2 && video.videoWidth > 0 && video.videoHeight > 0) {
        if (!video.paused) return video;
        fallback ??= video;
      }
    }
    return fallback;
  }

  Uint8ClampedList? _captureFramePixels(web.HTMLVideoElement video) {
    _canvas ??= web.HTMLCanvasElement()
      ..width = _canvasW
      ..height = _canvasH;
    _ctx ??= _canvas!.getContext('2d') as web.CanvasRenderingContext2D?;
    final ctx = _ctx;
    if (ctx == null) return null;

    try {
      ctx.drawImage(video, 0, 0, _canvasW.toDouble(), _canvasH.toDouble());
      final imageData = ctx.getImageData(0, 0, _canvasW, _canvasH);
      return imageData.data.toDart;
    } catch (_) {
      return null;
    }
  }

  /// Registers or re-locks a visual player template at [normalizedFootPos].
  bool registerTarget(String id, Offset normalizedFootPos) {
    final video = _findActiveVideo();
    if (video == null) return false;
    final pixels = _captureFramePixels(video);
    if (pixels == null) return false;

    final cx = (normalizedFootPos.dx * _canvasW)
        .round()
        .clamp(_patchHalfW, _canvasW - _patchHalfW - 1);
    final cy = ((normalizedFootPos.dy * _canvasH) - _footOffsetY)
        .round()
        .clamp(_patchHalfH, _canvasH - _patchHalfH - 1);

    final patch = _extractPatch(pixels, cx, cy);
    _targets[id] = _TrackedPatch(
      cx: cx.toDouble(),
      cy: cy.toDouble(),
      rgb: patch.rgb,
      weights: patch.weights,
    );
    _lastVideoTime = video.currentTime;
    return true;
  }

  void unregisterTarget(String id) {
    _targets.remove(id);
  }

  void clear() {
    _targets.clear();
  }

  void dispose() {
    _targets.clear();
    _ctx = null;
    _canvas = null;
  }

  /// Tracks all registered players on the current video frame and returns
  /// their updated normalized foot positions `(0.0..1.0)`.
  Map<String, Offset> trackFrame() {
    if (_targets.isEmpty) return const {};
    final video = _findActiveVideo();
    if (video == null) return const {};

    // Skip redundant work if the video hasn't advanced to a new frame
    final currentTime = video.currentTime;
    if ((currentTime - _lastVideoTime).abs() < 0.005) {
      return const {};
    }
    _lastVideoTime = currentTime;

    final pixels = _captureFramePixels(video);
    if (pixels == null) return const {};

    final results = <String, Offset>{};
    for (final entry in _targets.entries) {
      final target = entry.value;
      final startX = target.cx.round();
      final startY = target.cy.round();

      // Coarse pass (stride 2)
      var bestX = startX;
      var bestY = startY;
      var bestScore = double.infinity;

      final minX = math.max(_patchHalfW, startX - _searchRadius);
      final maxX = math.min(_canvasW - _patchHalfW - 1, startX + _searchRadius);
      final minY = math.max(_patchHalfH, startY - _searchRadius);
      final maxY = math.min(_canvasH - _patchHalfH - 1, startY + _searchRadius);

      for (var y = minY; y <= maxY; y += 2) {
        for (var x = minX; x <= maxX; x += 2) {
          final score = _matchScore(pixels, x, y, target);
          if (score < bestScore) {
            bestScore = score;
            bestX = x;
            bestY = y;
          }
        }
      }

      // Fine pass (stride 1 around best coarse hit)
      final fineMinX = math.max(_patchHalfW, bestX - 2);
      final fineMaxX = math.min(_canvasW - _patchHalfW - 1, bestX + 2);
      final fineMinY = math.max(_patchHalfH, bestY - 2);
      final fineMaxY = math.min(_canvasH - _patchHalfH - 1, bestY + 2);

      for (var y = fineMinY; y <= fineMaxY; y++) {
        for (var x = fineMinX; x <= fineMaxX; x++) {
          final score = _matchScore(pixels, x, y, target);
          if (score < bestScore) {
            bestScore = score;
            bestX = x;
            bestY = y;
          }
        }
      }

      // Smooth exponential filter for silky motion without jitter
      final dx = bestX - target.cx;
      final dy = bestY - target.cy;
      if (dx.abs() >= 0.4 || dy.abs() >= 0.4) {
        target.cx += dx * 0.62;
        target.cy += dy * 0.62;
      }

      // Gently adapt template to handle camera angle/lighting changes
      if (bestScore < 42.0) {
        _adaptTemplate(pixels, target.cx.round(), target.cy.round(), target);
      }

      final footNormX = (target.cx / _canvasW).clamp(0.02, 0.98);
      final footNormY = ((target.cy + _footOffsetY) / _canvasH).clamp(0.02, 0.98);
      results[entry.key] = Offset(footNormX, footNormY);
    }

    return results;
  }

  ({Float32List rgb, Float32List weights}) _extractPatch(
    Uint8ClampedList pixels,
    int cx,
    int cy,
  ) {
    final w = _patchHalfW * 2 + 1;
    final h = _patchHalfH * 2 + 1;
    final rgb = Float32List(w * h * 3);
    final weights = Float32List(w * h);

    var idx = 0;
    var wIdx = 0;
    for (var dy = -_patchHalfH; dy <= _patchHalfH; dy++) {
      final py = cy + dy;
      for (var dx = -_patchHalfW; dx <= _patchHalfW; dx++) {
        final px = cx + dx;
        final off = (py * _canvasW + px) * 4;
        final r = pixels[off].toDouble();
        final g = pixels[off + 1].toDouble();
        final b = pixels[off + 2].toDouble();

        rgb[idx++] = r;
        rgb[idx++] = g;
        rgb[idx++] = b;

        // Emphasize non-grass pixels (player jersey/body) so tracker locks onto
        // the player instead of background turf.
        final isGrass = g > r + 10 && g > b + 10;
        final distCenter = (dx * dx + dy * dy) /
            (_patchHalfW * _patchHalfW + _patchHalfH * _patchHalfH);
        final centerBias = 1.25 - 0.45 * distCenter;
        weights[wIdx++] = (isGrass ? 0.3 : 3.5) * centerBias;
      }
    }
    return (rgb: rgb, weights: weights);
  }

  double _matchScore(
    Uint8ClampedList pixels,
    int cx,
    int cy,
    _TrackedPatch target,
  ) {
    var weightedDiff = 0.0;
    var totalWeight = 0.0;
    var idx = 0;
    var wIdx = 0;

    for (var dy = -_patchHalfH; dy <= _patchHalfH; dy++) {
      final py = cy + dy;
      for (var dx = -_patchHalfW; dx <= _patchHalfW; dx++) {
        final px = cx + dx;
        final off = (py * _canvasW + px) * 4;
        final dr = (pixels[off] - target.rgb[idx++]).abs();
        final dg = (pixels[off + 1] - target.rgb[idx++]).abs();
        final db = (pixels[off + 2] - target.rgb[idx++]).abs();
        final w = target.weights[wIdx++];
        weightedDiff += (dr + dg + db) * w;
        totalWeight += w;
      }
    }
    return totalWeight > 0 ? (weightedDiff / (totalWeight * 3.0)) : 999.0;
  }

  void _adaptTemplate(
    Uint8ClampedList pixels,
    int cx,
    int cy,
    _TrackedPatch target,
  ) {
    const blend = 0.06;
    var idx = 0;
    for (var dy = -_patchHalfH; dy <= _patchHalfH; dy++) {
      final py = cy + dy;
      for (var dx = -_patchHalfW; dx <= _patchHalfW; dx++) {
        final px = cx + dx;
        final off = (py * _canvasW + px) * 4;
        target.rgb[idx] = target.rgb[idx] * (1 - blend) + pixels[off] * blend;
        target.rgb[idx + 1] =
            target.rgb[idx + 1] * (1 - blend) + pixels[off + 1] * blend;
        target.rgb[idx + 2] =
            target.rgb[idx + 2] * (1 - blend) + pixels[off + 2] * blend;
        idx += 3;
      }
    }
  }
}

class _TrackedPatch {
  _TrackedPatch({
    required this.cx,
    required this.cy,
    required this.rgb,
    required this.weights,
  });

  double cx;
  double cy;
  final Float32List rgb;
  final Float32List weights;
}
