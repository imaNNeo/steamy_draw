import 'dart:async';
import 'dart:ui' as ui;

import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';
import 'package:steamy_draw/data/entity/app_data_entity.dart';
import 'package:steamy_draw/data/repository/app_repository.dart';
import 'package:steamy_draw/editor/widgets/floating_styles.dart';
import 'package:steamy_draw/editor/widgets/labelled_slider.dart';
import 'package:steamy_draw/editor/widgets/settings_card.dart';
import 'package:steamy_draw/presentation/pages/home/home_page.dart';
import 'package:steamy_draw/presentation/pages/home/photo_choices.dart';
import 'package:steamy_draw/resources.dart';
import 'package:steamy_draw/snow/snow_controller.dart';
import 'package:steamy_draw/snow/snow_kind.dart';
import 'package:steamy_draw/snow/snow_painter.dart';
import 'package:steamy_draw/snow/snow_view.dart';
import 'package:steamy_draw/utils/images.dart';

abstract final class SnowTexts {
  static const wholeApp = 'خود برنامه';
  static const photo = 'عکس';
  static const snowAgain = 'برف تازه';
  static const sound = 'صدا';
  static const depth = 'عمق برف';
}

/// Where the samples of snow are tried out.
class SnowPage extends StatefulWidget {
  const SnowPage({super.key});

  @override
  State<SnowPage> createState() => _SnowPageState();
}

class _SnowPageState extends State<SnowPage> {
  final SnowController _snow = SnowController();
  SnowTools? _tools;
  SnowyPhoto? _photo;
  List<Background> _samples = const [];
  Object? _chosen;
  Object? _error;
  bool _settingsOpen = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final data = await AppRepository().getAppData();
      _samples = data.defaultBackgrounds;
      final tools = await SnowTools.load();
      if (!mounted) return tools.dispose();
      _tools = tools;
      await _useSample(_samples.first);
    } catch (error) {
      if (mounted) setState(() => _error = error);
    }
  }

  Future<void> _useSample(Background sample) async =>
      _use(await loadUiImage(sample.image), sample);

  Future<void> _use(ui.Image image, Object chosen) async {
    final photo = await SnowyPhoto.of(image);
    if (!mounted) return photo.dispose();
    final old = _photo;
    setState(() {
      _photo = photo;
      _chosen = chosen;
    });
    if (old == null) return;
    _snow.startOver();
    // It may still be on screen in this frame.
    WidgetsBinding.instance.addPostFrameCallback((_) => old.dispose());
  }

  Future<void> _choosePhoto() => showModalBottomSheet<void>(
    context: context,
    backgroundColor: AppColors.ink,
    builder: (sheet) => SafeArea(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: PhotoChoices(
          samples: _samples,
          selected: _chosen,
          onSource: (source) {
            // Browsers only ask for a file while a tap is being handled.
            final picked = pickPhoto(source);
            Navigator.of(sheet).pop();
            unawaited(_usePicked(picked, source));
          },
          onSample: (sample) {
            Navigator.of(sheet).pop();
            unawaited(_useSample(sample));
          },
        ),
      ),
    ),
  );

  Future<void> _usePicked(Future<ui.Image?> picked, ImageSource source) async {
    try {
      if (await picked case final image?) await _use(image, source);
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text(AppTexts.imageLoadFailed)));
    }
  }

  void _openApp() =>
      Navigator.of(context)
          .push(MaterialPageRoute<void>(builder: (_) => const HomePage()));

  @override
  void dispose() {
    _snow.dispose();
    _photo?.dispose();
    _tools?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final tools = _tools, photo = _photo;
    return Scaffold(
      backgroundColor: AppColors.ink,
      body: tools == null || photo == null
          ? Center(
              child: _error == null
                  ? const CircularProgressIndicator()
                  : Text('$_error'),
            )
          : Directionality(
              textDirection: TextDirection.ltr,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  SnowView(snow: _snow, photo: photo, tools: tools),
                  SafeArea(
                    minimum: const EdgeInsets.all(12),
                    child: ListenableBuilder(
                      listenable: _snow,
                      builder: (context, _) => _controls(),
                    ),
                  ),
                ],
              ),
            ),
    );
  }

  Widget _controls() => Column(
    mainAxisAlignment: MainAxisAlignment.spaceBetween,
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Row(
        spacing: 8,
        children: [
          _button(SnowTexts.wholeApp, Icons.home_outlined, _openApp),
          _button(SnowTexts.photo, Icons.photo_library_outlined, _choosePhoto),
          const Spacer(),
          if (_snow.hasSound)
            _button(
              SnowTexts.sound,
              _snow.isLoud ? Icons.volume_up : Icons.volume_off,
              () => _snow.isLoud = !_snow.isLoud,
            ),
          _button(AppTexts.undo, Icons.undo, _snow.canUndo ? _snow.undo : null),
          _button(SnowTexts.snowAgain, Icons.ac_unit, _snow.startOver),
        ],
      ),
      ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 420),
        child: SettingsCard(
          open: _settingsOpen,
          onToggle: () => setState(() => _settingsOpen = !_settingsOpen),
          child: _settings(),
        ),
      ),
    ],
  );

  Widget _button(String name, IconData icon, VoidCallback? onPressed) =>
      IconButton(
        tooltip: name,
        style: FloatingStyles.round,
        icon: Icon(icon),
        onPressed: onPressed,
      );

  Widget _settings() => Column(
    mainAxisSize: MainAxisSize.min,
    children: [
      Row(
        textDirection: TextDirection.rtl,
        spacing: 8,
        children: [
          for (final kind in SnowKind.values)
            Expanded(
              child: FilledButton(
                style: FilledButton.styleFrom(
                  minimumSize: const Size(0, 48),
                  padding: const EdgeInsets.symmetric(horizontal: 4),
                  backgroundColor: kind == _snow.kind
                      ? AppColors.accent
                      : AppColors.raised,
                  foregroundColor: kind == _snow.kind
                      ? AppColors.onAccent
                      : Colors.white,
                ),
                onPressed: () => _snow.startOver(kind: kind),
                child: FittedBox(child: Text(kind.name)),
              ),
            ),
        ],
      ),
      LabelledSlider(
        label: SnowTexts.depth,
        value: ((_snow.depth - 0.1) / 0.55).clamp(0, 1),
        onChanged: (value) => _snow.depth = 0.1 + 0.55 * value,
      ),
      Padding(
        padding: const EdgeInsets.only(left: FloatingStyles.size),
        child: LabelledSlider(
          label: AppTexts.brushSize,
          value: _snow.brush,
          onChanged: (value) => setState(() => _snow.brush = value),
        ),
      ),
    ],
  );
}
