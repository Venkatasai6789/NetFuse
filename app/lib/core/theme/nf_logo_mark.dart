import 'dart:ui' as ui;

import 'package:flutter/widgets.dart';

import 'nf_colors.dart';

/// Vector reproduction of NetFuse's brand emblem (`logo.png`):
/// two parallel rounded bars curving upward and fusing into one thicker stream.
/// Supports [progress] in `0.0..1.0` for the OB-00 / OB-01 merge animation.
class NfLogoMark extends StatelessWidget {
  const NfLogoMark({
    super.key,
    this.size = 48,
    this.progress = 1.0,
    this.color,
    this.withBadge = false,
  });

  final double size;
  final double progress;
  final Color? color;
  final bool withBadge;

  @override
  Widget build(BuildContext context) {
    final nf = context.nf;
    final markColor = color ?? nf.primary;
    final painter = CustomPaint(
      size: Size.square(size),
      painter: _NfLogoPainter(
        color: markColor,
        progress: progress.clamp(0.0, 1.0),
      ),
    );
    if (!withBadge) {
      return Semantics(label: 'NetFuse logo', child: painter);
    }
    return Semantics(
      label: 'NetFuse logo',
      child: Container(
        width: size,
        height: size,
        padding: EdgeInsets.all(size * 0.16),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(size * 0.26),
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: nf.isDark
                ? [nf.surface3, nf.surface1]
                : [nf.surface1, nf.surface2],
          ),
          border: Border.all(color: nf.borderDefault),
        ),
        child: CustomPaint(
          painter: _NfLogoPainter(
            color: markColor,
            progress: progress.clamp(0.0, 1.0),
          ),
        ),
      ),
    );
  }
}

class _NfLogoPainter extends CustomPainter {
  const _NfLogoPainter({required this.color, required this.progress});

  final Color color;
  final double progress;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;

    final upper = Path()
      ..moveTo(w * 0.17, h * 0.54)
      ..lineTo(w * 0.37, h * 0.54)
      ..cubicTo(w * 0.48, h * 0.54, w * 0.53, h * 0.48, w * 0.61, h * 0.39)
      ..lineTo(w * 0.80, h * 0.19);

    final lower = Path()
      ..moveTo(w * 0.17, h * 0.72)
      ..lineTo(w * 0.38, h * 0.72)
      ..cubicTo(w * 0.55, h * 0.72, w * 0.60, h * 0.58, w * 0.66, h * 0.44)
      ..lineTo(w * 0.80, h * 0.25);

    final merged = Path()
      ..moveTo(w * 0.57, h * 0.44)
      ..lineTo(w * 0.80, h * 0.20);

    final basePaint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = w * 0.115
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    final mergedPaint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = w * 0.155
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    _drawTrimmed(canvas, upper, basePaint, progress);
    _drawTrimmed(canvas, lower, basePaint, progress);
    if (progress > 0.45) {
      final mergedProgress = ((progress - 0.45) / 0.55).clamp(0.0, 1.0);
      _drawTrimmed(canvas, merged, mergedPaint, mergedProgress);
    }
  }

  void _drawTrimmed(Canvas canvas, Path path, Paint paint, double t) {
    if (t <= 0) return;
    if (t >= 1) {
      canvas.drawPath(path, paint);
      return;
    }
    for (final ui.PathMetric metric in path.computeMetrics()) {
      canvas.drawPath(metric.extractPath(0, metric.length * t), paint);
    }
  }

  @override
  bool shouldRepaint(_NfLogoPainter old) =>
      old.color != color || old.progress != progress;
}
