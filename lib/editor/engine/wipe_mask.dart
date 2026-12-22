import 'dart:math';
import 'dart:ui';

import 'package:steamy_draw/editor/engine/glass_controller.dart';
import 'package:steamy_draw/editor/engine/glass_mark.dart';
import 'package:steamy_draw/editor/engine/picture_image.dart';
import 'package:steamy_draw/editor/engine/wipe_pieces.dart';

/// The picture of what was wiped off one part of the glass, white on black.
///
/// Pieces that won't change any more are painted once and then kept, so that a
/// frame costs the same after one stroke and after a hundred, and at the start
/// of a stroke and after minutes of it.
class WipeMask {
  WipeMask(this._glass, {this.onPiecePainted});

  /// That many new pieces are simply painted again in every frame.
  static const _loosePieces = 8;

  /// How many marks a checkpoint stays behind, and how many until the next.
  static const _undoReserve = 8;

  static const _keptCheckpoints = 2;

  final GlassController _glass;

  /// Lets tests count.
  final void Function()? onPiecePainted;

  Rect _part = Rect.zero;
  Size _size = Size.zero;

  final Map<GlassMark, MarkPieces> _pieces = Map.identity();

  /// The picture that has the most in it. It is kept while something in it is
  /// undone, because a redo may bring that back.
  _Painted? _latest;

  /// Pictures of all but the last few marks, so that an undo need not start
  /// over. Oldest first.
  final List<_Painted> _checkpoints = [];

  /// What the last frame used, if that is none of the above.
  Image? _passing;

  /// The mask for [part] of the photo, [width] by [height] pixels. It is valid
  /// until the next call.
  Image update(Rect part, int width, int height) {
    final size = Size(width.toDouble(), height.toDouble());
    final hasMoved = part != _part || size != _size;
    if (hasMoved) {
      forgetPictures();
      _part = part;
      _size = size;
    }
    final marks = _glass.marks;
    // In steps, so that zooming rarely makes a difference.
    final finest = pow(
      2,
      (log(part.width / width) / ln2 * 4).round() / 4,
    ).toDouble();
    final photo = Offset.zero & _glass.photoSize;
    final settled = <WipePiece>[], moving = <WipePiece>[];
    var reserveFrom = 0;
    for (final (i, mark) in marks.indexed) {
      if (i == max(0, marks.length - _undoReserve)) {
        reserveFrom = settled.length;
      }
      (_pieces[mark] ??= MarkPieces(mark, photo: photo)).addTo(
        settled,
        moving,
        isFinished: mark != _glass.activeStroke && mark != _glass.textDraft,
        finest: finest,
      );
    }
    final there = Set<WipePiece>.identity()..addAll(settled);
    var best = _checkpoints.where((p) => p.isPartOf(there)).lastOrNull;
    // Starting over makes no checkpoint, so that zooming stays quick.
    if (!hasMoved) {
      final early = settled.take(reserveFrom);
      final missing = best == null
          ? early
          : early.where((p) => !best!.holds(p));
      if (missing.length >= _undoReserve) {
        best = _paint(best, missing);
        _checkpoints.add(best);
        if (_checkpoints.length > _keptCheckpoints) {
          _checkpoints.removeAt(0).image.dispose();
        }
      }
    }
    final latest = _latest;
    if (latest != null && latest.isPartOf(there)) best = latest;

    var loose = best == null
        ? settled
        : [...settled.where((piece) => !best!.holds(piece))];
    if (loose.length > (moving.isEmpty ? 0 : _loosePieces)) {
      best = _paint(best, loose);
      _latest?.image.dispose();
      _latest = best;
      loose = const [];
      _forgetMarksBut(marks);
    }
    _passing?.dispose();
    _passing = null;
    if (best != null && loose.isEmpty && moving.isEmpty) return best.image;
    final passing = _paint(best, loose.followedBy(moving)).image;
    for (final piece in moving) {
      piece.dispose();
    }
    return _passing = passing;
  }

  void _forgetMarksBut(Iterable<GlassMark> marks) {
    final kept = Set<GlassMark>.identity()..addAll(marks);
    _pieces.removeWhere((mark, pieces) {
      if (kept.contains(mark)) return false;
      pieces.dispose();
      return true;
    });
  }

  _Painted _paint(_Painted? on, Iterable<WipePiece> pieces) => _Painted(
    drawImageSync(_size.width.toInt(), _size.height.toInt(), (canvas) {
      canvas.drawColor(const Color(0xFF000000), BlendMode.src);
      if (on != null) canvas.drawImage(on.image, Offset.zero, Paint());
      canvas.scale(_size.width / _part.width, _size.height / _part.height);
      canvas.translate(-_part.left, -_part.top);
      for (final piece in pieces) {
        onPiecePainted?.call();
        piece.paint(canvas);
      }
    }),
    Set.identity()
      ..addAll(on?.pieces ?? const {})
      ..addAll(pieces),
  );

  /// Frees all pictures. The next frame makes them anew.
  void forgetPictures() {
    for (final painted in [?_latest, ..._checkpoints]) {
      painted.image.dispose();
    }
    _latest = null;
    _checkpoints.clear();
    _passing?.dispose();
    _passing = null;
  }

  void dispose() {
    forgetPictures();
    for (final pieces in _pieces.values) {
      pieces.dispose();
    }
    _pieces.clear();
  }
}

class _Painted {
  _Painted(this.image, this.pieces);

  final Image image;
  final Set<WipePiece> pieces;

  bool holds(WipePiece piece) => pieces.contains(piece);

  bool isPartOf(Set<WipePiece> other) => other.containsAll(pieces);
}
