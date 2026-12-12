import 'dart:math' as math;

import 'package:flutter/widgets.dart';

import '../theme/theme.dart';

/// Unified NetFuse icon family: 24 dp grid, 1.75 dp stroke, rounded caps & joins
/// (DS §3.5). Includes custom transport glyphs and filled active-tab variants.
enum NfIconData {
  // Navigation tabs (line + filled)
  home,
  homeFilled,
  boost,
  boostFilled,
  links,
  linksFilled,
  usage,
  usageFilled,
  settings,
  settingsFilled,

  // Link transports
  wifi,
  cellular,
  ethernet,
  bluetooth,
  relayPhone,

  // Chrome & actions
  back,
  chevronRight,
  chevronDown,
  kebab,
  bell,
  power,
  pulse,
  plus,
  close,
  copy,
  check,
  refresh,

  // Status & semantics
  shield,
  shieldAlert,
  lock,
  info,
  warning,
  cloudOff,
  key,
  battery,
  clock,
  moon,
  sun,
  server,
  sliders,
  arrowUpRight,
  arrowDownRight,
  arrowUp,
  arrowDown,
  sparkle,
  download,
  play,
  pause,
  fullscreen,
  fullscreenExit,
  pip,
  folder,
  unlock,
  replay10,
  forward10,
  audioTrack,
}

class NfIcon extends StatelessWidget {
  const NfIcon(
    this.icon, {
    super.key,
    this.size = 20,
    this.color,
    this.strokeWidth = 1.75,
    this.semanticLabel,
  });

  final NfIconData icon;
  final double size;
  final Color? color;
  final double strokeWidth;
  final String? semanticLabel;

  @override
  Widget build(BuildContext context) {
    final c = color ?? context.nf.textPrimary;
    return Semantics(
      label: semanticLabel,
      excludeSemantics: semanticLabel == null,
      child: RepaintBoundary(
        child: CustomPaint(
          size: Size.square(size),
          painter: _NfIconPainter(
            icon: icon,
            color: c,
            strokeWidth: strokeWidth * (size / 24.0),
          ),
        ),
      ),
    );
  }
}

class _NfIconPainter extends CustomPainter {
  const _NfIconPainter({
    required this.icon,
    required this.color,
    required this.strokeWidth,
  });

  final NfIconData icon;
  final Color color;
  final double strokeWidth;

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.width / 24.0;
    canvas.save();
    canvas.scale(s, s);

    final stroke = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth / s
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    final fill = Paint()
      ..color = color
      ..style = PaintingStyle.fill;

    switch (icon) {
      case NfIconData.home:
        final p = Path()
          ..moveTo(4, 10.5)
          ..lineTo(12, 4)
          ..lineTo(20, 10.5)
          ..lineTo(20, 19)
          ..quadraticBezierTo(20, 20, 19, 20)
          ..lineTo(5, 20)
          ..quadraticBezierTo(4, 20, 4, 19)
          ..close();
        canvas.drawPath(p, stroke);
        canvas.drawLine(const Offset(9.5, 20), const Offset(9.5, 14), stroke);
        canvas.drawLine(const Offset(9.5, 14), const Offset(14.5, 14), stroke);
        canvas.drawLine(const Offset(14.5, 14), const Offset(14.5, 20), stroke);
      case NfIconData.homeFilled:
        final p = Path()
          ..moveTo(3.5, 10.5)
          ..lineTo(12, 3.5)
          ..lineTo(20.5, 10.5)
          ..lineTo(20.5, 19)
          ..quadraticBezierTo(20.5, 20.5, 19, 20.5)
          ..lineTo(14.5, 20.5)
          ..lineTo(14.5, 14.5)
          ..lineTo(9.5, 14.5)
          ..lineTo(9.5, 20.5)
          ..lineTo(5, 20.5)
          ..quadraticBezierTo(3.5, 20.5, 3.5, 19)
          ..close();
        canvas.drawPath(p, fill);
      case NfIconData.links:
        final top = Path()
          ..moveTo(12, 4)
          ..lineTo(20, 8.5)
          ..lineTo(12, 13)
          ..lineTo(4, 8.5)
          ..close();
        canvas.drawPath(top, stroke);
        canvas.drawPath(
          Path()
            ..moveTo(4, 13)
            ..lineTo(12, 17.5)
            ..lineTo(20, 13),
          stroke,
        );
        canvas.drawPath(
          Path()
            ..moveTo(4, 16.5)
            ..lineTo(12, 21)
            ..lineTo(20, 16.5),
          stroke,
        );
      case NfIconData.linksFilled:
        final top = Path()
          ..moveTo(12, 3.5)
          ..lineTo(20.5, 8.5)
          ..lineTo(12, 13.5)
          ..lineTo(3.5, 8.5)
          ..close();
        canvas.drawPath(top, fill);
        canvas.drawPath(
          Path()
            ..moveTo(4, 13.5)
            ..lineTo(12, 18)
            ..lineTo(20, 13.5),
          stroke..strokeWidth = 2.1,
        );
        canvas.drawPath(
          Path()
            ..moveTo(4, 17)
            ..lineTo(12, 21)
            ..lineTo(20, 17),
          stroke..strokeWidth = 2.1,
        );
      case NfIconData.usage:
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            const Rect.fromLTWH(4, 13, 3.5, 7),
            const Radius.circular(1.5),
          ),
          stroke,
        );
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            const Rect.fromLTWH(10.25, 5, 3.5, 15),
            const Radius.circular(1.5),
          ),
          stroke,
        );
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            const Rect.fromLTWH(16.5, 9, 3.5, 11),
            const Radius.circular(1.5),
          ),
          stroke,
        );
      case NfIconData.usageFilled:
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            const Rect.fromLTWH(4, 13, 3.8, 7.5),
            const Radius.circular(1.8),
          ),
          fill,
        );
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            const Rect.fromLTWH(10.1, 4.5, 3.8, 16),
            const Radius.circular(1.8),
          ),
          fill,
        );
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            const Rect.fromLTWH(16.2, 8.5, 3.8, 12),
            const Radius.circular(1.8),
          ),
          fill,
        );
      case NfIconData.settings:
        canvas.drawCircle(const Offset(12, 12), 3.2, stroke);
        canvas.drawCircle(const Offset(12, 12), 7.2, stroke);
        for (var i = 0; i < 8; i++) {
          final a = i * math.pi / 4;
          canvas.drawLine(
            Offset(12 + math.cos(a) * 7.2, 12 + math.sin(a) * 7.2),
            Offset(12 + math.cos(a) * 9.5, 12 + math.sin(a) * 9.5),
            stroke,
          );
        }
      case NfIconData.settingsFilled:
        canvas.drawCircle(const Offset(12, 12), 7.4, fill);
        for (var i = 0; i < 8; i++) {
          final a = i * math.pi / 4;
          canvas.drawLine(
            Offset(12 + math.cos(a) * 6.5, 12 + math.sin(a) * 6.5),
            Offset(12 + math.cos(a) * 9.8, 12 + math.sin(a) * 9.8),
            stroke..strokeWidth = 2.6,
          );
        }
        canvas.drawCircle(
          const Offset(12, 12),
          2.8,
          Paint()..color = NfColors.obsidian.tabBarBg,
        );
      case NfIconData.wifi:
        canvas.drawArc(
          const Rect.fromLTWH(2.5, 5.5, 19, 19),
          -math.pi * 0.78,
          math.pi * 0.56,
          false,
          stroke,
        );
        canvas.drawArc(
          const Rect.fromLTWH(6, 9.5, 12, 12),
          -math.pi * 0.78,
          math.pi * 0.56,
          false,
          stroke,
        );
        canvas.drawArc(
          const Rect.fromLTWH(9.2, 13.3, 5.6, 5.6),
          -math.pi * 0.78,
          math.pi * 0.56,
          false,
          stroke,
        );
        canvas.drawCircle(const Offset(12, 19.2), 1.3, fill);
      case NfIconData.cellular:
        canvas.drawLine(
          const Offset(4.5, 19),
          const Offset(4.5, 15.5),
          stroke..strokeWidth = 2.0,
        );
        canvas.drawLine(const Offset(9.5, 19), const Offset(9.5, 12.2), stroke);
        canvas.drawLine(
          const Offset(14.5, 19),
          const Offset(14.5, 8.8),
          stroke,
        );
        canvas.drawLine(
          const Offset(19.5, 19),
          const Offset(19.5, 5.2),
          stroke,
        );
      case NfIconData.ethernet:
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            const Rect.fromLTWH(5, 4, 14, 10),
            const Radius.circular(2.5),
          ),
          stroke,
        );
        canvas.drawLine(const Offset(8.5, 4), const Offset(8.5, 8), stroke);
        canvas.drawLine(const Offset(12, 4), const Offset(12, 8), stroke);
        canvas.drawLine(const Offset(15.5, 4), const Offset(15.5, 8), stroke);
        canvas.drawLine(const Offset(12, 14), const Offset(12, 20), stroke);
        canvas.drawLine(const Offset(8.5, 20), const Offset(15.5, 20), stroke);
      case NfIconData.bluetooth:
        final p = Path()
          ..moveTo(7, 7.5)
          ..lineTo(17, 16.5)
          ..lineTo(12, 20.5)
          ..lineTo(12, 3.5)
          ..lineTo(17, 7.5)
          ..lineTo(7, 16.5);
        canvas.drawPath(p, stroke);
      case NfIconData.relayPhone:
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            const Rect.fromLTWH(6.5, 3.5, 11, 17),
            const Radius.circular(2.5),
          ),
          stroke,
        );
        canvas.drawLine(
          const Offset(10.5, 17.5),
          const Offset(13.5, 17.5),
          stroke,
        );
        canvas.drawArc(
          const Rect.fromLTWH(9, 7, 6, 6),
          -math.pi * 0.75,
          math.pi * 0.5,
          false,
          stroke,
        );
      case NfIconData.back:
        canvas.drawPath(
          Path()
            ..moveTo(14.5, 6)
            ..lineTo(8.5, 12)
            ..lineTo(14.5, 18),
          stroke,
        );
      case NfIconData.chevronRight:
        canvas.drawPath(
          Path()
            ..moveTo(9.5, 6)
            ..lineTo(15.5, 12)
            ..lineTo(9.5, 18),
          stroke,
        );
      case NfIconData.chevronDown:
        canvas.drawPath(
          Path()
            ..moveTo(6, 9.5)
            ..lineTo(12, 15.5)
            ..lineTo(18, 9.5),
          stroke,
        );
      case NfIconData.kebab:
        canvas.drawCircle(const Offset(12, 6.5), 1.35, fill);
        canvas.drawCircle(const Offset(12, 12), 1.35, fill);
        canvas.drawCircle(const Offset(12, 17.5), 1.35, fill);
      case NfIconData.bell:
        final p = Path()
          ..moveTo(6, 15.5)
          ..lineTo(18, 15.5)
          ..lineTo(17, 13.5)
          ..lineTo(17, 10)
          ..arcToPoint(
            const Offset(7, 10),
            radius: const Radius.circular(5),
            clockwise: false,
          )
          ..lineTo(7, 13.5)
          ..close();
        canvas.drawPath(p, stroke);
        canvas.drawArc(
          const Rect.fromLTWH(10, 17, 4, 3),
          0,
          math.pi,
          false,
          stroke,
        );
      case NfIconData.power:
        canvas.drawLine(
          const Offset(12, 3.5),
          const Offset(12, 11.5),
          stroke..strokeWidth = 2.1,
        );
        canvas.drawArc(
          const Rect.fromLTWH(5, 5.5, 14, 14),
          -math.pi * 0.28,
          math.pi * 1.56,
          false,
          stroke,
        );
      case NfIconData.pulse:
        final p = Path()
          ..moveTo(3, 12)
          ..lineTo(7, 12)
          ..lineTo(9.5, 6.5)
          ..lineTo(13.5, 17.5)
          ..lineTo(16.5, 12)
          ..lineTo(21, 12);
        canvas.drawPath(p, stroke);
      case NfIconData.plus:
        canvas.drawLine(const Offset(12, 5), const Offset(12, 19), stroke);
        canvas.drawLine(const Offset(5, 12), const Offset(19, 12), stroke);
      case NfIconData.close:
        canvas.drawLine(const Offset(6, 6), const Offset(18, 18), stroke);
        canvas.drawLine(const Offset(18, 6), const Offset(6, 18), stroke);
      case NfIconData.copy:
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            const Rect.fromLTWH(9, 9, 11, 11),
            const Radius.circular(2),
          ),
          stroke,
        );
        canvas.drawPath(
          Path()
            ..moveTo(5, 15)
            ..lineTo(5, 5)
            ..lineTo(15, 5),
          stroke,
        );
      case NfIconData.check:
        canvas.drawPath(
          Path()
            ..moveTo(5, 12.5)
            ..lineTo(10, 17.5)
            ..lineTo(19, 7),
          stroke,
        );
      case NfIconData.refresh:
        canvas.drawArc(
          const Rect.fromLTWH(4.5, 4.5, 15, 15),
          -math.pi * 0.3,
          math.pi * 1.55,
          false,
          stroke,
        );
        canvas.drawPath(
          Path()
            ..moveTo(15.5, 4.5)
            ..lineTo(19.5, 5.2)
            ..lineTo(18.5, 9),
          stroke,
        );
      case NfIconData.shield:
        final p = Path()
          ..moveTo(12, 3.5)
          ..lineTo(19, 6.5)
          ..lineTo(19, 12)
          ..quadraticBezierTo(19, 17.5, 12, 20.5)
          ..quadraticBezierTo(5, 17.5, 5, 12)
          ..lineTo(5, 6.5)
          ..close();
        canvas.drawPath(p, stroke);
      case NfIconData.shieldAlert:
        final p = Path()
          ..moveTo(12, 3.5)
          ..lineTo(19, 6.5)
          ..lineTo(19, 12)
          ..quadraticBezierTo(19, 17.5, 12, 20.5)
          ..quadraticBezierTo(5, 17.5, 5, 12)
          ..lineTo(5, 6.5)
          ..close();
        canvas.drawPath(p, stroke);
        canvas.drawLine(const Offset(12, 8.5), const Offset(12, 13), stroke);
        canvas.drawCircle(const Offset(12, 16), 1.0, fill);
      case NfIconData.lock:
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            const Rect.fromLTWH(5.5, 10.5, 13, 9.5),
            const Radius.circular(2.5),
          ),
          stroke,
        );
        canvas.drawArc(
          const Rect.fromLTWH(8.5, 4.5, 7, 10),
          math.pi,
          math.pi,
          false,
          stroke,
        );
      case NfIconData.info:
        canvas.drawCircle(const Offset(12, 12), 8.5, stroke);
        canvas.drawLine(const Offset(12, 11), const Offset(12, 16), stroke);
        canvas.drawCircle(const Offset(12, 8), 1.0, fill);
      case NfIconData.warning:
        final p = Path()
          ..moveTo(12, 4)
          ..lineTo(20.5, 19)
          ..lineTo(3.5, 19)
          ..close();
        canvas.drawPath(p, stroke);
        canvas.drawLine(const Offset(12, 9.5), const Offset(12, 13.8), stroke);
        canvas.drawCircle(const Offset(12, 16.5), 1.0, fill);
      case NfIconData.cloudOff:
        canvas.drawArc(
          const Rect.fromLTWH(6, 7, 12, 10),
          math.pi * 0.9,
          math.pi * 1.2,
          false,
          stroke,
        );
        canvas.drawLine(const Offset(4, 4), const Offset(20, 20), stroke);
      case NfIconData.key:
        canvas.drawCircle(const Offset(8.5, 12), 4, stroke);
        canvas.drawLine(const Offset(12.5, 12), const Offset(20, 12), stroke);
        canvas.drawLine(
          const Offset(17.5, 12),
          const Offset(17.5, 15.5),
          stroke,
        );
        canvas.drawLine(const Offset(20, 12), const Offset(20, 15), stroke);
      case NfIconData.battery:
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            const Rect.fromLTWH(3.5, 7.5, 15, 9),
            const Radius.circular(2),
          ),
          stroke,
        );
        canvas.drawLine(const Offset(20.5, 10), const Offset(20.5, 14), stroke);
        canvas.drawRect(const Rect.fromLTWH(6, 10, 6, 4), fill);
      case NfIconData.clock:
        canvas.drawCircle(const Offset(12, 12), 8.5, stroke);
        canvas.drawLine(const Offset(12, 7.5), const Offset(12, 12), stroke);
        canvas.drawLine(const Offset(12, 12), const Offset(15.5, 13.5), stroke);
      case NfIconData.moon:
        final p = Path()
          ..moveTo(16.5, 15.5)
          ..arcToPoint(
            const Offset(9.5, 6.5),
            radius: const Radius.circular(7),
            largeArc: true,
          )
          ..arcToPoint(
            const Offset(16.5, 15.5),
            radius: const Radius.circular(5.5),
            clockwise: false,
          );
        canvas.drawPath(p, fill);
      case NfIconData.sun:
        canvas.drawCircle(const Offset(12, 12), 4, fill);
        for (var i = 0; i < 8; i++) {
          final a = i * math.pi / 4;
          canvas.drawLine(
            Offset(12 + math.cos(a) * 6.5, 12 + math.sin(a) * 6.5),
            Offset(12 + math.cos(a) * 9, 12 + math.sin(a) * 9),
            stroke,
          );
        }
      case NfIconData.server:
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            const Rect.fromLTWH(4, 4.5, 16, 6),
            const Radius.circular(2),
          ),
          stroke,
        );
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            const Rect.fromLTWH(4, 13.5, 16, 6),
            const Radius.circular(2),
          ),
          stroke,
        );
        canvas.drawCircle(const Offset(8, 7.5), 1, fill);
        canvas.drawCircle(const Offset(8, 16.5), 1, fill);
      case NfIconData.sliders:
        canvas.drawLine(const Offset(4, 7), const Offset(20, 7), stroke);
        canvas.drawLine(const Offset(4, 12), const Offset(20, 12), stroke);
        canvas.drawLine(const Offset(4, 17), const Offset(20, 17), stroke);
        canvas.drawCircle(const Offset(9, 7), 2, fill);
        canvas.drawCircle(const Offset(15, 12), 2, fill);
        canvas.drawCircle(const Offset(10, 17), 2, fill);
      case NfIconData.arrowUpRight:
        canvas.drawLine(const Offset(6, 18), const Offset(18, 6), stroke);
        canvas.drawPath(
          Path()
            ..moveTo(10, 6)
            ..lineTo(18, 6)
            ..lineTo(18, 14),
          stroke,
        );
      case NfIconData.arrowDownRight:
        canvas.drawLine(const Offset(6, 6), const Offset(18, 18), stroke);
        canvas.drawPath(
          Path()
            ..moveTo(10, 18)
            ..lineTo(18, 18)
            ..lineTo(18, 10),
          stroke,
        );
      case NfIconData.arrowUp:
        canvas.drawLine(const Offset(12, 18), const Offset(12, 6), stroke);
        canvas.drawPath(
          Path()
            ..moveTo(7.5, 10.5)
            ..lineTo(12, 6)
            ..lineTo(16.5, 10.5),
          stroke,
        );
      case NfIconData.arrowDown:
        canvas.drawLine(const Offset(12, 6), const Offset(12, 18), stroke);
        canvas.drawPath(
          Path()
            ..moveTo(7.5, 13.5)
            ..lineTo(12, 18)
            ..lineTo(16.5, 13.5),
          stroke,
        );
      case NfIconData.sparkle:
        final p = Path()
          ..moveTo(12, 3)
          ..quadraticBezierTo(12, 12, 21, 12)
          ..quadraticBezierTo(12, 12, 12, 21)
          ..quadraticBezierTo(12, 12, 3, 12)
          ..quadraticBezierTo(12, 12, 12, 3)
          ..close();
        canvas.drawPath(p, stroke);
      case NfIconData.boost:
        final p = Path()
          ..moveTo(13.5, 3)
          ..lineTo(5.5, 13.5)
          ..lineTo(11.5, 13.5)
          ..lineTo(10.5, 21)
          ..lineTo(18.5, 10.5)
          ..lineTo(12.5, 10.5)
          ..close();
        canvas.drawPath(p, stroke);
      case NfIconData.boostFilled:
        final p = Path()
          ..moveTo(13.5, 3)
          ..lineTo(5.5, 13.5)
          ..lineTo(11.5, 13.5)
          ..lineTo(10.5, 21)
          ..lineTo(18.5, 10.5)
          ..lineTo(12.5, 10.5)
          ..close();
        canvas.drawPath(p, fill);
      case NfIconData.download:
        canvas.drawLine(const Offset(12, 4.5), const Offset(12, 15), stroke);
        canvas.drawPath(
          Path()
            ..moveTo(8, 11.5)
            ..lineTo(12, 15.5)
            ..lineTo(16, 11.5),
          stroke,
        );
        canvas.drawPath(
          Path()
            ..moveTo(5, 17.5)
            ..lineTo(5, 19.5)
            ..lineTo(19, 19.5)
            ..lineTo(19, 17.5),
          stroke,
        );
      case NfIconData.play:
        final p = Path()
          ..moveTo(7.5, 5.5)
          ..lineTo(18.5, 12)
          ..lineTo(7.5, 18.5)
          ..close();
        canvas.drawPath(p, fill);
      case NfIconData.pause:
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            const Rect.fromLTWH(6.5, 5.5, 3.8, 13),
            const Radius.circular(1),
          ),
          fill,
        );
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            const Rect.fromLTWH(13.7, 5.5, 3.8, 13),
            const Radius.circular(1),
          ),
          fill,
        );
      case NfIconData.fullscreen:
        canvas.drawPath(
          Path()
            ..moveTo(4.5, 9)
            ..lineTo(4.5, 4.5)
            ..lineTo(9, 4.5),
          stroke,
        );
        canvas.drawPath(
          Path()
            ..moveTo(15, 4.5)
            ..lineTo(19.5, 4.5)
            ..lineTo(19.5, 9),
          stroke,
        );
        canvas.drawPath(
          Path()
            ..moveTo(19.5, 15)
            ..lineTo(19.5, 19.5)
            ..lineTo(15, 19.5),
          stroke,
        );
        canvas.drawPath(
          Path()
            ..moveTo(9, 19.5)
            ..lineTo(4.5, 19.5)
            ..lineTo(4.5, 15),
          stroke,
        );
      case NfIconData.fullscreenExit:
        canvas.drawPath(
          Path()
            ..moveTo(9, 4.5)
            ..lineTo(9, 9)
            ..lineTo(4.5, 9),
          stroke,
        );
        canvas.drawPath(
          Path()
            ..moveTo(15, 4.5)
            ..lineTo(15, 9)
            ..lineTo(19.5, 9),
          stroke,
        );
        canvas.drawPath(
          Path()
            ..moveTo(19.5, 15)
            ..lineTo(15, 15)
            ..lineTo(15, 19.5),
          stroke,
        );
        canvas.drawPath(
          Path()
            ..moveTo(4.5, 15)
            ..lineTo(9, 15)
            ..lineTo(9, 19.5),
          stroke,
        );
      case NfIconData.pip:
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            const Rect.fromLTWH(3.5, 5, 17, 14),
            const Radius.circular(2.5),
          ),
          stroke,
        );
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            const Rect.fromLTWH(11.5, 11.5, 6.5, 5),
            const Radius.circular(1.2),
          ),
          fill,
        );
      case NfIconData.folder:
        final p = Path()
          ..moveTo(3.5, 7)
          ..lineTo(3.5, 18)
          ..lineTo(20.5, 18)
          ..lineTo(20.5, 9)
          ..lineTo(11.5, 9)
          ..lineTo(9.5, 6.5)
          ..lineTo(4, 6.5)
          ..close();
        canvas.drawPath(p, stroke);
      case NfIconData.unlock:
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            const Rect.fromLTWH(5.5, 10.5, 13, 9.5),
            const Radius.circular(2.5),
          ),
          stroke,
        );
        canvas.drawArc(
          const Rect.fromLTWH(8.5, 4.5, 7, 10),
          math.pi,
          math.pi * 0.72,
          false,
          stroke,
        );
      case NfIconData.replay10:
        canvas.drawArc(
          const Rect.fromLTWH(4.5, 5.5, 15, 15),
          -math.pi * 0.5,
          math.pi * 1.45,
          false,
          stroke,
        );
        canvas.drawPath(
          Path()
            ..moveTo(14.0, 3.6)
            ..lineTo(11.6, 5.5)
            ..lineTo(14.0, 7.4),
          stroke,
        );
        canvas.drawLine(
          const Offset(9.8, 11.4),
          const Offset(9.8, 15.2),
          stroke,
        );
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            const Rect.fromLTWH(12.0, 11.4, 2.8, 3.8),
            const Radius.circular(1.4),
          ),
          stroke,
        );
      case NfIconData.forward10:
        canvas.drawArc(
          const Rect.fromLTWH(4.5, 5.5, 15, 15),
          -math.pi * 0.5,
          -math.pi * 1.45,
          false,
          stroke,
        );
        canvas.drawPath(
          Path()
            ..moveTo(10.0, 3.6)
            ..lineTo(12.4, 5.5)
            ..lineTo(10.0, 7.4),
          stroke,
        );
        canvas.drawLine(
          const Offset(9.8, 11.4),
          const Offset(9.8, 15.2),
          stroke,
        );
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            const Rect.fromLTWH(12.0, 11.4, 2.8, 3.8),
            const Radius.circular(1.4),
          ),
          stroke,
        );
      case NfIconData.audioTrack:
        final p = Path()
          ..moveTo(4.5, 9.5)
          ..lineTo(8.5, 9.5)
          ..lineTo(13.5, 5.5)
          ..lineTo(13.5, 18.5)
          ..lineTo(8.5, 14.5)
          ..lineTo(4.5, 14.5)
          ..close();
        canvas.drawPath(p, stroke);
        canvas.drawArc(
          const Rect.fromLTWH(13.5, 8.5, 4.5, 7),
          -math.pi * 0.35,
          math.pi * 0.7,
          false,
          stroke,
        );
        canvas.drawArc(
          const Rect.fromLTWH(15.2, 6, 5.5, 12),
          -math.pi * 0.38,
          math.pi * 0.76,
          false,
          stroke,
        );
    }

    canvas.restore();
  }

  @override
  bool shouldRepaint(_NfIconPainter old) =>
      old.icon != icon || old.color != color || old.strokeWidth != strokeWidth;
}
