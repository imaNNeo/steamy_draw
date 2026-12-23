import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:steamy_draw/editor/engine/finished_picture.dart';
import 'package:steamy_draw/editor/sharing/picture_outlet.dart';
import 'package:steamy_draw/editor/sharing/result_controller.dart';
import 'package:steamy_draw/editor/widgets/confirm_leave_dialog.dart';
import 'package:steamy_draw/editor/widgets/floating_styles.dart';
import 'package:steamy_draw/editor/widgets/result_actions.dart';
import 'package:steamy_draw/editor/widgets/result_toast.dart';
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
  final GlobalKey _shareKey = GlobalKey();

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

  /// Leaves everything behind, for a fresh start.
  Future<void> _goHome() async {
    if (!(_result?.isKept ?? false)) {
      final leave = await confirmLeave(
        context,
        title: AppTexts.notSavedTitle,
        message: AppTexts.notSavedMessage,
      );
      if (!leave || !mounted) return;
    }
    Navigator.of(context)
        .pushNamedAndRemoveUntil(Navigator.defaultRouteName, (_) => false);
  }

  void _share() {
    final box = _shareKey.currentContext!.findRenderObject()! as RenderBox;
    _result!.share(origin: box.localToGlobal(Offset.zero) & box.size);
  }

  static const _headerMargin = 12.0;

  @override
  Widget build(BuildContext context) {
    final result = _result;
    return Theme(
      data: AppThemes.night,
      child: Scaffold(
        // Only colours the status bar.
        appBar: AppBar(
          toolbarHeight: 0,
          automaticallyImplyLeading: false,
          systemOverlayStyle: SystemUiOverlayStyle.light,
        ),
        body: SafeArea(
          child: Directionality(
            textDirection: TextDirection.ltr,
            child: Stack(
              children: [
                Column(
                  children: [
                    _header(),
                    Expanded(child: LayoutBuilder(builder: _content)),
                  ],
                ),
                if (result != null)
                  Positioned(
                    top: FloatingStyles.size + 2 * _headerMargin,
                    left: 12,
                    right: 12,
                    bottom: 12,
                    child: Align(
                      alignment: Alignment.topCenter,
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 440),
                        child: Directionality(
                          textDirection: TextDirection.rtl,
                          child: SingleChildScrollView(
                            child: ResultToast(result: result, onShare: _share),
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _header() => Padding(
    padding: const EdgeInsets.all(_headerMargin),
    child: SizedBox(
      height: FloatingStyles.size,
      child: NavigationToolbar(
        leading: BackButton(
          style: FloatingStyles.round.copyWith(
            backgroundColor: const WidgetStatePropertyAll(AppColors.panel),
          ),
        ),
        middle: const Text(
          AppTexts.ready,
          style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
        ),
        trailing: MediaQuery.withClampedTextScaling(
          maxScaleFactor: 1.3,
          child: ListenableBuilder(
            listenable: Listenable.merge([_result]),
            builder: (context, _) => FilledButton.icon(
              style: FilledButton.styleFrom(
                minimumSize: const Size(64, FloatingStyles.size),
                padding: const EdgeInsets.symmetric(horizontal: 16),
                backgroundColor: AppColors.panel,
                foregroundColor: Colors.white,
              ),
              onPressed: _result?.isSaving ?? false ? null : _goHome,
              icon: const Icon(Icons.home_outlined),
              label: const Text(AppTexts.home),
            ),
          ),
        ),
      ),
    ),
  );

  Widget _content(BuildContext context, BoxConstraints constraints) {
    final preview = Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12),
      child: Center(child: _preview()),
    );
    final actions = Padding(
      padding: const EdgeInsets.all(12),
      child: Directionality(
        textDirection: TextDirection.rtl,
        child: ResultActions(
          result: _result,
          shareKey: _shareKey,
          onShare: _share,
        ),
      ),
    );
    // The buttons only go beside the picture where that leaves it room.
    final isUpright =
        constraints.maxWidth <= constraints.maxHeight ||
        constraints.maxWidth < 520;
    return isUpright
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
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: preview,
                ),
              ),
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
          );
  }

  Widget _preview() {
    if (_result case final result?) {
      return _Picture(bytes: result.picture.bytes);
    }
    if (!_failed) return const CircularProgressIndicator();
    return TextButton.icon(
      onPressed: _tryAgain,
      icon: const Icon(Icons.refresh),
      label: const Text(AppTexts.saveFailed, textDirection: TextDirection.rtl),
    );
  }
}

/// Decoded no larger than the screen: the file itself can be 48 megapixels.
class _Picture extends StatelessWidget {
  const _Picture({required this.bytes});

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
