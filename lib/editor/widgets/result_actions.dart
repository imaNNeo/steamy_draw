import 'package:material_ui/material_ui.dart';
import 'package:steamy_draw/editor/sharing/result_controller.dart';
import 'package:steamy_draw/resources.dart';

/// The buttons to save and to share the picture.
class ResultActions extends StatelessWidget {
  const ResultActions({
    super.key,
    required this.result,
    required this.shareKey,
    required this.onShare,
  });

  /// Null while the picture is still being made.
  final ResultController? result;

  /// Finds the button that the share sheet points at.
  final GlobalKey shareKey;
  final VoidCallback onShare;

  @override
  Widget build(BuildContext context) {
    final result = this.result;
    return ListenableBuilder(
      listenable: Listenable.merge([result]),
      builder: (context, _) => LayoutBuilder(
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
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    _saveButton(result),
                    const SizedBox(height: 8),
                    _shareButton(result),
                  ],
                );
        },
      ),
    );
  }

  static final ButtonStyle _bigButton = FilledButton.styleFrom(
    minimumSize: const Size(48, 56),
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
      key: shareKey,
      style: _bigButton,
      onPressed: result == null || sharing ? null : onShare,
      icon: sharing ? const _Spinner() : const Icon(Icons.share),
      label: const Text(AppTexts.share),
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
