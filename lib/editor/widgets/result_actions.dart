import 'package:material_ui/material_ui.dart';
import 'package:steamy_draw/editor/sharing/picture_outlet.dart';
import 'package:steamy_draw/editor/sharing/result_controller.dart';
import 'package:steamy_draw/editor/widgets/result_notice.dart';
import 'package:steamy_draw/resources.dart';

/// Save, share and make another, with word on how it went.
class ResultActions extends StatefulWidget {
  const ResultActions({
    super.key,
    required this.result,
    required this.onMakeAnother,
  });

  /// Null while the picture is still being made.
  final ResultController? result;
  final VoidCallback onMakeAnother;

  @override
  State<ResultActions> createState() => _ResultActionsState();
}

class _ResultActionsState extends State<ResultActions> {
  final GlobalKey _shareKey = GlobalKey();

  void _share(ResultController result) {
    final box = _shareKey.currentContext!.findRenderObject()! as RenderBox;
    result.share(origin: box.localToGlobal(Offset.zero) & box.size);
  }

  @override
  Widget build(BuildContext context) {
    final result = widget.result;
    return ListenableBuilder(
      listenable: Listenable.merge([result]),
      builder: (context, _) => Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (result?.problem case final problem?)
            _problemNotice(result!, problem)
          else if (result != null && result.isSaved)
            _savedNotice(result),
          LayoutBuilder(
            builder: (context, constraints) {
              final wide =
                  constraints.maxWidth >=
                  MediaQuery.textScalerOf(context).scale(290);
              return wide
                  ? Row(
                      children: [
                        Expanded(child: _saveButton(result)),
                        const SizedBox(width: 8),
                        Expanded(child: _shareButton(result)),
                      ],
                    )
                  : Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        _saveButton(result),
                        const SizedBox(height: 8),
                        _shareButton(result),
                      ],
                    );
            },
          ),
          const SizedBox(height: 4),
          TextButton.icon(
            style: TextButton.styleFrom(minimumSize: const Size(48, 48)),
            onPressed: result?.isSaving ?? false ? null : widget.onMakeAnother,
            icon: const Icon(Icons.add_photo_alternate_outlined),
            label: const Text(AppTexts.makeAnother),
          ),
        ],
      ),
    );
  }

  static final ButtonStyle _bigButton = FilledButton.styleFrom(
    minimumSize: const Size(48, 52),
    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
  );

  Widget _saveButton(ResultController? result) {
    final saving = result?.isSaving ?? false;
    final saved = result?.isSaved ?? false;
    return FilledButton.icon(
      style: _bigButton,
      onPressed: saving || saved ? null : result?.save,
      icon: saving
          ? const _Spinner()
          : Icon(saved ? Icons.check : Icons.download),
      label: Text(
        saving
            ? AppTexts.saving
            : saved
            ? AppTexts.saved
            : AppTexts.save,
      ),
    );
  }

  Widget _shareButton(ResultController? result) {
    final sharing = result?.isSharing ?? false;
    return FilledButton.tonalIcon(
      key: _shareKey,
      style: _bigButton,
      onPressed: result == null || sharing ? null : () => _share(result),
      icon: sharing ? const _Spinner() : const Icon(Icons.share),
      label: const Text(AppTexts.share),
    );
  }

  Widget _savedNotice(ResultController result) {
    return switch (result.outlet.place) {
      SavePlace.gallery => ResultNotice(
        icon: Icons.check_circle,
        text: AppTexts.savedInGallery,
        actionLabel: AppTexts.openGallery,
        onAction: result.openGallery,
      ),
      SavePlace.downloads => ResultNotice(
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
      ResultProblem.shareFailed => (AppTexts.shareFailed, () => _share(result)),
      ResultProblem.galleryFailed => (
        AppTexts.openGalleryFailed,
        result.openGallery,
      ),
    };
    return ResultNotice(
      icon: Icons.error_outline,
      text: text,
      isError: true,
      actionLabel: AppTexts.tryAgain,
      onAction: retry,
    );
  }
}

class _Spinner extends StatelessWidget {
  const _Spinner();

  @override
  Widget build(BuildContext context) => const SizedBox.square(
    dimension: 18,
    child: CircularProgressIndicator(strokeWidth: 2),
  );
}
