import 'dart:async';
import 'dart:ui' as ui;

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/widgets.dart';

/// Provider for an image field of the app data: an asset path or a URL.
ImageProvider imageProviderFor(String source) => source.startsWith('http')
    ? CachedNetworkImageProvider(source)
    : AssetImage(source) as ImageProvider;

/// Decodes [source] for drawing on a canvas, scaled down to [maxHeight] if that
/// is given. The caller owns the image. Taking longer than [timeout] is an error.
Future<ui.Image> loadUiImage(
  String source, {
  int? maxHeight,
  Duration? timeout,
}) {
  final stream = ResizeImage.resizeIfNeeded(
    null,
    maxHeight,
    imageProviderFor(source),
  ).resolve(ImageConfiguration.empty);
  final completer = Completer<ui.Image>();
  late final ImageStreamListener listener;
  Timer? timer;
  listener = ImageStreamListener(
    (info, _) {
      if (!completer.isCompleted) {
        completer.complete(info.image.clone());
      }
      timer?.cancel();
      info.dispose();
      stream.removeListener(listener);
    },
    onError: (error, stack) {
      if (!completer.isCompleted) {
        completer.completeError(error, stack);
      }
      timer?.cancel();
      stream.removeListener(listener);
    },
  );
  if (timeout != null) {
    timer = Timer(timeout, () {
      stream.removeListener(listener);
      completer.completeError(
        TimeoutException('$source did not arrive', timeout),
      );
    });
  }
  stream.addListener(listener);
  return completer.future;
}
