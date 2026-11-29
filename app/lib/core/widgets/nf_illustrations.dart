import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../theme/theme.dart';

/// Six mono-line 160 dp geometric error illustrations (DS §3.5, FLOW §6.2).
/// Single accent colour, no faces, no characters.
enum NfIllustrationKind {
  offline,
  key,
  cloudOff,
  gaugeEmpty,
  shieldAlert,
  battery,
}

class NfIllustration extends StatelessWidget {
  const NfIllustration({
    super.key,
    required this.kind,
    this.size = 148,
    this.accentColor,
  });

  final NfIllustrationKind kind;
  final double size;
  final Color? accentColor;

  @override
  Widget build(BuildContext context) {
    final nf = context.nf;
    final accent = accentColor ??
        switch (kind) {
          NfIllustrationKind.offline => nf.coral,
          NfIllustrationKind.key => nf.primary,
          NfIllustrationKind.cloudOff => nf.coral,
          NfIllustrationKind.gaugeEmpty => nf.amber,
          NfIllustrationKind.shieldAlert => nf.coral,
          NfIllustrationKind.battery => nf.amber,
        };

    return ExcludeSemantics(
      child: RepaintBoundary(
        child: CustomPaint(
          size: Size.square(size),
          painter: _NfIllustrationPainter(
            kind: kind,
            accent: accent,
            muted: nf.borderStrong,
          ),
        ),
      ),
    );
  }
}

class _NfIllustrationPainter extends CustomPainter {
  const _NfIllustrationPainter({
    required this.kind,
    required this.accent,
    required this.muted,
  });

  final NfIllustrationKind kind;
  final Color accent;
  final Color muted;

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.width / 160.0;
    canvas.save();
    canvas.scale(s, s);

    final main = Paint()
      ..color = accent
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.4
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    final dim = Paint()
      ..color = muted.withValues(alpha: 0.45)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.4
      ..strokeCap = StrokeCap.round;

    // Precision concentric instrument rings behind every glyph
    canvas.drawCircle(const Offset(80, 80), 64, dim..color = muted.withValues(alpha: 0.2));
    canvas.drawCircle(const Offset(80, 80), 48, dim..color = muted.withValues(alpha: 0.35));

    switch (kind) {
      case NfIllustrationKind.offline:
        // Two broken link lines with slash
        canvas.drawLine(const Offset(42, 72), const Offset(68, 72), main);
        canvas.drawLine(const Offset(42, 92), const Offset(62, 92), main);
        canvas.drawLine(const Offset(94, 72), const Offset(118, 72), dim);
        canvas.drawLine(const Offset(98, 92), const Offset(118, 92), dim);
        canvas.drawLine(const Offset(66, 108), const Offset(96, 52), main);
      case NfIllustrationKind.key:
        canvas.drawCircle(const Offset(62, 80), 18, main);
        canvas.drawCircle(const Offset(62, 80), 6, dim);
        canvas.drawLine(const Offset(80, 80), const Offset(118, 80), main);
        canvas.drawLine(const Offset(104, 80), const Offset(104, 94), main);
        canvas.drawLine(const Offset(116, 80), const Offset(116, 92), main);
      case NfIllustrationKind.cloudOff:
        final cloud = Path()
          ..moveTo(52, 96)
          ..lineTo(108, 96)
          ..arcToPoint(const Offset(108, 68), radius: const Radius.circular(14), clockwise: false)
          ..arcToPoint(const Offset(62, 64), radius: const Radius.circular(22), clockwise: false)
          ..arcToPoint(const Offset(52, 96), radius: const Radius.circular(16), clockwise: false);
        canvas.drawPath(cloud, dim);
        canvas.drawLine(const Offset(46, 48), const Offset(114, 112), main);
      case NfIllustrationKind.gaugeEmpty:
        canvas.drawArc(
          const Rect.fromLTWH(40, 44, 80, 80),
          math.pi * 0.85,
          math.pi * 1.3,
          false,
          dim..strokeWidth = 4,
        );
        canvas.drawArc(
          const Rect.fromLTWH(40, 44, 80, 80),
          math.pi * 0.85,
          math.pi * 1.3,
          false,
          main..strokeWidth = 2.4,
        );
        canvas.drawLine(const Offset(80, 84), const Offset(108, 98), main);
        canvas.drawCircle(const Offset(80, 84), 4, Paint()..color = accent);
      case NfIllustrationKind.shieldAlert:
        final shield = Path()
          ..moveTo(80, 38)
          ..lineTo(116, 52)
          ..lineTo(116, 82)
          ..quadraticBezierTo(116, 110, 80, 124)
          ..quadraticBezierTo(44, 110, 44, 82)
          ..lineTo(44, 52)
          ..close();
        canvas.drawPath(shield, main);
        canvas.drawLine(const Offset(80, 64), const Offset(80, 88), main);
        canvas.drawCircle(const Offset(80, 100), 2.8, Paint()..color = accent);
      case NfIllustrationKind.battery:
        canvas.drawRRect(
          RRect.fromRectAndRadius(const Rect.fromLTWH(44, 58, 66, 44), const Radius.circular(8)),
          main,
        );
        canvas.drawRRect(
          RRect.fromRectAndRadius(const Rect.fromLTWH(112, 71, 7, 18), const Radius.circular(3)),
          Paint()..color = accent,
        );
        canvas.drawLine(const Offset(77, 68), const Offset(71, 80), main);
        canvas.drawLine(const Offset(71, 80), const Offset(83, 80), main);
        canvas.drawLine(const Offset(83, 80), const Offset(77, 92), main);
    }

    canvas.restore();
  }

  @override
  bool shouldRepaint(_NfIllustrationPainter old) =>
      old.kind != kind || old.accent != accent;
}
