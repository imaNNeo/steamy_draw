import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:steamy_draw/editor/engine/finished_picture.dart';
import 'package:steamy_draw/editor/sharing/picture_outlet.dart';
import 'package:steamy_draw/editor/sharing/result_controller.dart';
import 'package:steamy_draw/editor/widgets/confirm_leave_dialog.dart';
import 'package:steamy_draw/editor/widgets/floating_styles.dart';
import 'package:steamy_draw/editor/widgets/result_actions.dart';
import 'package:steamy_draw/editor/widgets/scroll_edge_fade.dart';
import 'package:steamy_draw/resources.dart';

/// Shows the finished picture and gets it out of the app.
class ResultPage extends StatefulWidget {
  const ResultPage({
    super.key,
    required this.picture,
    this.outlet = PictureOutlet.device,
  });

  /// The page takes ownership and disposes it.
  final FinishedPicture picture;
  final PictureOutlet outlet;

  @override
  State<ResultPage> createState() => _ResultPageState();
}

class _ResultPageState extends State<ResultPage> {
  /// The finished file, or null while it is being made.
  ResultController? _result;
  bool _failed = false;

  @override
  void initState() {
    super.initState();
    _make();
  }

  @override
  void dispose() {
    _result?.dispose();
    widget.picture.dispose();
    super.dispose();
  }

  Future<void> _make() async {
    try {
      final bytes = await widget.picture.toJpeg();
      if (!mounted) return;
      setState(
        () => _result = ResultController(bytes: bytes, outlet: widget.outlet),
      );
    } catch (_) {
      if (mounted) setState(() => _failed = true);
    }
  }

  void _tryAgain() {
    setState(() => _failed = false);
    _make();
  }

  Future<void> _makeAnother() async {
    if (!(_result?.isKept ?? false)) {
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
    final result = _result;
    final preview = Column(
      children: [
        Padding(
          padding: const EdgeInsets.all(12),
          child: SizedBox(
            height: FloatingStyles.size,
            child: NavigationToolbar(
              leading: BackButton(
                style: FloatingStyles.round.copyWith(
                  backgroundColor: const WidgetStatePropertyAll(
                    AppColors.panel,
                  ),
                ),
              ),
              middle: const Text(
                AppTexts.ready,
                style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
              ),
            ),
          ),
        ),
        Expanded(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: Center(
              child: result != null
                  ? _Preview(bytes: result.picture.bytes)
                  : _failed
                  ? TextButton.icon(
                      onPressed: _tryAgain,
                      icon: const Icon(Icons.refresh),
                      label: const Text(
                        AppTexts.saveFailed,
                        textDirection: TextDirection.rtl,
                      ),
                    )
                  : const CircularProgressIndicator(),
            ),
          ),
        ),
      ],
    );
    final actions = Padding(
      padding: const EdgeInsets.fromLTRB(12, 12, 12, 8),
      child: Directionality(
        textDirection: TextDirection.rtl,
        child: ResultActions(result: result, onMakeAnother: _makeAnother),
      ),
    );
    return Theme(
      data: AppThemes.night,
      child: Scaffold(
        // Only colours the status bar. The back button sits above the picture,
        // which leaves the full height to the actions in landscape.
        appBar: AppBar(
          toolbarHeight: 0,
          automaticallyImplyLeading: false,
          systemOverlayStyle: SystemUiOverlayStyle.light,
        ),
        body: SafeArea(
          child: Directionality(
            textDirection: TextDirection.ltr,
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
                          child: ScrollEdgeFade(
                            axis: Axis.vertical,
                            child: SingleChildScrollView(child: actions),
                          ),
                        ),
                      ],
                    )
                  : Row(
                      children: [
                        Expanded(child: preview),
                        SizedBox(
                          width: 320,
                          child: Center(
                            child: ScrollEdgeFade(
                              axis: Axis.vertical,
                              child: SingleChildScrollView(child: actions),
                            ),
                          ),
                        ),
                      ],
                    ),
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
    return ClipRRect(
      borderRadius: BorderRadius.circular(28),
      child: Image(
        image: ResizeImage(
          MemoryImage(bytes),
          width: longestSide,
          height: longestSide,
          policy: ResizeImagePolicy.fit,
        ),
        gaplessPlayback: true,
        semanticLabel: AppTexts.finishedPicture,
      ),
    );
  }
}
