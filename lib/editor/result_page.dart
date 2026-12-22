import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';
import 'package:steamy_draw/editor/sharing/picture_outlet.dart';
import 'package:steamy_draw/editor/sharing/result_controller.dart';
import 'package:steamy_draw/editor/widgets/confirm_leave_dialog.dart';
import 'package:steamy_draw/editor/widgets/result_actions.dart';
import 'package:steamy_draw/resources.dart';

/// Shows the finished picture and gets it out of the app.
class ResultPage extends StatefulWidget {
  const ResultPage({
    super.key,
    required this.picture,
    this.outlet = PictureOutlet.device,
  });

  /// The picture file's bytes.
  final Uint8List picture;
  final PictureOutlet outlet;

  @override
  State<ResultPage> createState() => _ResultPageState();
}

class _ResultPageState extends State<ResultPage> {
  /// Holds the bytes on show. Setting new ones forgets that the old were saved.
  late final ResultController _result = ResultController(
    bytes: widget.picture,
    outlet: widget.outlet,
  );

  @override
  void didUpdateWidget(ResultPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(widget.picture, oldWidget.picture)) {
      _result.bytes = widget.picture;
    }
  }

  @override
  void dispose() {
    _result.dispose();
    super.dispose();
  }

  Future<void> _makeAnother() async {
    if (!_result.isKept) {
      final leave = await confirmLeave(
        context,
        title: AppTexts.notSavedTitle,
        message: AppTexts.notSavedMessage,
      );
      if (!leave || !mounted) return;
    }
    Navigator.of(context).popUntil((route) => route.isFirst);
  }

  @override
  Widget build(BuildContext context) {
    final preview = Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12),
      child: Center(
        child: ListenableBuilder(
          listenable: _result,
          builder: (context, _) => _Preview(bytes: _result.bytes),
        ),
      ),
    );
    final actions = Padding(
      padding: const EdgeInsets.fromLTRB(12, 12, 12, 4),
      child: ResultActions(result: _result, onMakeAnother: _makeAnother),
    );
    return Theme(
      data: AppThemes.editor,
      child: Scaffold(
        appBar: AppBar(toolbarHeight: 48),
        body: SafeArea(
          child: LayoutBuilder(
            builder: (context, constraints) =>
                constraints.maxWidth <= constraints.maxHeight
                ? Column(
                    children: [
                      Expanded(child: preview),
                      ConstrainedBox(
                        constraints: BoxConstraints(
                          maxWidth: 480,
                          maxHeight: constraints.maxHeight * 0.7,
                        ),
                        child: SingleChildScrollView(child: actions),
                      ),
                    ],
                  )
                : Row(
                    children: [
                      Expanded(child: preview),
                      SizedBox(
                        width: 320,
                        child: Center(
                          child: SingleChildScrollView(child: actions),
                        ),
                      ),
                    ],
                  ),
          ),
        ),
      ),
    );
  }
}

/// Decoded no larger than the screen: the file itself can be 48 megapixels.
class _Preview extends StatelessWidget {
  const _Preview({required this.bytes});

  final Uint8List bytes;

  @override
  Widget build(BuildContext context) {
    final longestSide =
        (MediaQuery.sizeOf(context).longestSide *
                MediaQuery.devicePixelRatioOf(context))
            .ceil();
    return Image(
      image: ResizeImage(
        MemoryImage(bytes),
        width: longestSide,
        height: longestSide,
        policy: ResizeImagePolicy.fit,
      ),
      gaplessPlayback: true,
      semanticLabel: AppTexts.finishedPicture,
    );
  }
}
