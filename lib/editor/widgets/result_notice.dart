import 'package:material_ui/material_ui.dart';
import 'package:steamy_draw/resources.dart';

/// A message that stays on the page, with one thing to do about it.
class ResultNotice extends StatelessWidget {
  const ResultNotice({
    super.key,
    required this.icon,
    required this.text,
    this.detail,
    this.isError = false,
    required this.actionLabel,
    required this.onAction,
  });

  final IconData icon;
  final String text;

  /// A file name, always shown left to right.
  final String? detail;
  final bool isError;
  final String actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final foreground = isError ? colors.onErrorContainer : colors.onSurface;
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      color: isError ? colors.errorContainer : colors.surfaceContainerHighest,
      child: Padding(
        padding: const EdgeInsetsDirectional.fromSTEB(12, 10, 12, 0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Semantics(
              liveRegion: true,
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(icon, color: isError ? foreground : AppColors.secondary),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          text,
                          style: theme.textTheme.bodyMedium?.copyWith(
                            color: foreground,
                          ),
                        ),
                        if (detail != null)
                          FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Text(
                              detail!,
                              textDirection: TextDirection.ltr,
                              style: theme.textTheme.bodySmall?.copyWith(
                                color: foreground,
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            Align(
              alignment: AlignmentDirectional.centerEnd,
              child: TextButton(
                style: TextButton.styleFrom(
                  minimumSize: const Size(48, 48),
                  foregroundColor: isError ? foreground : null,
                ),
                onPressed: onAction,
                child: Text(actionLabel),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
