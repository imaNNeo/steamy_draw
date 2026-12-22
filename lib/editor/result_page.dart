import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';
import 'package:steamy_draw/editor/engine/export_shape.dart';
import 'package:steamy_draw/editor/engine/glass_controller.dart';
import 'package:steamy_draw/editor/engine/glass_exporter.dart';
import 'package:steamy_draw/editor/widgets/shape_picker.dart';
import 'package:steamy_draw/resources.dart';

/// Shows the finished picture.
class ResultPage extends StatefulWidget {
  const ResultPage({super.key, required this.glass});

  /// Captured as it is when the page opens.
  final GlassController glass;

  @override
  State<ResultPage> createState() => _ResultPageState();
}

class _ResultPageState extends State<ResultPage> {
  late final FinishedPicture _picture = FinishedPicture.of(widget.glass);
  final Map<ExportShape, Uint8List> _made = {};
  ExportShape _shape = ExportShape.original;
  bool _making = false;
  bool _failed = false;

  /// The finished file (JPEG) in the chosen shape, or null while it is made.
  Uint8List? get _bytes => _made[_shape];

  @override
  void initState() {
    super.initState();
    _make();
  }

  @override
  void dispose() {
    _picture.dispose();
    super.dispose();
  }

  /// Makes the chosen shape. One at a time: each needs a lot of memory.
  Future<void> _make() async {
    if (_making) return;
    _making = true;
    while (mounted && _bytes == null && !_failed) {
      final shape = _shape;
      try {
        final bytes = await _picture.toJpeg(shape);
        if (mounted) setState(() => _made[shape] = bytes);
      } catch (_) {
        if (mounted && shape == _shape) setState(() => _failed = true);
      }
    }
    _making = false;
  }

  void _choose(ExportShape shape) {
    setState(() {
      _shape = shape;
      _failed = false;
    });
    _make();
  }

  @override
  Widget build(BuildContext context) {
    final bytes = _bytes;
    return Theme(
      data: AppThemes.editor,
      child: Scaffold(
        appBar: AppBar(toolbarHeight: 48),
        body: SafeArea(
          child: Column(
            children: [
              Expanded(
                child: bytes != null
                    ? Image.memory(
                        bytes,
                        width: double.infinity,
                        fit: BoxFit.contain,
                      )
                    : Center(
                        child: _failed
                            ? const Text(AppTexts.saveFailed)
                            : const CircularProgressIndicator(),
                      ),
              ),
              ShapePicker(
                photoSize: _picture.size,
                selected: _shape,
                onSelected: _choose,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
