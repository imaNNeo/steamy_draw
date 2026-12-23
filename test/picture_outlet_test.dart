import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:steamy_draw/editor/sharing/picture_file.dart';
import 'package:steamy_draw/editor/sharing/picture_outlet.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  const shareChannel = MethodChannel('dev.fluttercommunity.plus/share');
  const pathChannel = MethodChannel('plugins.flutter.io/path_provider');
  late Directory temp;

  setUp(() {
    temp = Directory.systemTemp.createTempSync();
    messenger.setMockMethodCallHandler(pathChannel, (_) async => temp.path);
  });

  tearDown(() {
    messenger.setMockMethodCallHandler(shareChannel, null);
    messenger.setMockMethodCallHandler(pathChannel, null);
    temp.deleteSync(recursive: true);
  });

  PictureFile picture(int second) => PictureFile(
    Uint8List.fromList([0xFF, 0xD8, 0xFF, second]),
    time: DateTime(2026, 12, 22, 14, 30, second),
  );

  void failWith(String message) => messenger.setMockMethodCallHandler(
    shareChannel,
    (_) async => throw PlatformException(code: 'error', message: message),
  );

  for (final reason in ['is unavailable', 'is false']) {
    test('a browser where canShare() $reason cannot share', () async {
      failWith('Navigator.canShare() $reason');
      expect(
        await const BrowserOutlet().share(picture(1)),
        ShareOutcome.unsupported,
      );
    });
  }

  test('a denied share in a browser is a failure, not unsupported', () async {
    failWith('Navigator.share() failed: Permission denied');
    await expectLater(
      const BrowserOutlet().share(picture(1)),
      throwsA(isA<PlatformException>()),
    );
  });

  test('sharing on a phone leaves only the last file behind', () async {
    final paths = <String>[];
    messenger.setMockMethodCallHandler(shareChannel, (call) async {
      final arguments = call.arguments as Map<Object?, Object?>;
      expect(arguments['mimeTypes'], ['image/jpeg']);
      final path = (arguments['paths']! as List<Object?>).single! as String;
      expect(File(path).existsSync(), isTrue);
      paths.add(path);
      return 'some.app';
    });

    for (final second in [1, 2]) {
      expect(
        await const GalleryOutlet().share(picture(second)),
        ShareOutcome.shared,
      );
    }
    expect(paths.last, endsWith(picture(2).name));
    expect(File(paths.first).existsSync(), isFalse);
    expect(File(paths.last).readAsBytesSync(), picture(2).bytes);
    expect(File(paths.last).parent.listSync(), hasLength(1));
    File(paths.last).parent.deleteSync(recursive: true);
  });
}
