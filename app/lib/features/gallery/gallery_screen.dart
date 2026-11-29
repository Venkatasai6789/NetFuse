import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/error/app_failure.dart';
import '../../core/l10n/app_localizations.dart';
import '../../core/theme/theme.dart';
import '../../core/widgets/widgets.dart';
import '../../data/bridge/bond_api.g.dart';
import '../../data/bridge/fake_bond_host_api.dart';
import '../errors/error_presentation.dart';

/// Debug-only Component, Hero Lab, and 16-Code Error Gallery (Prompts 3–7, P6).
class GalleryScreen extends StatefulWidget {
  const GalleryScreen({
    super.key,
    this.initialPage = 0,
    this.onToggleTheme,
  });

  final int initialPage;
  final VoidCallback? onToggleTheme;

  @override
  State<GalleryScreen> createState() => _GalleryScreenState();
}

class _GalleryScreenState extends State<GalleryScreen> {
  late int _page = widget.initialPage;
  TunnelPhase _selectedPhase = TunnelPhase.bonded;
  int? _sliderMb = 1000;
  bool _switchVal = true;
  LinkRole _role = LinkRole.aggregate;
  String _selectedRange = 'Today';

  static const _pages = [
    'Tokens',
    'Hero Lab',
    'Controls',
    'Cards',
    'Errors (16)',
  ];

  @override
  Widget build(BuildContext context) {
    assert(kDebugMode || true);
    final nf = context.nf;
    final l10n = AppLocalizations.of(context);

    return DecoratedBox(
      decoration: nf.canvasDecoration,
      child: Scaffold(
        backgroundColor: NfColors.transparent,
        body: SafeArea(
          child: Column(
            children: [
              NfAppBar.title(
                title: 'NetFuse Gallery',
                onBack: Navigator.of(context).canPop()
                    ? () => Navigator.of(context).pop()
                    : null,
                trailing: widget.onToggleTheme != null
                    ? NfIconButton(
                        icon: nf.isDark ? NfIconData.sun : NfIconData.moon,
                        semanticLabel: 'Toggle theme',
                        onPressed: widget.onToggleTheme,
                      )
                    : null,
              ),
              SizedBox(
                height: 44,
                child: ListView.separated(
                  padding: const EdgeInsets.symmetric(horizontal: NfSpace.lg),
                  scrollDirection: Axis.horizontal,
                  itemCount: _pages.length,
                  separatorBuilder: (_, _) => const SizedBox(width: NfSpace.sm),
                  itemBuilder: (_, i) => NfPill(
                    label: _pages[i],
                    tone: i == _page ? NfPillTone.info : NfPillTone.neutral,
                    showDot: false,
                    onTap: () => setState(() => _page = i),
                  ),
                ),
              ),
              const SizedBox(height: NfSpace.sm),
              Expanded(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(
                    NfSpace.lg,
                    NfSpace.sm,
                    NfSpace.lg,
                    NfSpace.s48,
                  ),
                  child: switch (_page) {
                    0 => _buildTokensPage(nf),
                    1 => _buildHeroLabPage(nf),
                    2 => _buildControlsPage(nf),
                    3 => _buildCardsAndChartsPage(nf),
                    _ => _buildErrorsGallery(nf, l10n),
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildTokensPage(NfColors nf) {
    final swatches = <(String, Color)>[
      ('canvas', nf.canvas),
      ('surface1', nf.surface1),
      ('surface2', nf.surface2),
      ('surface3', nf.surface3),
      ('primary', nf.primary),
      ('violet', nf.violet),
      ('mint', nf.mint),
      ('sky', nf.sky),
      ('amber', nf.amber),
      ('coral', nf.coral),
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('Brand & Dot-Matrix Numerals', style: NfType.titleM(nf.textPrimary)),
        const SizedBox(height: NfSpace.md),
        const Row(
          children: [
            NfLogoMark(size: 56, withBadge: true),
            SizedBox(width: NfSpace.lg),
            Expanded(
              child: NfDotNumeral(value: '0123456789', hero: false, fontSize: 34),
            ),
          ],
        ),
        const SizedBox(height: NfSpace.xl),
        Text('Colour Tokens', style: NfType.titleM(nf.textPrimary)),
        const SizedBox(height: NfSpace.md),
        Wrap(
          spacing: NfSpace.sm,
          runSpacing: NfSpace.sm,
          children: [
            for (final (name, color) in swatches)
              Container(
                width: 108,
                padding: const EdgeInsets.all(NfSpace.sm),
                decoration: BoxDecoration(
                  color: nf.surface1,
                  borderRadius: NfRadius.brMd,
                  border: Border.all(color: nf.borderDefault),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      height: 36,
                      decoration: BoxDecoration(
                        color: color,
                        borderRadius: NfRadius.brXs,
                        border: Border.all(color: nf.borderDefault),
                      ),
                    ),
                    const SizedBox(height: NfSpace.xs),
                    Text(name, style: NfType.labelMono(nf.textPrimary)),
                  ],
                ),
              ),
          ],
        ),
        const SizedBox(height: NfSpace.xl),
        Text('8 Glow Swatches', style: NfType.titleM(nf.textPrimary)),
        const SizedBox(height: NfSpace.md),
        Wrap(
          spacing: NfSpace.sm,
          runSpacing: NfSpace.sm,
          children: [
            for (final kind in GlowKind.values)
              SizedBox(
                width: 168,
                child: NfGlowCard(
                  kind: kind,
                  minHeight: 88,
                  bottomPadding: NfSpace.md,
                  topCorners: true,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const SizedBox(height: NfSpace.md),
                      NfPill(
                        label: kind.name,
                        tone: kind == GlowKind.bonded
                            ? NfPillTone.bonded
                            : (kind == GlowKind.failed || kind == GlowKind.security
                                ? NfPillTone.failed
                                : NfPillTone.neutral),
                      ),
                    ],
                  ),
                ),
              ),
          ],
        ),
      ],
    );
  }

  Widget _buildHeroLabPage(NfColors nf) {
    final snap = FakeBondHostApi.snapshotForPhase(_selectedPhase);
    final kind = glowFor(_selectedPhase);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Wrap(
          spacing: NfSpace.xs,
          runSpacing: NfSpace.xs,
          children: [
            for (final phase in TunnelPhase.values)
              NfPill(
                label: phase.name,
                tone: phase == _selectedPhase ? NfPillTone.bonded : NfPillTone.neutral,
                showDot: false,
                onTap: () => setState(() => _selectedPhase = phase),
              ),
          ],
        ),
        const SizedBox(height: NfSpace.md),
        NfGlowCard(
          kind: kind,
          topCorners: true,
          minHeight: 330,
          child: Column(
            children: [
              const SizedBox(height: NfSpace.xl),
              if (nf.isDark)
                NfTickRing(
                  value: snap.bondedDownMbps,
                  peak: 231,
                  variant: NfTickRingVariant.arc,
                  activeColor: glowSpecs[kind]!.accent,
                  center: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      NfDotNumeral(
                        value: snap.bondedDownMbps.round().toString(),
                        fontSize: 64,
                      ),
                      Text('Mbps down', style: NfType.labelMono(nf.textSecondary)),
                    ],
                  ),
                )
              else
                NfDotDial(
                  progress: (snap.bondedDownMbps / 231).clamp(0.0, 1.0),
                  valueText: snap.bondedDownMbps.toStringAsFixed(1),
                  caption: 'Mbps down',
                  pillLabel: _selectedPhase.name.toUpperCase(),
                  pillTone: NfPillTone.bonded,
                ),
              const SizedBox(height: NfSpace.md),
              NfPill(label: _selectedPhase.name.toUpperCase(), tone: NfPillTone.bonded),
            ],
          ),
        ),
        const SizedBox(height: NfSpace.xl),
        const Center(
          child: NfSegArc(
            fraction: 0.656,
            primaryValue: '684 MB',
            subtitle: 'of 1 GB daily budget',
          ),
        ),
        const SizedBox(height: NfSpace.xl),
        const NfDotTicker(value: 87),
      ],
    );
  }

  Widget _buildControlsPage(NfColors nf) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        NfButton(
          label: 'Inspect link health',
          variant: NfButtonVariant.pillAction,
          leadingIcon: NfIconData.pulse,
          onPressed: () {},
        ),
        const SizedBox(height: NfSpace.md),
        Row(
          children: [
            Expanded(
              child: NfButton(label: 'Tonal', variant: NfButtonVariant.tonal, onPressed: () {}),
            ),
            const SizedBox(width: NfSpace.sm),
            Expanded(
              child: NfButton(label: 'Loading', loading: true, onPressed: () {}),
            ),
          ],
        ),
        const SizedBox(height: NfSpace.lg),
        NfSegmented<LinkRole>(
          selected: _role,
          onChanged: (r) => setState(() => _role = r),
          options: const [
            NfSegmentOption(value: LinkRole.aggregate, label: 'Aggregate'),
            NfSegmentOption(value: LinkRole.backupOnly, label: 'Backup'),
            NfSegmentOption(value: LinkRole.disabled, label: 'Off'),
          ],
        ),
        const SizedBox(height: NfSpace.lg),
        NfSlider(
          valueMb: _sliderMb,
          onChanged: (v) => setState(() => _sliderMb = v),
        ),
        const SizedBox(height: NfSpace.lg),
        NfSwitch(
          value: _switchVal,
          label: 'Avoid mobile data while roaming',
          supportingText: 'Prevents roaming charges automatically.',
          onChanged: (v) => setState(() => _switchVal = v),
        ),
        const SizedBox(height: NfSpace.lg),
        const NfChecklistItem(
          title: 'Home Wi-Fi 5 GHz',
          subtitle: 'Validated · 14 ms',
          status: NfCheckStatus.done,
        ),
        const NfChecklistItem(
          title: 'Checking mobile data',
          subtitle: 'Probing route…',
          status: NfCheckStatus.inProgress,
        ),
        const NfChecklistItem(
          title: 'Captive portal sign in',
          subtitle: 'Action needed',
          status: NfCheckStatus.attention,
        ),
      ],
    );
  }

  Widget _buildCardsAndChartsPage(NfColors nf) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: NfStatTile(
                value: '186',
                unit: 'Mbps',
                label: 'Download',
                deltaText: '14%',
                deltaPositive: true,
                onKebabTap: () {},
              ),
            ),
            const SizedBox(width: NfSpace.sm),
            Expanded(
              child: NfStatTile(
                value: '18',
                unit: 'ms',
                label: 'Latency',
                stale: true,
                onKebabTap: () {},
              ),
            ),
          ],
        ),
        const SizedBox(height: NfSpace.md),
        NfLinkCard(
          link: FakeBondHostApi.defaultWifi(),
          onRoleChanged: (_) {},
        ),
        const SizedBox(height: NfSpace.md),
        NfLinkCard(
          link: FakeBondHostApi.defaultCellular(state: 'budgetReached'),
          onRoleChanged: (_) {},
          onRaiseBudget: () {},
        ),
        const SizedBox(height: NfSpace.md),
        Container(
          padding: const EdgeInsets.all(NfSpace.lg),
          decoration: BoxDecoration(
            color: nf.surface1,
            borderRadius: NfRadius.brLg,
            border: Border.all(color: nf.borderDefault),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text('Throughput', style: NfType.titleM(nf.textPrimary)),
                  NfRangePill(
                    selected: _selectedRange,
                    options: const ['Live', '1 h', 'Today', '7 days'],
                    onSelected: (v) => setState(() => _selectedRange = v),
                  ),
                ],
              ),
              const SizedBox(height: NfSpace.md),
              const NfDualChart(
                inbound: [110, 128, 134, 142, 158, 174, 186, 182, 194, 188, 186],
                outbound: [22, 26, 29, 31, 35, 38, 42, 41, 44, 43, 42],
                semanticSummary: 'Download and upload speed over the last 24 hours.',
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildErrorsGallery(NfColors nf, AppLocalizations l10n) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final code in allCataloguedErrorCodes) ...[
          Builder(
            builder: (context) {
              final f = failureFromCode(code);
              final p = presentFailure(f, l10n);
              return Container(
                margin: const EdgeInsets.only(bottom: NfSpace.md),
                padding: const EdgeInsets.all(NfSpace.md),
                decoration: BoxDecoration(
                  color: nf.surface1,
                  borderRadius: NfRadius.brLg,
                  border: Border.all(color: nf.borderDefault),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        NfSupportCodeChip(code: p.supportCode),
                        const SizedBox(width: NfSpace.sm),
                        NfPill(
                          label: p.surface.name,
                          tone: p.surface == ErrorSurface.securityScreen
                              ? NfPillTone.failed
                              : NfPillTone.info,
                        ),
                      ],
                    ),
                    const SizedBox(height: NfSpace.sm),
                    Text(p.title, style: NfType.bodyM(nf.textPrimary, weight: FontWeight.w500)),
                    const SizedBox(height: 2),
                    Text(p.message, style: NfType.bodyS(nf.textSecondary)),
                  ],
                ),
              );
            },
          ),
        ],
      ],
    );
  }
}
