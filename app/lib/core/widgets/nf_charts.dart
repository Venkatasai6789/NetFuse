import 'dart:async';
import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../theme/theme.dart';
import 'nf_cards.dart';
import 'nf_icons.dart';

/// Down-samples any series to at most [maxPoints] (default 240, DS §7.4)
/// while guaranteeing the exact global minimum and maximum values are preserved.
List<double> downsampleMinMax(List<double> input, {int maxPoints = 240}) {
  if (input.length <= maxPoints || maxPoints < 4) return List<double>.of(input);
  final buckets = (maxPoints / 2).floor();
  final bucketSize = input.length / buckets;
  final out = <double>[];
  for (var b = 0; b < buckets; b++) {
    final start = (b * bucketSize).floor();
    final end = math.min(((b + 1) * bucketSize).floor(), input.length);
    if (start >= end) continue;
    var minIdx = start;
    var maxIdx = start;
    for (var i = start + 1; i < end; i++) {
      if (input[i] < input[minIdx]) minIdx = i;
      if (input[i] > input[maxIdx]) maxIdx = i;
    }
    if (minIdx == maxIdx) {
      out.add(input[minIdx]);
    } else if (minIdx < maxIdx) {
      out.add(input[minIdx]);
      out.add(input[maxIdx]);
    } else {
      out.add(input[maxIdx]);
      out.add(input[minIdx]);
    }
  }
  return out.length > maxPoints ? out.sublist(0, maxPoints) : out;
}

/// NF-35 · Range dropdown pill ("Today ⌄" from REF-D1 Heart).
class NfRangePill extends StatelessWidget {
  const NfRangePill({
    super.key,
    required this.selected,
    required this.options,
    required this.onSelected,
  });

  final String selected;
  final List<String> options;
  final ValueChanged<String> onSelected;

  @override
  Widget build(BuildContext context) {
    final nf = context.nf;
    return Semantics(
      button: true,
      label: 'Time range, $selected',
      child: PopupMenuButton<String>(
        initialValue: selected,
        color: nf.surface4,
        shape: RoundedRectangleBorder(
          borderRadius: NfRadius.brMd,
          side: BorderSide(color: nf.borderDefault),
        ),
        onSelected: (v) {
          unawaited(NfHaptics.detent());
          onSelected(v);
        },
        itemBuilder: (_) => [
          for (final opt in options)
            PopupMenuItem<String>(
              value: opt,
              child: Text(
                opt,
                style: NfType.bodyM(
                  opt == selected ? nf.primary : nf.textPrimary,
                  weight: opt == selected ? FontWeight.w500 : FontWeight.w400,
                ),
              ),
            ),
        ],
        child: Container(
          height: 32,
          padding: const EdgeInsets.symmetric(horizontal: NfSpace.md),
          decoration: BoxDecoration(
            color: nf.isDark ? nf.surface2 : nf.surface3,
            borderRadius: NfRadius.brPill,
            border: Border.all(color: nf.borderDefault),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              NfIcon(NfIconData.chevronDown, size: 14, color: nf.textSecondary),
              const SizedBox(width: 6),
              Text(
                selected,
                style: NfType.bodyS(nf.textPrimary, weight: FontWeight.w500),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// NF-30 · Stepped area chart with optional Y-axis state rail, start/end markers,
/// dotted guide lines, live endpoint beacon, and overflow-safe X-axis ticks.
class NfStepChart extends StatelessWidget {
  const NfStepChart({
    super.key,
    required this.levels,
    required this.xLabels,
    required this.semanticSummary,
    this.maxLevel = 3,
    this.levelLabels,
    this.accentColor,
    this.height = 148,
    this.showEndMarkers = true,
    this.highlightIndex,
    this.highlightLabel,
  });

  final List<double> levels;
  final List<String> xLabels;
  final String semanticSummary;
  final double maxLevel;

  /// Optional Y-axis tier names ordered from bottom (`0`) to top (`maxLevel`),
  /// e.g. `['Offline', 'Ready', 'Active', 'Bonded']`.
  final List<String>? levelLabels;
  final Color? accentColor;
  final double height;
  final bool showEndMarkers;
  final int? highlightIndex;
  final String? highlightLabel;

  List<String> _buildVisibleXLabels() {
    if (xLabels.isEmpty) return const [];
    final List<String> sampled;
    if (xLabels.length <= 4) {
      sampled = List<String>.of(xLabels);
    } else {
      final last = xLabels.length - 1;
      sampled = [
        xLabels.first,
        xLabels[(last / 3).round()],
        xLabels[(last * 2 / 3).round()],
        xLabels.last,
      ];
    }

    // Collapse identical repeated timestamps (e.g. 4x "13:15") into clean start/now endpoints.
    final distinct = <String>[];
    for (final lbl in sampled) {
      if (distinct.isEmpty || distinct.last != lbl) {
        distinct.add(lbl);
      }
    }
    if (distinct.length == 1 && xLabels.length > 1) {
      return ['Start', distinct.first];
    }
    return distinct;
  }

  @override
  Widget build(BuildContext context) {
    final nf = context.nf;
    final pts = downsampleMinMax(levels);
    final lineColor = accentColor ?? nf.violet;
    final latestLevel = pts.isNotEmpty ? pts.last.round() : 0;
    final visibleLabels = _buildVisibleXLabels();
    final hasRail = levelLabels != null && levelLabels!.length >= 2;
    const railWidth = 50.0;

    return Semantics(
      label: semanticSummary,
      child: Column(
        children: [
          if (showEndMarkers)
            Padding(
              padding: const EdgeInsets.only(bottom: NfSpace.xs),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  _EndMarkerCircle(icon: NfIconData.moon, nf: nf),
                  if (highlightLabel != null)
                    Text(highlightLabel!, style: NfType.labelMono(lineColor)),
                  _EndMarkerCircle(icon: NfIconData.sun, nf: nf),
                ],
              ),
            ),
          SizedBox(
            height: height,
            width: double.infinity,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (hasRail) ...[
                  SizedBox(
                    width: railWidth,
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 4),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          for (var i = levelLabels!.length - 1; i >= 0; i--)
                            FittedBox(
                              fit: BoxFit.scaleDown,
                              alignment: Alignment.centerLeft,
                              child: Text(
                                levelLabels![i],
                                maxLines: 1,
                                style:
                                    NfType.chipMono(
                                      i == latestLevel
                                          ? lineColor
                                          : nf.textTertiary,
                                    ).copyWith(
                                      fontWeight: i == latestLevel
                                          ? FontWeight.w600
                                          : FontWeight.w500,
                                      letterSpacing: 0.3,
                                    ),
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(width: NfSpace.sm),
                ],
                Expanded(
                  child: RepaintBoundary(
                    child: CustomPaint(
                      painter: _NfStepChartPainter(
                        points: pts,
                        maxVal: maxLevel,
                        bandCount: hasRail ? levelLabels!.length : 4,
                        lineColor: lineColor,
                        secondaryBand: nf.sky,
                        gridColor: nf.borderSubtle,
                        highlightIndex: highlightIndex,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
          if (visibleLabels.isNotEmpty) ...[
            const SizedBox(height: NfSpace.sm),
            Padding(
              padding: EdgeInsets.only(
                left: hasRail ? railWidth + NfSpace.sm : 0,
              ),
              child: Row(
                children: [
                  for (var i = 0; i < visibleLabels.length; i++) ...[
                    if (i > 0) const SizedBox(width: NfSpace.sm),
                    Expanded(
                      child: Text(
                        visibleLabels[i],
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        textAlign: i == 0
                            ? TextAlign.start
                            : (i == visibleLabels.length - 1
                                  ? TextAlign.end
                                  : TextAlign.center),
                        style: NfType.labelMono(nf.textTertiary),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _EndMarkerCircle extends StatelessWidget {
  const _EndMarkerCircle({required this.icon, required this.nf});
  final NfIconData icon;
  final NfColors nf;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 22,
      height: 22,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: nf.surface3,
        border: Border.all(color: nf.borderDefault),
      ),
      child: Center(child: NfIcon(icon, size: 11, color: nf.textPrimary)),
    );
  }
}

class _NfStepChartPainter extends CustomPainter {
  const _NfStepChartPainter({
    required this.points,
    required this.maxVal,
    required this.bandCount,
    required this.lineColor,
    required this.secondaryBand,
    required this.gridColor,
    this.highlightIndex,
  });

  final List<double> points;
  final double maxVal;
  final int bandCount;
  final Color lineColor;
  final Color secondaryBand;
  final Color gridColor;
  final int? highlightIndex;

  @override
  void paint(Canvas canvas, Size size) {
    if (points.length < 2) return;
    const vPad = 10.0;
    final usableH = math.max(1.0, size.height - vPad * 2);

    double yFor(double v) =>
        size.height -
        vPad -
        ((v / math.max(maxVal, 1.0)).clamp(0.0, 1.0) * usableH);

    final gridPaint = Paint()
      ..color = gridColor
      ..strokeWidth = 1;

    // Horizontal dotted guide lines aligned cleanly to each state tier
    final tiers = math.max(2, bandCount);
    for (var tier = 0; tier < tiers; tier++) {
      final level = (tier / (tiers - 1)) * maxVal;
      final y = yFor(level);
      for (double x = 0; x < size.width; x += 6) {
        canvas.drawLine(
          Offset(x, y),
          Offset(math.min(x + 2.5, size.width), y),
          gridPaint,
        );
      }
    }

    const rightPad = 5.0;
    final plotW = math.max(1.0, size.width - rightPad);
    final stepW = plotW / (points.length - 1);
    final linePath = Path();
    final fillPath = Path();

    final firstY = yFor(points.first);
    linePath.moveTo(0, firstY);
    fillPath.moveTo(0, size.height - vPad);
    fillPath.lineTo(0, firstY);

    for (var i = 1; i < points.length; i++) {
      final x = i * stepW;
      final prevY = yFor(points[i - 1]);
      final y = yFor(points[i]);
      linePath.lineTo(x, prevY);
      linePath.lineTo(x, y);
      fillPath.lineTo(x, prevY);
      fillPath.lineTo(x, y);
    }
    fillPath.lineTo(plotW, size.height - vPad);
    fillPath.close();

    final fillPaint = Paint()
      ..shader = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [
          lineColor.withValues(alpha: 0.24),
          secondaryBand.withValues(alpha: 0.06),
          NfColors.transparent,
        ],
      ).createShader(Offset.zero & size);

    canvas.drawPath(fillPath, fillPaint);
    canvas.drawPath(
      linePath,
      Paint()
        ..color = lineColor
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.1
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round,
    );

    // Live endpoint indicator at latest sample
    final endX = plotW;
    final endY = yFor(points.last);
    canvas.drawCircle(
      Offset(endX, endY),
      6.5,
      Paint()..color = lineColor.withValues(alpha: 0.22),
    );
    canvas.drawCircle(Offset(endX, endY), 3.2, Paint()..color = lineColor);

    if (highlightIndex != null && highlightIndex! < points.length) {
      final hx = highlightIndex! * stepW;
      final hy = yFor(points[highlightIndex!]);
      canvas.drawLine(
        Offset(hx, vPad),
        Offset(hx, size.height - vPad),
        Paint()
          ..color = lineColor
          ..strokeWidth = 1.4,
      );
      canvas.drawCircle(Offset(hx, hy), 4, Paint()..color = lineColor);
    }
  }

  @override
  bool shouldRepaint(_NfStepChartPainter old) =>
      old.points != points ||
      old.lineColor != lineColor ||
      old.bandCount != bandCount ||
      old.highlightIndex != highlightIndex;
}

/// NF-31 · Smooth gradient area chart (REF-L1/L2 Network Traffic).
class NfAreaChart extends StatelessWidget {
  const NfAreaChart({
    super.key,
    required this.values,
    required this.xLabels,
    required this.semanticSummary,
    this.color,
    this.height = 132,
  });

  final List<double> values;
  final List<String> xLabels;
  final String semanticSummary;
  final Color? color;
  final double height;

  @override
  Widget build(BuildContext context) {
    final nf = context.nf;
    final pts = downsampleMinMax(values);
    final c = color ?? nf.chartViolet;

    return Semantics(
      label: semanticSummary,
      child: Column(
        children: [
          SizedBox(
            height: height,
            width: double.infinity,
            child: RepaintBoundary(
              child: CustomPaint(
                painter: _NfAreaPainter(
                  points: pts,
                  color: c,
                  isDark: nf.isDark,
                ),
              ),
            ),
          ),
          const SizedBox(height: NfSpace.xs),
          Builder(
            builder: (context) {
              // Cap visible axis labels to at most 4 evenly-spaced entries so live
              // state timelines with 8..12 transitions never trigger RenderFlex overflow.
              final List<String> visibleLabels;
              if (xLabels.length <= 4) {
                visibleLabels = xLabels;
              } else {
                final last = xLabels.length - 1;
                visibleLabels = [
                  xLabels.first,
                  xLabels[(last / 3).round()],
                  xLabels[(last * 2 / 3).round()],
                  xLabels.last,
                ];
              }
              return Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  for (final lbl in visibleLabels)
                    Flexible(
                      child: Text(
                        lbl,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: NfType.labelMono(nf.textTertiary),
                      ),
                    ),
                ],
              );
            },
          ),
        ],
      ),
    );
  }
}

class _NfAreaPainter extends CustomPainter {
  const _NfAreaPainter({
    required this.points,
    required this.color,
    required this.isDark,
  });

  final List<double> points;
  final Color color;
  final bool isDark;

  @override
  void paint(Canvas canvas, Size size) {
    if (points.length < 2) return;
    final maxV = points.reduce(math.max);
    final minV = points.reduce(math.min);
    final span = math.max(maxV - minV, 1.0);
    final dx = size.width / (points.length - 1);

    Offset pt(int i) {
      final norm = (points[i] - minV) / span;
      return Offset(i * dx, size.height - 8 - norm * (size.height - 18));
    }

    final path = Path()..moveTo(pt(0).dx, pt(0).dy);
    for (var i = 0; i < points.length - 1; i++) {
      final p0 = pt(i);
      final p1 = pt(i + 1);
      final midX = (p0.dx + p1.dx) / 2;
      path.cubicTo(midX, p0.dy, midX, p1.dy, p1.dx, p1.dy);
    }

    final fill = Path.from(path)
      ..lineTo(size.width, size.height)
      ..lineTo(0, size.height)
      ..close();

    canvas.drawPath(
      fill,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            color.withValues(alpha: isDark ? 0.24 : 0.20),
            NfColors.transparent,
          ],
        ).createShader(Offset.zero & size),
    );

    canvas.drawPath(
      path,
      Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.0
        ..strokeCap = StrokeCap.round,
    );
  }

  @override
  bool shouldRepaint(_NfAreaPainter old) =>
      old.points != points || old.color != color;
}

double _niceChartCeiling(double rawMax, {required bool isSpeed}) {
  if (!isSpeed) {
    return math.max(rawMax * 1.15, 10.0);
  }
  if (rawMax <= 0.005) return 1.0;
  if (rawMax < 0.08) return 0.1;
  if (rawMax < 0.4) return 0.5;
  if (rawMax < 0.85) return 1.0;
  if (rawMax < 4.2) return 5.0;
  if (rawMax < 8.5) return 10.0;
  if (rawMax < 22.0) return 25.0;
  if (rawMax < 44.0) return 50.0;
  if (rawMax < 88.0) return 100.0;
  if (rawMax < 220.0) return 250.0;
  return (((rawMax * 1.15) / 100.0).ceil() * 100.0).clamp(100.0, 10000.0);
}

String _formatAxisTick(
  double val, {
  required bool isSpeed,
  required String unit,
}) {
  if (!isSpeed) return '${val.round()} $unit';
  final f = formatLiveSpeed(val);
  return '${f.value} ${f.unit}';
}

/// NF-32 · Dual-series interactive scrubber chart (REF-L1/L2 "Resource Performance").
/// Features dynamic engineering Y-axis scaling, smooth curves with soft area wash,
/// vertical hatched shading & arrow-capped scrub cursor on drag, calm idle hint,
/// haptic gridline detents, and 2 s release reset.
class NfDualChart extends StatefulWidget {
  const NfDualChart({
    super.key,
    required this.inbound,
    required this.outbound,
    required this.semanticSummary,
    this.inboundLabel = 'Download',
    this.outboundLabel = 'Upload',
    this.timeframeLabel = 'Last 24 hours',
    this.unit = 'Mbps',
    this.height = 172,
    this.onScrubChanged,
  });

  final List<double> inbound;
  final List<double> outbound;
  final String semanticSummary;
  final String inboundLabel;
  final String outboundLabel;
  final String timeframeLabel;
  final String unit;
  final double height;
  final ValueChanged<int?>? onScrubChanged;

  @override
  State<NfDualChart> createState() => _NfDualChartState();
}

class _NfDualChartState extends State<NfDualChart> {
  int? _scrubIdx;
  int? _lastHapticGrid;
  Timer? _releaseTimer;

  List<double> get _inPts => downsampleMinMax(widget.inbound);
  List<double> get _outPts => downsampleMinMax(widget.outbound);

  void _updateScrub(double localX, double width) {
    final len = _inPts.length;
    if (len < 2 || width <= 0) return;
    _releaseTimer?.cancel();
    final idx = ((localX / width).clamp(0.0, 1.0) * (len - 1)).round();
    final gridBucket = (idx * 6) ~/ math.max(1, len - 1);
    if (gridBucket != _lastHapticGrid) {
      _lastHapticGrid = gridBucket;
      unawaited(NfHaptics.detent());
    }
    if (idx != _scrubIdx) {
      setState(() => _scrubIdx = idx);
      widget.onScrubChanged?.call(idx);
    }
  }

  void _scheduleRelease() {
    _releaseTimer?.cancel();
    _releaseTimer = Timer(NfTiming.scrubReleaseHold, () {
      if (mounted) {
        setState(() {
          _scrubIdx = null;
          _lastHapticGrid = null;
        });
        widget.onScrubChanged?.call(null);
      }
    });
  }

  @override
  void dispose() {
    _releaseTimer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final nf = context.nf;
    final inPts = _inPts;
    final outPts = _outPts;
    final idx = _scrubIdx ?? (inPts.isNotEmpty ? inPts.length - 1 : 0);
    final readout = inPts.isNotEmpty
        ? inPts[idx.clamp(0, inPts.length - 1)]
        : 0.0;
    final outReadout = outPts.isNotEmpty
        ? outPts[idx.clamp(0, outPts.length - 1)]
        : 0.0;

    final isSpeedUnit = widget.unit == 'Mbps';
    final inFmt = isSpeedUnit ? formatLiveSpeed(readout) : null;
    final outFmt = isSpeedUnit ? formatLiveSpeed(outReadout) : null;
    final primaryValue = inFmt?.value ?? readout.round().toString();
    final primaryUnit = inFmt?.unit ?? widget.unit;

    final allPts = [...inPts, ...outPts];
    final rawPeak = allPts.isEmpty ? 0.0 : allPts.reduce(math.max);
    final isIdle = isSpeedUnit && rawPeak <= 0.0005;
    final maxV = _niceChartCeiling(rawPeak, isSpeed: isSpeedUnit);
    final peakFmt = isSpeedUnit && rawPeak > 0.005
        ? formatLiveSpeed(rawPeak)
        : null;
    final isScrubbing = _scrubIdx != null;

    return Semantics(
      label: widget.semanticSummary,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Row(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.baseline,
                textBaseline: TextBaseline.alphabetic,
                children: [
                  Text(
                    primaryValue,
                    key: const ValueKey<String>('dual-chart-readout'),
                    textScaler: NfType.clampedNumeralScaler(context),
                    style: NfType.numberL(nf.textNumeral, size: 30),
                  ),
                  const SizedBox(width: 5),
                  Text(primaryUnit, style: NfType.labelMono(nf.textSecondary)),
                ],
              ),
              const SizedBox(width: NfSpace.md),
              Expanded(
                child: Align(
                  alignment: Alignment.centerRight,
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerRight,
                    child: AnimatedContainer(
                      duration: NfMotion.effective(context, NfMotion.instant),
                      padding: EdgeInsets.symmetric(
                        horizontal: isScrubbing ? 10 : 4,
                        vertical: isScrubbing ? 4 : 2,
                      ),
                      decoration: BoxDecoration(
                        color: isScrubbing ? nf.surface3 : NfColors.transparent,
                        borderRadius: NfRadius.brSm,
                        border: isScrubbing
                            ? Border.all(color: nf.borderStrong)
                            : null,
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Container(
                            width: 6,
                            height: 6,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: nf.inbound,
                            ),
                          ),
                          const SizedBox(width: 5),
                          Text(
                            isSpeedUnit
                                ? '↓ ${inFmt!.value} ${inFmt.unit}'
                                : '↓ ${readout.toStringAsFixed(0)}',
                            style: NfType.labelMono(
                              isScrubbing ? nf.textPrimary : nf.textSecondary,
                            ),
                          ),
                          const SizedBox(width: NfSpace.md),
                          Container(
                            width: 6,
                            height: 6,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: nf.outbound,
                            ),
                          ),
                          const SizedBox(width: 5),
                          Text(
                            isSpeedUnit
                                ? '↑ ${outFmt!.value} ${outFmt.unit}'
                                : '↑ ${outReadout.toStringAsFixed(0)}',
                            style: NfType.labelMono(
                              isScrubbing ? nf.textPrimary : nf.textSecondary,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: NfSpace.md),
          LayoutBuilder(
            builder: (context, constraints) {
              return GestureDetector(
                behavior: HitTestBehavior.opaque,
                onHorizontalDragStart: (d) =>
                    _updateScrub(d.localPosition.dx, constraints.maxWidth),
                onHorizontalDragUpdate: (d) =>
                    _updateScrub(d.localPosition.dx, constraints.maxWidth),
                onHorizontalDragEnd: (_) => _scheduleRelease(),
                onLongPressMoveUpdate: (d) =>
                    _updateScrub(d.localPosition.dx, constraints.maxWidth),
                onLongPressEnd: (_) => _scheduleRelease(),
                child: SizedBox(
                  height: widget.height,
                  width: double.infinity,
                  child: Stack(
                    children: [
                      Positioned.fill(
                        child: RepaintBoundary(
                          child: CustomPaint(
                            painter: _NfDualChartPainter(
                              inbound: inPts,
                              outbound: outPts,
                              maxV: maxV,
                              inboundColor: nf.inbound,
                              outboundColor: nf.outbound,
                              gridColor: nf.borderSubtle,
                              isDark: nf.isDark,
                              scrubIndex:
                                  _scrubIdx ?? (inPts.length - 1).clamp(0, 999),
                              isScrubbing: isScrubbing,
                              isIdle: isIdle,
                            ),
                          ),
                        ),
                      ),
                      if (!isIdle) ...[
                        Positioned(
                          right: 12,
                          top: 0,
                          child: IgnorePointer(
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 4,
                                vertical: 1,
                              ),
                              decoration: BoxDecoration(
                                color: nf.surface1.withValues(alpha: 0.86),
                                borderRadius: BorderRadius.circular(4),
                              ),
                              child: Text(
                                _formatAxisTick(
                                  maxV,
                                  isSpeed: isSpeedUnit,
                                  unit: widget.unit,
                                ),
                                style: NfType.chipMono(nf.textTertiary)
                                    .copyWith(letterSpacing: 0.2),
                              ),
                            ),
                          ),
                        ),
                        Positioned(
                          right: 12,
                          top: (14.0 + (widget.height - 22.0) * 0.5) - 16.0,
                          child: IgnorePointer(
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 4,
                                vertical: 1,
                              ),
                              decoration: BoxDecoration(
                                color: nf.surface1.withValues(alpha: 0.86),
                                borderRadius: BorderRadius.circular(4),
                              ),
                              child: Text(
                                _formatAxisTick(
                                  maxV / 2,
                                  isSpeed: isSpeedUnit,
                                  unit: widget.unit,
                                ),
                                style: NfType.chipMono(nf.textTertiary)
                                    .copyWith(letterSpacing: 0.2),
                              ),
                            ),
                          ),
                        ),
                      ],
                      if (isIdle && !isScrubbing)
                        Center(
                          child: IgnorePointer(
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: NfSpace.md,
                                vertical: 6,
                              ),
                              decoration: BoxDecoration(
                                color: nf.surface2.withValues(alpha: 0.85),
                                borderRadius: NfRadius.brPill,
                                border: Border.all(color: nf.borderSubtle),
                              ),
                              child: Text(
                                'Idle · Waiting for traffic',
                                style: NfType.labelMono(nf.textTertiary),
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              );
            },
          ),
          const SizedBox(height: NfSpace.md),
          Row(
            children: [
              _LegendSwatch(color: nf.inbound, label: widget.inboundLabel),
              const SizedBox(width: NfSpace.lg),
              _LegendSwatch(color: nf.outbound, label: widget.outboundLabel),
              const SizedBox(width: NfSpace.sm),
              Expanded(
                child: Text(
                  peakFmt != null
                      ? 'Peak ${peakFmt.value} ${peakFmt.unit} · ${widget.timeframeLabel}'
                      : widget.timeframeLabel,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.end,
                  style: NfType.labelMono(nf.textTertiary),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _LegendSwatch extends StatelessWidget {
  const _LegendSwatch({required this.color, required this.label});
  final Color color;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 10,
          height: 10,
          decoration: BoxDecoration(
            color: color,
            borderRadius: BorderRadius.circular(3),
          ),
        ),
        const SizedBox(width: 6),
        Text(
          label,
          style: NfType.bodyS(
            context.nf.textSecondary,
            weight: FontWeight.w500,
          ),
        ),
      ],
    );
  }
}

class _NfDualChartPainter extends CustomPainter {
  const _NfDualChartPainter({
    required this.inbound,
    required this.outbound,
    required this.maxV,
    required this.inboundColor,
    required this.outboundColor,
    required this.gridColor,
    required this.isDark,
    required this.scrubIndex,
    required this.isScrubbing,
    required this.isIdle,
  });

  final List<double> inbound;
  final List<double> outbound;
  final double maxV;
  final Color inboundColor;
  final Color outboundColor;
  final Color gridColor;
  final bool isDark;
  final int scrubIndex;
  final bool isScrubbing;
  final bool isIdle;

  Path _buildSmoothPath(
    List<double> pts,
    double plotW,
    double Function(double) yFor,
  ) {
    final dx = plotW / math.max(1, pts.length - 1);
    final path = Path()..moveTo(0, yFor(pts.first));
    for (var i = 0; i < pts.length - 1; i++) {
      final x0 = i * dx;
      final y0 = yFor(pts[i]);
      final x1 = (i + 1) * dx;
      final y1 = yFor(pts[i + 1]);
      final midX = (x0 + x1) / 2;
      path.cubicTo(midX, y0, midX, y1, x1, y1);
    }
    return path;
  }

  @override
  void paint(Canvas canvas, Size size) {
    if (inbound.length < 2) return;
    const topPad = 14.0;
    const bottomPad = 8.0;
    const rightPad = 5.0;
    final plotW = math.max(1.0, size.width - rightPad);
    final plotH = math.max(1.0, size.height - topPad - bottomPad);
    final baselineY = size.height - bottomPad;
    final dx = plotW / (inbound.length - 1);

    // Subtle horizontal gridlines (4 divisions)
    final gridPaint = Paint()
      ..color = gridColor
      ..strokeWidth = 1;
    for (var i = 0; i <= 4; i++) {
      final y = topPad + plotH * (i / 4);
      if (i == 4) {
        canvas.drawLine(Offset(0, y), Offset(plotW, y), gridPaint);
      } else {
        for (double x = 0; x < plotW; x += 6) {
          canvas.drawLine(
            Offset(x, y),
            Offset(math.min(x + 2.5, plotW), y),
            gridPaint,
          );
        }
      }
    }

    double yFor(double v) =>
        baselineY - (v / math.max(maxV, 0.01)).clamp(0.0, 1.0) * plotH;

    final clampedScrub = scrubIndex.clamp(0, inbound.length - 1);
    final scrubX = clampedScrub * dx;

    // Soft area gradient under inbound curve (always subtle, never loud)
    final inPath = _buildSmoothPath(inbound, plotW, yFor);
    if (!isIdle) {
      final areaPath = Path.from(inPath)
        ..lineTo(plotW, baselineY)
        ..lineTo(0, baselineY)
        ..close();
      canvas.drawPath(
        areaPath,
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              inboundColor.withValues(alpha: isDark ? 0.22 : 0.16),
              inboundColor.withValues(alpha: 0.02),
              NfColors.transparent,
            ],
            stops: const [0.0, 0.65, 1.0],
          ).createShader(Rect.fromLTWH(0, topPad, plotW, plotH)),
      );
    }

    // Vertical hatched hairlines up to scrub point (REF-L2 signature detail during scrub or active flow)
    if (!isIdle && isScrubbing) {
      final hatchPaint = Paint()
        ..color = inboundColor.withValues(alpha: isDark ? 0.16 : 0.14)
        ..strokeWidth = 1.0;
      for (double x = 2; x <= scrubX; x += 5) {
        final idxFloat = (x / dx).clamp(0.0, (inbound.length - 1).toDouble());
        final i0 = idxFloat.floor();
        final i1 = math.min(i0 + 1, inbound.length - 1);
        final t = idxFloat - i0;
        final interpY = yFor(inbound[i0] * (1 - t) + inbound[i1] * t);
        canvas.drawLine(Offset(x, interpY), Offset(x, baselineY), hatchPaint);
      }
    }

    // Draw inbound smooth curve
    canvas.drawPath(
      inPath,
      Paint()
        ..color = isIdle ? inboundColor.withValues(alpha: 0.45) : inboundColor
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.1
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round,
    );

    // Draw outbound smooth curve (amber)
    if (outbound.length >= 2) {
      final outPath = _buildSmoothPath(outbound, plotW, yFor);
      canvas.drawPath(
        outPath,
        Paint()
          ..color = isIdle
              ? outboundColor.withValues(alpha: 0.45)
              : outboundColor
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.8
          ..strokeCap = StrokeCap.round
          ..strokeJoin = StrokeJoin.round,
      );
    }

    if (isScrubbing) {
      // Interactive arrow-capped vertical scrub line (REF-L1/L2)
      final safeScrubX = scrubX
          .clamp(4.0, math.max(4.0, plotW - 4.0))
          .toDouble();
      canvas.drawLine(
        Offset(safeScrubX, topPad - 4),
        Offset(safeScrubX, baselineY),
        Paint()
          ..color = inboundColor
          ..strokeWidth = 1.6,
      );
      final capPaint = Paint()..color = inboundColor;
      canvas.drawPath(
        Path()
          ..moveTo(safeScrubX, topPad - 2)
          ..lineTo(safeScrubX - 3.5, topPad - 8)
          ..lineTo(safeScrubX + 3.5, topPad - 8)
          ..close(),
        capPaint,
      );
      final inY = yFor(inbound[clampedScrub]);
      canvas.drawCircle(
        Offset(safeScrubX, inY),
        6.0,
        Paint()..color = inboundColor.withValues(alpha: 0.24),
      );
      canvas.drawCircle(
        Offset(safeScrubX, inY),
        3.4,
        Paint()..color = inboundColor,
      );
      if (outbound.isNotEmpty) {
        final outIdx = clampedScrub.clamp(0, outbound.length - 1);
        final outY = yFor(outbound[outIdx]);
        canvas.drawCircle(
          Offset(safeScrubX, outY),
          3.0,
          Paint()..color = outboundColor,
        );
      }
    } else if (!isIdle) {
      // Calm glowing live endpoint beacons at the latest sample
      final inEndY = yFor(inbound.last);
      canvas.drawCircle(
        Offset(plotW, inEndY),
        6.5,
        Paint()..color = inboundColor.withValues(alpha: 0.22),
      );
      canvas.drawCircle(
        Offset(plotW, inEndY),
        3.2,
        Paint()..color = inboundColor,
      );
      if (outbound.isNotEmpty) {
        final outEndY = yFor(outbound.last);
        canvas.drawCircle(
          Offset(plotW, outEndY),
          2.8,
          Paint()..color = outboundColor,
        );
      }
    }
  }

  @override
  bool shouldRepaint(_NfDualChartPainter old) =>
      old.scrubIndex != scrubIndex ||
      old.isScrubbing != isScrubbing ||
      old.maxV != maxV ||
      old.isIdle != isIdle ||
      old.inbound != inbound ||
      old.outbound != outbound;
}

/// NF-33 · Stacked per-link daily usage bars (7-day or 30-day).
@immutable
class NfUsageBarDay {
  const NfUsageBarDay({
    required this.isoDate,
    required this.shortLabel,
    required this.wifiGb,
    required this.cellularGb,
    required this.ethernetGb,
    this.isToday = false,
  });

  final String isoDate;
  final String shortLabel;
  final double wifiGb;
  final double cellularGb;
  final double ethernetGb;
  final bool isToday;

  double get totalGb => wifiGb + cellularGb + ethernetGb;
}

class NfUsageBars extends StatelessWidget {
  const NfUsageBars({
    super.key,
    required this.days,
    this.selectedIndex,
    this.filterTransport,
    required this.onSelectDay,
    this.height = 160,
  });

  final List<NfUsageBarDay> days;
  final int? selectedIndex;
  final String? filterTransport; // null = all, "wifi", "cellular", "ethernet"
  final ValueChanged<int> onSelectDay;
  final double height;

  double _valFor(NfUsageBarDay d) => switch (filterTransport) {
    'wifi' => d.wifiGb,
    'cellular' => d.cellularGb,
    'ethernet' => d.ethernetGb,
    _ => d.totalGb,
  };

  @override
  Widget build(BuildContext context) {
    final nf = context.nf;
    final maxGb = days.isEmpty
        ? 1.0
        : math.max(days.map(_valFor).reduce(math.max), 0.5);

    return Semantics(
      label: 'Daily data usage chart across ${days.length} days',
      child: SizedBox(
        height: height + 28,
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            for (var i = 0; i < days.length; i++)
              Expanded(
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: () {
                    unawaited(NfHaptics.detent());
                    onSelectDay(i);
                  },
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: [
                      Expanded(
                        child: Align(
                          alignment: Alignment.bottomCenter,
                          child: _StackedBar(
                            day: days[i],
                            maxGb: maxGb,
                            filterTransport: filterTransport,
                            selected:
                                selectedIndex == i ||
                                (selectedIndex == null && days[i].isToday),
                            nf: nf,
                            barWidth: days.length > 10 ? 6 : 18,
                          ),
                        ),
                      ),
                      const SizedBox(height: NfSpace.sm),
                      Text(
                        days[i].shortLabel,
                        maxLines: 1,
                        style: NfType.labelMono(
                          (selectedIndex == i || days[i].isToday)
                              ? nf.textPrimary
                              : nf.textTertiary,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _StackedBar extends StatelessWidget {
  const _StackedBar({
    required this.day,
    required this.maxGb,
    required this.filterTransport,
    required this.selected,
    required this.nf,
    required this.barWidth,
  });

  final NfUsageBarDay day;
  final double maxGb;
  final String? filterTransport;
  final bool selected;
  final NfColors nf;
  final double barWidth;

  @override
  Widget build(BuildContext context) {
    final showWifi = filterTransport == null || filterTransport == 'wifi';
    final showCell = filterTransport == null || filterTransport == 'cellular';
    final showEth = filterTransport == null || filterTransport == 'ethernet';

    final total =
        (showWifi ? day.wifiGb : 0.0) +
        (showCell ? day.cellularGb : 0.0) +
        (showEth ? day.ethernetGb : 0.0);
    final totalFrac = (total / maxGb).clamp(0.04, 1.0);

    return Opacity(
      opacity: selected ? 1.0 : 0.62,
      child: FractionallySizedBox(
        heightFactor: totalFrac,
        child: ClipRRect(
          borderRadius: const BorderRadius.vertical(top: Radius.circular(6)),
          child: SizedBox(
            width: barWidth,
            child: total <= 0
                ? Container(color: nf.surface3)
                : Column(
                    children: [
                      if (showEth && day.ethernetGb > 0)
                        Expanded(
                          flex: math.max(1, (day.ethernetGb * 100).round()),
                          child: Container(color: nf.linkEthernet),
                        ),
                      if (showCell && day.cellularGb > 0)
                        Expanded(
                          flex: math.max(1, (day.cellularGb * 100).round()),
                          child: Container(color: nf.linkCellular),
                        ),
                      if (showWifi && day.wifiGb > 0)
                        Expanded(
                          flex: math.max(1, (day.wifiGb * 100).round()),
                          child: Container(color: nf.linkWifi),
                        ),
                    ],
                  ),
          ),
        ),
      ),
    );
  }
}

/// NF-34 · 60-second inline sparkline with 6 dp end dot.
class NfSpark extends StatelessWidget {
  const NfSpark({
    super.key,
    required this.points,
    this.color,
    this.stale = false,
  });

  final List<double> points;
  final Color? color;
  final bool stale;

  @override
  Widget build(BuildContext context) {
    final nf = context.nf;
    final c = stale ? nf.textTertiary : (color ?? nf.primary);
    return RepaintBoundary(
      child: CustomPaint(
        size: const Size(double.infinity, 24),
        painter: _NfSparkPainter(
          points: downsampleMinMax(points, maxPoints: 60),
          color: c,
        ),
      ),
    );
  }
}

class _NfSparkPainter extends CustomPainter {
  const _NfSparkPainter({required this.points, required this.color});
  final List<double> points;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    if (points.length < 2) return;
    final maxV = points.reduce(math.max);
    final minV = points.reduce(math.min);
    final span = math.max(maxV - minV, 1.0);
    final dx = (size.width - 7) / (points.length - 1);

    Offset pt(int i) {
      final norm = (points[i] - minV) / span;
      return Offset(i * dx, size.height - 4 - norm * (size.height - 8));
    }

    final first = pt(0);
    final path = Path()..moveTo(first.dx, first.dy);
    Offset last = first;
    for (var i = 0; i < points.length - 1; i++) {
      final p0 = pt(i);
      final p1 = pt(i + 1);
      final midX = (p0.dx + p1.dx) / 2;
      path.cubicTo(midX, p0.dy, midX, p1.dy, p1.dx, p1.dy);
      last = p1;
    }

    final fill = Path.from(path)
      ..lineTo(last.dx, size.height)
      ..lineTo(first.dx, size.height)
      ..close();

    canvas.drawPath(
      fill,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [color.withValues(alpha: 0.22), NfColors.transparent],
        ).createShader(Offset.zero & size),
    );

    canvas.drawPath(
      path,
      Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.7
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round,
    );
    canvas.drawCircle(
      last,
      4.5,
      Paint()..color = color.withValues(alpha: 0.28),
    );
    canvas.drawCircle(last, 2.6, Paint()..color = color);
  }

  @override
  bool shouldRepaint(_NfSparkPainter old) =>
      old.points != points || old.color != color;
}
