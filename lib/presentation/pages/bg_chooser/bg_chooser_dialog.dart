import 'dart:math';

import 'package:material_ui/material_ui.dart';
import 'package:steamy_draw/data/entity/app_data_entity.dart';
import 'package:steamy_draw/resources.dart';
import 'package:steamy_draw/utils/images.dart';

class BgChooserDialog extends StatefulWidget {
  final List<Background> backgrounds;

  const BgChooserDialog({super.key, required this.backgrounds});

  @override
  State<BgChooserDialog> createState() => _BgChooserDialogState();
}

class _BgChooserDialogState extends State<BgChooserDialog> {
  static const _pictureShape = 16 / 9;
  static const _thumbSize = 60.0;
  static const _startSize = 56.0;
  static const _bottomGap = 16.0;

  int currentIndex = 0;
  final PageController _pages = PageController(viewportFraction: 0.3);

  @override
  void dispose() {
    _pages.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Dialog(
      backgroundColor: Colors.white,
      surfaceTintColor: Colors.transparent,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.all(Radius.circular(16)),
      ),
      clipBehavior: Clip.antiAlias,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final roomy = constraints.maxHeight >= 480;
          final gap = roomy ? 32.0 : 12.0;
          final controlsHeight =
              gap + _thumbSize + gap + _startSize + _bottomGap;
          // On low screens the picture shrinks so the button stays in reach.
          final pictureHeight = min(
            constraints.maxWidth / _pictureShape,
            max(80.0, constraints.maxHeight - controlsHeight),
          );
          return SizedBox(
            width: pictureHeight * _pictureShape,
            child: SingleChildScrollView(
              child: Column(
                children: [
                  SizedBox(
                    height: pictureHeight,
                    width: double.infinity,
                    child: _picture(),
                  ),
                  SizedBox(height: gap),
                  SizedBox(height: _thumbSize, child: _thumbs()),
                  SizedBox(height: gap),
                  FloatingActionButton(
                    backgroundColor: AppColors.primary,
                    onPressed: () =>
                        Navigator.of(context)
                            .pop(widget.backgrounds[currentIndex]),
                    child: const Text(
                      AppTexts.start,
                      style: TextStyle(color: AppColors.onPrimary),
                    ),
                  ),
                  const SizedBox(height: _bottomGap),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _picture() => Image(
    image: imageProviderFor(widget.backgrounds[currentIndex].image),
    fit: BoxFit.cover,
    errorBuilder: (_, _, _) =>
        const ColoredBox(color: AppColors.loadImagePlaceHolder),
  );

  Widget _thumbs() => PageView.builder(
    itemCount: widget.backgrounds.length,
    controller: _pages,
    onPageChanged: (int index) => setState(() => currentIndex = index),
    itemBuilder: (_, i) => Transform.scale(
      scale: i == currentIndex ? 1 : 0.9,
      child: Opacity(
        opacity: i == currentIndex ? 1 : 0.5,
        child: Image(
          image: imageProviderFor(widget.backgrounds[i].thumbnail),
          errorBuilder: (_, _, _) => const DecoratedBox(
            decoration: BoxDecoration(
              color: AppColors.loadImagePlaceHolder,
              shape: BoxShape.circle,
            ),
          ),
        ),
      ),
    ),
  );
}
