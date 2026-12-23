import 'package:flutter/scheduler.dart';
import 'package:flutter_web_plugins/url_strategy.dart';
import 'package:material_ui/material_ui.dart';
import 'package:steamy_draw/editor/engine/glass_check.dart';
import 'package:steamy_draw/editor/engine/glass_shaders.dart';
import 'package:steamy_draw/presentation/app_scroll_behaviour.dart';
import 'package:steamy_draw/resources.dart';
import 'package:steamy_draw/snow/snow_page.dart';

/// Opens with the samples of snow instead of the app, for trying them out:
/// `flutter run -t lib/main_snow.dart`.
void main() {
  // The page may be shown inside of another one, which owns the address.
  setUrlStrategy(null);
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const _SnowApp());
  SchedulerBinding.instance.addPostFrameCallback(
    (_) => GlassShaders.load(works: canPaintGlass),
  );
}

class _SnowApp extends StatelessWidget {
  const _SnowApp();

  @override
  Widget build(BuildContext context) => MaterialApp(
    title: AppTexts.appName,
    scrollBehavior: AppScrollBehavior(),
    theme: AppThemes.night,
    locale: const Locale('fa'),
    supportedLocales: const [Locale('fa')],
    localizationsDelegates: GlobalMaterialLocalizations.delegates,
    home: const SnowPage(),
  );
}
