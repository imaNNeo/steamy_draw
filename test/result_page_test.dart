import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:steamy_draw/editor/engine/export_shape.dart';
import 'package:steamy_draw/editor/engine/finished_picture.dart';
import 'package:steamy_draw/editor/result_page.dart';
import 'package:steamy_draw/editor/sharing/picture_file.dart';
import 'package:steamy_draw/editor/sharing/picture_outlet.dart';
import 'package:steamy_draw/resources.dart';

import 'helpers.dart';

Uint8List onePixel() => base64Decode(
  'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNk+M9QDwADhgGAWjR9'
  'awAAAABJRU5ErkJggg==',
);

class FakePicture implements FinishedPicture {
  final Map<ExportShape, Uint8List> files = {
    for (final shape in ExportShape.values) shape: onePixel(),
  };
  Future<void> Function() onMake = () async {};

  @override
  Size get size => const Size(300, 400);

  @override
  Future<Uint8List> toJpeg(ExportShape shape) async {
    await onMake();
    return files[shape]!;
  }

  @override
  void dispose() {}

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class FakeOutlet implements PictureOutlet {
  FakeOutlet({this.place = SavePlace.gallery});

  @override
  final SavePlace place;

  final List<PictureFile> saved = [];
  int shares = 0;
  Rect? shareOrigin;

  Future<void> Function() onSave = () async {};
  Future<ShareOutcome> Function() onShare = () async => ShareOutcome.shared;
  Future<void> Function() onOpenGallery = () async {};

  @override
  Future<void> save(PictureFile picture) async {
    saved.add(picture);
    await onSave();
  }

  @override
  Future<ShareOutcome> share(PictureFile picture, {Rect? origin}) {
    shares++;
    shareOrigin = origin;
    return onShare();
  }

  @override
  Future<void> openGallery() => onOpenGallery();
}

void main() {
  late FakeOutlet outlet;
  late FakePicture picture;

  setUpAll(() => loadFont('Vazirmatn', 'assets/fonts/vazirmatn.ttf'));

  setUp(() {
    outlet = FakeOutlet();
    picture = FakePicture();
  });

  /// Home, with the result page on top.
  Future<void> open(WidgetTester tester, {Size size = const Size(390, 844)}) {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    return tester
        .pumpWidget(
          MaterialApp(
            locale: const Locale('fa'),
            supportedLocales: const [Locale('fa')],
            localizationsDelegates: GlobalMaterialLocalizations.delegates,
            home: Builder(
              builder: (context) => TextButton(
                onPressed: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) =>
                        ResultPage(picture: picture, outlet: outlet),
                  ),
                ),
                child: const Text('home'),
              ),
            ),
          ),
        )
        .then((_) => tester.tap(find.text('home')))
        .then((_) => tester.pumpAndSettle());
  }

  Future<void> tap(WidgetTester tester, String text) async {
    await tester.tap(find.text(text));
    await tester.pumpAndSettle();
  }

  testWidgets('says where the picture went and opens the gallery', (
    tester,
  ) async {
    var opened = false;
    outlet.onOpenGallery = () async => opened = true;
    await open(tester);

    await tap(tester, AppTexts.save);
    await tester.pump(const Duration(minutes: 1));
    expect(find.text(AppTexts.savedInGallery), findsOneWidget);
    expect(find.text(AppTexts.saved), findsOneWidget);

    await tap(tester, AppTexts.openGallery);
    expect(opened, isTrue);
  });

  testWidgets('a browser download names the folder and the file', (
    tester,
  ) async {
    outlet = FakeOutlet(place: SavePlace.downloads);
    await open(tester);

    await tap(tester, AppTexts.save);
    expect(find.text(AppTexts.savedInDownloads), findsOneWidget);
    expect(find.text(outlet.saved.single.name), findsOneWidget);
    expect(find.text(AppTexts.openGallery), findsNothing);

    await tap(tester, AppTexts.downloadAgain);
    expect(outlet.saved, hasLength(2));
  });

  testWidgets('a failed second download can be tried again', (tester) async {
    outlet = FakeOutlet(place: SavePlace.downloads);
    await open(tester);
    await tap(tester, AppTexts.save);

    outlet.onSave = () async => throw Exception('blocked');
    await tap(tester, AppTexts.downloadAgain);
    expect(find.text(AppTexts.downloadAgainFailed), findsOneWidget);
    expect(find.text(AppTexts.savedInDownloads), findsNothing);

    outlet.onSave = () async {};
    await tap(tester, AppTexts.tryAgain);
    expect(outlet.saved, hasLength(3));
    expect(find.text(AppTexts.downloadAgainFailed), findsNothing);
    expect(find.text(AppTexts.savedInDownloads), findsOneWidget);
  });

  testWidgets('repeated taps save once', (tester) async {
    final done = Completer<void>();
    outlet.onSave = () => done.future;
    await open(tester);

    final button = find.text(AppTexts.save);
    await tester.tap(button);
    await tester.tap(button);
    await tester.pump();
    expect(find.text(AppTexts.saving), findsOneWidget);
    await tester.tap(find.text(AppTexts.saving));

    done.complete();
    await tester.pumpAndSettle();
    await tester.tap(find.text(AppTexts.saved));
    await tester.pumpAndSettle();
    expect(outlet.saved, hasLength(1));
  });

  for (final (failure, message) in [
    (
      const SaveException(SaveFailure.permissionDenied),
      AppTexts.savePermissionDenied,
    ),
    (const SaveException(SaveFailure.noSpace), AppTexts.saveNoSpace),
    (const SaveException(SaveFailure.other), AppTexts.saveNotDone),
    (Exception('surprise'), AppTexts.saveNotDone),
  ]) {
    testWidgets('explains $failure "$message" and retries', (tester) async {
      outlet.onSave = () async => throw failure;
      await open(tester);

      await tap(tester, AppTexts.save);
      expect(find.text(message), findsOneWidget);
      expect(find.text(AppTexts.saved), findsNothing);

      outlet.onSave = () async {};
      await tap(tester, AppTexts.tryAgain);
      expect(find.text(message), findsNothing);
      expect(find.text(AppTexts.savedInGallery), findsOneWidget);
    });
  }

  testWidgets('cancelling the share sheet is silent and keeps nothing', (
    tester,
  ) async {
    outlet.onShare = () async => ShareOutcome.cancelled;
    await open(tester);

    await tap(tester, AppTexts.share);
    expect(outlet.shares, 1);
    expect(outlet.shareOrigin!.size, isNot(Size.zero));
    expect(find.byIcon(Icons.error_outline), findsNothing);

    await tap(tester, AppTexts.makeAnother);
    expect(find.text(AppTexts.notSavedTitle), findsOneWidget);
  });

  testWidgets('a failed share can be tried again', (tester) async {
    outlet.onShare = () async => throw Exception('no sheet');
    await open(tester);

    await tap(tester, AppTexts.share);
    expect(find.text(AppTexts.shareFailed), findsOneWidget);

    outlet.onShare = () async => ShareOutcome.shared;
    await tap(tester, AppTexts.tryAgain);
    expect(find.text(AppTexts.shareFailed), findsNothing);
    expect(outlet.shares, 2);
  });

  testWidgets('downloads once where the browser cannot share', (tester) async {
    outlet = FakeOutlet(place: SavePlace.downloads)
      ..onShare = () async => ShareOutcome.unsupported;
    await open(tester);

    await tap(tester, AppTexts.share);
    await tap(tester, AppTexts.share);
    expect(find.text(AppTexts.savedInsteadOfShared), findsOneWidget);
    expect(outlet.saved, hasLength(1));
  });

  testWidgets('asks before dropping an unsaved picture', (tester) async {
    await open(tester);

    await tap(tester, AppTexts.makeAnother);
    await tap(tester, AppTexts.stay);
    expect(find.text(AppTexts.save), findsOneWidget);

    await tap(tester, AppTexts.makeAnother);
    await tap(tester, AppTexts.discard);
    expect(find.text('home'), findsOneWidget);
  });

  for (final kept in [AppTexts.save, AppTexts.share]) {
    testWidgets('goes home without asking after "$kept"', (tester) async {
      await open(tester);
      await tap(tester, kept);
      await tap(tester, AppTexts.makeAnother);
      expect(find.text('home'), findsOneWidget);
    });
  }

  testWidgets('each shape is saved on its own', (tester) async {
    await open(tester);
    await tap(tester, AppTexts.save);

    await tap(tester, AppTexts.shapeSquare);
    expect(find.text(AppTexts.savedInGallery), findsNothing);
    await tap(tester, AppTexts.save);
    expect(outlet.saved.last.bytes, same(picture.files[ExportShape.square]));

    await tap(tester, AppTexts.shapeOriginal);
    expect(find.text(AppTexts.saved), findsOneWidget);
    expect(outlet.saved, hasLength(2));
  });

  testWidgets('a picture that cannot be made can be tried again', (
    tester,
  ) async {
    picture.onMake = () async => throw Exception('out of memory');
    await open(tester);
    await tap(tester, AppTexts.save);
    expect(outlet.saved, isEmpty);

    picture.onMake = () async {};
    await tap(tester, AppTexts.saveFailed);
    await tap(tester, AppTexts.save);
    expect(outlet.saved, hasLength(1));
  });

  for (final size in const [Size(280, 653), Size(640, 360), Size(390, 844)]) {
    testWidgets('all buttons are in sight on $size after saving', (
      tester,
    ) async {
      outlet = FakeOutlet(place: SavePlace.downloads)
        ..onShare = () async => ShareOutcome.unsupported;
      await open(tester, size: size);
      await tap(tester, AppTexts.share);
      expect(find.text(AppTexts.savedInsteadOfShared), findsOneWidget);
      for (final label in [
        AppTexts.shapeOriginal,
        AppTexts.downloadAgain,
        AppTexts.saved,
        AppTexts.share,
        AppTexts.makeAnother,
      ]) {
        final box = tester.getRect(find.text(label));
        expect(box.top, greaterThanOrEqualTo(0), reason: label);
        expect(box.bottom, lessThanOrEqualTo(size.height - 12), reason: label);
      }
      final scroll = tester.state<ScrollableState>(find.byType(Scrollable));
      expect(scroll.position.maxScrollExtent, 0);
    });
  }

  for (final size in const [Size(280, 653), Size(640, 360), Size(820, 1180)]) {
    testWidgets('fits $size with large text', (tester) async {
      tester.platformDispatcher.textScaleFactorTestValue = 2;
      addTearDown(tester.platformDispatcher.clearAllTestValues);
      outlet.onSave = () async =>
          throw const SaveException(SaveFailure.permissionDenied);
      await open(tester, size: size);

      await tester.ensureVisible(find.text(AppTexts.save));
      await tap(tester, AppTexts.save);
      expect(find.text(AppTexts.savePermissionDenied), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }
}
