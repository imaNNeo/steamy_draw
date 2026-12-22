import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:steamy_draw/editor/engine/finger_text.dart';
import 'package:steamy_draw/editor/engine/writable_text.dart';
import 'package:steamy_draw/resources.dart';

typedef Writing = ({String text, FingerFont font});

/// Asks what to write on the glass, starting from [initial].
///
/// `answer` is null if the user goes back; [onChanged] tells what was entered so
/// far. `closed` completes when the sheet is out of sight, a little later. Until
/// then, taps fall through it.
({Future<Writing?> answer, Future<void> closed}) askWriting(
  BuildContext context, {
  required Writing initial,
  required ValueChanged<Writing> onChanged,
}) {
  final sheet = ModalBottomSheetRoute<Writing>(
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: AppThemes.editor.colorScheme.surface,
    // The steamed photo stays visible: it is what the text is for.
    modalBarrierColor: const Color(0x66000000),
    barrierLabel: MaterialLocalizations.of(context).scrimLabel,
    builder: (_) => Theme(
      data: AppThemes.editor,
      child: TextSheet(initial: initial, onChanged: onChanged),
    ),
  );
  return (answer: Navigator.of(context).push(sheet), closed: sheet.completed);
}

class TextSheet extends StatefulWidget {
  const TextSheet({super.key, required this.initial, required this.onChanged});

  final Writing initial;
  final ValueChanged<Writing> onChanged;

  @override
  State<TextSheet> createState() => _TextSheetState();
}

class _TextSheetState extends State<TextSheet> {
  static const _maxLetters = 200;

  late final _typed = TextEditingController(text: widget.initial.text)
    ..addListener(_onChanged);
  late FingerFont _font = widget.initial.font;

  WritableText get _text => WritableText.of(_typed.text);

  @override
  void dispose() {
    _typed.dispose();
    super.dispose();
  }

  void _onChanged() {
    widget.onChanged((text: _typed.text, font: _font));
    setState(() {});
  }

  void _choose(FingerFont font) {
    _font = font;
    _onChanged();
  }

  static String _someOf(Set<String> signs) =>
      [...signs.take(8), if (signs.length > 8) '…'].join(' ');

  @override
  Widget build(BuildContext context) {
    final text = _text;
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(12),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _typed,
                    autofocus: true,
                    minLines: 1,
                    maxLines: 2,
                    keyboardType: TextInputType.multiline,
                    textCapitalization: TextCapitalization.sentences,
                    textDirection: directionOf(_typed.text),
                    inputFormatters: [
                      LengthLimitingTextInputFormatter(_maxLetters),
                    ],
                    decoration: const InputDecoration(
                      hintText: AppTexts.textHint,
                      hintMaxLines: 1,
                      border: OutlineInputBorder(),
                      isDense: true,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                IconButton.filled(
                  tooltip: AppTexts.putOnGlass,
                  icon: const Icon(Icons.check),
                  onPressed: text.isEmpty
                      ? null
                      : () =>
                            Navigator.of(context)
                                .pop((text: text.text, font: _font)),
                ),
              ],
            ),
            for (final notice in [
              if (_typed.text.characters.length >= _maxLetters)
                AppTexts.textIsFull,
              if (text.leftOut.isNotEmpty)
                AppTexts.notWritten(_someOf(text.leftOut)),
            ])
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Text(
                  notice,
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ),
            const SizedBox(height: 10),
            Row(
              spacing: 8,
              children: [
                for (final font in FingerFont.values)
                  Expanded(
                    child: _FontChoice(
                      text: text.isEmpty ? AppTexts.textSample : text.text,
                      font: font,
                      selected: font == _font,
                      onTap: () => _choose(font),
                    ),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// Shows the text the way [font] writes it.
class _FontChoice extends StatelessWidget {
  const _FontChoice({
    required this.text,
    required this.font,
    required this.selected,
    required this.onTap,
  });

  final String text;
  final FingerFont font;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Semantics(
      button: true,
      selected: selected,
      label: switch (font) {
        FingerFont.mikhak => AppTexts.handwritingMikhak,
        FingerFont.playpen => AppTexts.handwritingPlaypen,
      },
      child: Material(
        color: colors.surfaceContainerHighest,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
          side: BorderSide(
            width: 2,
            color: selected ? AppColors.secondary : Colors.transparent,
          ),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: SizedBox(
            height: 64,
            child: CustomPaint(
              painter: _WritingPainter(text, font, colors.onSurface),
            ),
          ),
        ),
      ),
    );
  }
}

class _WritingPainter extends CustomPainter {
  _WritingPainter(this.text, this.font, this.color);

  final String text;
  final FingerFont font;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    const thickest = 4.5;
    final room = Size(size.width - 16, size.height - 8);
    final written = FingerText.fitted(
      text,
      font,
      room: room,
      readable: 2.5,
      thickest: thickest,
    );
    final scale = written.scaleFor(room, thickest);
    canvas.translate(size.width / 2, size.height / 2);
    canvas.scale(scale);
    canvas.translate(-written.size.width / 2, -written.size.height / 2);
    written.paint(canvas, color);
    written.dispose();
  }

  @override
  bool shouldRepaint(_WritingPainter old) =>
      old.text != text || old.font != font || old.color != color;
}
