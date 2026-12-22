/// [typed] with every letter in its ordinary form. Some keyboards and copied
/// texts hold joined letters, or letters apart from their accents, in ways that
/// fonts need not know.
String plainLetters(String typed) =>
    String.fromCharCodes(
      typed.runes.expand((rune) => _plain[rune]?.runes ?? [rune]),
    ).replaceAllMapped(_loose, (match) {
      final (letters, accented) = _accented[match[2]]!;
      final i = letters.indexOf(match[1]!);
      return i < 0 ? match[0]! : accented[i];
    });

final _loose = RegExp('([A-Za-z])([${_accented.keys.join()}])');

/// Letters without and with the accent.
const _accented = {
  '\u0300': ('AEIOUaeiou', 'ÀÈÌÒÙàèìòù'),
  '\u0301': ('AEIOUaeiouYy', 'ÁÉÍÓÚáéíóúÝý'),
  '\u0302': ('AEIOUaeiou', 'ÂÊÎÔÛâêîôû'),
  '\u0303': ('AOaoNn', 'ÃÕãõÑñ'),
  '\u0306': ('Gg', 'Ğğ'),
  '\u0307': ('I', 'İ'),
  '\u0308': ('AEIOUaeiouyXxHh', 'ÄËÏÖÜäëïöüÿẌẍḦḧ'),
  '\u030A': ('Aa', 'Åå'),
  '\u030C': ('Rr', 'Řř'),
  '\u0327': ('CcSs', 'ÇçŞş'),
};

final _plain = {
  0x06C0: '\u0647\u0654',
  for (final MapEntry(key: first, value: letters) in _joined.entries)
    for (final (i, letter) in [
      for (final part in letters.split(' '))
        ...List.filled(
          int.parse(part.substring(part.length - 1)),
          part.substring(0, part.length - 1),
        ),
    ].indexed)
      first + i: letter,
  0xFDF2: 'الله',
  0xFDF3: 'اكبر',
  0xFDF4: 'محمد',
  0xFDF5: 'صلعم',
  0xFDF6: 'رسول',
  0xFDF7: 'عليه',
  0xFDF8: 'وسلم',
  0xFDF9: 'صلى',
  0xFDFA: 'صلى الله عليه وسلم',
  0xFDFB: 'جل جلاله',
  0xFDFC: 'ریال',
  0xFDFD: 'بسم الله الرحمن الرحيم',
};

/// The first of a run of characters, and what they stand for: each letter with
/// the number of shapes it has.
const _joined = {
  0xFB50: 'ٱ2',
  0xFB56: 'پ4',
  0xFB66: 'ٹ4',
  0xFB6A: 'ڤ4',
  0xFB7A: 'چ4',
  0xFB88: 'ڈ2 ژ2 ڑ2 ک4 گ4',
  0xFB9E: 'ں2',
  0xFBA4: '\u0647\u06542 ہ4 ھ4 ے2',
  0xFBD9: 'ۆ2',
  0xFBEC: 'ئە2',
  0xFBFC: 'ی4',
  0xFE70: '\u064B2 \u064C1',
  0xFE74: '\u064D1',
  0xFE76: '\u064E2 \u064F2 \u06502 \u06512 \u06522',
  0xFE80:
      'ء1 آ2 أ2 ؤ2 إ2 ئ4 ا2 ب4 ة2 ت4 ث4 ج4 ح4 خ4 د2 ذ2 ر2 ز2 س4 ش4 ص4 ض4 '
      'ط4 ظ4 ع4 غ4 ف4 ق4 ك4 ل4 م4 ن4 ه4 و2 ى2 ي4 لآ2 لأ2 لإ2 لا2',
};
