import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/painting.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:steamy_draw/editor/engine/finger_text.dart';
import 'package:steamy_draw/editor/engine/writable_text.dart';

import 'helpers.dart';

void main() {
  void expectText(
    String typed,
    String text, {
    List<String> leftOut = const [],
  }) {
    final writable = WritableText.of(typed);
    expect(writable.text, text);
    expect(writable.leftOut, leftOut, reason: typed);
  }

  test('Persian, English and digits stay as typed', () {
    for (final text in [
      'پژمان گچ کیک',
      'می‌خواهمت ۱۲۳',
      'Love, سارا! 2026',
      'José',
    ]) {
      expectText(text, text);
    }
  });

  test('every heart becomes the heart that can be drawn', () {
    expectText('من ❤️ تو 💕♥', 'من $heart تو $heart$heart');
    expectText('❤️‍🔥', heart);
  });

  test('what no font can write is left out, and that is said', () {
    expectText(
      'سلام 😍👨‍👩‍👧 خوبی',
      'سلام خوبی',
      leftOut: ['😍', '👨‍👩‍👧'],
    );
    expectText('1️⃣ 愛', '1', leftOut: ['1️⃣', '愛']);
    expectText('😍😍', '', leftOut: ['😍']);
    expectText('Wałęsa', 'Wasa', leftOut: ['ł', 'ę']);
    expectText('e\u0328', 'e', leftOut: ['e\u0328']);
  });

  test('Turkish, Azeri and Kurdish letters stay', () {
    for (final text in [
      'İstanbul ğüneş ŞARKI ıIĞ Çiçek',
      'Şəki Əziz Qax',
      'hêvî jîyan ûÛ Ẍẍ Ḧḧ Řř',
      'خۆشەویستی ڕێ ڵ ڤ',
    ]) {
      expectText(text, text);
    }
    expectText('I\u0307g\u0306s\u0327 cafe\u0301', 'İğş café');
  });

  test('ready-joined Arabic characters become their letters', () {
    expectText('سﻼم ﻻ ﷲ', 'سلام لا الله');
    expectText('\uFEB3\uFEFC\uFEE1', 'سلام');
    expectText('\uFB58\uFB7B\uFB8B\uFB91\uFB95\uFBFF', 'پچژکگی');
    expectText('\uFE80\uFE8B\uFE8E\uFEF4\uFEFB', 'ءئايلا');
    expectText('\uFE8F\uFE76\uFE7C', 'ب\u064E\u0651');
  });

  test('invisible characters go silently', () {
    expectText('\uFEFF\u200Fسارا\u200E', 'سارا');
  });

  test('empty lines and spaces do not count as text', () {
    expectText('  a \n\n \u200C \n\tb  c', 'a\nb c');
    expect(WritableText.of(' \n\u200C\u064E').isEmpty, isTrue);
  });

  test('the first letter decides the direction', () {
    expect(directionOf('12 Love سارا'), TextDirection.ltr);
    expect(directionOf('«سارا» Love'), TextDirection.rtl);
    expect(directionOf('əziz سارا'), TextDirection.ltr);
    expect(directionOf('ﻻ Love'), TextDirection.rtl);
    expect(directionOf(''), TextDirection.rtl);
  });

  test('every handwriting font has all that counts as writable', () {
    expect(
      handwritingFiles.keys,
      unorderedEquals(FingerFont.values.map((font) => font.family)),
    );
    final writable = [
      for (var rune = 0x21; rune < 0x2E80; rune++)
        if (!_isJoiner(rune) &&
            WritableText.of('a${String.fromCharCode(rune)}').text ==
                'a${String.fromCharCode(rune)}')
          rune,
    ];
    expect(writable, containsAll('پچژگکی۰۹آأئةİıŞşĞğƏəẌḧŘ'.runes));
    for (final path in handwritingFiles.values) {
      final covered = _lettersIn(File(path).readAsBytesSync());
      expect(writable.where((rune) => !covered.contains(rune)), isEmpty);
      expect(covered, containsAll([0x200C, 0x200D]));
    }
  });
}

bool _isJoiner(int rune) =>
    rune == 0x200C || rune == 0x200D || rune == heart.runes.single;

/// The characters in the format 4 table of a font file.
Set<int> _lettersIn(Uint8List bytes) {
  final font = ByteData.sublistView(bytes);
  final tables = {
    for (var i = 0; i < font.getUint16(4); i++)
      String.fromCharCodes(bytes, 12 + i * 16, 16 + i * 16): font.getUint32(
        20 + i * 16,
      ),
  };
  final cmap = tables['cmap']!;
  for (var i = 0; i < font.getUint16(cmap + 2); i++) {
    final table = cmap + font.getUint32(cmap + 8 + i * 8);
    if (font.getUint16(table) != 4) continue;
    final segments = font.getUint16(table + 6) ~/ 2;
    return {
      for (var s = 0; s < segments; s++)
        for (
          var rune = font.getUint16(table + 16 + (segments + s) * 2);
          rune <= font.getUint16(table + 14 + s * 2);
          rune++
        )
          rune,
    };
  }
  throw StateError('no format 4 table');
}
