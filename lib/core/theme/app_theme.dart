import "package:flutter/material.dart";
import "package:flutter/services.dart";

/// Design tokens from MediSlash `design.md` (Clean Modern UI).
/// MediSlash design v1.0 colour tokens. Values follow the active brightness;
/// the app rebuilds its widget tree when [dark] changes (see `theme_mode.dart`).
abstract final class AppColors {
  static bool dark = false;
  static Color _p(int light, int night) => Color(dark ? night : light);

  // Brand
  static Color get primary => _p(0xFF1E75BD, 0xFF4AA8EC);
  /// Filled buttons and selected chips keep white text in both themes.
  static Color get action => _p(0xFF1E75BD, 0xFF2A82CC);
  static Color get actionDeep => _p(0xFF1A63AE, 0xFF1F6DAF);
  static Color get secondary => _p(0xFF3BB98A, 0xFF3BB98A);
  static const Color white = Color(0xFFFFFFFF);
  static const Color navy = Color(0xFF0A2747);

  // Neutrals
  static Color get textPrimary => _p(0xFF1C2740, 0xFFEEF2FA);
  static Color get textMuted => _p(0xFF6C7690, 0xFF9AA6BF);
  static Color get border => _p(0xFFE9ECF4, 0xFF27324B);
  static Color get surfaceSubtle => _p(0xFFF4F6FB, 0xFF1D2539);
  static Color get primaryTint => _p(0xFFEAF4FD, 0xFF172B45);
  static Color get secondaryTint => _p(0xFFE8F7F0, 0xFF14332E);
  static Color get success => _p(0xFF157352, 0xFF6ADBAC);
  static Color get successButton => _p(0xFF26896A, 0xFF238866);
  static Color get warning => _p(0xFF85580C, 0xFFF0C46B);
  static Color get error => _p(0xFFC63D33, 0xFFFF8F87);
  static Color get disabled => _p(0xFF98A2B8, 0xFF66728E);

  // Surfaces
  static Color get background => _p(0xFFFFFFFF, 0xFF0F1524);
  static Color get listBackground => _p(0xFFF6F7FB, 0xFF0F1524);
  static Color get surface => _p(0xFFFFFFFF, 0xFF171E2E);
  static Color get surfaceElevated => surface;
  static Color get card => surface;
  static Color get divider => border;

  // Compat aliases used across the app
  static Color get primaryBlue => primary;
  static Color get primarySelect => primary;
  static Color get accentGreen => secondary;
  static Color get accentMint => secondary;
  static Color get surfaceMuted => surfaceSubtle;
  static Color get surfaceContainerHighest => surfaceSubtle;
  static Color get tiber => textPrimary;
  static Color get info => primary;

  /// A pale literal tint, darkened (same hue) in the dark theme.
  static Color tone(int argb) {
    final c = Color(argb);
    if (!dark) return c;
    final h = HSLColor.fromColor(c);
    if (h.saturation < 0.12 || c.computeLuminance() > 0.96) {
      return h.lightness > 0.97 ? surface : surfaceSubtle;
    }
    return h.withSaturation(0.34).withLightness(0.20).toColor();
  }

  /// A dark literal ink colour, lightened in the dark theme.
  static Color inkTone(int argb) {
    final c = Color(argb);
    if (!dark) return c;
    final h = HSLColor.fromColor(c);
    if (h.saturation < 0.45) return h.lightness < 0.2 ? textPrimary : textMuted;
    return h.withLightness(0.72).toColor();
  }
}

abstract final class AppSpacing {
  static const double xxs = 4; // space.1
  static const double micro = 6;
  static const double xs = 8; // space.2
  static const double sm = 12; // space.3
  static const double md = 16; // space.4
  static const double screen = 20; // default horizontal padding
  static const double lg = 24; // space.6 section gap
  static const double xl = 32; // space.8
  static const double xxl = 40; // space.10
  static const double huge = 48; // space.12
}

abstract final class AppRadius {
  static const double xs = 8;
  static const double sm = 8; // chips / compact
  static const double md = 14; // inputs, compact cards
  static const double lg = 20; // main cards
  static const double xl = 24; // hero only
  static const double pill = 999;
}

abstract final class AppShadows {
  /// One soft shadow with a hairline ring.
  static List<BoxShadow> get soft => [
        BoxShadow(color: AppColors.dark ? const Color(0x1F96AFE6) : const Color(0x0E233C6E), spreadRadius: 1),
        BoxShadow(
          color: AppColors.dark ? const Color(0x66000000) : const Color(0x26233C6E),
          blurRadius: 26,
          spreadRadius: -14,
          offset: const Offset(0, 14),
        ),
      ];

  static List<BoxShadow> get card => soft;
  static List<BoxShadow> get elevated => soft;

  /// Deprecated decorative glow — kept empty so call sites stay calm.
  static List<BoxShadow> get heroGlow => const [];

  static List<BoxShadow> get bottomBar => const [];
}

abstract final class AppMotion {
  static const Duration fast = Duration(milliseconds: 180);
  static const Duration standard = Duration(milliseconds: 240);
  static const Duration page = Duration(milliseconds: 280);
  static const Curve curve = Curves.easeOutCubic;
}

abstract final class AppTheme {
  static TextTheme _textTheme() {
    final base = ThemeData(brightness: AppColors.dark ? Brightness.dark : Brightness.light).textTheme.apply(fontFamily: 'Figtree');
    // Slightly tighter scale for phone grids / dense healthcare UI.
    // Material's own letter spacing is removed: the approved design uses none unless stated.
    final scale = base.copyWith(
      displayLarge: base.displayLarge?.copyWith(
        fontSize: 30,
        height: 36 / 30,
        fontWeight: FontWeight.w700,
        color: AppColors.textPrimary,
      ),
      headlineLarge: base.headlineLarge?.copyWith(
        fontSize: 26,
        height: 32 / 26,
        fontWeight: FontWeight.w700,
        color: AppColors.textPrimary,
      ),
      headlineMedium: base.headlineMedium?.copyWith(
        fontSize: 20,
        height: 26 / 20,
        fontWeight: FontWeight.w600,
        color: AppColors.textPrimary,
      ),
      headlineSmall: base.headlineSmall?.copyWith(
        fontSize: 17,
        height: 22 / 17,
        fontWeight: FontWeight.w600,
        color: AppColors.textPrimary,
      ),
      titleLarge: base.titleLarge?.copyWith(
        fontSize: 16,
        height: 22 / 16,
        fontWeight: FontWeight.w600,
        color: AppColors.textPrimary,
      ),
      titleMedium: base.titleMedium?.copyWith(
        fontSize: 15,
        height: 22 / 15,
        fontWeight: FontWeight.w500,
        color: AppColors.textPrimary,
      ),
      titleSmall: base.titleSmall?.copyWith(
        fontSize: 13,
        height: 18 / 13,
        fontWeight: FontWeight.w500,
        color: AppColors.textPrimary,
      ),
      bodyLarge: base.bodyLarge?.copyWith(
        fontSize: 15,
        height: 22 / 15,
        fontWeight: FontWeight.w400,
        color: AppColors.textPrimary,
      ),
      bodyMedium: base.bodyMedium?.copyWith(
        fontSize: 14,
        height: 20 / 14,
        fontWeight: FontWeight.w400,
        color: AppColors.textPrimary,
      ),
      bodySmall: base.bodySmall?.copyWith(
        fontSize: 11,
        height: 15 / 11,
        fontWeight: FontWeight.w400,
        color: AppColors.textMuted,
      ),
      labelLarge: base.labelLarge?.copyWith(
        fontSize: 14,
        height: 18 / 14,
        fontWeight: FontWeight.w600,
        color: AppColors.textPrimary,
      ),
      labelMedium: base.labelMedium?.copyWith(
        fontSize: 12,
        height: 16 / 12,
        fontWeight: FontWeight.w500,
        color: AppColors.textMuted,
      ),
      labelSmall: base.labelSmall?.copyWith(
        fontSize: 11,
        height: 14 / 11,
        fontWeight: FontWeight.w500,
        color: AppColors.textMuted,
      ),
    );
    TextStyle? flat(TextStyle? t) => t?.copyWith(letterSpacing: 0);
    return scale.copyWith(
      displayLarge: flat(scale.displayLarge),
      displayMedium: flat(scale.displayMedium),
      displaySmall: flat(scale.displaySmall),
      headlineLarge: flat(scale.headlineLarge),
      headlineMedium: flat(scale.headlineMedium),
      headlineSmall: flat(scale.headlineSmall),
      titleLarge: flat(scale.titleLarge),
      titleMedium: flat(scale.titleMedium),
      titleSmall: flat(scale.titleSmall),
      bodyLarge: flat(scale.bodyLarge),
      bodyMedium: flat(scale.bodyMedium),
      bodySmall: flat(scale.bodySmall),
      labelLarge: flat(scale.labelLarge),
      labelMedium: flat(scale.labelMedium),
      labelSmall: flat(scale.labelSmall),
    );
  }

  static ThemeData current() {
    final brightness = AppColors.dark ? Brightness.dark : Brightness.light;
    final scheme = ColorScheme(
      brightness: brightness,
      primary: AppColors.action,
      onPrimary: Colors.white,
      secondary: AppColors.secondary,
      onSecondary: AppColors.textPrimary,
      tertiary: AppColors.secondary,
      onTertiary: AppColors.textPrimary,
      error: AppColors.error,
      onError: Colors.white,
      surface: AppColors.background,
      onSurface: AppColors.textPrimary,
      surfaceContainerHighest: AppColors.surfaceSubtle,
      onSurfaceVariant: AppColors.textMuted,
      outline: AppColors.border,
      outlineVariant: AppColors.border,
      shadow: Color(0x140F172A),
      surfaceTint: AppColors.primary,
    );

    final textTheme = _textTheme();
    final radiusMd = BorderRadius.circular(AppRadius.md);
    final radiusLg = BorderRadius.circular(AppRadius.lg);

    return ThemeData(
      useMaterial3: true,
      fontFamily: 'Figtree',
      colorScheme: scheme,
      scaffoldBackgroundColor: AppColors.background,
      splashFactory: InkRipple.splashFactory,
      visualDensity: VisualDensity.adaptivePlatformDensity,
      pageTransitionsTheme: const PageTransitionsTheme(
        builders: {
          TargetPlatform.android: CupertinoPageTransitionsBuilder(),
          TargetPlatform.iOS: CupertinoPageTransitionsBuilder(),
          TargetPlatform.windows: CupertinoPageTransitionsBuilder(),
          TargetPlatform.macOS: CupertinoPageTransitionsBuilder(),
          TargetPlatform.linux: CupertinoPageTransitionsBuilder(),
        },
      ),
      dividerTheme: DividerThemeData(
        color: AppColors.border,
        thickness: 1,
        space: 1,
      ),
      appBarTheme: AppBarTheme(
        centerTitle: false,
        elevation: 0,
        scrolledUnderElevation: 0,
        backgroundColor: AppColors.background,
        foregroundColor: AppColors.textPrimary,
        surfaceTintColor: Colors.transparent,
        systemOverlayStyle: (AppColors.dark ? SystemUiOverlayStyle.light : SystemUiOverlayStyle.dark)
            .copyWith(statusBarColor: Colors.transparent),
        titleTextStyle: _figtree(
          color: AppColors.textPrimary,
          fontSize: 16,
          fontWeight: FontWeight.w600,
          height: 22 / 16,
        ),
        iconTheme: IconThemeData(color: AppColors.textPrimary, size: 24),
        actionsIconTheme: IconThemeData(color: AppColors.textPrimary, size: 24),
      ),
      navigationBarTheme: NavigationBarThemeData(
        elevation: 0,
        height: 68,
        backgroundColor: AppColors.surface,
        indicatorColor: AppColors.primaryTint,
        indicatorShape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppRadius.md)),
        labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
        iconTheme: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) {
            return IconThemeData(color: AppColors.primary, size: 24);
          }
          return IconThemeData(color: AppColors.textMuted, size: 24);
        }),
        labelTextStyle: WidgetStateProperty.resolveWith((states) {
          final selected = states.contains(WidgetState.selected);
          return _figtree(
            color: selected ? AppColors.primary : AppColors.textMuted,
            fontSize: 12,
            fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
            height: 16 / 12,
          );
        }),
      ),
      cardTheme: CardThemeData(
        color: AppColors.card,
        elevation: 0,
        margin: EdgeInsets.zero,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: radiusLg,
          side: BorderSide(color: AppColors.border),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: AppColors.action,
          foregroundColor: Colors.white,
          disabledBackgroundColor: AppColors.disabled.withValues(alpha: 0.35),
          disabledForegroundColor: Colors.white.withValues(alpha: 0.9),
          elevation: 0,
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 15),
          minimumSize: const Size(48, 52),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(17)),
          textStyle: _figtree(fontWeight: FontWeight.w700, fontSize: 15, height: 18 / 15),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: AppColors.primary,
          disabledForegroundColor: AppColors.disabled,
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
          minimumSize: const Size(48, 48),
          side: BorderSide(color: AppColors.border),
          shape: RoundedRectangleBorder(borderRadius: radiusMd),
          textStyle: _figtree(fontWeight: FontWeight.w600, fontSize: 15),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: AppColors.primary,
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          minimumSize: const Size(48, 40),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppRadius.sm)),
          textStyle: _figtree(fontWeight: FontWeight.w600, fontSize: 14),
        ),
      ),
      iconButtonTheme: IconButtonThemeData(
        style: IconButton.styleFrom(
          foregroundColor: AppColors.textPrimary,
          disabledForegroundColor: AppColors.disabled,
          minimumSize: const Size(48, 48),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppRadius.sm)),
        ),
      ),
      floatingActionButtonTheme: FloatingActionButtonThemeData(
        backgroundColor: AppColors.primary,
        foregroundColor: Colors.white,
        elevation: 2,
        shape: RoundedRectangleBorder(borderRadius: radiusLg),
      ),
      chipTheme: ChipThemeData(
        backgroundColor: AppColors.surfaceSubtle,
        selectedColor: AppColors.primaryTint,
        disabledColor: AppColors.surfaceSubtle,
        labelStyle: _figtree(
          fontWeight: FontWeight.w500,
          fontSize: 14,
          color: AppColors.textPrimary,
        ),
        secondaryLabelStyle: _figtree(
          fontWeight: FontWeight.w600,
          fontSize: 14,
          color: AppColors.primary,
        ),
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 0),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.pill),
          side: BorderSide(color: AppColors.border),
        ),
        side: BorderSide(color: AppColors.border),
        showCheckmark: false,
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: AppColors.surfaceSubtle,
        border: OutlineInputBorder(
          borderRadius: radiusMd,
          borderSide: BorderSide(color: AppColors.border),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: radiusMd,
          borderSide: BorderSide(color: AppColors.border),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: radiusMd,
          borderSide: BorderSide(color: AppColors.primary, width: 1.5),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: radiusMd,
          borderSide: BorderSide(color: AppColors.error),
        ),
        focusedErrorBorder: OutlineInputBorder(
          borderRadius: radiusMd,
          borderSide: BorderSide(color: AppColors.error, width: 1.5),
        ),
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        labelStyle: _figtree(color: AppColors.textMuted, fontWeight: FontWeight.w500, fontSize: 14),
        floatingLabelStyle: _figtree(color: AppColors.primary, fontWeight: FontWeight.w600, fontSize: 14),
        hintStyle: _figtree(color: AppColors.disabled, fontWeight: FontWeight.w400, fontSize: 16),
        errorStyle: _figtree(color: AppColors.error, fontSize: 12, fontWeight: FontWeight.w500),
        prefixIconColor: AppColors.textMuted,
        suffixIconColor: AppColors.textMuted,
      ),
      listTileTheme: ListTileThemeData(
        contentPadding: const EdgeInsets.symmetric(horizontal: AppSpacing.md, vertical: AppSpacing.xxs),
        minVerticalPadding: 10,
        iconColor: AppColors.primary,
        textColor: AppColors.textPrimary,
        titleTextStyle: _figtree(fontWeight: FontWeight.w600, fontSize: 16, color: AppColors.textPrimary),
        subtitleTextStyle: _figtree(fontWeight: FontWeight.w400, fontSize: 14, color: AppColors.textMuted, height: 1.35),
        shape: RoundedRectangleBorder(borderRadius: radiusMd),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: AppColors.surface,
        surfaceTintColor: Colors.transparent,
        elevation: 4,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppRadius.lg)),
        titleTextStyle: _figtree(fontWeight: FontWeight.w700, fontSize: 18, color: AppColors.textPrimary),
        contentTextStyle: _figtree(fontWeight: FontWeight.w400, fontSize: 16, color: AppColors.textMuted, height: 1.45),
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: AppColors.surface,
        surfaceTintColor: Colors.transparent,
        elevation: 4,
        showDragHandle: true,
        dragHandleColor: AppColors.border,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(AppRadius.xl)),
        ),
      ),
      progressIndicatorTheme: ProgressIndicatorThemeData(
        color: AppColors.primary,
        linearTrackColor: AppColors.border,
        circularTrackColor: AppColors.border,
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: AppColors.navy,
        contentTextStyle: _figtree(color: Colors.white, fontWeight: FontWeight.w500, fontSize: 14),
        shape: RoundedRectangleBorder(borderRadius: radiusMd),
        elevation: 2,
      ),
      tabBarTheme: TabBarThemeData(
        labelColor: AppColors.primary,
        unselectedLabelColor: AppColors.textMuted,
        indicatorColor: AppColors.primary,
        indicatorSize: TabBarIndicatorSize.label,
        labelStyle: _figtree(fontWeight: FontWeight.w600, fontSize: 14),
        unselectedLabelStyle: _figtree(fontWeight: FontWeight.w500, fontSize: 14),
        dividerColor: AppColors.border,
      ),
      switchTheme: SwitchThemeData(
        thumbColor: const WidgetStatePropertyAll(Colors.white),
        trackColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) return AppColors.secondary;
          return AppColors.border;
        }),
      ),
      checkboxTheme: CheckboxThemeData(
        fillColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) return AppColors.primary;
          return Colors.transparent;
        }),
        side: BorderSide(color: AppColors.border, width: 1.5),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(4)),
      ),
      textTheme: textTheme,
    );
  }

}

TextStyle _figtree({Color? color, double? fontSize, FontWeight? fontWeight, double? height, double? letterSpacing}) =>
    TextStyle(fontFamily: 'Figtree', color: color, fontSize: fontSize, fontWeight: fontWeight, height: height, letterSpacing: letterSpacing);
