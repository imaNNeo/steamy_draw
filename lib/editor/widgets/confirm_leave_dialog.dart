import 'package:material_ui/material_ui.dart';
import 'package:steamy_draw/resources.dart';

/// Asks before something is lost. True means go ahead.
Future<bool> confirmLeave(
  BuildContext context, {
  required String title,
  required String message,
}) async {
  final leave = await showDialog<bool>(
    context: context,
    builder: (_) => Theme(
      data: AppThemes.night,
      child: Builder(
        builder: (context) => Directionality(
          textDirection: TextDirection.ltr,
          child: AlertDialog(
            scrollable: true,
            title: Text(title, textDirection: TextDirection.rtl),
            titleTextStyle: Theme.of(context).textTheme.titleLarge,
            content: Text(message, textDirection: TextDirection.rtl),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(context).pop(true),
                child: const Text(AppTexts.discard),
              ),
              FilledButton(
                onPressed: () => Navigator.of(context).pop(false),
                child: const Text(AppTexts.stay),
              ),
            ],
          ),
        ),
      ),
    ),
  );
  return leave ?? false;
}
