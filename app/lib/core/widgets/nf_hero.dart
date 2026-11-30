import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/scheduler.dart';
import 'package:material_ui/material_ui.dart';

import '../../data/bridge/bond_api.g.dart';
import '../theme/theme.dart';
import 'nf_icons.dart';

/// NF-10 · Signature 6-layer Glow Header Card (PALETTE §7.1, REF-D1).
/// - Obsidian: surface1 base, 4-stop vertical gradient, bottom-centered radial bloom,
///   3% procedural film grain (anti-banding), 1 px glass top highlight, 24 dp overlap hook.
/// - Frost: soft daylight state wash (PALETTE §5).
/// - Security glow NEVER animates, even when reduce-motion is off.
class NfGlowCard extends StatefulWidget {
  const NfGlowCard({
    super.key,
    required this.kind,
    required this.child,
    this.minHeight = 320,
    this.topAppBar,
    this.bottomPadding = NfSpace.s32,
    this.topCorners = false,
    this.activity = 0.0,
    this.speedMbps = 0.0,
  });

  final GlowKind kind;
  final Widget child;
  final double minHeight;
  final Widget? topAppBar;
  final double bottomPadding;
  final bool topCorners;
  final double activity;
  final double speedMbps;

  @override
  State<NfGlowCard> createState() => _NfGlowCardState();
}

class _NfGlowCardState extends State<NfGlowCard>
    with SingleTickerProviderStateMixin {
  late final Ticker _ticker;
  final ValueNotifier<double> _phaseNotifier = ValueNotifier<double>(0.5);
  Duration _lastElapsed = Duration.zero;
  double _phase = 0.25;
  bool _reduceMotion = false;

  @override
  void initState() {
    super.initState();
    _ticker = createTicker(_onTick);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _reduceMotion = MediaQuery.disableAnimationsOf(context);
    _syncAnimation();
  }

  @override
  void didUpdateWidget(NfGlowCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.kind != widget.kind) {
      _syncAnimation();
    }
  }

  double _speedFactor() {
    if (widget.speedMbps > 0.01) {
      return (math.log(1.0 + widget.speedMbps) / math.log(301.0)).clamp(0.0, 1.0);
    }
    return widget.activity.clamp(0.0, 1.0);
  }

  void _onTick(Duration elapsed) {
    if (_lastElapsed == Duration.zero) {
      _lastElapsed = elapsed;
      return;
    }
    final dtMs = (elapsed - _lastElapsed).inMicroseconds / 1000.0;
    _lastElapsed = elapsed;
    if (dtMs <= 0) return;

    final spec = glowSpecs[widget.kind]!;
    final double periodMs;
    if (widget.kind == GlowKind.bonded) {
      // Smoothly accelerates emerald sweep cadence as real-time internet speed increases:
      // 5.0 s calm idle -> 2.4 s moderate (Usage rhythm) -> 1.25 s high speed.
      periodMs = 5000.0 - _speedFactor() * 3750.0;
    } else {
      periodMs = spec.pulse.inMilliseconds.toDouble().clamp(400.0, 10000.0);
    }

    _phase = (_phase + (dtMs / periodMs)) % 1.0;
    _phaseNotifier.value = _phase;
  }

  void _syncAnimation() {
    final spec = glowSpecs[widget.kind]!;
    final shouldRun = spec.animated && spec.pulse > Duration.zero && !_reduceMotion;
    if (!shouldRun) {
      if (_ticker.isActive) {
        _ticker.stop();
      }
      _lastElapsed = Duration.zero;
      _phaseNotifier.value = 0.5;
      return;
    }
    if (!_ticker.isActive) {
      _lastElapsed = Duration.zero;
      unawaited(_ticker.start());
    }
  }

  @override
  void dispose() {
    _ticker.dispose();
    _phaseNotifier.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final nf = context.nf;
    final spec = glowSpecs[widget.kind]!;
    final reduce = MediaQuery.disableAnimationsOf(context);
    final shouldAnimate = spec.animated && !reduce && spec.pulse > Duration.zero;
    final borderRadius = widget.topCorners
        ? NfRadius.brXl
        : const BorderRadius.vertical(bottom: Radius.circular(NfRadius.xl));

    return RepaintBoundary(
      child: AnimatedContainer(
        duration: reduce ? NfMotion.quick : NfMotion.emphasis,
        curve: NfMotion.standard,
        constraints: BoxConstraints(minHeight: widget.minHeight),
        decoration: BoxDecoration(
          color: nf.surface1,
          borderRadius: borderRadius,
          border: nf.isDark ? Border.all(color: nf.borderDefault) : null,
          gradient: nf.isDark
              ? LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [spec.fade, spec.fade, spec.mid, spec.core],
                  stops: const [0.0, 0.38, 0.72, 1.0],
                )
              : LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomCenter,
                  colors: [spec.lightWash, nf.canvasMid, nf.canvasBottom],
                  stops: const [0.0, 0.55, 1.0],
                ),
        ),
        clipBehavior: Clip.antiAlias,
        child: Stack(
          children: [
            // Layer 3: Speed-reactive sweeping aurora glow (Obsidian) + daylight wash breath (Frost).
            // Security glow & reduce-motion stay strictly static.
            if (nf.isDark)
              Positioned.fill(
                child: IgnorePointer(
                  child: ValueListenableBuilder<double>(
                    valueListenable: _phaseNotifier,
                    builder: (context, tVal, _) {
                      final t = shouldAnimate ? tVal : 0.5;
                      final energy = _speedFactor();
                      final isBondedSweep = widget.kind == GlowKind.bonded;
                      final wave = 0.5 + 0.5 * math.sin(t * math.pi * 2);
                      final sweep = math.sin(t * math.pi * 2);
                      final counterSweep = math.cos(t * math.pi * 2);

                      final primaryOpacity = spec.isShimmer
                          ? 0.60
                          : isBondedSweep
                              ? (0.48 + energy * 0.26 + (wave - 0.5) * 0.14).clamp(0.42, 0.84)
                              : (0.46 + (wave - 0.5) * 0.22 + energy * 0.10).clamp(0.36, 0.76);
                      final primaryRadius = spec.isShimmer
                          ? 1.10
                          : isBondedSweep
                              ? (1.02 + energy * 0.22 + wave * 0.08)
                              : (0.98 + wave * 0.18 + energy * 0.08);
                      final centerX = spec.isShimmer
                          ? -0.65 + t * 2.3
                          : isBondedSweep
                              ? sweep * (0.48 + energy * 0.30)
                              : sweep * 0.16;
                      final centerY = spec.isShimmer
                          ? 1.06
                          : isBondedSweep
                              ? (1.04 - energy * 0.08 - wave * 0.05)
                              : (1.08 - wave * 0.10);
                      final haloAlpha = spec.animated
                          ? (0.05 + wave * 0.06 + energy * 0.11).clamp(0.05, 0.24)
                          : 0.06;
                      final rimPeak = (0.5 + (centerX * 0.36)).clamp(0.14, 0.86);
                      final rimAlpha = spec.animated
                          ? (0.20 + wave * 0.18 + energy * 0.26).clamp(0.16, 0.66)
                          : 0.18;

                      return Stack(
                        fit: StackFit.expand,
                        children: [
                          // Primary bottom-horizon sweeping emerald / state bloom
                          Opacity(
                            opacity: primaryOpacity,
                            child: DecoratedBox(
                              decoration: BoxDecoration(
                                gradient: RadialGradient(
                                  center: Alignment(centerX, centerY),
                                  radius: primaryRadius,
                                  colors: [
                                    spec.accent.withValues(alpha: 0.42 + energy * 0.16),
                                    spec.core,
                                    spec.mid.withValues(alpha: 0.46),
                                    NfColors.transparent,
                                  ],
                                  stops: const [0.0, 0.22, 0.60, 1.0],
                                ),
                              ),
                            ),
                          ),
                          // Counter-drifting secondary corner depth bloom (Usage / Body Age parallax)
                          if (isBondedSweep || spec.isShimmer)
                            DecoratedBox(
                              decoration: BoxDecoration(
                                gradient: RadialGradient(
                                  center: Alignment(-centerX * 0.72, 0.96 + counterSweep * 0.05),
                                  radius: 0.86 + energy * 0.14,
                                  colors: [
                                    spec.accent.withValues(alpha: 0.14 + energy * 0.12),
                                    spec.core.withValues(alpha: 0.24),
                                    NfColors.transparent,
                                  ],
                                  stops: const [0.0, 0.42, 1.0],
                                ),
                              ),
                            ),
                          // Subtle atmospheric halo behind the center gauge rising with speed
                          DecoratedBox(
                            decoration: BoxDecoration(
                              gradient: RadialGradient(
                                center: Alignment(centerX * 0.35, 0.12 - wave * 0.06),
                                radius: 0.82 + energy * 0.14,
                                colors: [
                                  spec.accent.withValues(alpha: haloAlpha),
                                  NfColors.transparent,
                                ],
                                stops: const [0.0, 1.0],
                              ),
                            ),
                          ),
                          // Luminous bottom-horizon sweeping rim above the stacked sheet
                          Align(
                            alignment: Alignment.bottomCenter,
                            child: Container(
                              height: 2.0,
                              decoration: BoxDecoration(
                                gradient: LinearGradient(
                                  colors: [
                                    NfColors.transparent,
                                    spec.core.withValues(alpha: rimAlpha * 0.55),
                                    spec.accent.withValues(alpha: rimAlpha),
                                    spec.core.withValues(alpha: rimAlpha * 0.55),
                                    NfColors.transparent,
                                  ],
                                  stops: [
                                    0.02,
                                    (rimPeak - 0.16).clamp(0.04, 0.94),
                                    rimPeak,
                                    (rimPeak + 0.16).clamp(0.06, 0.96),
                                    0.98,
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ],
                      );
                    },
                  ),
                ),
              )
            else if (shouldAnimate)
              Positioned.fill(
                child: IgnorePointer(
                  child: ValueListenableBuilder<double>(
                    valueListenable: _phaseNotifier,
                    builder: (context, tVal, _) {
                      final wave = 0.5 + 0.5 * math.sin(tVal * math.pi * 2);
                      final energy = _speedFactor();
                      return DecoratedBox(
                        decoration: BoxDecoration(
                          gradient: RadialGradient(
                            center: Alignment(math.sin(tVal * math.pi * 2) * 0.45, 0.96),
                            radius: 0.95 + wave * 0.16 + energy * 0.10,
                            colors: [
                              spec.accent.withValues(alpha: 0.12 + wave * 0.08 + energy * 0.08),
                              NfColors.transparent,
                            ],
                          ),
                        ),
                      );
                    },
                  ),
                ),
              ),
            // Layer 4: Subtle 3% monochrome grain (stops OLED banding — PALETTE §7.1)
            if (nf.isDark)
              const Positioned.fill(
                child: IgnorePointer(
                  child: RepaintBoundary(
                    child: CustomPaint(painter: _OledGrainPainter()),
                  ),
                ),
              ),
            // Layer 5: 1 px top glass edge highlight
            if (nf.isDark)
              Positioned.fill(
                child: IgnorePointer(
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      borderRadius: borderRadius,
                      gradient: nf.glassTopHighlight,
                    ),
                  ),
                ),
              ),
            // Foreground slots
            Padding(
              padding: EdgeInsets.only(bottom: widget.bottomPadding),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (widget.topAppBar != null) widget.topAppBar!,
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: NfSpace.xl),
                    child: widget.child,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _OledGrainPainter extends CustomPainter {
  const _OledGrainPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final rng = math.Random(1337);
    final lightDot = Paint()..color = NfColors.pureWhite.withValues(alpha: 0.025);
    final darkDot = Paint()..color = NfColors.pureInk.withValues(alpha: 0.03);
    final count = ((size.width * size.height) / 900).round().clamp(80, 420);
    for (var i = 0; i < count; i++) {
      final x = rng.nextDouble() * size.width;
      final y = rng.nextDouble() * size.height;
      canvas.drawRect(
        Rect.fromLTWH(x, y, 1.5, 1.5),
        i.isEven ? lightDot : darkDot,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _OledGrainPainter oldDelegate) => false;
}

/// Reusable shorter hero header for Links, Usage, and Settings tabs (NAV §6).
class NfTabHero extends StatelessWidget {
  const NfTabHero({
    super.key,
    required this.kind,
    required this.title,
    this.trailing,
    this.subtitleWidget,
    this.centerWidget,
  });

  final GlowKind kind;
  final String title;
  final Widget? trailing;
  final Widget? subtitleWidget;
  final Widget? centerWidget;

  @override
  Widget build(BuildContext context) {
    final nf = context.nf;
    return NfGlowCard(
      kind: kind,
      minHeight: centerWidget != null ? 210 : 136,
      bottomPadding: NfSpace.s32 + NfSpace.sm,
      child: SafeArea(
        bottom: false,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const SizedBox(height: NfSpace.md),
            Row(
              children: [
                Expanded(
                  child: Text(
                    title,
                    style: NfType.titleL(nf.textPrimary),
                  ),
                ),
                ?trailing,
              ],
            ),
            if (subtitleWidget != null) ...[
              const SizedBox(height: NfSpace.sm),
              subtitleWidget!,
            ],
            if (centerWidget != null) ...[
              const SizedBox(height: NfSpace.md),
              Center(child: centerWidget!),
            ],
          ],
        ),
      ),
    );
  }
}

/// Stacked sheet container overlapping [NfGlowCard] by 24 dp (PALETTE §7.1, DS §3.1).
class NfStackedSheet extends StatelessWidget {
  const NfStackedSheet({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.fromLTRB(
      NfSpace.screenPad,
      NfSpace.xl,
      NfSpace.screenPad,
      NfSpace.scrollBottomClearance,
    ),
  });

  final Widget child;
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) {
    final nf = context.nf;
    return Transform.translate(
      offset: const Offset(0, -NfSpace.sheetOverlap),
      child: Container(
        width: double.infinity,
        decoration: BoxDecoration(
          color: nf.isDark ? nf.canvas : nf.surface2,
          borderRadius: const BorderRadius.vertical(
            top: Radius.circular(NfRadius.xl),
          ),
          border: nf.isDark
              ? Border(
                  top: BorderSide(color: nf.borderHighlight, width: 1),
                )
              : null,
        ),
        padding: padding,
        child: child,
      ),
    );
  }
}

/// NF-60 · Home Connect Orb (96 dp circular control in idle/failed/connecting states).
class NfConnectOrb extends StatefulWidget {
  const NfConnectOrb({
    super.key,
    required this.phase,
    required this.onConnect,
    required this.onCancel,
    this.progressCaption,
    this.showSlowHint = false,
  });

  final TunnelPhase phase;
  final VoidCallback onConnect;
  final VoidCallback onCancel;
  final String? progressCaption;
  final bool showSlowHint;

  @override
  State<NfConnectOrb> createState() => _NfConnectOrbState();
}

class _NfConnectOrbState extends State<NfConnectOrb> {
  bool _pressed = false;

  bool get _isConnecting =>
      widget.phase == TunnelPhase.preparing ||
      widget.phase == TunnelPhase.discoveringLinks ||
      widget.phase == TunnelPhase.handshaking ||
      widget.phase == TunnelPhase.reconnecting;

  @override
  Widget build(BuildContext context) {
    final nf = context.nf;
    final isFailed = widget.phase == TunnelPhase.failed;

    final String label = switch (widget.phase) {
      TunnelPhase.failed => 'Retry',
      TunnelPhase.preparing ||
      TunnelPhase.discoveringLinks ||
      TunnelPhase.handshaking ||
      TunnelPhase.reconnecting =>
        'Cancel',
      _ => 'Connect',
    };

    final String hint = _isConnecting
        ? 'Double tap to cancel connection'
        : 'Double tap to connect';

    final Color ringAccent = isFailed
        ? nf.coral
        : (_isConnecting ? nf.violet : nf.primary);

    return Semantics(
      button: true,
      label: label,
      hint: hint,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapDown: (_) => setState(() => _pressed = true),
        onTapUp: (_) => setState(() => _pressed = false),
        onTapCancel: () => setState(() => _pressed = false),
        onTap: () {
          unawaited(NfHaptics.connect());
          if (_isConnecting) {
            widget.onCancel();
          } else {
            widget.onConnect();
          }
        },
        child: AnimatedScale(
          scale: _pressed ? 0.96 : 1.0,
          duration: NfMotion.effective(context, NfMotion.instant),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 104,
                height: 104,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: nf.isDark ? nf.surface2 : nf.surface1,
                  border: Border.all(
                    color: ringAccent.withValues(alpha: 0.7),
                    width: 2,
                  ),
                  boxShadow: nf.isDark
                      ? null
                      : [
                          BoxShadow(
                            color: ringAccent.withValues(alpha: 0.22),
                            blurRadius: 18,
                            offset: const Offset(0, 6),
                          ),
                        ],
                ),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    if (_isConnecting)
                      SizedBox(
                        width: 28,
                        height: 28,
                        child: CircularProgressIndicator(
                          strokeWidth: 2.4,
                          valueColor: AlwaysStoppedAnimation<Color>(ringAccent),
                        ),
                      )
                    else
                      NfIcon(
                        isFailed ? NfIconData.refresh : NfIconData.power,
                        size: 28,
                        color: ringAccent,
                      ),
                    const SizedBox(height: 6),
                    Text(
                      label,
                      style: NfType.labelMono(nf.textPrimary),
                    ),
                  ],
                ),
              ),
              if (_isConnecting && widget.progressCaption != null) ...[
                const SizedBox(height: NfSpace.sm),
                Text(
                  widget.progressCaption!,
                  textAlign: TextAlign.center,
                  style: NfType.bodyS(nf.textSecondary),
                ),
              ],
              if (_isConnecting && widget.showSlowHint) ...[
                const SizedBox(height: NfSpace.xs),
                Text(
                  'Taking longer than usual — checking routes…',
                  textAlign: TextAlign.center,
                  style: NfType.bodyS(nf.amber),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
