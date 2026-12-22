import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart';
import 'package:steamy_draw/editor/sharing/picture_file.dart';
import 'package:steamy_draw/editor/sharing/picture_outlet.dart';

enum ResultProblem {
  permissionDenied,
  noSpace,
  saveFailed,
  shareFailed,
  galleryFailed,
}

/// The finished picture and what has happened to it so far.
class ResultController extends ChangeNotifier {
  ResultController({required Uint8List bytes, required this.outlet})
    : _picture = PictureFile(bytes);

  final PictureOutlet outlet;

  PictureFile _picture;
  bool _disposed = false;
  bool _saving = false;
  bool _sharing = false;
  bool _saved = false;
  bool _shared = false;
  bool _savedInsteadOfShared = false;
  ResultProblem? _problem;

  PictureFile get picture => _picture;

  Uint8List get bytes => _picture.bytes;

  /// A different picture has not been saved or shared yet.
  set bytes(Uint8List value) {
    if (identical(value, _picture.bytes)) return;
    _picture = PictureFile(value);
    _saving = _sharing = _saved = _shared = _savedInsteadOfShared = false;
    _problem = null;
    notifyListeners();
  }

  bool get isSaving => _saving;
  bool get isSharing => _sharing;
  bool get isSaved => _saved;

  /// Whether the picture exists somewhere outside the app.
  bool get isKept => _saved || _shared;

  /// Sharing was asked for, but the browser could only save.
  bool get savedInsteadOfShared => _savedInsteadOfShared;

  /// What went wrong last, until the next attempt.
  ResultProblem? get problem => _problem;

  Future<void> save() async {
    if (_saved) return;
    await _save();
  }

  /// Saves another copy, for a download that never arrived.
  Future<void> saveAgain() => _save();

  Future<void> _save() async {
    if (_saving) return;
    final picture = _picture;
    _saving = true;
    _problem = null;
    notifyListeners();
    ResultProblem? problem;
    try {
      await outlet.save(picture);
    } on SaveException catch (e) {
      problem = switch (e.failure) {
        SaveFailure.permissionDenied => ResultProblem.permissionDenied,
        SaveFailure.noSpace => ResultProblem.noSpace,
        SaveFailure.other => ResultProblem.saveFailed,
      };
    } catch (_) {
      problem = ResultProblem.saveFailed;
    }
    if (_isGone(picture)) return;
    _saving = false;
    _saved = _saved || problem == null;
    _problem = problem;
    notifyListeners();
  }

  Future<void> share({Rect? origin}) async {
    if (_sharing) return;
    final picture = _picture;
    _sharing = true;
    _problem = null;
    notifyListeners();
    ShareOutcome? outcome;
    try {
      outcome = await outlet.share(picture, origin: origin);
    } catch (_) {
      outcome = null;
    }
    if (_isGone(picture)) return;
    _sharing = false;
    switch (outcome) {
      case ShareOutcome.shared:
        _shared = true;
      case ShareOutcome.cancelled:
        break;
      case ShareOutcome.unsupported:
        _savedInsteadOfShared = true;
        await save();
      case null:
        _problem = ResultProblem.shareFailed;
    }
    if (_isGone(picture)) return;
    notifyListeners();
  }

  Future<void> openGallery() async {
    final picture = _picture;
    _problem = null;
    notifyListeners();
    try {
      await outlet.openGallery();
    } catch (_) {
      if (_isGone(picture)) return;
      _problem = ResultProblem.galleryFailed;
      notifyListeners();
    }
  }

  bool _isGone(PictureFile picture) =>
      _disposed || !identical(picture, _picture);

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
