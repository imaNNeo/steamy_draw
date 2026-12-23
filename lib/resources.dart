import 'package:material_ui/material_ui.dart';

class AppTexts {
  static const String appName = 'بخار روی عکس';

  static const String homeMessage = 'روی عکست بخار بنشان و با انگشت بنویس.';
  static const String start = 'شروع';

  static const String choosePhotoTitle = 'روی کدام عکس؟';
  static const String chooseSteamTitle = 'بخار یا برف؟';
  static const String next = 'بعدی';
  static const String previous = 'قبلی';
  static const String letsGo = 'بزن بریم';
  static const String gallery = 'گالری';
  static const String orSample = 'یا با یکی از این‌ها امتحان کن';
  static const String samplePhoto = 'عکس نمونه';
  static const String camera = 'دوربین';

  static const String done = 'تمام';
  static const String undo = 'برگرداندن';
  static const String redo = 'انجام دوباره';
  static const String brushSize = 'اندازه قلم';
  static const String settings = 'تنظیمات';
  static const String hideSettings = 'پنهان کردن تنظیمات';
  static const String steam = 'بخار';
  static const String text = 'متن';
  static const String drops = 'قطره‌ها';
  static const String noDrops = 'بدون قطره';
  static const String turnPhone = 'با چرخاندن گوشی، عکس بزرگ‌تر می‌شود';
  static const String steamLoadFailed =
      'این بخار باز نشد. اینترنت را بررسی کنید و دوباره تلاش کنید.';
  static const String steamLoading = 'در حال باز شدن';
  static const String isNew = 'جدید';
  static const String fog = 'غلظت بخار';
  static const String snowDepth = 'عمق برف';

  static const String writeText = 'نوشتن متن';
  static const String textHint = 'یک اسم یا یک جمله بنویسید';
  static String notWritten(String signs) => 'نوشته نمی‌شود: \u2068$signs\u2069';
  static const String textIsFull = 'بیشتر از ۲۰۰ حرف جا نمی‌شود.';
  static const String putOnGlass = 'بنویس روی شیشه';
  static const String editText = 'ویرایش متن';
  static const String keepText = 'تأیید متن';
  static const String cancelText = 'لغو متن';
  static const String placingHint =
      'با یک انگشت جابه‌جا، با دو انگشت بزرگ یا کج کنید';

  static const String showWholePhoto = 'نمایش کامل عکس';

  static const String imageLoadFailed = 'تصویر باز نشد. دوباره تلاش کنید.';
  static const String saveFailed = 'ساخت تصویر انجام نشد. دوباره تلاش کنید.';

  static const String ready = 'آماده است';
  static const String finishedPicture = 'تصویر نهایی';
  static const String save = 'ذخیره';
  static const String saving = 'در حال ذخیره…';
  static const String saved = 'ذخیره شد';
  static const String share = 'اشتراک‌گذاری';
  static const String home = 'خانه';
  static const String tryAgain = 'تلاش دوباره';
  static const String savedInGallery =
      'تصویر در گالری گوشی، آلبوم «Foggy Draw» ذخیره شد.';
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

/// A wet window at night, with the golden lights of a city behind it.
class AppColors {
  static const Color ink = Color(0xFF07131F);
  static const Color panel = Color(0xFF0E1E2D);
  static const Color raised = Color(0xFF1C3347);
  static const Color quiet = Color(0xFFB0C1CF);
  static const Color accent = Color(0xFFFFB81C);
  static const Color onAccent = ink;
}

class AppThemes {
  /// Dark, so the photo is the brightest thing on screen.
  static final ThemeData night = ThemeData(
    colorScheme:
        ColorScheme.fromSeed(
          brightness: Brightness.dark,
          seedColor: AppColors.accent,
        ).copyWith(
          primary: AppColors.accent,
          onPrimary: AppColors.onAccent,
          secondaryContainer: AppColors.raised,
          onSecondaryContainer: Colors.white,
          surface: AppColors.ink,
          onSurface: Colors.white,
          onSurfaceVariant: AppColors.quiet,
          surfaceContainer: AppColors.panel,
          surfaceContainerHigh: AppColors.panel,
          surfaceContainerHighest: AppColors.raised,
        ),
    fontFamily: 'Vazirmatn',
    // Desktop browsers would otherwise shrink buttons below a fingertip.
    visualDensity: VisualDensity.standard,
    materialTapTargetSize: MaterialTapTargetSize.padded,
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        textStyle: const TextStyle(
          fontFamily: 'Vazirmatn',
          fontSize: 16,
          fontWeight: FontWeight.w700,
        ),
      ),
    ),
    sliderTheme: const SliderThemeData(
      trackHeight: 4,
      activeTrackColor: Colors.white,
      inactiveTrackColor: AppColors.raised,
      thumbColor: Colors.white,
    ),
  );
}
