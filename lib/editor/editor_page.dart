import 'dart:async';
import 'dart:math';
import 'dart:ui' as ui;

import 'package:flutter/gestures.dart' show kDoubleTapTimeout;
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:steamy_draw/data/entity/app_data_entity.dart';
import 'package:steamy_draw/data/repository/app_repository.dart';
import 'package:steamy_draw/editor/engine/finished_picture.dart';
import 'package:steamy_draw/editor/engine/finger_text.dart';
import 'package:steamy_draw/editor/engine/glass_controller.dart';
import 'package:steamy_draw/editor/engine/glass_shaders.dart';
import 'package:steamy_draw/editor/engine/photo_loader.dart';
import 'package:steamy_draw/editor/engine/steam_look.dart';
import 'package:steamy_draw/editor/engine/steam_previews.dart';
import 'package:steamy_draw/editor/result_page.dart';
import 'package:steamy_draw/editor/widgets/confirm_leave_dialog.dart';
import 'package:steamy_draw/editor/widgets/editor_settings.dart';
import 'package:steamy_draw/editor/widgets/editor_top_bar.dart';
import 'package:steamy_draw/editor/widgets/glass_canvas.dart';
import 'package:steamy_draw/editor/widgets/gravity_listener.dart';
import 'package:steamy_draw/editor/widgets/photo_ambience.dart';
import 'package:steamy_draw/editor/widgets/photo_sheet.dart';
import 'package:steamy_draw/editor/widgets/placing_bar.dart';
import 'package:steamy_draw/editor/widgets/settings_card.dart';
import 'package:steamy_draw/editor/widgets/steam_strip.dart';
import 'package:steamy_draw/editor/widgets/text_sheet.dart';
import 'package:steamy_draw/resources.dart';

/// Where the photo gets steamed up and drawn on.
class EditorPage extends StatefulWidget {
  const EditorPage({super.key, required this.photo});

  /// The page takes ownership and disposes it.
  final ui.Image photo;

  @override
  State<EditorPage> createState() => _EditorPageState();
}

class _EditorPageState extends State<EditorPage> {
  late final GlassController _glass = GlassController(photo: widget.photo);
  late SteamPreviews _previews = SteamPreviews(widget.photo);
  List<Steam> _steams = const [];

  /// Slug of the steam on its way. Until it is there, the old one stays.
  String? _loadingSteam;

  /// What the text sheet opens with: all that was typed and is not yet left on
  /// the glass.
  Writing _writing = (text: '', font: FingerFont.mikhak);

  /// Whether a text is on its way from the sheet to the glass. A second tap on
  /// the sheet's button must not reach what is behind it.
  bool _isWriting = false;

  /// Whether another photo is on its way behind the glass.
  bool _isChangingPhoto = false;

  /// Only the user closes the settings.
  bool _settingsOpen = true;
  SettingsTab _tab = SettingsTab.steam;

  /// The buttons make way for a finger that is drawing. Open settings stay.
  bool _controlsHidden = false;
  bool _isDrawing = false;
  Timer? _controlsTimer;

  @override
  void initState() {
    super.initState();
    _glass.addListener(_onGlassChanged);
    _loadSteams();
  }

  @override
  void dispose() {
    _controlsTimer?.cancel();
    _previews.dispose();
    _glass.dispose();
    super.dispose();
  }

  Future<void> _loadSteams() async {
    final appData = await AppRepository().getAppData();
    if (GlassShaders.ready == null) await GlassShaders.load();
    if (!mounted) return;
    setState(() => _steams = appData.steams);
    await _selectSteam(_steams.first);
    await _preparePreviews();
  }

  /// Those that show first should be there when the settings open.
  Future<void> _preparePreviews() async {
    final previews = _previews;
    for (final steam in _steams.take(6)) {
      if (!mounted || previews != _previews) return;
      await previews.of(steam);
    }
  }

  Future<void> _selectSteam(Steam steam) async {
    if (steam.slug == _glass.look?.slug) {
      setState(() => _loadingSteam = null);
      return;
    }
    setState(() => _loadingSteam = steam.slug);
    try {
      final look = await SteamLook.load(
        steam,
        landscape: _glass.photoSize.width >= _glass.photoSize.height,
      );
      // A later tap may have won while this one was loading.
      if (!mounted || _loadingSteam != steam.slug) {
        look.dispose();
        return;
      }
      final previous = _glass.look;
      setState(() {
        _glass.look = look;
        _loadingSteam = null;
      });
      previous?.dispose();
    } catch (_) {
      if (!mounted || _loadingSteam != steam.slug) return;
      setState(() => _loadingSteam = null);
      _showMessage(AppTexts.steamLoadFailed);
    }
  }

  Future<void> _turnPhoto() => _changePhoto(() => turnPhoto(_glass.photo));

  Future<void> _choosePhoto() => _changePhoto(() => choosePhoto(context));

  /// Puts another photo behind the glass. The drawing and the steam stay.
  Future<void> _changePhoto(Future<ui.Image?> Function() getPhoto) async {
    if (_isChangingPhoto) return;
    setState(() => _isChangingPhoto = true);
    ui.Image? photo;
    try {
      photo = await getPhoto();
      if (photo == null || !mounted) return;
      final slug = _loadingSteam ?? _glass.look?.slug;
      final steam = _steams.where((steam) => steam.slug == slug).firstOrNull;
      final look = steam == null
          ? null
          : await SteamLook.load(steam, landscape: photo.width >= photo.height);
      if (!mounted) return look?.dispose();
      final previews = _previews;
      _previews = SteamPreviews(photo);
      _loadingSteam = null;
      _glass.changePhoto(photo, look: look);
      photo = null; // It is the glass's now.
      previews.dispose();
      _preparePreviews();
    } catch (_) {
      if (mounted) _showMessage(AppTexts.imageLoadFailed);
    } finally {
      photo?.dispose();
      if (mounted) setState(() => _isChangingPhoto = false);
    }
  }

  Future<void> _write() async {
    if (_glass.textDraft?.shape case final shape?
        when _writing.text.trim().isEmpty) {
      _writing = (text: shape.text, font: shape.font);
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

  Future<void> _draft(Writing? writing) async {
    if (writing == null || !mounted) return;
    final shape = await TextShape.write(
      writing.text,
      writing.font,
      screen: _glass.visibleArea.size * _glass.viewScale,
    );
    if (mounted && shape != null) _glass.draftText(shape);
  }

  void _keepText() {
    if (_glass.textDraft == null) return;
    _glass.confirmText();
    _writing = (text: '', font: _writing.font);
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

  void _showMessage(String text) {
    ScaffoldMessenger.of(context)
      ..clearSnackBars()
      ..showSnackBar(SnackBar(content: Text(text)));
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
      () => setState(() => _controlsHidden = drawing),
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
              // Another photo starts out in full.
              child: GlassCanvas(key: ObjectKey(_glass.photo), glass: _glass),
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
            absorbing: _isWriting || _isChangingPhoto,
            child: page,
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
  EdgeInsetsDirectional _besideSettings() {
    if (!_isLowAndWide || !_settingsOpen) return EdgeInsetsDirectional.zero;
    final notch = MediaQuery.paddingOf(context);
    final rtl = Directionality.of(context) == TextDirection.rtl;
    final (start, end) = rtl
        ? (notch.right, notch.left)
        : (notch.left, notch.right);
    return EdgeInsetsDirectional.only(
      start: max(_margin, start) + _settingsWidth + _margin,
      end: end,
    );
  }

  Widget _controls() => SafeArea(
    minimum: const EdgeInsets.all(_margin),
    child: Column(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _MakesWay(
          hidden: _controlsHidden,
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
                hidden: _controlsHidden && !_settingsOpen,
                child: _settings(),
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
    child: EditorSettings(
      glass: _glass,
      tab: _tab,
      onTab: (tab) => setState(() => _tab = tab),
      onWrite: _write,
      onTurnPhoto: _turnPhoto,
      onChangePhoto: _choosePhoto,
      steams: SteamStrip(
        steams: _steams,
        selected: _glass.look?.slug,
        loading: _loadingSteam,
        previews: _previews,
        onSelected: _selectSteam,
      ),
    ),
  );
}

/// Fades [child] out and lets touches through while it is [hidden].
class _MakesWay extends StatelessWidget {
  const _MakesWay({required this.hidden, required this.child});

  final bool hidden;
  final Widget child;

  @override
  Widget build(BuildContext context) => IgnorePointer(
    ignoring: hidden,
    child: AnimatedOpacity(
      opacity: hidden ? 0 : 1,
      duration: const Duration(milliseconds: 180),
      child: child,
    ),
  );
}
