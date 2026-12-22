import 'dart:ui';

import 'package:flutter/foundation.dart';
import 'package:gal/gal.dart';
import 'package:share_plus/share_plus.dart';
import 'package:steamy_draw/editor/sharing/picture_file.dart';

/// Where saved pictures end up.
enum SavePlace { gallery, downloads }

enum ShareOutcome { shared, cancelled, unsupported }

enum SaveFailure { permissionDenied, noSpace, other }

class SaveException implements Exception {
  const SaveException(this.failure);

  final SaveFailure failure;
}

/// The way out of the app for a finished picture.
abstract interface class PictureOutlet {
  /// The one for the device the app runs on.
  static const PictureOutlet device = kIsWeb
      ? BrowserOutlet()
      : GalleryOutlet();

  SavePlace get place;

  /// Throws a [SaveException] when the picture could not be saved.
  Future<void> save(PictureFile picture);

  /// [origin] is the button on screen; tablets show the sheet next to it.
  Future<ShareOutcome> share(PictureFile picture, {Rect? origin});

  Future<void> openGallery();
}

/// Phones and tablets: the photo gallery and the system share sheet.
class GalleryOutlet implements PictureOutlet {
  const GalleryOutlet();

  static const String album = 'Steamy Draw';

  @override
  SavePlace get place => SavePlace.gallery;

  @override
  Future<void> save(PictureFile picture) async {
    try {
      // Saving asks too, but ignores a refusal and may then fail without
      // naming the reason.
      if (!await Gal.requestPermission(toAlbum: true)) {
        throw const SaveException(SaveFailure.permissionDenied);
      }
      await Gal.putImageBytes(
        picture.bytes,
        album: album,
        name: picture.baseName,
      );
    } on GalException catch (e) {
      throw SaveException(switch (e.type) {
        GalExceptionType.permissionDenied => SaveFailure.permissionDenied,
        GalExceptionType.notEnoughSpace => SaveFailure.noSpace,
        _ => SaveFailure.other,
      });
    }
  }

  @override
  Future<ShareOutcome> share(PictureFile picture, {Rect? origin}) =>
      _openShareSheet(picture, origin);

  @override
  Future<void> openGallery() => Gal.open();
}

/// Browsers: a download, and the share sheet where the browser has one.
class BrowserOutlet implements PictureOutlet {
  const BrowserOutlet();

  @override
  SavePlace get place => SavePlace.downloads;

  @override
  Future<void> save(PictureFile picture) =>
      _asXFile(picture).saveTo(picture.name);

  @override
  Future<ShareOutcome> share(PictureFile picture, {Rect? origin}) async {
    try {
      return await _openShareSheet(picture, origin);
    } catch (_) {
      return ShareOutcome.unsupported;
    }
  }

  @override
  Future<void> openGallery() =>
      throw UnsupportedError('Browsers have no gallery');
}

XFile _asXFile(PictureFile picture) => XFile.fromData(
  picture.bytes,
  mimeType: picture.mimeType,
  name: picture.name,
);

Future<ShareOutcome> _openShareSheet(PictureFile picture, Rect? origin) async {
  final result = await SharePlus.instance.share(
    ShareParams(
      files: [_asXFile(picture)],
      fileNameOverrides: [picture.name],
      sharePositionOrigin: origin,
      downloadFallbackEnabled: false,
    ),
  );
  // "Unavailable" means the sheet was shown but doesn't tell what was chosen.
  return result.status == ShareResultStatus.dismissed
      ? ShareOutcome.cancelled
      : ShareOutcome.shared;
}
