import 'dart:async';
import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../theme/theme.dart';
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
              Text(selected, style: NfType.bodyS(nf.textPrimary, weight: FontWeight.w500)),
            ],
          ),
        ),
      ),
    );
  }
}

/// NF-30 · Stepped area chart with start/end markers & dotted guide lines (REF-D1/D2 Sleep Stages & Heart Rate).
class NfStepChart extends StatelessWidget {
  const NfStepChart({
    super.key,
    required this.levels,
    required this.xLabels,
    required this.semanticSummary,
    this.maxLevel = 3,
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
  final Color? accentColor;
  final double height;
  final bool showEndMarkers;
  final int? highlightIndex;
  final String? highlightLabel;

  @override
  Widget build(BuildContext context) {
    final nf = context.nf;
    final pts = downsampleMinMax(levels);
    final lineColor = accentColor ?? nf.violet;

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
            child: RepaintBoundary(
              child: CustomPaint(
                painter: _NfStepChartPainter(
                  points: pts,
                  maxVal: maxLevel,
                  lineColor: lineColor,
                  secondaryBand: nf.sky,
                  gridColor: nf.borderSubtle,
                  highlightIndex: highlightIndex,
                ),
              ),
            ),
          ),
          const SizedBox(height: NfSpace.xs),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              for (final lbl in xLabels)
                Text(lbl, style: NfType.labelMono(nf.textTertiary)),
            ],
          ),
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
    required this.lineColor,
    required this.secondaryBand,
    required this.gridColor,
    this.highlightIndex,
  });

  final List<double> points;
  final double maxVal;
  final Color lineColor;
  final Color secondaryBand;
  final Color gridColor;
  final int? highlightIndex;

  @override
  void paint(Canvas canvas, Size size) {
    if (points.length < 2) return;
    final gridPaint = Paint()
      ..color = gridColor
      ..strokeWidth = 1;

    // 3 horizontal dotted guide lines
    for (var row = 1; row <= 3; row++) {
      final y = size.height * row / 4;
      for (double x = 0; x < size.width; x += 6) {
        canvas.drawLine(Offset(x, y), Offset(math.min(x + 2.5, size.width), y), gridPaint);
      }
    }

    final stepW = size.width / (points.length - 1);
    final linePath = Path();
    final fillPath = Path();

    double yFor(double v) =>
        size.height - 8 - ((v / math.max(maxVal, 1.0)).clamp(0.0, 1.0) * (size.height - 16));

    final firstY = yFor(points.first);
    linePath.moveTo(0, firstY);
    fillPath.moveTo(0, size.height);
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
    fillPath.lineTo(size.width, size.height);
    fillPath.close();

    final fillPaint = Paint()
      ..shader = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [
          lineColor.withValues(alpha: 0.28),
          secondaryBand.withValues(alpha: 0.08),
          NfColors.transparent,
        ],
      ).createShader(Offset.zero & size);

    canvas.drawPath(fillPath, fillPaint);
    canvas.drawPath(
      linePath,
      Paint()
        ..color = lineColor
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.0
        ..strokeJoin = StrokeJoin.round,
    );

    if (highlightIndex != null && highlightIndex! < points.length) {
      final hx = highlightIndex! * stepW;
      final hy = yFor(points[highlightIndex!]);
      canvas.drawLine(
        Offset(hx, 0),
        Offset(hx, size.height),
        Paint()
          ..color = lineColor
          ..strokeWidth = 1.4,
      );
      canvas.drawCircle(Offset(hx, hy), 4, Paint()..color = lineColor);
    }
  }

  @override
  bool shouldRepaint(_NfStepChartPainter old) =>
      old.points != points || old.lineColor != lineColor || old.highlightIndex != highlightIndex;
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
                painter: _NfAreaPainter(points: pts, color: c, isDark: nf.isDark),
              ),
            ),
          ),
          const SizedBox(height: NfSpace.xs),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              for (final lbl in xLabels)
                Text(lbl, style: NfType.labelMono(nf.textTertiary)),
            ],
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
  bool shouldRepaint(_NfAreaPainter old) => old.points != points || old.color != color;
}

/// NF-32 · Dual-series interactive scrubber chart (REF-L1/L2 "Resource Performance" 842 Mbps).
/// Features vertical hatched shading up to scrub point, arrow-capped vertical line,
/// live top-left readout, square swatches, haptic ticks on gridlines, and 2 s release reset.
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
    this.height = 176,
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
    final readout = inPts.isNotEmpty ? inPts[idx.clamp(0, inPts.length - 1)] : 0.0;
    final outReadout = outPts.isNotEmpty ? outPts[idx.clamp(0, outPts.length - 1)] : 0.0;

    return Semantics(
      label: widget.semanticSummary,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            children: [
              Text(
                readout.round().toString(),
                key: const ValueKey<String>('dual-chart-readout'),
                textScaler: NfType.clampedNumeralScaler(context),
                style: NfType.numberL(nf.textNumeral),
              ),
              const SizedBox(width: NfSpace.xs),
              Text(widget.unit, style: NfType.labelMono(nf.textSecondary)),
              if (_scrubIdx != null) ...[
                const SizedBox(width: NfSpace.md),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                  decoration: BoxDecoration(
                    color: nf.surface4,
                    borderRadius: NfRadius.brXs,
                  ),
                  child: Text(
                    '↓${readout.toStringAsFixed(0)}  ↑${outReadout.toStringAsFixed(0)}',
                    style: NfType.labelMono(nf.textPrimary),
                  ),
                ),
              ],
            ],
          ),
          const SizedBox(height: NfSpace.sm),
          LayoutBuilder(
            builder: (context, constraints) {
              return GestureDetector(
                behavior: HitTestBehavior.opaque,
                onHorizontalDragStart: (d) => _updateScrub(d.localPosition.dx, constraints.maxWidth),
                onHorizontalDragUpdate: (d) => _updateScrub(d.localPosition.dx, constraints.maxWidth),
                onHorizontalDragEnd: (_) => _scheduleRelease(),
                onLongPressMoveUpdate: (d) => _updateScrub(d.localPosition.dx, constraints.maxWidth),
                onLongPressEnd: (_) => _scheduleRelease(),
                child: SizedBox(
                  height: widget.height,
                  width: double.infinity,
                  child: RepaintBoundary(
                    child: CustomPaint(
                      painter: _NfDualChartPainter(
                        inbound: inPts,
                        outbound: outPts,
                        inboundColor: nf.inbound,
                        outboundColor: nf.outbound,
                        gridColor: nf.borderSubtle,
                        scrubIndex: _scrubIdx ?? (inPts.length - 1).clamp(0, 999),
                        isScrubbing: _scrubIdx != null,
                      ),
                    ),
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
              const Spacer(),
              Text(widget.timeframeLabel, style: NfType.labelMono(nf.textTertiary)),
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
          width: 11,
          height: 11,
          decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(3)),
        ),
        const SizedBox(width: 6),
        Text(label, style: NfType.bodyS(context.nf.textPrimary, weight: FontWeight.w500)),
      ],
    );
  }
}

class _NfDualChartPainter extends CustomPainter {
  const _NfDualChartPainter({
    required this.inbound,
    required this.outbound,
    required this.inboundColor,
    required this.outboundColor,
    required this.gridColor,
    required this.scrubIndex,
    required this.isScrubbing,
  });

  final List<double> inbound;
  final List<double> outbound;
  final Color inboundColor;
  final Color outboundColor;
  final Color gridColor;
  final int scrubIndex;
  final bool isScrubbing;

  @override
  void paint(Canvas canvas, Size size) {
    if (inbound.length < 2) return;
    final all = [...inbound, ...outbound];
    final maxV = math.max(all.reduce(math.max) * 1.15, 10.0);
    final dx = size.width / (inbound.length - 1);

    // Subtle 1 px horizontal + vertical grid (REF-L2)
    final gridPaint = Paint()
      ..color = gridColor
      ..strokeWidth = 1;
    for (var i = 1; i <= 4; i++) {
      final y = size.height * i / 5;
      canvas.drawLine(Offset(0, y), Offset(size.width, y), gridPaint);
    }

    double yFor(double v) => size.height - 6 - (v / maxV).clamp(0.0, 1.0) * (size.height - 16);

    // Vertical hatched lines up to scrub point (REF-L2 signature detail!)
    final clampedScrub = scrubIndex.clamp(0, inbound.length - 1);
    final scrubX = clampedScrub * dx;
    final hatchPaint = Paint()
      ..color = inboundColor.withValues(alpha: 0.14)
      ..strokeWidth = 1.0;
    for (double x = 2; x <= scrubX; x += 5) {
      final idxFloat = (x / dx).clamp(0.0, (inbound.length - 1).toDouble());
      final i0 = idxFloat.floor();
      final i1 = math.min(i0 + 1, inbound.length - 1);
      final t = idxFloat - i0;
      final interpY = yFor(inbound[i0] * (1 - t) + inbound[i1] * t);
      canvas.drawLine(Offset(x, interpY), Offset(x, size.height), hatchPaint);
    }

    // Draw inbound solid smooth line
    final inPath = Path()..moveTo(0, yFor(inbound.first));
    for (var i = 1; i < inbound.length; i++) {
      inPath.lineTo(i * dx, yFor(inbound[i]));
    }
    canvas.drawPath(
      inPath,
      Paint()
        ..color = inboundColor
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.0
        ..strokeJoin = StrokeJoin.round,
    );

    // Draw outbound line (amber)
    if (outbound.length >= 2) {
      final outDx = size.width / (outbound.length - 1);
      final outPath = Path()..moveTo(0, yFor(outbound.first));
      for (var i = 1; i < outbound.length; i++) {
        outPath.lineTo(i * outDx, yFor(outbound[i]));
      }
      canvas.drawPath(
        outPath,
        Paint()
          ..color = outboundColor
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.0
          ..strokeJoin = StrokeJoin.round,
      );
    }

    // Blue arrow-capped vertical scrub line (REF-L1/L2)
    final markerPaint = Paint()
      ..color = inboundColor
      ..strokeWidth = isScrubbing ? 1.8 : 1.3;
    canvas.drawLine(Offset(scrubX, 6), Offset(scrubX, size.height - 6), markerPaint);

    // Top & bottom small arrow caps
    final capPaint = Paint()..color = inboundColor;
    canvas.drawPath(
      Path()
        ..moveTo(scrubX, 8)
        ..lineTo(scrubX - 3.5, 2)
        ..lineTo(scrubX + 3.5, 2)
        ..close(),
      capPaint,
    );
    canvas.drawPath(
      Path()
        ..moveTo(scrubX, size.height - 8)
        ..lineTo(scrubX - 3.5, size.height - 2)
        ..lineTo(scrubX + 3.5, size.height - 2)
        ..close(),
      capPaint,
    );
  }

  @override
  bool shouldRepaint(_NfDualChartPainter old) =>
      old.scrubIndex != scrubIndex ||
      old.isScrubbing != isScrubbing ||
      old.inbound != inbound;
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
                            selected: selectedIndex == i ||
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

    final total = (showWifi ? day.wifiGb : 0.0) +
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
            child: Column(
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
        painter: _NfSparkPainter(points: downsampleMinMax(points, maxPoints: 60), color: c),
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
    final dx = (size.width - 6) / (points.length - 1);

    final path = Path();
    Offset last = Offset.zero;
    for (var i = 0; i < points.length; i++) {
      final norm = (points[i] - minV) / span;
      final pt = Offset(i * dx, size.height - 4 - norm * (size.height - 8));
      if (i == 0) {
        path.moveTo(pt.dx, pt.dy);
      } else {
        path.lineTo(pt.dx, pt.dy);
      }
      last = pt;
    }

    canvas.drawPath(
      path,
      Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.6
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round,
    );
    canvas.drawCircle(last, 3.0, Paint()..color = color);
  }

  @override
  bool shouldRepaint(_NfSparkPainter old) => old.points != points || old.color != color;
}
