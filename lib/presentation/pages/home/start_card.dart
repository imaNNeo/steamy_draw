import 'package:material_ui/material_ui.dart';
import 'package:steamy_draw/editor/widgets/floating_styles.dart';
import 'package:steamy_draw/resources.dart';

/// What is chosen before drawing, in this order.
enum StartStep {
  photo(AppTexts.choosePhotoTitle),
  steam(AppTexts.chooseSteamTitle);

  const StartStep(this.title);

  final String title;
}

/// Holds the choices to make before drawing, one step at a time, with arrows to
/// go back and on.
class StartCard extends StatelessWidget {
  const StartCard({
    super.key,
    required this.step,
    required this.isBesidePhoto,
    required this.onBack,
    required this.onNext,
    required this.photos,
    required this.steams,
  });

  /// How round the card is at the side of the photo.
  static const corner = 32.0;

  final StartStep step;

  /// Whether the photo is beside the card instead of above it.
  final bool isBesidePhoto;
  final VoidCallback onBack;

  /// Goes to the next step, or on to the drawing. Null if that has to wait.
  final VoidCallback? onNext;

  /// What there is to choose in either step.
  final Widget photos;
  final Widget steams;

  @override
  Widget build(BuildContext context) => Material(
    color: AppColors.ink,
    borderRadius: isBesidePhoto
        ? const BorderRadius.horizontal(right: Radius.circular(corner))
        : const BorderRadius.vertical(top: Radius.circular(corner)),
    child: SafeArea(
      top: isBesidePhoto,
      right: !isBesidePhoto,
      minimum: const EdgeInsets.fromLTRB(20, 20, 20, 16),
      child: Center(
        heightFactor: isBesidePhoto ? null : 1,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 440),
          child: MediaQuery.withClampedTextScaling(
            maxScaleFactor: 1.4,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Flexible(
                  child: SingleChildScrollView(
                    // Both are there, so the card keeps its height.
                    child: Stack(
                      children: [
                        _content(StartStep.photo, photos),
                        _content(StartStep.steam, steams),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                // Back is at the left and what comes next at the right,
                // although the texts are Persian.
                Directionality(
                  textDirection: TextDirection.ltr,
                  child: _navigation(),
                ),
              ],
            ),
          ),
        ),
      ),
    ),
  );

  Widget _content(StartStep its, Widget child) {
    final shown = its == step;
    const time = Duration(milliseconds: 250);
    return IgnorePointer(
      ignoring: !shown,
      child: ExcludeFocus(
        excluding: !shown,
        child: ExcludeSemantics(
          excluding: !shown,
          child: AnimatedSlide(
            offset: Offset(shown ? 0 : (its.index - step.index) * 0.15, 0),
            duration: time,
            curve: Curves.easeOutCubic,
            child: AnimatedOpacity(
              opacity: shown ? 1 : 0,
              duration: time,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    its.title,
                    style: const TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                  const SizedBox(height: 12),
                  child,
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _navigation() {
    final isLast = step == StartStep.values.last;
    return Row(
      children: [
        Expanded(
          child: Align(
            alignment: Alignment.centerLeft,
            child: IconButton(
              tooltip: AppTexts.previous,
              style: FloatingStyles.round.copyWith(
                backgroundColor: const WidgetStatePropertyAll(AppColors.raised),
              ),
              icon: const Icon(Icons.arrow_back),
              onPressed: onBack,
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8),
          child: _Dots(step: step),
        ),
        Expanded(
          child: Align(
            alignment: Alignment.centerRight,
            child: FilledButton(
              style: FilledButton.styleFrom(
                minimumSize: const Size(64, FloatingStyles.size),
                padding: const EdgeInsets.symmetric(horizontal: 16),
              ),
              onPressed: onNext,
              child: isLast
                  ? const FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(AppTexts.letsGo),
                    )
                  : const Icon(
                      Icons.arrow_forward,
                      semanticLabel: AppTexts.next,
                    ),
            ),
          ),
        ),
      ],
    );
  }
}

/// A dot for each step. That of the current one is long.
class _Dots extends StatelessWidget {
  const _Dots({required this.step});

  final StartStep step;

  @override
  Widget build(BuildContext context) => Semantics(
    label: '${step.index + 1} / ${StartStep.values.length}',
    child: Row(
      mainAxisSize: MainAxisSize.min,
      spacing: 6,
      children: [
        for (final its in StartStep.values)
          AnimatedContainer(
            duration: const Duration(milliseconds: 250),
            curve: Curves.easeOutCubic,
            width: its == step ? 22 : 8,
            height: 8,
            decoration: BoxDecoration(
              color: its == step ? AppColors.accent : AppColors.raised,
              borderRadius: BorderRadius.circular(4),
            ),
          ),
      ],
    ),
  );
}
