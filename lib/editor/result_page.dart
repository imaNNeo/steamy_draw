import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';
import 'package:steamy_draw/resources.dart';

/// Shows the finished picture.
class ResultPage extends StatelessWidget {
  const ResultPage({super.key, required this.png});

  final Uint8List png;

  @override
  Widget build(BuildContext context) {
    return Theme(
      data: AppThemes.editor,
      child: Scaffold(
        appBar: AppBar(toolbarHeight: 48),
        body: SafeArea(child: Center(child: Image.memory(png))),
      ),
    );
  }
}
