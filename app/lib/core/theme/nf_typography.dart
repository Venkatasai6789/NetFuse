import 'package:material_ui/material_ui.dart';

/// NetFuse typography scale (DS §3.4 & §7.2).
/// Bundled OFL variable fonts: Geist, GeistMono, Doto.
class NfType {
  const NfType._();

  static const String doto = 'Doto';
  static const String geist = 'Geist';
  static const String mono = 'GeistMono';

  static const List<FontFeature> tabular = [FontFeature.tabularFigures()];

  /// `display.hero` — Doto 96/96, wght 700, ROND 100.
  static TextStyle displayHero(Color color, {double size = 96}) => TextStyle(
        fontFamily: doto,
        fontSize: size,
        height: 1.0,
        letterSpacing: 0,
        color: color,
        fontFeatures: tabular,
        fontVariations: const [
          FontVariation('wght', 700),
          FontVariation('ROND', 100),
        ],
      );

  /// `display.metric` — Doto 64/64, wght 600, ROND 100.
  static TextStyle displayMetric(Color color, {double size = 64}) => TextStyle(
        fontFamily: doto,
        fontSize: size,
        height: 1.0,
        letterSpacing: 0,
        color: color,
        fontFeatures: tabular,
        fontVariations: const [
          FontVariation('wght', 600),
          FontVariation('ROND', 100),
        ],
      );

  /// `number.xl` — Geist 40/44 Medium tabular.
  static TextStyle numberXl(Color color, {double size = 40}) => TextStyle(
        fontFamily: geist,
        fontSize: size,
        height: 44 / 40,
        letterSpacing: -0.5,
        fontWeight: FontWeight.w500,
        color: color,
        fontFeatures: tabular,
      );

  /// `number.l` — Geist 26/32 Medium tabular.
  static TextStyle numberL(Color color, {double size = 26}) => TextStyle(
        fontFamily: geist,
        fontSize: size,
        height: 32 / 26,
        letterSpacing: -0.3,
        fontWeight: FontWeight.w500,
        color: color,
        fontFeatures: tabular,
      );

  /// `title.l` — Geist 20/28 Medium.
  static TextStyle titleL(Color color) => TextStyle(
        fontFamily: geist,
        fontSize: 20,
        height: 28 / 20,
        letterSpacing: -0.2,
        fontWeight: FontWeight.w500,
        color: color,
      );

  /// `title.m` — Geist 16/24 Medium.
  static TextStyle titleM(Color color) => TextStyle(
        fontFamily: geist,
        fontSize: 16,
        height: 24 / 16,
        letterSpacing: 0,
        fontWeight: FontWeight.w500,
        color: color,
      );

  /// Button label — Geist 15/20 Medium (DS NF-02).
  static TextStyle button(Color color) => TextStyle(
        fontFamily: geist,
        fontSize: 15,
        height: 20 / 15,
        letterSpacing: 0,
        fontWeight: FontWeight.w500,
        color: color,
      );

  /// `body.m` — Geist 14/20 Regular.
  static TextStyle bodyM(Color color, {FontWeight weight = FontWeight.w400}) =>
      TextStyle(
        fontFamily: geist,
        fontSize: 14,
        height: 20 / 14,
        letterSpacing: 0,
        fontWeight: weight,
        color: color,
      );

  /// `body.s` — Geist 12/16 Regular (minimum UI body text size 12 sp).
  static TextStyle bodyS(Color color, {FontWeight weight = FontWeight.w400}) =>
      TextStyle(
        fontFamily: geist,
        fontSize: 12,
        height: 16 / 12,
        letterSpacing: 0.1,
        fontWeight: weight,
        color: color,
      );

  /// `label.mono` — Geist Mono 12/16 Medium.
  static TextStyle labelMono(Color color) => TextStyle(
        fontFamily: mono,
        fontSize: 12,
        height: 16 / 12,
        letterSpacing: 0.4,
        fontWeight: FontWeight.w500,
        color: color,
        fontFeatures: tabular,
      );

  /// `chip.mono` — Geist Mono 11/14 UPPERCASE Medium (pills & inline chips).
  static TextStyle chipMono(Color color) => TextStyle(
        fontFamily: mono,
        fontSize: 11,
        height: 14 / 11,
        letterSpacing: 0.8,
        fontWeight: FontWeight.w500,
        color: color,
        fontFeatures: tabular,
      );

  /// `unit.sup` — Geist 14 raised 6 dp for "8ʰ 32ᵐ" / "186 ᴹᵇᵖˢ" (DS §3.4 & REF-D2).
  static TextStyle unitSup(Color color) => TextStyle(
        fontFamily: geist,
        fontSize: 13,
        height: 1.0,
        fontWeight: FontWeight.w400,
        color: color,
      );

  /// Clamps system text scale at 1.3x for hero & tile numerals (DS §3.4).
  static TextScaler clampedNumeralScaler(BuildContext context) {
    final current = MediaQuery.textScalerOf(context);
    return current.clamp(minScaleFactor: 1.0, maxScaleFactor: 1.3);
  }
}
