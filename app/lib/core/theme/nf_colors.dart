import 'package:material_ui/material_ui.dart';

/// NetFuse design-system colour tokens (PALETTE §§4–5, 9, 12).
/// Obsidian (dark) is the default theme; Frost (light) is derived from REF-L1/L2.
@immutable
class NfColors extends ThemeExtension<NfColors> {
  const NfColors({
    required this.isDark,
    required this.canvas,
    required this.canvasTop,
    required this.canvasMid,
    required this.canvasBottom,
    required this.surface1,
    required this.surface2,
    required this.surface3,
    required this.surface4,
    required this.surface5,
    required this.borderSubtle,
    required this.borderDefault,
    required this.borderHighlight,
    required this.borderStrong,
    required this.scrim,
    required this.tabBarBg,
    required this.tabBarBorder,
    required this.tabBarInactive,
    required this.textPrimary,
    required this.textNumeral,
    required this.textSecondary,
    required this.textTertiary,
    required this.textDisabled,
    required this.textInverse,
    required this.tickerMuted,
    required this.inactiveTick,
    required this.primary,
    required this.primaryPressed,
    required this.primaryContainer,
    required this.onPrimary,
    required this.violet,
    required this.mint,
    required this.sky,
    required this.amber,
    required this.coral,
    required this.coralStroke,
    required this.dangerFill,
    required this.successFill,
    required this.warningFill,
    required this.linkWifi,
    required this.linkCellular,
    required this.linkEthernet,
    required this.linkBluetooth,
    required this.inbound,
    required this.outbound,
    required this.chartViolet,
    required this.dialDotAccent,
    required this.track,
    required this.lightCardShadow,
  });

  final bool isDark;
  final Color canvas;
  final Color canvasTop;
  final Color canvasMid;
  final Color canvasBottom;
  final Color surface1;
  final Color surface2;
  final Color surface3;
  final Color surface4;
  final Color surface5;
  final Color borderSubtle;
  final Color borderDefault;
  final Color borderHighlight;
  final Color borderStrong;
  final Color scrim;
  final Color tabBarBg;
  final Color tabBarBorder;
  final Color tabBarInactive;
  final Color textPrimary;
  final Color textNumeral;
  final Color textSecondary;
  final Color textTertiary;
  final Color textDisabled;
  final Color textInverse;
  final Color tickerMuted;
  final Color inactiveTick;
  final Color primary;
  final Color primaryPressed;
  final Color primaryContainer;
  final Color onPrimary;
  final Color violet;
  final Color mint;
  final Color sky;
  final Color amber;
  final Color coral;
  final Color coralStroke;
  final Color dangerFill;
  final Color successFill;
  final Color warningFill;
  final Color linkWifi;
  final Color linkCellular;
  final Color linkEthernet;
  final Color linkBluetooth;
  final Color inbound;
  final Color outbound;
  final Color chartViolet;
  final Color dialDotAccent;
  final Color track;
  final Color lightCardShadow;

  /// Pure transparent token so feature code never needs Colors.transparent.
  static const Color transparent = Color(0x00000000);

  /// Pure white token for bright-on-glow and destructive fills.
  static const Color pureWhite = Color(0xFFFFFFFF);

  /// Pure near-black ink for high-contrast chips on bright dark accents.
  static const Color pureInk = Color(0xFF0A0A0A);

  /// Original sampled logo.png blue for launcher badge parity (CONFLICTS C4).
  static const Color logoBrandBlue = Color(0xFF6E8EFD);

  /// Dark theme (default): Obsidian — PALETTE §4 & §12.
  static const NfColors obsidian = NfColors(
    isDark: true,
    canvas: Color(0xFF0E0E0F),
    canvasTop: Color(0xFF0E0E0F),
    canvasMid: Color(0xFF0E0E0F),
    canvasBottom: Color(0xFF0E0E0F),
    surface1: Color(0xFF141415),
    surface2: Color(0xFF1B1B1C),
    surface3: Color(0xFF242425),
    surface4: Color(0xFF2E2E30),
    surface5: Color(0xFF38383A),
    borderSubtle: Color(0x0FFFFFFF),
    borderDefault: Color(0x1AFFFFFF),
    borderHighlight: Color(0x29FFFFFF),
    borderStrong: Color(0xFF6B6B70),
    scrim: Color(0x99000000),
    tabBarBg: Color(0xFF242425),
    tabBarBorder: Color(0x1AFFFFFF),
    tabBarInactive: Color(0xFFA6A6AB),
    textPrimary: Color(0xFFF5F5F6),
    textNumeral: Color(0xFFFFFFFF),
    textSecondary: Color(0xFFA6A6AB),
    textTertiary: Color(0xFF8A8A90),
    textDisabled: Color(0xFF55555A),
    textInverse: Color(0xFF0A0A0A),
    tickerMuted: Color(0xFF676768),
    inactiveTick: Color(0xFF4A4A4F),
    primary: Color(0xFF7B93FF),
    primaryPressed: Color(0xFF6680F5),
    primaryContainer: Color(0x297B93FF),
    onPrimary: Color(0xFF0A0A0A),
    violet: Color(0xFF7782FD),
    mint: Color(0xFF7EFFD1),
    sky: Color(0xFF87CCFF),
    amber: Color(0xFFFFBE3D),
    coral: Color(0xFFFF6B5E),
    coralStroke: Color(0xFFFF4A3C),
    dangerFill: Color(0xFFC8372D),
    successFill: Color(0xFF7EFFD1),
    warningFill: Color(0xFFFFBE3D),
    linkWifi: Color(0xFF87CCFF),
    linkCellular: Color(0xFF9D8CFF),
    linkEthernet: Color(0xFF7EFFD1),
    linkBluetooth: Color(0xFFFF9EC4),
    inbound: Color(0xFF7B93FF),
    outbound: Color(0xFFFFBE3D),
    chartViolet: Color(0xFF7782FD),
    dialDotAccent: Color(0xFF7782FD),
    track: Color(0xFF242425),
    lightCardShadow: Color(0x00000000),
  );

  /// Light theme: Frost — PALETTE §5 & §12 (lavender wash from REF-L1/L2).
  static const NfColors frost = NfColors(
    isDark: false,
    canvas: Color(0xFFF1F4FF),
    canvasTop: Color(0xFFDDE6FD),
    canvasMid: Color(0xFFF1F4FF),
    canvasBottom: Color(0xFFFFFFFF),
    surface1: Color(0xFFFFFFFF),
    surface2: Color(0xFFF6F8FF),
    surface3: Color(0xFFE8EDFF),
    surface4: Color(0xFFFFFFFF),
    surface5: Color(0xFFFFFFFF),
    borderSubtle: Color(0xFFEBF0FF),
    borderDefault: Color(0xFFE3E8F5),
    borderHighlight: Color(0x00FFFFFF),
    borderStrong: Color(0xFF7A86A6),
    scrim: Color(0x66000000),
    tabBarBg: Color(0xFF101010),
    tabBarBorder: Color(0x1AFFFFFF),
    tabBarInactive: Color(0xFFA6A6AB),
    textPrimary: Color(0xFF0C0F11),
    textNumeral: Color(0xFF0C0F11),
    textSecondary: Color(0xFF4A5568),
    textTertiary: Color(0xFF5E6572),
    textDisabled: Color(0xFF9AA3B5),
    textInverse: Color(0xFFFFFFFF),
    tickerMuted: Color(0xFF8A94A6),
    inactiveTick: Color(0xFFD8E1F8),
    primary: Color(0xFF2765FF),
    primaryPressed: Color(0xFF1F55D6),
    primaryContainer: Color(0xFFE8EDFF),
    onPrimary: Color(0xFFFFFFFF),
    violet: Color(0xFF5B4BD0),
    mint: Color(0xFF157515),
    sky: Color(0xFF0B6FB8),
    amber: Color(0xFF9A6200),
    coral: Color(0xFFCE1212),
    coralStroke: Color(0xFFCE1212),
    dangerFill: Color(0xFFCE1212),
    successFill: Color(0xFF1FA35C),
    warningFill: Color(0xFFF5AF00),
    linkWifi: Color(0xFF1C7FD0),
    linkCellular: Color(0xFF6A55E0),
    linkEthernet: Color(0xFF0E8F6B),
    linkBluetooth: Color(0xFFB0306B),
    inbound: Color(0xFF3C73FE),
    outbound: Color(0xFFB87300),
    chartViolet: Color(0xFF7B63D8),
    dialDotAccent: Color(0xFF8E92E7),
    track: Color(0xFFEBF0FF),
    lightCardShadow: Color(0x0F2765FF),
  );

  /// Screen background decoration: flat neutral canvas in Obsidian, lavender-to-white wash in Frost.
  BoxDecoration get canvasDecoration => isDark
      ? BoxDecoration(color: canvas)
      : BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomCenter,
            colors: [canvasTop, canvasMid, canvasBottom],
            stops: const [0.0, 0.35, 0.70],
          ),
        );

  /// Top sheen gradient for Obsidian glass tiles (L2) per DS §3.3 & REF-D2.
  LinearGradient get glassTopHighlight => LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: isDark
            ? [const Color(0x14FFFFFF), const Color(0x00FFFFFF)]
            : [const Color(0x00FFFFFF), const Color(0x00FFFFFF)],
        stops: const [0.0, 0.40],
      );

  /// Soft drop shadow only in Frost (never on Obsidian — PALETTE §3).
  List<BoxShadow> get cardShadows => isDark
      ? const []
      : [
          BoxShadow(
            color: lightCardShadow,
            blurRadius: 16,
            offset: const Offset(0, 4),
          ),
        ];

  @override
  NfColors copyWith() => this;

  @override
  NfColors lerp(ThemeExtension<NfColors>? other, double t) {
    if (other is! NfColors) return this;
    return t < 0.5 ? this : other;
  }
}

extension NfColorsX on BuildContext {
  NfColors get nf => Theme.of(this).extension<NfColors>() ?? NfColors.obsidian;
}
