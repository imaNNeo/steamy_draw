import 'package:material_ui/material_ui.dart';
import 'package:steamy_draw/resources.dart';

/// A message over the page, with one thing to do about it.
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
    final message = Semantics(
      liveRegion: true,
      child: Row(
        children: [
          Icon(icon, color: isError ? foreground : AppColors.accent),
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
    );
    final action = TextButton(
      style: TextButton.styleFrom(
        minimumSize: const Size(48, 48),
        foregroundColor: isError ? foreground : null,
      ),
      onPressed: onAction,
      child: Text(actionLabel),
    );
    // Good news fits beside its button. Problems take some explaining.
    final isShort = !isError && detail == null;
    return Card(
      margin: EdgeInsets.zero,
      elevation: 12,
      shadowColor: Colors.black,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
      color: isError ? colors.errorContainer : colors.surfaceContainerHighest,
      child: Padding(
        padding: const EdgeInsetsDirectional.fromSTEB(14, 4, 6, 4),
        child: isShort
            ? Row(
                children: [
                  Expanded(child: message),
                  action,
                ],
              )
            : Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Padding(
                    padding: const EdgeInsetsDirectional.only(top: 8, end: 8),
                    child: message,
                  ),
                  Align(
                    alignment: AlignmentDirectional.centerEnd,
                    child: action,
                  ),
                ],
              ),
      ),
    );
  }
}
