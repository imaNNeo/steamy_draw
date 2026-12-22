import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';
import 'package:steamy_draw/data/entity/app_data_entity.dart';
import 'package:steamy_draw/data/repository/app_repository.dart';
import 'package:steamy_draw/editor/engine/finished_picture.dart';
import 'package:steamy_draw/editor/engine/finger_text.dart';
import 'package:steamy_draw/editor/engine/glass_controller.dart';
import 'package:steamy_draw/editor/engine/steam_look.dart';
import 'package:steamy_draw/editor/engine/steam_previews.dart';
import 'package:steamy_draw/editor/result_page.dart';
import 'package:steamy_draw/editor/widgets/confirm_leave_dialog.dart';
import 'package:steamy_draw/editor/widgets/editor_toolbar.dart';
import 'package:steamy_draw/editor/widgets/glass_canvas.dart';
import 'package:steamy_draw/editor/widgets/gravity_listener.dart';
import 'package:steamy_draw/editor/widgets/steam_panel.dart';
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
  late final SteamPreviews _previews = SteamPreviews(widget.photo);
  List<Steam> _steams = const [];

  /// Slug of the steam on its way. Until it is there, the old one stays.
  String? _loadingSteam;

  /// What the text sheet opens with.
  Writing _writing = (text: '', font: FingerFont.mikhak);

  @override
  void initState() {
    super.initState();
    _loadSteams();
  }

  @override
  void dispose() {
    _previews.dispose();
    _glass.dispose();
    super.dispose();
  }

  Future<void> _loadSteams() async {
    final appData = await AppRepository().getAppData();
    if (!mounted) return;
    setState(() => _steams = appData.steams);
    await _selectSteam(_steams.first);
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

  Future<void> _write() async {
    if (_glass.textDraft?.shape case final shape?) {
      _writing = (text: shape.text, font: shape.font);
    }
    final writing = await askWriting(
      context,
      initial: _writing,
      onChanged: (writing) => _writing = writing,
    );
    if (writing == null) return;
    final shape = await TextShape.write(
      writing.text,
      writing.font,
      screen: _glass.visibleArea.size * _glass.viewScale,
    );
    if (!mounted || shape == null) return;
    _writing = (text: '', font: writing.font);
    _glass.draftText(shape);
  }

  void _finish() {
    _glass
      ..endStroke()
      ..confirmText();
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

  @override
  Widget build(BuildContext context) {
    final canvas = GravityListener(
      glass: _glass,
      child: GlassCanvas(glass: _glass),
    );
    final controls = Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        SteamPanel(
          glass: _glass,
          steams: _steams,
          selected: _glass.look?.slug,
          loading: _loadingSteam,
          previews: _previews,
          onSelected: _selectSteam,
        ),
        EditorToolbar(glass: _glass, onWrite: _write),
      ],
    );
    final page = Theme(
      data: AppThemes.editor,
      child: Scaffold(
        // The keyboard only ever belongs to the sheet over this page.
        resizeToAvoidBottomInset: false,
        appBar: AppBar(
          toolbarHeight: 48,
          actions: [
            TextButton.icon(
              onPressed: _finish,
              icon: const Icon(Icons.check),
              label: const Text(AppTexts.done),
            ),
            const SizedBox(width: 8),
          ],
        ),
        body: SafeArea(
          child: LayoutBuilder(
            builder: (context, constraints) {
              final sideBySide =
                  constraints.maxWidth > constraints.maxHeight &&
                  constraints.maxWidth >= 560;
              // One Flex for both, so turning the phone keeps the canvas alive.
              return Flex(
                direction: sideBySide ? Axis.horizontal : Axis.vertical,
                children: [
                  Expanded(child: canvas),
                  sideBySide
                      ? SizedBox(
                          width: 300,
                          child: SingleChildScrollView(child: controls),
                        )
                      : controls,
                ],
              );
            },
          ),
        ),
      ),
    );
    return ListenableBuilder(
      listenable: _glass,
      builder: (context, child) => PopScope(
        canPop: !_glass.canUndo,
        onPopInvokedWithResult: (didPop, _) {
          if (!didPop) _confirmLeave();
        },
        child: child!,
      ),
      child: page,
    );
  }
}
