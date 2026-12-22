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
  static const String steam = 'بخار';
  static const String steamLoadFailed =
      'این بخار باز نشد. اینترنت را بررسی کنید و دوباره تلاش کنید.';
  static const String steamLoading = 'در حال باز شدن';
  static const String fog = 'غلظت بخار';

  static const String writeText = 'نوشتن متن';
  static const String textHint = 'یک اسم یا یک جمله بنویسید';
  static const String textSample = 'دوستت دارم Love';
  static String notWritten(String signs) => 'نوشته نمی‌شود: \u2068$signs\u2069';
  static const String textIsFull = 'بیشتر از ۲۰۰ حرف جا نمی‌شود.';
  static const String handwritingMikhak = 'دست‌خط ساده';
  static const String handwritingPlaypen = 'دست‌خط بازیگوش';
  static const String putOnGlass = 'بنویس روی شیشه';
  static const String editText = 'ویرایش متن';
  static const String keepText = 'تأیید متن';
  static const String cancelText = 'لغو متن';
  static const String placingHint =
      'با یک انگشت جابه‌جا کنید، با دو انگشت بزرگ یا کج کنید';

  static const String showWholePhoto = 'نمایش کامل عکس';

  static const String shapeOriginal = 'اصلی';
  static const String shapeSquare = 'مربع';
  static const String shapeStory = 'استوری';

  static const String imageLoadFailed = 'تصویر باز نشد. دوباره تلاش کنید.';
  static const String saveFailed = 'ساخت تصویر انجام نشد. دوباره تلاش کنید.';

  static const String finishedPicture = 'تصویر نهایی';
  static const String save = 'ذخیره';
  static const String saving = 'در حال ذخیره…';
  static const String saved = 'ذخیره شد';
  static const String share = 'اشتراک‌گذاری';
  static const String makeAnother = 'یکی دیگر';
  static const String tryAgain = 'تلاش دوباره';
  static const String savedInGallery =
      'تصویر در گالری گوشی، آلبوم «Steamy Draw» ذخیره شد.';
  static const String openGallery = 'باز کردن گالری';
  static const String savedInDownloads =
      'تصویر در پوشه دانلودها (Downloads) ذخیره شد.';
  static const String savedInsteadOfShared =
      'این مرورگر نمی‌تواند تصویر را مستقیم بفرستد. تصویر در پوشه دانلودها '
      '(Downloads) ذخیره شد؛ از آنجا بفرستید.';
  static const String downloadAgain = 'دانلود دوباره';
  static const String downloadAgainFailed =
      'دانلود دوباره انجام نشد. دوباره تلاش کنید.';
  static const String savePermissionDenied =
      'برنامه اجازه ذخیره در گالری را ندارد. دوباره تلاش کنید و اجازه بدهید. '
      'اگر سؤالی نیامد، در تنظیمات گوشی اجازه «عکس‌ها» یا «حافظه» را به برنامه '
      'بدهید.';
  static const String saveNoSpace =
      'حافظه گوشی پر است. کمی جا باز کنید و دوباره تلاش کنید.';
  static const String saveNotDone = 'تصویر ذخیره نشد. دوباره تلاش کنید.';
  static const String shareFailed = 'اشتراک‌گذاری انجام نشد. دوباره تلاش کنید.';
  static const String openGalleryFailed =
      'گالری باز نشد. برنامه گالری گوشی را خودتان باز کنید.';

  static const String stay = 'ماندن';
  static const String discard = 'دور انداختن';
  static const String notSavedTitle = 'تصویر ذخیره نشده';
  static const String notSavedMessage =
      'اگر یکی دیگر بسازید، این تصویر از بین می‌رود.';
  static const String leaveDrawingTitle = 'نقاشی دور انداخته شود؟';
  static const String leaveDrawingMessage =
      'اگر بیرون بروید، نقاشی روی شیشه از بین می‌رود.';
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
    // Desktop browsers would otherwise shrink buttons below a fingertip.
    visualDensity: VisualDensity.standard,
    materialTapTargetSize: MaterialTapTargetSize.padded,
  );
}
