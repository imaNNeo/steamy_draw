import 'package:material_ui/material_ui.dart';

class AppTexts {
  static const String appName = 'بخار روی عکس';

  static const String start = 'شروع';
  static const String startWithAppImages = 'شروع با تصاویر برنامه';
  static const String startWithOwnPhoto = 'شروع با گالری یا دوربین';
  static const String gallery = 'گالری';
  static const String camera = 'دوربین';

  static const String done = 'تمام';
  static const String undo = 'برگرداندن';
  static const String redo = 'انجام دوباره';
  static const String startOver = 'از نو';
  static const String brushSize = 'اندازه قلم';
  static const String fog = 'غلظت بخار';

  static const String showWholePhoto = 'نمایش کامل عکس';

  static const String shapeOriginal = 'اصلی';
  static const String shapeSquare = 'مربع';
  static const String shapeStory = 'استوری';

  static const String imageLoadFailed = 'تصویر باز نشد. دوباره امتحان کنید.';
  static const String saveFailed = 'ساخت تصویر انجام نشد. دوباره امتحان کنید.';
}

class AppColors {
  static const Color primary = Color(0xFF607d8c);
  static const Color secondary = Color(0xFFfcc103);
  static const Color error = Colors.redAccent;
  static const Color onPrimary = Colors.white;
  static const Color onSecondary = Color(0xFF263238);
  static const Color loadImagePlaceHolder = Color(0xff7b8688);
  static const Color editorBackground = Color(0xFF172025);
}

class AppThemes {
  static final ThemeData light = ThemeData(
    colorScheme: ColorScheme.fromSeed(
      seedColor: AppColors.primary,
      primary: AppColors.primary,
      onPrimary: AppColors.onPrimary,
      secondary: AppColors.secondary,
      onSecondary: AppColors.onSecondary,
      error: AppColors.error,
    ),
    fontFamily: 'IranSans',
  );

  /// Dark, so the photo is the brightest thing on screen.
  static final ThemeData editor = ThemeData(
    colorScheme: ColorScheme.fromSeed(
      brightness: Brightness.dark,
      seedColor: AppColors.primary,
      primary: AppColors.secondary,
      onPrimary: AppColors.onSecondary,
      surface: AppColors.editorBackground,
    ),
    fontFamily: 'IranSans',
  );
}
