import 'package:material_ui/material_ui.dart';

import '../../data/bridge/bond_api.g.dart';

/// Eight canonical tunnel glow states from PALETTE §7.2.
enum GlowKind {
  bonded,
  degraded,
  singlePath,
  connecting,
  reconnecting,
  failed,
  security,
  idle,
}

@immutable
class GlowSpec {
  const GlowSpec({
    required this.fade,
    required this.mid,
    required this.core,
    required this.lightWash,
    required this.accent,
    this.pulse = Duration.zero,
    this.animated = true,
    this.isShimmer = false,
  });

  final Color fade;
  final Color mid;
  final Color core;
  final Color lightWash;
  final Color accent;
  final Duration pulse;
  final bool animated;
  final bool isShimmer;
}

/// Exact glow stops sampled/derived from REF-D1 and specified in PALETTE §7.2 & §5.
const Map<GlowKind, GlowSpec> glowSpecs = <GlowKind, GlowSpec>{
  GlowKind.bonded: GlowSpec(
    fade: Color(0xFF161818),
    mid: Color(0xFF46665C),
    core: Color(0xFF5D8D7D),
    lightWash: Color(0xFFD6F5EA),
    accent: Color(0xFF7EFFD1),
    pulse: Duration(seconds: 6),
  ),
  GlowKind.degraded: GlowSpec(
    fade: Color(0xFF1F1B14),
    mid: Color(0xFF5E4519),
    core: Color(0xFFA8792A),
    lightWash: Color(0xFFFFF0CF),
    accent: Color(0xFFFFBE3D),
    pulse: Duration(seconds: 3),
  ),
  GlowKind.singlePath: GlowSpec(
    fade: Color(0xFF14181D),
    mid: Color(0xFF2A4C6B),
    core: Color(0xFF3F7FB5),
    lightWash: Color(0xFFDCEEFF),
    accent: Color(0xFF87CCFF),
    animated: false,
  ),
  GlowKind.connecting: GlowSpec(
    fade: Color(0xFF1C1C26),
    mid: Color(0xFF43436E),
    core: Color(0xFF5B5DB7),
    lightWash: Color(0xFFE2E4FF),
    accent: Color(0xFF7782FD),
    pulse: Duration(milliseconds: 2400),
    isShimmer: true,
  ),
  GlowKind.reconnecting: GlowSpec(
    fade: Color(0xFF1F1B14),
    mid: Color(0xFF5E4519),
    core: Color(0xFFA8792A),
    lightWash: Color(0xFFFFF0CF),
    accent: Color(0xFFFFBE3D),
    pulse: Duration(milliseconds: 1600),
  ),
  GlowKind.failed: GlowSpec(
    fade: Color(0xFF1F1A1A),
    mid: Color(0xFF6E5350),
    core: Color(0xFF9C4039),
    lightWash: Color(0xFFFFDDD9),
    accent: Color(0xFFFF6B5E),
    animated: false,
  ),
  GlowKind.security: GlowSpec(
    fade: Color(0xFF1F1A1A),
    mid: Color(0xFF7E3430),
    core: Color(0xFFB8453B),
    lightWash: Color(0xFFFFCEC8),
    accent: Color(0xFFFF6B5E),
    animated: false, // Security glow NEVER animates (PALETTE §7.2, §11).
  ),
  GlowKind.idle: GlowSpec(
    fade: Color(0xFF161617),
    mid: Color(0xFF2E2E30),
    core: Color(0xFF4A4A4F),
    lightWash: Color(0xFFE9ECF4),
    accent: Color(0xFF7B93FF),
    animated: false,
  ),
};

/// Exhaustive TunnelPhase -> GlowKind mapper (PALETTE §12).
GlowKind glowFor(
  TunnelPhase phase, {
  bool securityError = false,
  bool smartModeBestSingle = false,
}) =>
    switch (phase) {
      TunnelPhase.bonded =>
        smartModeBestSingle ? GlowKind.singlePath : GlowKind.bonded,
      TunnelPhase.degraded => GlowKind.degraded,
      TunnelPhase.singlePath => GlowKind.singlePath,
      TunnelPhase.preparing ||
      TunnelPhase.discoveringLinks ||
      TunnelPhase.handshaking =>
        GlowKind.connecting,
      TunnelPhase.reconnecting => GlowKind.reconnecting,
      TunnelPhase.failed => securityError ? GlowKind.security : GlowKind.failed,
      TunnelPhase.idle || TunnelPhase.disconnecting => GlowKind.idle,
    };
