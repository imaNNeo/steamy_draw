import 'dart:typed_data';

/// A finished picture with the name it gets outside the app.
class PictureFile {
  PictureFile(this.bytes, {DateTime? time}) : _time = time ?? DateTime.now();

  final Uint8List bytes;
  final DateTime _time;

  bool get _isJpeg =>
      bytes.length > 2 &&
      bytes[0] == 0xFF &&
      bytes[1] == 0xD8 &&
      bytes[2] == 0xFF;

  String get mimeType => _isJpeg ? 'image/jpeg' : 'image/png';

  /// Without the extension. Sorts by time, down to the millisecond so that
  /// shapes made right after each other differ:
  /// steamy_draw_20261222_143005_042.
  String get baseName {
    String pad(int value, [int width = 2]) => '$value'.padLeft(width, '0');
    final date = '${pad(_time.year, 4)}${pad(_time.month)}${pad(_time.day)}';
    final clock = '${pad(_time.hour)}${pad(_time.minute)}${pad(_time.second)}';
    return 'steamy_draw_${date}_${clock}_${pad(_time.millisecond, 3)}';
  }

  String get name => '$baseName.${_isJpeg ? 'jpg' : 'png'}';
}
