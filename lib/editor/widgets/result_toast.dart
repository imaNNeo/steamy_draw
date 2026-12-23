import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:steamy_draw/editor/sharing/picture_outlet.dart';
import 'package:steamy_draw/editor/sharing/result_controller.dart';
import 'package:steamy_draw/editor/widgets/result_notice.dart';
import 'package:steamy_draw/resources.dart';

/// Tells how saving or sharing went, over the page. Good news leaves by itself.
/// A problem stays until it is solved.
class ResultToast extends StatefulWidget {
  const ResultToast({super.key, required this.result, required this.onShare});

  final ResultController result;
  final VoidCallback onShare;

  @override
  State<ResultToast> createState() => _ResultToastState();
}

class _ResultToastState extends State<ResultToast> {
  static const _readingTime = Duration(seconds: 6);

  bool _isSaving = false;

  /// Whether to tell that the picture was saved.
  bool _tellsSaved = false;
  Timer? _leaving;

  @override
  void initState() {
    super.initState();
    widget.result.addListener(_onResultChanged);
  }

  @override
  void dispose() {
    widget.result.removeListener(_onResultChanged);
    _leaving?.cancel();
    super.dispose();
  }

  void _onResultChanged() {
    final result = widget.result;
    final wasSaving = _isSaving;
    _isSaving = result.isSaving;
    setState(() {
      if (result.isSaving || result.problem != null) {
        _tellsSaved = false;
      } else if (wasSaving) {
        _tellsSaved = true;
        _leaving?.cancel();
        _leaving = Timer(
          _readingTime,
          () => setState(() => _tellsSaved = false),
        );
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final result = widget.result;
    final problem = result.problem;
    return AnimatedSwitcher(
      duration: const Duration(milliseconds: 300),
      switchInCurve: Curves.easeOutCubic,
      switchOutCurve: Curves.easeInCubic,
      transitionBuilder: (child, animation) => FadeTransition(
        opacity: animation,
        child: SlideTransition(
          position: animation.drive(
            Tween(begin: const Offset(0, -0.3), end: Offset.zero),
          ),
          child: child,
        ),
      ),
      child: problem != null
          ? _problemNotice(result, problem)
          : _tellsSaved
          ? _savedNotice(result)
          : const SizedBox.shrink(),
    );
  }

  Widget _savedNotice(ResultController result) {
    return switch (result.outlet.place) {
      SavePlace.gallery => ResultNotice(
        key: const ValueKey('saved'),
        icon: Icons.check_circle,
        text: AppTexts.savedInGallery,
        actionLabel: AppTexts.openGallery,
        onAction: result.openGallery,
      ),
      SavePlace.downloads => ResultNotice(
        key: const ValueKey('saved'),
        icon: Icons.check_circle,
        text: result.savedInsteadOfShared
            ? AppTexts.savedInsteadOfShared
            : AppTexts.savedInDownloads,
        detail: result.picture.name,
        actionLabel: AppTexts.downloadAgain,
        onAction: result.isSaving ? null : result.saveAgain,
      ),
    };
  }

  Widget _problemNotice(ResultController result, ResultProblem problem) {
    final (text, retry) = switch (problem) {
      ResultProblem.permissionDenied => (
        AppTexts.savePermissionDenied,
        result.save,
      ),
      ResultProblem.noSpace => (AppTexts.saveNoSpace, result.save),
      ResultProblem.saveFailed when result.isSaved => (
        AppTexts.downloadAgainFailed,
        result.saveAgain,
      ),
      ResultProblem.saveFailed => (AppTexts.saveNotDone, result.save),
      ResultProblem.shareFailed => (AppTexts.shareFailed, widget.onShare),
      ResultProblem.galleryFailed => (
        AppTexts.openGalleryFailed,
        result.openGallery,
      ),
    };
    return ResultNotice(
      key: ValueKey(problem),
      icon: Icons.error_outline,
      text: text,
      isError: true,
      actionLabel: AppTexts.tryAgain,
      onAction: retry,
    );
  }
}
