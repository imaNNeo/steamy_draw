import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:steamy_draw/editor/engine/glass_check.dart';
import 'package:steamy_draw/editor/engine/glass_shaders.dart';
import 'package:steamy_draw/presentation/app_scroll_behaviour.dart';
import 'package:steamy_draw/presentation/pages/home/home_page.dart';
import 'package:steamy_draw/resources.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  if (const bool.fromEnvironment('SEMANTICS')) {
    // Lets browser tests find buttons by name: --dart-define=SEMANTICS=true
    WidgetsBinding.instance.ensureSemantics();
  }
  LicenseRegistry.addLicense(_fontLicenses);
  // Photos reach behind the bars of the system.
  SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
  SystemChrome.setSystemUIOverlayStyle(
    const SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      systemNavigationBarColor: Colors.transparent,
    ),
  );
  runApp(const MyApp());
  // The first picture has to be on screen before the GPU can be tried out.
  WidgetsBinding.instance.addPostFrameCallback(
    (_) => GlassShaders.load(works: canPaintGlass),
  );
}

Stream<LicenseEntry> _fontLicenses() async* {
  for (final (font, file) in [
    ('Vazirmatn', 'vazirmatn'),
    ('Mikhak', 'mikhak'),
    ('Playpen Sans Arabic', 'playpen-sans-arabic'),
  ]) {
    final text = await rootBundle.loadString('assets/licenses/$file.txt');
    yield LicenseEntryWithLineBreaks([font], text);
  }
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: AppTexts.appName,
      scrollBehavior: AppScrollBehavior(),
      theme: AppThemes.night,
      locale: const Locale('fa'),
      supportedLocales: const [Locale('fa')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      home: const HomePage(),
    );
  }
}
