import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:netfuse/core/theme/theme.dart';
import 'package:netfuse/data/bridge/bond_api.g.dart';

import '../helpers/pump_nf.dart';

double _relativeLuminance(Color c) {
  double lin(double channel) =>
      channel <= 0.04045 ? channel / 12.92 : math.pow((channel + 0.055) / 1.055, 2.4).toDouble();
  return 0.2126 * lin(c.r) + 0.7152 * lin(c.g) + 0.0722 * lin(c.b);
}

double contrastRatio(Color fg, Color bg) {
  final l1 = _relativeLuminance(fg);
  final l2 = _relativeLuminance(bg);
  final bright = math.max(l1, l2);
  final dark = math.min(l1, l2);
  return (bright + 0.05) / (dark + 0.05);
}

void main() {
  group('WCAG 2.x Contrast Audit (PALETTE §10.1–10.4)', () {
    test('Obsidian text & accent pairings meet 4.5:1 (or documented exception)', () {
      const c = NfColors.obsidian;
      final surfaces = [c.canvas, c.surface1, c.surface2, c.surface3, c.surface4];

      for (final bg in surfaces) {
        expect(contrastRatio(c.textPrimary, bg), greaterThanOrEqualTo(4.5));
        expect(contrastRatio(c.textSecondary, bg), greaterThanOrEqualTo(4.5));
        expect(contrastRatio(c.primary, bg), greaterThanOrEqualTo(4.5));
        expect(contrastRatio(c.mint, bg), greaterThanOrEqualTo(4.5));
        expect(contrastRatio(c.sky, bg), greaterThanOrEqualTo(4.5));
        expect(contrastRatio(c.amber, bg), greaterThanOrEqualTo(4.5));
        expect(contrastRatio(c.coral, bg), greaterThanOrEqualTo(4.5));
        expect(contrastRatio(c.linkWifi, bg), greaterThanOrEqualTo(3.0));
        expect(contrastRatio(c.linkCellular, bg), greaterThanOrEqualTo(3.0));
        expect(contrastRatio(c.linkEthernet, bg), greaterThanOrEqualTo(3.0));
        expect(contrastRatio(c.linkBluetooth, bg), greaterThanOrEqualTo(3.0));
      }

      // text.tertiary passes on canvas through surface3 (>=4.5) and is FORBIDDEN on surface4 (<4.5)
      for (final bg in [c.canvas, c.surface1, c.surface2, c.surface3]) {
        expect(contrastRatio(c.textTertiary, bg), greaterThanOrEqualTo(4.5));
      }
      expect(
        contrastRatio(c.textTertiary, c.surface4),
        lessThan(4.5),
        reason: 'PALETTE §10.1 documents text.tertiary on surface4 as forbidden',
      );

      // Non-text 3:1
      expect(contrastRatio(c.borderStrong, c.surface1), greaterThanOrEqualTo(3.0));
      expect(contrastRatio(c.inbound, c.surface1), greaterThanOrEqualTo(3.0));
      expect(contrastRatio(c.outbound, c.surface1), greaterThanOrEqualTo(3.0));

      // Key pairs (PALETTE §10.3)
      expect(contrastRatio(c.onPrimary, c.primary), greaterThanOrEqualTo(7.0));
      expect(contrastRatio(NfColors.pureWhite, c.dangerFill), greaterThanOrEqualTo(4.5));
    });

    test('Frost text, accents & non-text strokes meet WCAG minimums', () {
      const c = NfColors.frost;
      for (final bg in [c.surface1, c.canvas]) {
        expect(contrastRatio(c.textPrimary, bg), greaterThanOrEqualTo(4.5));
        expect(contrastRatio(c.textSecondary, bg), greaterThanOrEqualTo(4.5));
        expect(contrastRatio(c.textTertiary, bg), greaterThanOrEqualTo(4.5));
        expect(contrastRatio(c.primaryPressed, bg), greaterThanOrEqualTo(4.5));
        expect(contrastRatio(c.violet, bg), greaterThanOrEqualTo(4.5));
        expect(contrastRatio(c.mint, bg), greaterThanOrEqualTo(4.5));
        expect(contrastRatio(c.amber, bg), greaterThanOrEqualTo(4.5));
        expect(contrastRatio(c.coral, bg), greaterThanOrEqualTo(4.5));
        expect(contrastRatio(c.sky, bg), greaterThanOrEqualTo(4.5));
      }
      expect(contrastRatio(c.onPrimary, c.primary), greaterThanOrEqualTo(4.5));
      expect(contrastRatio(c.borderStrong, c.surface1), greaterThanOrEqualTo(3.0));
      expect(contrastRatio(c.inbound, c.surface1), greaterThanOrEqualTo(3.0));
      expect(contrastRatio(c.outbound, c.surface1), greaterThanOrEqualTo(3.0));
    });
  });

  group('Glow specification parity (PALETTE §7.2)', () {
    test('all 8 GlowKind stops match PALETTE §7.2 exactly', () {
      expect(glowSpecs[GlowKind.bonded]!.fade, const Color(0xFF161818));
      expect(glowSpecs[GlowKind.bonded]!.mid, const Color(0xFF46665C));
      expect(glowSpecs[GlowKind.bonded]!.core, const Color(0xFF5D8D7D));

      expect(glowSpecs[GlowKind.degraded]!.fade, const Color(0xFF1F1B14));
      expect(glowSpecs[GlowKind.degraded]!.mid, const Color(0xFF5E4519));
      expect(glowSpecs[GlowKind.degraded]!.core, const Color(0xFFA8792A));

      expect(glowSpecs[GlowKind.singlePath]!.fade, const Color(0xFF14181D));
      expect(glowSpecs[GlowKind.singlePath]!.mid, const Color(0xFF2A4C6B));
      expect(glowSpecs[GlowKind.singlePath]!.core, const Color(0xFF3F7FB5));

      expect(glowSpecs[GlowKind.connecting]!.fade, const Color(0xFF1C1C26));
      expect(glowSpecs[GlowKind.connecting]!.mid, const Color(0xFF43436E));
      expect(glowSpecs[GlowKind.connecting]!.core, const Color(0xFF5B5DB7));

      expect(glowSpecs[GlowKind.failed]!.fade, const Color(0xFF1F1A1A));
      expect(glowSpecs[GlowKind.failed]!.mid, const Color(0xFF6E5350));
      expect(glowSpecs[GlowKind.failed]!.core, const Color(0xFF9C4039));

      expect(glowSpecs[GlowKind.security]!.mid, const Color(0xFF7E3430));
      expect(glowSpecs[GlowKind.security]!.core, const Color(0xFFB8453B));
      expect(glowSpecs[GlowKind.security]!.animated, isFalse);

      expect(glowSpecs[GlowKind.idle]!.fade, const Color(0xFF161617));
      expect(glowSpecs[GlowKind.idle]!.mid, const Color(0xFF2E2E30));
      expect(glowSpecs[GlowKind.idle]!.core, const Color(0xFF4A4A4F));

      // Exhaustive over TunnelPhase
      for (final phase in TunnelPhase.values) {
        expect(glowSpecs.containsKey(glowFor(phase)), isTrue);
      }
      expect(glowFor(TunnelPhase.failed, securityError: true), GlowKind.security);
    });
  });

  group('Typography rules (DS §3.4)', () {
    testWidgets('tabular figures keep identical width for 111 and 888', (tester) async {
      await pumpNf(
        tester,
        Scaffold(
          body: Column(
            children: [
              Text('111', key: const Key('n111'), style: NfType.numberXl(NfColors.obsidian.textNumeral)),
              Text('888', key: const Key('n888'), style: NfType.numberXl(NfColors.obsidian.textNumeral)),
            ],
          ),
        ),
      );
      final w1 = tester.getSize(find.byKey(const Key('n111'))).width;
      final w8 = tester.getSize(find.byKey(const Key('n888'))).width;
      expect((w1 - w8).abs(), lessThan(1.0));
    });
  });
}
