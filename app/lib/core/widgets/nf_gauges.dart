import 'dart:async';
import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../theme/theme.dart';
import 'nf_icons.dart';
import 'nf_primitives.dart';

/// NF-04 · Dot-matrix numeral using bundled Doto variable font (wght 700, ROND 100).
/// Clamps system text scale at 1.3x and rolls smoothly on integer deltas >= 1.
class NfDotNumeral extends StatelessWidget {
  const NfDotNumeral({
    super.key,
    required this.value,
    this.hero = true,
    this.fontSize,
    this.color,
    this.semanticLabel,
  });

  final String value;
  final bool hero;
  final double? fontSize;
  final Color? color;
  final String? semanticLabel;

  @override
  Widget build(BuildContext context) {
    final nf = context.nf;
    final c = color ?? nf.textNumeral;
    final style = hero
        ? NfType.displayHero(c, size: fontSize ?? 76)
        : NfType.displayMetric(c, size: fontSize ?? 52);

    // Doto renders '.' as a 5-dot cross resembling '+'; use a crisp Geist decimal dot instead.
    final dotIdx = value.indexOf('.');
    final Widget content = dotIdx >= 0
        ? Text.rich(
            TextSpan(
              children: [
                TextSpan(text: value.substring(0, dotIdx), style: style),
                TextSpan(
                  text: '.',
                  style: NfType.numberXl(c, size: (style.fontSize ?? 72) * 0.62),
                ),
                TextSpan(text: value.substring(dotIdx + 1), style: style),
              ],
            ),
            maxLines: 1,
            softWrap: false,
            overflow: TextOverflow.visible,
            textScaler: NfType.clampedNumeralScaler(context),
          )
        : Text(
            value,
            maxLines: 1,
            softWrap: false,
            overflow: TextOverflow.visible,
            textScaler: NfType.clampedNumeralScaler(context),
            style: style,
          );

    return Semantics(
      label: semanticLabel ?? value,
      excludeSemantics: semanticLabel != null,
      child: content,
    );
  }
}

/// NF-04 · Horizontal dot-matrix number ticker ("85 86 [87] 88 89" from REF-D1 Sleep).
/// Neighbours are decorative and excluded from TalkBack.
class NfDotTicker extends StatelessWidget {
  const NfDotTicker({
    super.key,
    required this.value,
    this.min = 0,
    this.max = 999,
    this.step = 1,
    this.unitSuffix = '',
    this.onScrubChanged,
    this.semanticLabel,
  });

  final int value;
  final int min;
  final int max;
  final int step;
  final String unitSuffix;
  final ValueChanged<int>? onScrubChanged;
  final String? semanticLabel;

  @override
  Widget build(BuildContext context) {
    final nf = context.nf;

    Widget neighbour(int offset, double scale, double opacity) {
      final n = value + offset * step;
      if (n < min || n > max) {
        return const SizedBox(width: 44);
      }
      return ExcludeSemantics(
        child: Opacity(
          opacity: opacity,
          child: Text(
            '$n$unitSuffix',
            maxLines: 1,
            softWrap: false,
            textScaler: NfType.clampedNumeralScaler(context),
            style: NfType.displayMetric(nf.tickerMuted, size: 54 * scale),
          ),
        ),
      );
    }

    final row = Row(
      mainAxisAlignment: MainAxisAlignment.center,
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        neighbour(-2, 0.48, 0.35),
        const SizedBox(width: NfSpace.md),
        neighbour(-1, 0.70, 0.72),
        const SizedBox(width: NfSpace.lg),
        NfDotNumeral(
          value: '$value$unitSuffix',
          hero: false,
          fontSize: 60,
          semanticLabel: semanticLabel ?? '$value$unitSuffix',
        ),
        const SizedBox(width: NfSpace.lg),
        neighbour(1, 0.70, 0.72),
        const SizedBox(width: NfSpace.md),
        neighbour(2, 0.48, 0.35),
      ],
    );

    if (onScrubChanged == null) return row;

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onHorizontalDragUpdate: (details) {
        if (details.primaryDelta != null && details.primaryDelta!.abs() > 4) {
          final dir = details.primaryDelta! > 0 ? -1 : 1;
          final next = (value + dir * step).clamp(min, max);
          if (next != value) {
            NfHaptics.detent();
            onScrubChanged!(next);
          }
        }
      },
      child: row,
    );
  }
}

/// NF-11 · Tick ring gauge (radial 24 ticks like REF-D1 Heart, fine 60 ticks like REF-D1 Body Age, or dual).
enum NfTickRingVariant { radial, arc, dual }

class NfTickRing extends StatefulWidget {
  const NfTickRing({
    super.key,
    required this.value,
    required this.peak,
    this.secondaryValue = 0,
    this.secondaryPeak = 100,
    this.variant = NfTickRingVariant.arc,
    this.diameter = 232,
    this.scanning = false,
    this.activeColor,
    this.secondaryColor,
    this.center,
    this.onTap,
    this.onLongPress,
    this.semanticLabel,
  });

  final double value;
  final double peak;
  final double secondaryValue;
  final double secondaryPeak;
  final NfTickRingVariant variant;
  final double diameter;
  final bool scanning;
  final Color? activeColor;
  final Color? secondaryColor;
  final Widget? center;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;
  final String? semanticLabel;

  static int tickCountFor(NfTickRingVariant v) => switch (v) {
        NfTickRingVariant.radial => 24,
        NfTickRingVariant.arc => 60,
        NfTickRingVariant.dual => 60,
      };

  static int litCountFor({
    required double value,
    required double peak,
    required NfTickRingVariant variant,
  }) {
    final total = tickCountFor(variant);
    if (peak <= 0 || value <= 0) return 0;
    return ((value / peak) * total).round().clamp(0, total);
  }

  @override
  State<NfTickRing> createState() => _NfTickRingState();
}

class _NfTickRingState extends State<NfTickRing>
    with SingleTickerProviderStateMixin {
  late final AnimationController _scanCtrl;

  @override
  void initState() {
    super.initState();
    _scanCtrl = AnimationController(
      vsync: this,
      duration: NfMotion.shimmer,
    );
    if (widget.scanning) {
      unawaited(_scanCtrl.repeat());
    }
  }

  @override
  void didUpdateWidget(NfTickRing oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.scanning != oldWidget.scanning) {
      if (widget.scanning) {
        unawaited(_scanCtrl.repeat());
      } else {
        _scanCtrl.stop();
      }
    }
  }

  @override
  void dispose() {
    _scanCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final nf = context.nf;
    final total = NfTickRing.tickCountFor(widget.variant);
    final rawLit = (widget.peak <= 0 || widget.value <= 0)
        ? 0.0
        : ((widget.value / widget.peak) * total).clamp(0.0, total.toDouble());
    final secondaryLit = widget.secondaryPeak <= 0 || widget.secondaryValue <= 0
        ? 0
        : ((widget.secondaryValue / widget.secondaryPeak) * 36).round().clamp(0, 36);
    final reduce = MediaQuery.disableAnimationsOf(context);
    final isScanning = widget.scanning && !reduce;

    final widgetRing = SizedBox(
      width: widget.diameter,
      height: widget.diameter,
      child: Stack(
        alignment: Alignment.center,
        children: [
          RepaintBoundary(
            child: TweenAnimationBuilder<double>(
              tween: Tween<double>(end: rawLit),
              duration: reduce ? NfMotion.instant : NfMotion.quick,
              curve: NfMotion.standard,
              builder: (context, animLit, _) {
                return AnimatedBuilder(
                  animation: _scanCtrl,
                  builder: (context, _) => CustomPaint(
                    size: Size.square(widget.diameter),
                    painter: _NfTickRingPainter(
                      variant: widget.variant,
                      totalTicks: total,
                      litTicks: animLit,
                      secondaryLitTicks: secondaryLit.toDouble(),
                      scanProgress: isScanning ? _scanCtrl.value : -1.0,
                      activeColor: widget.activeColor ?? nf.mint,
                      secondaryColor: widget.secondaryColor ?? nf.amber,
                      inactiveColor: nf.inactiveTick,
                    ),
                  ),
                );
              },
            ),
          ),
          ?widget.center,
        ],
      ),
    );

    final wrapped = (widget.onTap != null || widget.onLongPress != null)
        ? GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: widget.onTap,
            onLongPress: widget.onLongPress,
            child: widgetRing,
          )
        : widgetRing;

    return Semantics(
      label: widget.semanticLabel,
      child: wrapped,
    );
  }
}

class _NfTickRingPainter extends CustomPainter {
  const _NfTickRingPainter({
    required this.variant,
    required this.totalTicks,
    required this.litTicks,
    required this.secondaryLitTicks,
    required this.scanProgress,
    required this.activeColor,
    required this.secondaryColor,
    required this.inactiveColor,
  });

  final NfTickRingVariant variant;
  final int totalTicks;
  final double litTicks;
  final double secondaryLitTicks;
  final double scanProgress;
  final Color activeColor;
  final Color secondaryColor;
  final Color inactiveColor;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final outerR = size.width / 2 - 6;
    final tickLen = variant == NfTickRingVariant.radial ? 15.0 : 12.5;
    final innerR = outerR - tickLen;
    final strokeW = variant == NfTickRingVariant.radial ? 2.6 : 2.3;
    final leadIdx = litTicks.floor().clamp(0, totalTicks - 1);
    final scanHead = scanProgress >= 0 ? (scanProgress * totalTicks) : -1.0;

    // Start at top (-pi/2) going clockwise, matching REF-D1 Body Age & Heart rings
    const startAngle = -math.pi / 2;
    const sweepTotal = math.pi * 2;

    // Subtle luminous center focus well behind the speed numeral when active
    if (litTicks > 0.2 && scanHead < 0) {
      final fillFrac = (litTicks / totalTicks).clamp(0.0, 1.0);
      final wellRadius = innerR - 6;
      canvas.drawCircle(
        center,
        wellRadius,
        Paint()
          ..shader = RadialGradient(
            colors: [
              activeColor.withValues(alpha: 0.07 + fillFrac * 0.07),
              activeColor.withValues(alpha: 0.02),
              NfColors.transparent,
            ],
            stops: const [0.0, 0.62, 1.0],
          ).createShader(Rect.fromCircle(center: center, radius: wellRadius)),
      );
    }

    // Crisp inner instrument hairline track + 4 cardinal calibration markers
    if (variant != NfTickRingVariant.dual) {
      final guideR = innerR - 7.5;
      canvas.drawCircle(
        center,
        guideR,
        Paint()
          ..color = inactiveColor.withValues(alpha: 0.24)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 0.9,
      );
      if (litTicks > 0.2 && scanHead < 0) {
        final activeSweep = sweepTotal * (litTicks / totalTicks).clamp(0.0, 1.0);
        canvas.drawArc(
          Rect.fromCircle(center: center, radius: guideR),
          startAngle,
          activeSweep,
          false,
          Paint()
            ..color = activeColor.withValues(alpha: 0.42)
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.15
            ..strokeCap = StrokeCap.round,
        );
      }
      for (var q = 0; q < 4; q++) {
        final qAngle = startAngle + (sweepTotal * q / 4);
        final passed = scanHead < 0 && litTicks >= (totalTicks * q / 4) && litTicks > 0.2;
        final dotPos = Offset(
          center.dx + math.cos(qAngle) * guideR,
          center.dy + math.sin(qAngle) * guideR,
        );
        canvas.drawCircle(
          dotPos,
          passed ? 2.0 : 1.5,
          Paint()..color = passed ? activeColor.withValues(alpha: 0.85) : inactiveColor.withValues(alpha: 0.55),
        );
      }
    }

    final inactivePaint = Paint()
      ..color = inactiveColor.withValues(alpha: 0.72)
      ..strokeWidth = strokeW
      ..strokeCap = StrokeCap.round;

    for (var i = 0; i < totalTicks; i++) {
      final angle = startAngle + (sweepTotal * i / totalTicks);
      final cosA = math.cos(angle);
      final sinA = math.sin(angle);
      final isMajor = totalTicks == 60 && i % 5 == 0;
      final tInner = isMajor ? innerR - 1.5 : innerR;
      final p1 = Offset(center.dx + cosA * tInner, center.dy + sinA * tInner);
      final p2 = Offset(center.dx + cosA * outerR, center.dy + sinA * outerR);

      if (scanHead >= 0) {
        final dist = ((scanHead - i) % totalTicks + totalTicks) % totalTicks;
        if (dist < 10.0) {
          final intensity = (1.0 - dist / 10.0).clamp(0.0, 1.0);
          final p = Paint()
            ..color = Color.lerp(inactiveColor, activeColor, intensity)!
            ..strokeWidth = strokeW + intensity * 0.7
            ..strokeCap = StrokeCap.round;
          canvas.drawLine(p1, p2, p);
          if (dist < 1.2) {
            final glowPaint = Paint()
              ..color = activeColor.withValues(alpha: 0.52 * intensity)
              ..strokeWidth = strokeW + 3.5
              ..strokeCap = StrokeCap.round
              ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 5);
            canvas.drawLine(p1, p2, glowPaint);
          }
          continue;
        }
        canvas.drawLine(p1, p2, inactivePaint);
        continue;
      }

      final frac = (litTicks - i).clamp(0.0, 1.0);
      if (frac > 0.0) {
        // Subtle luminous ramp toward the leading speed needle for kinetic precision
        final trailPos = litTicks > 0 ? (i / litTicks).clamp(0.0, 1.0) : 1.0;
        final intensity = (0.68 + 0.32 * trailPos) * frac;
        final nearHead = (litTicks - i).abs() <= 2.5;
        final p = Paint()
          ..color = Color.lerp(inactiveColor, activeColor, intensity)!
          ..strokeWidth = nearHead ? strokeW + 0.45 : strokeW
          ..strokeCap = StrokeCap.round;
        canvas.drawLine(p1, p2, p);

        // Leading lit tick carries a crisp soft bloom (DS NF-11)
        if (i == leadIdx || (litTicks >= totalTicks && i == totalTicks - 1)) {
          final glowPaint = Paint()
            ..color = activeColor.withValues(alpha: 0.62 * frac)
            ..strokeWidth = strokeW + 3.5
            ..strokeCap = StrokeCap.round
            ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 6);
          canvas.drawLine(p1, p2, glowPaint);
        }
      } else {
        canvas.drawLine(p1, p2, inactivePaint);
      }
    }

    // Precision glowing leading energy bead riding the active speed tip
    if (scanHead < 0 && litTicks > 0.25) {
      final tipAngle = startAngle + (sweepTotal * (litTicks.clamp(0.0, totalTicks.toDouble()) / totalTicks));
      final tipPos = Offset(
        center.dx + math.cos(tipAngle) * (outerR + 0.5),
        center.dy + math.sin(tipAngle) * (outerR + 0.5),
      );
      canvas.drawCircle(
        tipPos,
        6.5,
        Paint()
          ..color = activeColor.withValues(alpha: 0.42)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 5),
      );
      canvas.drawCircle(
        tipPos,
        2.8,
        Paint()..color = NfColors.pureWhite,
      );
    }

    if (variant == NfTickRingVariant.dual) {
      const innerTotal = 36;
      final innerOuter = outerR - tickLen - 8;
      const innerLen = 6.0;
      final innerLit = secondaryLitTicks.round().clamp(0, innerTotal);
      final secActive = Paint()
        ..color = secondaryColor
        ..strokeWidth = 1.8
        ..strokeCap = StrokeCap.round;
      final secInactive = Paint()
        ..color = inactiveColor.withValues(alpha: 0.45)
        ..strokeWidth = 1.5
        ..strokeCap = StrokeCap.round;

      for (var i = 0; i < innerTotal; i++) {
        final angle = startAngle + (sweepTotal * i / innerTotal);
        final cosA = math.cos(angle);
        final sinA = math.sin(angle);
        final p1 = Offset(center.dx + cosA * (innerOuter - innerLen), center.dy + sinA * (innerOuter - innerLen));
        final p2 = Offset(center.dx + cosA * innerOuter, center.dy + sinA * innerOuter);
        canvas.drawLine(p1, p2, i < innerLit ? secActive : secInactive);
      }
    }
  }

  @override
  bool shouldRepaint(_NfTickRingPainter old) =>
      old.litTicks != litTicks ||
      old.secondaryLitTicks != secondaryLitTicks ||
      old.scanProgress != scanProgress ||
      old.activeColor != activeColor ||
      old.inactiveColor != inactiveColor ||
      old.variant != variant;
}

/// NF-12 · 12-block 220° segmented arc gauge with beveled blocks & dotted inner arc (REF-L1 Resource Usage).
class NfSegArc extends StatelessWidget {
  const NfSegArc({
    super.key,
    required this.fraction,
    required this.primaryValue,
    required this.subtitle,
    this.topLabel,
    this.diameter = 236,
    this.budgetReachedLabel = 'BUDGET REACHED',
  });

  final double fraction; // 0.0 .. 1.0+
  final String primaryValue;
  final String subtitle;
  final String? topLabel;
  final double diameter;
  final String budgetReachedLabel;

  @override
  Widget build(BuildContext context) {
    final nf = context.nf;
    final clamped = fraction.clamp(0.0, 1.0);
    final pct = (clamped * 100).toStringAsFixed(clamped == 0 || clamped == 1 ? 0 : 1);
    final isFull = fraction >= 1.0;
    final isWarn = fraction >= 0.8;
    final reduce = MediaQuery.disableAnimationsOf(context);

    return Semantics(
      label: '${topLabel ?? 'Usage'} $pct percent, $primaryValue $subtitle',
      child: SizedBox(
        width: diameter,
        height: diameter * 0.78,
        child: Stack(
          alignment: Alignment.center,
          children: [
            RepaintBoundary(
              child: TweenAnimationBuilder<double>(
                tween: Tween<double>(end: clamped),
                duration: reduce ? NfMotion.quick : NfMotion.ring,
                curve: NfMotion.standard,
                builder: (context, animF, _) {
                  return CustomPaint(
                    size: Size(diameter, diameter * 0.78),
                    painter: _NfSegArcPainter(
                      fraction: animF,
                      primaryColor: nf.primary,
                      warnColor: nf.amber,
                      trackColor: nf.track,
                      isDark: nf.isDark,
                      isFull: isFull,
                    ),
                  );
                },
              ),
            ),
            Padding(
              padding: EdgeInsets.only(top: diameter * 0.14),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    '${topLabel ?? 'Usage'}: $pct%',
                    style: NfType.labelMono(isWarn ? nf.amber : nf.primary),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    primaryValue,
                    textScaler: NfType.clampedNumeralScaler(context),
                    style: NfType.numberXl(nf.textNumeral, size: 34),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    subtitle,
                    style: NfType.bodyS(nf.textSecondary),
                  ),
                  if (isFull) ...[
                    const SizedBox(height: NfSpace.sm),
                    NfPill(label: budgetReachedLabel, tone: NfPillTone.degraded),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _NfSegArcPainter extends CustomPainter {
  const _NfSegArcPainter({
    required this.fraction,
    required this.primaryColor,
    required this.warnColor,
    required this.trackColor,
    required this.isDark,
    required this.isFull,
  });

  final double fraction;
  final Color primaryColor;
  final Color warnColor;
  final Color trackColor;
  final bool isDark;
  final bool isFull;

  @override
  void paint(Canvas canvas, Size size) {
    const blocks = 12;
    const sweepDeg = 220.0;
    const gapDeg = 4.2;
    const startDeg = 160.0; // Bottom-left sweeping up and over to bottom-right
    const blockDeg = (sweepDeg - (blocks - 1) * gapDeg) / blocks;
    final filledCount = (fraction * blocks).round().clamp(0, blocks);

    final center = Offset(size.width / 2, size.height * 0.72);
    final outerR = size.width * 0.47;
    final innerR = outerR - 22;

    // Fine dotted inner track (REF-L1)
    final dotR = innerR - 9;
    final dotPaint = Paint()..color = trackColor.withValues(alpha: isDark ? 0.9 : 1.0);
    for (var i = 0; i <= 32; i++) {
      final rad = (startDeg + sweepDeg * i / 32) * math.pi / 180;
      canvas.drawCircle(
        Offset(center.dx + math.cos(rad) * dotR, center.dy + math.sin(rad) * dotR),
        1.7,
        dotPaint,
      );
    }

    for (var i = 0; i < blocks; i++) {
      final sDeg = startDeg + i * (blockDeg + gapDeg);
      final sRad = sDeg * math.pi / 180;
      final eRad = (sDeg + blockDeg) * math.pi / 180;
      final isFilled = i < filledCount;

      Color fillColor = trackColor;
      if (isFilled) {
        if (isFull || i >= 9) {
          fillColor = warnColor;
        } else {
          fillColor = primaryColor;
        }
      }

      final path = Path()
        ..arcTo(Rect.fromCircle(center: center, radius: outerR), sRad, eRad - sRad, false)
        ..arcTo(Rect.fromCircle(center: center, radius: innerR), eRad, -(eRad - sRad), false)
        ..close();

      canvas.drawPath(
        path,
        Paint()
          ..color = fillColor
          ..style = PaintingStyle.fill,
      );

      // Subtle 1 px top bevel highlight on filled segments (REF-L1 3D feel)
      if (isFilled) {
        canvas.drawPath(
          path,
          Paint()
            ..color = NfColors.pureWhite.withValues(alpha: isDark ? 0.16 : 0.32)
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.0,
        );
      }
    }
  }

  @override
  bool shouldRepaint(_NfSegArcPainter old) =>
      old.fraction != fraction ||
      old.primaryColor != primaryColor ||
      old.isFull != isFull;
}

/// NF-13 · Three-layer concentric dotted dial (REF-L1 & REF-L2 Frost dashboard hero).
/// Outer 48 progress dots -> 120-tick pale radial hatch band -> dashed inner circle -> clean inner disc.
class NfDotDial extends StatelessWidget {
  const NfDotDial({
    super.key,
    required this.progress,
    required this.valueText,
    required this.caption,
    required this.pillLabel,
    required this.pillTone,
    this.badgeIcon = NfIconData.shield,
    this.diameter = 276,
    this.onTap,
    this.onPillTap,
  });

  final double progress; // 0.0 .. 1.0
  final String valueText;
  final String caption;
  final String pillLabel;
  final NfPillTone pillTone;
  final NfIconData badgeIcon;
  final double diameter;
  final VoidCallback? onTap;
  final VoidCallback? onPillTap;

  @override
  Widget build(BuildContext context) {
    final nf = context.nf;
    final reduce = MediaQuery.disableAnimationsOf(context);
    final discSize = diameter * 0.65;

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: SizedBox(
        width: diameter,
        height: diameter,
        child: Stack(
          alignment: Alignment.center,
          children: [
            RepaintBoundary(
              child: TweenAnimationBuilder<double>(
                tween: Tween<double>(end: progress.clamp(0.0, 1.0)),
                duration: reduce ? NfMotion.quick : NfMotion.ring,
                curve: NfMotion.standard,
                builder: (context, p, _) => CustomPaint(
                  size: Size.square(diameter),
                  painter: _NfDotDialPainter(
                    progress: p,
                    dotColor: nf.dialDotAccent,
                    hatchColor: nf.primary.withValues(alpha: nf.isDark ? 0.22 : 0.18),
                    dashedColor: nf.primary.withValues(alpha: nf.isDark ? 0.30 : 0.28),
                    emptyDotColor: nf.isDark ? nf.surface4 : NfColors.pureWhite,
                  ),
                ),
              ),
            ),
            // Inner clean disc (REF-L1/L2)
            Container(
              width: discSize,
              height: discSize,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: nf.surface1,
                border: Border.all(color: nf.borderSubtle),
                boxShadow: nf.isDark
                    ? null
                    : [
                        BoxShadow(
                          color: nf.primary.withValues(alpha: 0.08),
                          blurRadius: 24,
                          offset: const Offset(0, 6),
                        ),
                      ],
              ),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Container(
                    width: 28,
                    height: 28,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: nf.primaryContainer,
                    ),
                    child: Center(
                      child: NfIcon(badgeIcon, size: 15, color: nf.primary),
                    ),
                  ),
                  const SizedBox(height: NfSpace.xs),
                  Text(
                    valueText,
                    maxLines: 1,
                    textScaler: NfType.clampedNumeralScaler(context),
                    style: NfType.numberXl(nf.textNumeral, size: 36),
                  ),
                  Text(
                    caption,
                    maxLines: 1,
                    style: NfType.bodyS(nf.textSecondary),
                  ),
                  const SizedBox(height: NfSpace.sm),
                  NfPill(
                    label: pillLabel,
                    tone: pillTone,
                    showDot: false,
                    onTap: onPillTap,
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

class _NfDotDialPainter extends CustomPainter {
  const _NfDotDialPainter({
    required this.progress,
    required this.dotColor,
    required this.hatchColor,
    required this.dashedColor,
    required this.emptyDotColor,
  });

  final double progress;
  final Color dotColor;
  final Color hatchColor;
  final Color dashedColor;
  final Color emptyDotColor;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final outerDotR = size.width / 2 - 6;

    // 1. Outer 48 progress dots fading from violet/primary to white
    const dots = 48;
    final activeDots = (progress * dots).round().clamp(0, dots);
    const startAngle = -math.pi / 2;
    for (var i = 0; i < dots; i++) {
      final a = startAngle + (math.pi * 2 * i / dots);
      final pt = Offset(center.dx + math.cos(a) * outerDotR, center.dy + math.sin(a) * outerDotR);
      final Color c;
      if (i < activeDots) {
        final t = activeDots <= 1 ? 1.0 : i / (activeDots - 1);
        c = Color.lerp(dotColor, emptyDotColor, t * 0.65)!;
      } else {
        c = emptyDotColor.withValues(alpha: 0.7);
      }
      canvas.drawCircle(pt, i < activeDots ? 3.2 : 2.3, Paint()..color = c);
    }

    // 2. Radial hatch band (~120 thin ticks)
    final hatchOuter = outerDotR - 10;
    final hatchInner = hatchOuter - 16;
    final hatchPaint = Paint()
      ..color = hatchColor
      ..strokeWidth = 1.2
      ..strokeCap = StrokeCap.round;
    const ticks = 120;
    for (var i = 0; i < ticks; i++) {
      final a = math.pi * 2 * i / ticks;
      canvas.drawLine(
        Offset(center.dx + math.cos(a) * hatchInner, center.dy + math.sin(a) * hatchInner),
        Offset(center.dx + math.cos(a) * hatchOuter, center.dy + math.sin(a) * hatchOuter),
        hatchPaint,
      );
    }

    // 3. Dashed inner circle
    final dashR = hatchInner - 8;
    final dashPaint = Paint()
      ..color = dashedColor
      ..strokeWidth = 1.3
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;
    const dashes = 42;
    for (var i = 0; i < dashes; i++) {
      final a = math.pi * 2 * i / dashes;
      canvas.drawArc(
        Rect.fromCircle(center: center, radius: dashR),
        a,
        (math.pi * 2 / dashes) * 0.45,
        false,
        dashPaint,
      );
    }
  }

  @override
  bool shouldRepaint(_NfDotDialPainter old) =>
      old.progress != progress || old.dotColor != dotColor;
}
