import 'package:material_ui/material_ui.dart';
import 'package:steamy_draw/presentation/app_scroll_behaviour.dart';
import 'package:steamy_draw/presentation/pages/home/home_page.dart';
import 'package:steamy_draw/resources.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  if (const bool.fromEnvironment('SEMANTICS')) {
    // Lets browser tests find buttons by name: --dart-define=SEMANTICS=true
    WidgetsBinding.instance.ensureSemantics();
  }
  runApp(const MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: AppTexts.appName,
      scrollBehavior: AppScrollBehavior(),
      theme: AppThemes.light,
      locale: const Locale('fa'),
      supportedLocales: const [Locale('fa')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      home: const HomePage(),
    );
  }
}
