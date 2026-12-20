import 'dart:async';
import 'dart:ui' as ui;

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/cupertino.dart';

class Utils {
  static Future<ui.Image> getCachedImage(String imageUrl) {
    final provider = CachedNetworkImageProvider(imageUrl);
    final ImageStream imageCompleter =
        provider.resolve(ImageConfiguration.empty);

    Completer<ui.Image> c = Completer();

    late ImageStreamListener listener;
    listener = ImageStreamListener((ImageInfo image, bool synchronousCall) {
      c.complete(image.image);
      imageCompleter.removeListener(listener);
    }, onError: (Object exception, StackTrace? stack) {
      c.completeError(exception, stack);
      imageCompleter.removeListener(listener);
    });
    imageCompleter.addListener(listener);
    return c.future;
  }



}