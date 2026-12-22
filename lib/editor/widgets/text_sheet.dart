import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:steamy_draw/editor/engine/writable_text.dart';
import 'package:steamy_draw/resources.dart';

/// Asks what to write on the glass, starting from [initial].
///
/// `answer` is null if the user goes back; [onChanged] tells what was entered so
/// far. `closed` completes when the sheet is out of sight, a little later. Until
/// then, taps fall through it.
({Future<String?> answer, Future<void> closed}) askWriting(
  BuildContext context, {
  required String initial,
  required ValueChanged<String> onChanged,
}) {
  final sheet = ModalBottomSheetRoute<String>(
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: AppThemes.night.colorScheme.surface,
    // The steamed photo stays visible: it is what the text is for.
    modalBarrierColor: const Color(0x66000000),
    barrierLabel: MaterialLocalizations.of(context).scrimLabel,
    builder: (_) => Theme(
      data: AppThemes.night,
      child: TextSheet(initial: initial, onChanged: onChanged),
    ),
  );
  return (answer: Navigator.of(context).push(sheet), closed: sheet.completed);
}

class TextSheet extends StatefulWidget {
  const TextSheet({super.key, required this.initial, required this.onChanged});

  final String initial;
  final ValueChanged<String> onChanged;

  @override
  State<TextSheet> createState() => _TextSheetState();
}

class _TextSheetState extends State<TextSheet> {
  static const _maxLetters = 200;

  late final _typed = TextEditingController(text: widget.initial)
    ..addListener(_onChanged);

  WritableText get _text => WritableText.of(_typed.text);

  @override
  void dispose() {
    _typed.dispose();
    super.dispose();
  }

  void _onChanged() {
    widget.onChanged(_typed.text);
    setState(() {});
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
              textDirection: TextDirection.ltr,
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
                      : () => Navigator.of(context).pop(text.text),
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
          ],
        ),
      ),
    );
  }
}
