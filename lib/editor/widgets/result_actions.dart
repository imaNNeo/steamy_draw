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

  final ResultController result;
  final VoidCallback onMakeAnother;

  @override
  State<ResultActions> createState() => _ResultActionsState();
}

class _ResultActionsState extends State<ResultActions> {
  final GlobalKey _shareKey = GlobalKey();

  ResultController get _result => widget.result;

  void _share() {
    final box = _shareKey.currentContext!.findRenderObject()! as RenderBox;
    _result.share(origin: box.localToGlobal(Offset.zero) & box.size);
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: _result,
      builder: (context, _) => Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (_result.isSaved) _savedNotice(),
          if (_result.problem case final problem?) _problemNotice(problem),
          LayoutBuilder(
            builder: (context, constraints) {
              final wide =
                  constraints.maxWidth >=
                  MediaQuery.textScalerOf(context).scale(290);
              return wide
                  ? Row(
                      children: [
                        Expanded(child: _saveButton()),
                        const SizedBox(width: 8),
                        Expanded(child: _shareButton()),
                      ],
                    )
                  : Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        _saveButton(),
                        const SizedBox(height: 8),
                        _shareButton(),
                      ],
                    );
            },
          ),
          const SizedBox(height: 4),
          TextButton.icon(
            style: TextButton.styleFrom(minimumSize: const Size(48, 48)),
            onPressed: _result.isSaving ? null : widget.onMakeAnother,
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

  Widget _saveButton() {
    return FilledButton.icon(
      style: _bigButton,
      onPressed: _result.isSaving || _result.isSaved ? null : _result.save,
      icon: _result.isSaving
          ? const _Spinner()
          : Icon(_result.isSaved ? Icons.check : Icons.download),
      label: Text(
        _result.isSaving
            ? AppTexts.saving
            : _result.isSaved
            ? AppTexts.saved
            : AppTexts.save,
      ),
    );
  }

  Widget _shareButton() {
    return FilledButton.tonalIcon(
      key: _shareKey,
      style: _bigButton,
      onPressed: _result.isSharing ? null : _share,
      icon: _result.isSharing ? const _Spinner() : const Icon(Icons.share),
      label: const Text(AppTexts.share),
    );
  }

  Widget _savedNotice() {
    return switch (_result.outlet.place) {
      SavePlace.gallery => ResultNotice(
        icon: Icons.check_circle,
        text: AppTexts.savedInGallery,
        actionLabel: AppTexts.openGallery,
        onAction: _result.openGallery,
      ),
      SavePlace.downloads => ResultNotice(
        icon: Icons.check_circle,
        text: _result.savedInsteadOfShared
            ? AppTexts.savedInsteadOfShared
            : AppTexts.savedInDownloads,
        detail: _result.picture.name,
        actionLabel: AppTexts.downloadAgain,
        onAction: _result.isSaving ? null : _result.saveAgain,
      ),
    };
  }

  Widget _problemNotice(ResultProblem problem) {
    final (text, retry) = switch (problem) {
      ResultProblem.permissionDenied => (
        AppTexts.savePermissionDenied,
        _result.save,
      ),
      ResultProblem.noSpace => (AppTexts.saveNoSpace, _result.save),
      ResultProblem.saveFailed => (AppTexts.saveNotDone, _result.save),
      ResultProblem.shareFailed => (AppTexts.shareFailed, _share),
      ResultProblem.galleryFailed => (
        AppTexts.openGalleryFailed,
        _result.openGallery,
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
