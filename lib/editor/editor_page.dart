import 'dart:async';
import 'dart:math';
import 'dart:ui' as ui;

import 'package:flutter/gestures.dart' show kDoubleTapTimeout;
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:steamy_draw/editor/engine/finished_picture.dart';
import 'package:steamy_draw/editor/engine/finger_text.dart';
import 'package:steamy_draw/editor/engine/glass_controller.dart';
import 'package:steamy_draw/editor/engine/steam_look.dart';
import 'package:steamy_draw/editor/result_page.dart';
import 'package:steamy_draw/editor/widgets/confirm_leave_dialog.dart';
import 'package:steamy_draw/editor/widgets/editor_settings.dart';
import 'package:steamy_draw/editor/widgets/editor_top_bar.dart';
import 'package:steamy_draw/editor/widgets/glass_canvas.dart';
import 'package:steamy_draw/editor/widgets/gravity_listener.dart';
import 'package:steamy_draw/editor/widgets/photo_ambience.dart';
import 'package:steamy_draw/editor/widgets/placing_bar.dart';
import 'package:steamy_draw/editor/widgets/settings_card.dart';
import 'package:steamy_draw/editor/widgets/text_sheet.dart';
import 'package:steamy_draw/editor/widgets/turn_hint.dart';
import 'package:steamy_draw/resources.dart';

/// Where the steamed up photo gets drawn on.
class EditorPage extends StatefulWidget {
  const EditorPage({super.key, required this.photo, this.look, this.fog = 0.6});

  /// The page takes ownership and disposes it, like the [look].
  final ui.Image photo;

  /// The steam on the photo, and how thick it is, 0 to 1.
  final SteamLook? look;
  final double fog;

  @override
  State<EditorPage> createState() => _EditorPageState();
}

class _EditorPageState extends State<EditorPage> {
  late final GlassController _glass = GlassController(photo: widget.photo)
    ..look = widget.look
    ..fog = widget.fog;

  /// What the text sheet opens with: all that was typed and is not yet left on
  /// the glass.
  String _writing = '';

  /// Whether a text is on its way from the sheet to the glass. A second tap on
  /// the sheet's button must not reach what is behind it.
  bool _isWriting = false;

  /// Only the user closes the settings.
  bool _settingsOpen = true;

  /// The controls turn see-through for a finger that is drawing.
  bool _controlsFaded = false;
  bool _isDrawing = false;
  Timer? _controlsTimer;

  @override
  void initState() {
    super.initState();
    _glass.addListener(_onGlassChanged);
  }

  @override
  void dispose() {
    _controlsTimer?.cancel();
    TurnHint.letGo();
    _glass.dispose();
    super.dispose();
  }

  Future<void> _write() async {
    if (_glass.textDraft?.shape case final shape?
        when _writing.trim().isEmpty) {
      _writing = shape.text;
    }
    final sheet = askWriting(
      context,
      initial: _writing,
      onChanged: (writing) => _writing = writing,
    );
    setState(() => _isWriting = true);
    try {
      await _draft(await sheet.answer);
      await sheet.closed;
      // Tracing the letters holds up taps, which then arrive late.
      await Future<void>.delayed(kDoubleTapTimeout);
    } finally {
      if (mounted) setState(() => _isWriting = false);
    }
  }

  Future<void> _draft(String? writing) async {
    if (writing == null || !mounted) return;
    final shape = await TextShape.write(
      writing,
      screen: _glass.visibleArea.size * _glass.viewScale,
    );
    if (mounted && shape != null) _glass.draftText(shape);
  }

  void _keepText() {
    if (_glass.textDraft == null) return;
    _glass.confirmText();
    _writing = '';
  }

  void _finish() {
    _glass.endStroke();
    _keepText();
    final picture = FinishedPicture.of(_glass);
    Navigator.of(context).push(
      MaterialPageRoute<void>(builder: (_) => ResultPage(picture: picture)),
    );
  }

  Future<void> _confirmLeave() async {
    if (_glass.textDraft != null) return _glass.cancelText();
    final leave = await confirmLeave(
      context,
      title: AppTexts.leaveDrawingTitle,
      message: AppTexts.leaveDrawingMessage,
    );
    if (leave && mounted) Navigator.of(context).pop();
  }

  void _toggleSettings() => setState(() => _settingsOpen = !_settingsOpen);

  /// Nothing may be in the way of a finger that draws. Taps and the start of a
  /// pinch are too short to make the buttons flicker.
  void _onGlassChanged() {
    final drawing = _glass.activeStroke != null;
    if (drawing == _isDrawing) return;
    _isDrawing = drawing;
    _controlsTimer?.cancel();
    _controlsTimer = Timer(
      drawing
          ? const Duration(milliseconds: 150)
          : const Duration(milliseconds: 400),
      () => setState(() => _controlsFaded = drawing),
    );
  }

  @override
  Widget build(BuildContext context) {
    final page = Scaffold(
      // The keyboard only ever belongs to the sheet over this page.
      resizeToAvoidBottomInset: false,
      body: Stack(
        fit: StackFit.expand,
        children: [
          PhotoAmbience(photo: _glass.photo),
          GravityListener(
            glass: _glass,
            child: AnimatedPadding(
              duration: const Duration(milliseconds: 240),
              curve: Curves.easeOutCubic,
              padding: _besideSettings(),
              child: GlassCanvas(glass: _glass),
            ),
          ),
          // Painted apart from the glass, which changes in every frame.
          RepaintBoundary(child: _controls()),
        ],
      ),
    );
    return AnnotatedRegion(
      value: SystemUiOverlayStyle.light.copyWith(
        statusBarColor: Colors.transparent,
        systemNavigationBarColor: Colors.transparent,
      ),
      child: Theme(
        data: AppThemes.night,
        child: ListenableBuilder(
          listenable: _glass,
          builder: (context, child) => PopScope(
            canPop: _glass.marks.isEmpty,
            onPopInvokedWithResult: (didPop, _) {
              if (!didPop) _confirmLeave();
            },
            child: child!,
          ),
          child: AbsorbPointer(
            absorbing: _isWriting,
            // Back is at the left and what comes next at the right, although
            // the texts are Persian.
            child: Directionality(
              textDirection: TextDirection.ltr,
              child: page,
            ),
          ),
        ),
      ),
    );
  }

  static const _margin = 12.0;

  /// Whether this is a phone on its side. The settings would cover most of the
  /// photo there, so the photo goes beside them.
  bool get _isLowAndWide {
    final size = MediaQuery.sizeOf(context);
    return size.height < 500 && size.width >= 560;
  }

  double get _settingsWidth => _isLowAndWide ? 300 : 420;

  /// The room that the photo leaves for the settings.
  EdgeInsets _besideSettings() {
    if (!_isLowAndWide || !_settingsOpen) return EdgeInsets.zero;
    final notch = MediaQuery.paddingOf(context);
    return EdgeInsets.only(
      left: max(_margin, notch.left) + _settingsWidth + _margin,
      right: notch.right,
    );
  }

  Widget _controls() => SafeArea(
    minimum: const EdgeInsets.all(_margin),
    child: Column(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _MakesWay(
          faded: _controlsFaded,
          child: EditorTopBar(glass: _glass, onDone: _finish),
        ),
        Flexible(
          child: ConstrainedBox(
            constraints: BoxConstraints(maxWidth: _settingsWidth),
            child: ListenableBuilder(
              listenable: _glass,
              builder: (context, settings) => _glass.textDraft != null
                  ? PlacingBar(glass: _glass, onEdit: _write, onKeep: _keepText)
                  : settings!,
              child: _MakesWay(
                faded: _controlsFaded,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  spacing: 12,
                  children: [
                    Flexible(child: TurnHint(glass: _glass)),
                    _settings(),
                  ],
                ),
              ),
            ),
          ),
        ),
      ],
    ),
  );

  Widget _settings() => SettingsCard(
    open: _settingsOpen,
    onToggle: _toggleSettings,
    child: EditorSettings(glass: _glass, onWrite: _write),
  );
}

/// Shows what is behind [child], and lets touches through, while it is [faded].
class _MakesWay extends StatelessWidget {
  const _MakesWay({required this.faded, required this.child});

  final bool faded;
  final Widget child;

  @override
  Widget build(BuildContext context) => IgnorePointer(
    ignoring: faded,
    child: AnimatedOpacity(
      opacity: faded ? 0.35 : 1,
      duration: const Duration(milliseconds: 350),
      curve: Curves.easeInOut,
      child: child,
    ),
  );
}
