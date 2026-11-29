import 'package:material_ui/material_ui.dart';

import 'nf_colors.dart';
import 'nf_typography.dart';

/// Builds NetFuse Material 3 ThemeData with stock Material tells suppressed
/// (no default splash/ripple, no surface elevation tint, custom Geist type).
class NfTheme {
  const NfTheme._();

  static ThemeData obsidian() => _build(NfColors.obsidian, Brightness.dark);
  static ThemeData frost() => _build(NfColors.frost, Brightness.light);

  static ThemeData _build(NfColors nf, Brightness brightness) {
    final baseScheme = ColorScheme(
      brightness: brightness,
      primary: nf.primary,
      onPrimary: nf.onPrimary,
      secondary: nf.violet,
      onSecondary: nf.onPrimary,
      error: nf.coral,
      onError: NfColors.pureWhite,
      surface: nf.surface1,
      onSurface: nf.textPrimary,
      outline: nf.borderStrong,
      outlineVariant: nf.borderDefault,
    );

    return ThemeData(
      useMaterial3: true,
      brightness: brightness,
      colorScheme: baseScheme,
      scaffoldBackgroundColor: nf.canvas,
      canvasColor: nf.canvas,
      fontFamily: NfType.geist,
      splashFactory: NoSplash.splashFactory,
      splashColor: NfColors.transparent,
      highlightColor: NfColors.transparent,
      hoverColor: NfColors.transparent,
      dividerColor: nf.borderSubtle,
      textTheme: TextTheme(
        displayLarge: NfType.displayHero(nf.textNumeral),
        displayMedium: NfType.displayMetric(nf.textNumeral),
        headlineMedium: NfType.numberXl(nf.textPrimary),
        headlineSmall: NfType.numberL(nf.textPrimary),
        titleLarge: NfType.titleL(nf.textPrimary),
        titleMedium: NfType.titleM(nf.textPrimary),
        bodyMedium: NfType.bodyM(nf.textPrimary),
        bodySmall: NfType.bodyS(nf.textSecondary),
        labelMedium: NfType.labelMono(nf.textSecondary),
        labelSmall: NfType.chipMono(nf.textSecondary),
      ),
      pageTransitionsTheme: const PageTransitionsTheme(
        builders: {
          TargetPlatform.android: FadeForwardsPageTransitionsBuilder(),
        },
      ),
      extensions: [nf],
    );
  }
}
