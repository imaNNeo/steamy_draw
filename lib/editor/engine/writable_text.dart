import 'package:flutter/widgets.dart';
import 'package:steamy_draw/editor/engine/plain_letters.dart';

/// Stands for every heart emoji. No font has it: it is drawn by hand.
const heart = '\u2764';

/// What a typed text turns into on the glass.
class WritableText {
  const WritableText._(this.text, {required this.leftOut});

  factory WritableText.of(String typed) {
    final text = StringBuffer();
    final leftOut = <String>{};
    for (final letter in plainLetters(typed).characters) {
      if (letter.runes.any(_hearts.contains)) {
        text.write(heart);
        continue;
      }
      for (final (i, rune) in letter.runes.indexed) {
        if (_canWrite(rune)) {
          text.writeCharCode(rune);
        } else if (!_isInvisible(rune)) {
          leftOut.add(letter);
          // Accents and joiners mean nothing without the letter they are for.
          if (i == 0) break;
        }
      }
    }
    final lines = text
        .toString()
        .split(RegExp(r'\r\n|\r|\n'))
        .map((line) => line.replaceAll(RegExp(r'\s+'), ' ').trim())
        .where(_ink.hasMatch);
    return WritableText._(lines.join('\n'), leftOut: leftOut);
  }

  /// Lines of only letters that every [FingerFont] has, and [heart]s.
  final String text;

  /// The letters, signs and emoji that could not be written, or only without
  /// their accent.
  final Set<String> leftOut;

  bool get isEmpty => text.isEmpty;

  /// Anything that is not a space, a joiner or a loose accent.
  static final _ink = RegExp(
    '[^\\s\u200C\u200D\u0615\u064B-\u0656\u065A\u0670\u06DB\u0640]',
  );

  static bool _canWrite(int rune) =>
      rune == 0x0A ||
      rune == 0x0D ||
      rune == 0x09 ||
      _ranges.any((range) => rune >= range.$1 && rune <= range.$2);

  /// Direction marks, emoji selectors and the like.
  static bool _isInvisible(int rune) =>
      rune < 0x20 ||
      rune == 0xAD ||
      rune == 0x61C ||
      rune >= 0x200B && rune <= 0x200F ||
      rune >= 0x2028 && rune <= 0x202E ||
      rune >= 0x2060 && rune <= 0x206F ||
      rune >= 0xFE00 && rune <= 0xFE0F ||
      rune == 0xFEFF;

  /// Everything that all of the bundled handwriting fonts were cut down to.
  static const _ranges = [
    (0x20, 0x7E),
    (0xA0, 0xAC),
    (0xAE, 0xFF),
    (0x11E, 0x11F),
    (0x130, 0x131),
    (0x152, 0x153),
    (0x158, 0x159),
    (0x15E, 0x15F),
    (0x18F, 0x18F),
    (0x259, 0x259),
    (0x60C, 0x60C),
    (0x615, 0x615),
    (0x61B, 0x61B),
    (0x61F, 0x61F),
    (0x621, 0x63A),
    (0x640, 0x656),
    (0x65A, 0x65A),
    (0x660, 0x671),
    (0x679, 0x679),
    (0x67E, 0x67E),
    (0x686, 0x686),
    (0x688, 0x688),
    (0x691, 0x691),
    (0x695, 0x695),
    (0x698, 0x698),
    (0x6A1, 0x6A1),
    (0x6A4, 0x6A4),
    (0x6A9, 0x6A9),
    (0x6AF, 0x6AF),
    (0x6B5, 0x6B5),
    (0x6BA, 0x6BA),
    (0x6BE, 0x6BE),
    (0x6C1, 0x6C3),
    (0x6C6, 0x6C6),
    (0x6CC, 0x6CC),
    (0x6CE, 0x6CE),
    (0x6D2, 0x6D2),
    (0x6D4, 0x6D5),
    (0x6DB, 0x6DB),
    (0x6F0, 0x6F9),
    (0x1E26, 0x1E27),
    (0x1E8C, 0x1E8D),
    (0x200C, 0x200D),
    (0x2013, 0x2014),
    (0x2018, 0x201A),
    (0x201C, 0x201E),
    (0x2022, 0x2022),
    (0x2026, 0x2026),
    (0x2032, 0x2033),
    (0x2039, 0x203A),
    (0x20AC, 0x20AC),
  ];

  static const _hearts = {
    0x2661, 0x2665, 0x2763, 0x2764, 0x1F90D, 0x1F90E, 0x1F9E1, //
    0x1F493, 0x1F494, 0x1F495, 0x1F496, 0x1F497, 0x1F498, 0x1F499,
    0x1F49A, 0x1F49B, 0x1F49C, 0x1F49D, 0x1F49E, 0x1F49F, 0x1F5A4,
    0x1FA75, 0x1FA76, 0x1FA77,
  };
}

/// Whether [text] reads from the right: the first letter decides.
TextDirection directionOf(String text) {
  final first = RegExp(
    '[A-Za-z\u00C0-\u02AF\u1E00-\u1EFF\u0590-\u08FF\uFB1D-\uFEFC]',
  ).stringMatch(text);
  return first == null || !_latin.hasMatch(first)
      ? TextDirection.rtl
      : TextDirection.ltr;
}

final _latin = RegExp('[A-Za-z\u00C0-\u02AF\u1E00-\u1EFF]');
