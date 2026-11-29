import 'dart:async';
import 'dart:math' as math;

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
  });

  final GlowKind kind;
  final Widget child;
  final double minHeight;
  final Widget? topAppBar;
  final double bottomPadding;
  final bool topCorners;

  @override
  State<NfGlowCard> createState() => _NfGlowCardState();
}

class _NfGlowCardState extends State<NfGlowCard>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(vsync: this);
    _syncAnimation();
  }

  @override
  void didUpdateWidget(NfGlowCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.kind != widget.kind) {
      _syncAnimation();
    }
  }

  void _syncAnimation() {
    final spec = glowSpecs[widget.kind]!;
    if (!spec.animated || spec.pulse == Duration.zero) {
      _controller.stop();
      _controller.value = 0.5;
      return;
    }
    _controller.duration = spec.pulse;
    unawaited(_controller.repeat(reverse: !spec.isShimmer));
  }

  @override
  void dispose() {
    _controller.dispose();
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
                  stops: const [0.0, 0.30, 0.70, 1.0],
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
            // Layer 3: Bottom-centered radial bloom (Obsidian)
            if (nf.isDark)
              Positioned.fill(
                child: AnimatedBuilder(
                  animation: _controller,
                  builder: (context, _) {
                    final t = shouldAnimate ? _controller.value : 0.5;
                    final opacity = spec.isShimmer
                        ? 0.55
                        : 0.52 + (math.sin(t * math.pi) - 0.5) * 0.16;
                    final centerX = spec.isShimmer ? -0.6 + t * 2.2 : 0.0;
                    return Opacity(
                      opacity: opacity.clamp(0.35, 0.72),
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          gradient: RadialGradient(
                            center: Alignment(centerX, 1.08),
                            radius: 1.05,
                            colors: [
                              spec.core,
                              spec.mid.withValues(alpha: 0.45),
                              NfColors.transparent,
                            ],
                            stops: const [0.0, 0.55, 1.0],
                          ),
                        ),
                      ),
                    );
                  },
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
