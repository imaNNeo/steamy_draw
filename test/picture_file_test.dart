import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:steamy_draw/editor/sharing/picture_file.dart';

void main() {
  test('names sort by time and follow the format of the bytes', () {
    final png = PictureFile(
      Uint8List.fromList([0x89, 0x50, 0x4E, 0x47]),
      time: DateTime(2026, 12, 2, 4, 30, 5),
    );
    expect(png.name, 'steamy_draw_20261202_043005_000.png');
    expect(png.mimeType, 'image/png');

    final jpeg = PictureFile(
      Uint8List.fromList([0xFF, 0xD8, 0xFF, 0xE0]),
      time: DateTime(2026, 12, 2, 14, 30, 5, 42),
    );
    expect(jpeg.name, 'steamy_draw_20261202_143005_042.jpg');
    expect(jpeg.mimeType, 'image/jpeg');
    expect(png.name.compareTo(jpeg.name), isNegative);
  });

  test(
    'pictures made within the same second get their own names, in order',
    () {
      final names = [
        for (final milliseconds in [7, 42, 310])
          PictureFile(
            Uint8List(0),
            time: DateTime(2026, 12, 2, 14, 30, 5, milliseconds),
          ).name,
      ];
      expect(names.toSet(), hasLength(3));
      expect([...names]..sort(), names);
    },
  );
}
