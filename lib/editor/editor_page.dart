import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';
import 'package:steamy_draw/data/entity/app_data_entity.dart';
import 'package:steamy_draw/data/repository/app_repository.dart';
import 'package:steamy_draw/editor/engine/glass_controller.dart';
import 'package:steamy_draw/editor/engine/glass_exporter.dart';
import 'package:steamy_draw/editor/engine/steam_look.dart';
import 'package:steamy_draw/editor/result_page.dart';
import 'package:steamy_draw/editor/widgets/confirm_leave_dialog.dart';
import 'package:steamy_draw/editor/widgets/editor_toolbar.dart';
import 'package:steamy_draw/editor/widgets/glass_canvas.dart';
import 'package:steamy_draw/editor/widgets/gravity_listener.dart';
import 'package:steamy_draw/editor/widgets/steam_panel.dart';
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
  List<Steam> _steams = const [];
  String? _wantedSteam;
  bool _exporting = false;

  @override
  void initState() {
    super.initState();
    _loadSteams();
  }

  @override
  void dispose() {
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
    _wantedSteam = steam.slug;
    try {
      final look = await SteamLook.load(
        steam,
        landscape: _glass.photoSize.width >= _glass.photoSize.height,
      );
      // A later tap may have won while this one was loading.
      if (!mounted || _wantedSteam != steam.slug) {
        look.dispose();
        return;
      }
      final previous = _glass.look;
      _glass.look = look;
      previous?.dispose();
    } catch (_) {
      if (mounted) _showMessage(AppTexts.imageLoadFailed);
    }
  }

  Future<void> _finish() async {
    setState(() => _exporting = true);
    try {
      final picture = await const GlassExporter().export(_glass);
      if (!mounted) return;
      await Navigator.of(context).push(
        MaterialPageRoute<void>(builder: (_) => ResultPage(picture: picture)),
      );
    } catch (_) {
      if (mounted) _showMessage(AppTexts.saveFailed);
    } finally {
      if (mounted) setState(() => _exporting = false);
    }
  }

  Future<void> _confirmLeave() async {
    // The export still reads the photo, which leaving disposes.
    if (_exporting) return;
    final leave = await confirmLeave(
      context,
      title: AppTexts.leaveDrawingTitle,
      message: AppTexts.leaveDrawingMessage,
    );
    if (leave && mounted) Navigator.of(context).pop();
  }

  void _showMessage(String text) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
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
        SteamPanel(glass: _glass, steams: _steams, onSelected: _selectSteam),
        EditorToolbar(glass: _glass),
      ],
    );
    final page = Theme(
      data: AppThemes.editor,
      child: Scaffold(
        appBar: AppBar(
          toolbarHeight: 48,
          actions: [
            TextButton.icon(
              onPressed: _exporting ? null : _finish,
              icon: const Icon(Icons.check),
              label: const Text(AppTexts.done),
            ),
            const SizedBox(width: 8),
          ],
        ),
        body: SafeArea(
          child: OrientationBuilder(
            builder: (context, orientation) =>
                orientation == Orientation.portrait
                ? Column(
                    children: [
                      Expanded(child: canvas),
                      controls,
                    ],
                  )
                : Row(
                    children: [
                      Expanded(child: canvas),
                      SizedBox(
                        width: 300,
                        child: SingleChildScrollView(child: controls),
                      ),
                    ],
                  ),
          ),
        ),
      ),
    );
    return ListenableBuilder(
      listenable: _glass,
      builder: (context, child) => PopScope(
        canPop: !_glass.canUndo && !_exporting,
        onPopInvokedWithResult: (didPop, _) {
          if (!didPop) _confirmLeave();
        },
        child: child!,
      ),
      child: page,
    );
  }
}
