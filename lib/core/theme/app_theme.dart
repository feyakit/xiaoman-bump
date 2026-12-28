import 'package:flutter/material.dart';

class AppColors {
  AppColors._();

  static const Color ember = Color(0xFFA75536); // "you are here" signal
  static const Color inkPill = Color(0xFF195344); // primary action & active tab
  static const Color tick = Color(0xFFA9C9C6);
  static const Color tickRead = Color(0xFFFFAB87);

  static const Color orbRose = Color(0xFFFCE4CC); // haze-peach
  static const Color orbSky = Color(0xFFCBE9F2); // haze-mist
  static const Color orbPeach = Color(0xFFCCECE4); // haze-mint

  static const Color bgCream = Color(0xFFFBF9F5); // canvas
  static const Color cardWhite = Color(0xFFFFFFFF); // card
  static const Color borderWarm = Color(0xFFE5E5DB); // hairline
  static const Color surfaceTint = Color(0xFFEAF0E7); // chip / track
  static const Color peachSoft = Color(0xFFFDE3D7);
  static const Color peachTint = Color(0xFFFFF1E9);
  static const Color warmShadow = Color(0xFF164C50);

  static const Color textPrimary = Color(0xFF153F3B); // ink
  static const Color textBody = Color(0xFF2C4942); // text
  static const Color textSecondary = Color(0xFF516760); // secondary
  static const Color textMuted = Color(0xFF63746E); // tertiary

  static const Color darkBg = Color(0xFF091C27);
  static const Color darkCard = Color(0xFF112C37);
  static const Color darkChip = Color(0xFF1B3943);
  static const Color darkBorder = Color(0xFF264551);
  static const Color darkTick = Color(0xFF486872);
  static const Color darkTickRead = Color(0xFFE47967);
  static const Color darkPeachSoft = Color(0xFF542F30);
  static const Color darkPeachTint = Color(0xFF3F2D30);
  static const Color darkTextPrimary = Color(0xFFE3F7F4);
  static const Color darkTextBody = Color(0xFFCFDFE1);
  static const Color darkTextSecondary = Color(0xFFA4C1C5);
  static const Color darkTextMuted = Color(0xFF92AAAD);
  static const Color darkHazePeach = Color(0xFF5A3524);
  static const Color darkHazeMist = Color(0xFF1F2A33);
  static const Color darkHazeMint = Color(0xFF1D2B24);

  static const Color primaryCoral = ember;
  static const Color primaryPeach = tickRead;
  static const Color primarySoft = peachSoft;
  static const Color sageGreen = Color(0xFF157A70);
  static const Color sageSoft = Color(0xFFE1F3EC);
  static const Color wheatGold = Color(0xFFB66B21);
  static const Color wheatSoft = peachTint;
  static const Color hazeBlue = Color(0xFF417899);
  static const Color hazeSoft = Color(0xFFECF1F5);
  static const Color alertRed = Color(0xFFC95A42);
  static const Color alertSoft = Color(0xFFF9EAE6);

  static const LinearGradient heroGradient = LinearGradient(
    colors: [Color(0xFF9AE0D0), Color(0xFFBFEADD), Color(0xFFFFDFBF)],
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
  );
}

class AppType {
  AppType._();

  static const List<String> _serifFallbacks = [
    'PingFang SC',
    'Noto Sans CJK SC',
    'Source Han Serif SC',
    'Songti SC',
    'STSong',
    'serif',
  ];

  static TextStyle serif(
    double size, {
    Color? color,
    double height = 1.15,
    double letterSpacing = -0.3,
    FontWeight weight = FontWeight.w700,
    FontStyle style = FontStyle.normal,
    bool tabular = false,
  }) {
    return TextStyle(
      fontFamily: 'sans-serif',
      fontFamilyFallback: _serifFallbacks,
      fontSize: size,
      fontWeight: weight,
      fontStyle: style,
      height: height,
      letterSpacing: letterSpacing,
      color: color,
      fontFeatures: tabular ? const [FontFeature.tabularFigures()] : null,
    );
  }
}

extension AppInkContext on BuildContext {
  bool get isDarkMode => Theme.of(this).brightness == Brightness.dark;
  Color get inkAccent => isDarkMode ? AppColors.tickRead : AppColors.ember;
  Color get inkSuccess => isDarkMode ? const Color(0xFF96E6D0) : const Color(0xFF116356);
  Color get inkWarning => isDarkMode ? const Color(0xFFFFCE8E) : const Color(0xFF8C500F);
  Color get inkDanger => isDarkMode ? const Color(0xFFFFB7A9) : const Color(0xFFA23827);
  Color get inkInfo => isDarkMode ? const Color(0xFFA3D6F6) : const Color(0xFF305F7A);
  Color get inkCanvas => isDarkMode ? AppColors.darkBg : AppColors.bgCream;
  Color get inkCard => isDarkMode ? AppColors.darkCard : AppColors.cardWhite;
  Color get inkChip => isDarkMode ? AppColors.darkChip : AppColors.surfaceTint;
  Color get inkHairline =>
      isDarkMode ? AppColors.darkBorder : AppColors.borderWarm;
  Color get inkPrimary =>
      isDarkMode ? AppColors.darkTextPrimary : AppColors.textPrimary;
  Color get inkBody => isDarkMode ? AppColors.darkTextBody : AppColors.textBody;
  Color get inkSecondary =>
      isDarkMode ? AppColors.darkTextSecondary : AppColors.textSecondary;
  Color get inkMuted =>
      isDarkMode ? AppColors.darkTextMuted : AppColors.textMuted;
  Color get inkPillBg =>
      isDarkMode ? AppColors.darkTextPrimary : AppColors.inkPill;
  Color get inkPillFg => isDarkMode ? AppColors.darkBg : AppColors.bgCream;
  Color get inkPeachSoft =>
      isDarkMode ? AppColors.darkPeachSoft : AppColors.peachSoft;
  Color get inkPeachTint =>
      isDarkMode ? AppColors.darkPeachTint : AppColors.peachTint;
}

class AppTheme {
  AppTheme._();

  static ThemeData light() {
    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.light,
      scaffoldBackgroundColor: AppColors.bgCream,
      colorScheme: const ColorScheme.light(
        primary: AppColors.inkPill,
        onPrimary: AppColors.bgCream,
        secondary: AppColors.ember,
        onSecondary: AppColors.bgCream,
        surface: AppColors.cardWhite,
        surfaceContainerHigh: AppColors.cardWhite,
        surfaceContainerHighest: AppColors.surfaceTint,
        secondaryContainer: AppColors.surfaceTint,
        onSecondaryContainer: AppColors.textPrimary,
        primaryContainer: AppColors.surfaceTint,
        onPrimaryContainer: AppColors.textPrimary,
        onSurface: AppColors.textPrimary,
        error: AppColors.alertRed,
      ),
      dialogTheme: const DialogThemeData(
        backgroundColor: AppColors.cardWhite, surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.all(Radius.circular(24))),
      ),
      bottomSheetTheme: const BottomSheetThemeData(
        backgroundColor: AppColors.cardWhite, surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(26))),
      ),
      appBarTheme: AppBarTheme(
        backgroundColor: AppColors.bgCream,
        foregroundColor: AppColors.textPrimary,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: true,
        titleTextStyle: AppType.serif(
          20,
          color: AppColors.textPrimary,
          letterSpacing: -0.2,
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: AppColors.inkPill,
          foregroundColor: AppColors.bgCream,
          elevation: 0,
          minimumSize: const Size(0, 48),
          shape: const StadiumBorder(),
          textStyle: const TextStyle(
            fontFamily: 'Roboto',
            fontSize: 15,
            fontWeight: FontWeight.w600,
            letterSpacing: 0.1,
          ),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: AppColors.textPrimary,
          backgroundColor: AppColors.cardWhite,
          side: const BorderSide(color: AppColors.borderWarm, width: 1.0),
          minimumSize: const Size(0, 46),
          shape: const StadiumBorder(),
          textStyle: const TextStyle(
              fontFamily: 'Roboto', fontSize: 14, fontWeight: FontWeight.w500),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: AppColors.cardWhite,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: AppColors.borderWarm, width: 0.8),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: AppColors.borderWarm, width: 0.8),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: AppColors.inkPill, width: 1.2),
        ),
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        labelStyle:
            const TextStyle(fontSize: 13, color: AppColors.textSecondary),
        hintStyle: const TextStyle(fontSize: 13, color: AppColors.textMuted),
      ),
      snackBarTheme: const SnackBarThemeData(
        backgroundColor: AppColors.inkPill,
        contentTextStyle: TextStyle(color: AppColors.bgCream, fontSize: 13),
        behavior: SnackBarBehavior.floating,
      ),
      dividerTheme: const DividerThemeData(
        color: AppColors.borderWarm,
        thickness: 0.7,
      ),
    );
  }

  static ThemeData dark() {
    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.dark,
      scaffoldBackgroundColor: AppColors.darkBg,
      colorScheme: const ColorScheme.dark(
        primary: AppColors.darkTextPrimary,
        onPrimary: AppColors.darkBg,
        secondary: AppColors.tickRead,
        onSecondary: AppColors.darkBg,
        surface: AppColors.darkCard,
        surfaceContainerHigh: AppColors.darkCard,
        surfaceContainerHighest: AppColors.darkChip,
        secondaryContainer: AppColors.darkChip,
        onSecondaryContainer: AppColors.darkTextPrimary,
        primaryContainer: AppColors.darkChip,
        onPrimaryContainer: AppColors.darkTextPrimary,
        onSurface: AppColors.darkTextPrimary,
        error: AppColors.alertRed,
      ),
      dialogTheme: const DialogThemeData(
        backgroundColor: AppColors.darkCard, surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.all(Radius.circular(24))),
      ),
      bottomSheetTheme: const BottomSheetThemeData(
        backgroundColor: AppColors.darkCard, surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(26))),
      ),
      appBarTheme: AppBarTheme(
        backgroundColor: AppColors.darkBg,
        foregroundColor: AppColors.darkTextPrimary,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: true,
        titleTextStyle: AppType.serif(
          20,
          color: AppColors.darkTextPrimary,
          letterSpacing: -0.2,
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: AppColors.darkTextPrimary,
          foregroundColor: AppColors.darkBg,
          elevation: 0,
          minimumSize: const Size(0, 48),
          shape: const StadiumBorder(),
          textStyle: const TextStyle(
            fontFamily: 'Roboto',
            fontSize: 15,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: AppColors.darkTextPrimary,
          side: const BorderSide(color: AppColors.darkBorder, width: 1.0),
          minimumSize: const Size(0, 46),
          shape: const StadiumBorder(),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: AppColors.darkCard,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: AppColors.darkBorder),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: AppColors.darkBorder),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: AppColors.ember, width: 1.2),
        ),
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        labelStyle:
            const TextStyle(fontSize: 13, color: AppColors.darkTextSecondary),
        hintStyle:
            const TextStyle(fontSize: 13, color: AppColors.darkTextMuted),
      ),
      snackBarTheme: const SnackBarThemeData(
        backgroundColor: AppColors.darkCard,
        contentTextStyle:
            TextStyle(color: AppColors.darkTextPrimary, fontSize: 13),
        behavior: SnackBarBehavior.floating,
      ),
      dividerTheme: const DividerThemeData(
        color: AppColors.darkBorder,
        thickness: 0.7,
      ),
    );
  }
}
