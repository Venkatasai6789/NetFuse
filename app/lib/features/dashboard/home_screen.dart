import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/l10n/app_localizations.dart';
import '../../core/router/boot_state.dart';
import '../../core/theme/theme.dart';
import '../../core/widgets/widgets.dart';
import '../../data/bridge/bond_api.g.dart';
import '../../data/bridge/bridge_providers.dart';
import '../errors/error_presenter_host.dart';
import 'tunnel_controller.dart';

/// S-10 · Home screen: state-first glow hero with collapsing bar, 2x2 glass tiles,
/// live compact connections strip, Smart-mode sheet (S-12), and coach marks (OB-12).
class HomeScreen extends ConsumerStatefulWidget {
  const HomeScreen({super.key, this.scrollController});

  final ScrollController? scrollController;

  @override
  ConsumerState<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends ConsumerState<HomeScreen>
    with WidgetsBindingObserver {
  late final ScrollController _scroll = widget.scrollController ?? ScrollController();
  double _scrollOffset = 0;
  int _coachStep = 0;
  bool _showPeakTooltip = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _scroll.addListener(_onScroll);
  }

  void _onScroll() {
    if (!mounted) return;
    final off = _scroll.offset;
    if ((off - _scrollOffset).abs() >= 1.0) {
      setState(() => _scrollOffset = off);
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    final visible = state == AppLifecycleState.resumed;
    ref.read(tunnelControllerProvider.notifier).setVisible(visible);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _scroll.removeListener(_onScroll);
    if (widget.scrollController == null) {
      _scroll.dispose();
    }
    super.dispose();
  }

  void _openWhyThisModeSheet(BuildContext context, TunnelSnapshot snap) {
    final l10n = AppLocalizations.of(context);
    final isBestSingle = snap.strategy == 'best-single';

    unawaited(
      NfBottomSheet.show<void>(
        context,
        child: NfBottomSheet(
          title: isBestSingle ? 'Using your fastest link only' : 'Smart mode: Bonded',
          message: snap.strategyReason ??
              'NetFuse continuously compares bonded speed and latency against your fastest single connection.',
          body: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const NfDualChart(
                inbound: [122, 134, 152, 174, 186, 182, 191, 186],
                outbound: [118, 120, 119, 121, 120, 122, 119, 120],
                inboundLabel: 'Bonded',
                outboundLabel: 'Best single',
                timeframeLabel: 'Last 60 s',
                height: 120,
                semanticSummary: 'Comparison of bonded speed versus best single connection over the last 60 seconds.',
              ),
              const SizedBox(height: NfSpace.md),
              NfKeyValueList(
                entries: [
                  ('Strategy', isBestSingle ? 'Best single link' : 'Bonded (ECF)'),
                  ('Download', '${snap.bondedDownMbps.toStringAsFixed(1)} Mbps'),
                  ('Latency', '${snap.bondedRttMs} ms'),
                  ('Packet loss', '${snap.bondedLossPercent.toStringAsFixed(1)}%'),
                ],
              ),
            ],
          ),
          primaryLabel: isBestSingle ? l10n.actionForceBonding : l10n.actionDone,
          onPrimary: () async {
            Navigator.of(context).pop();
            if (isBestSingle) {
              final ok = await NfDialog.show(
                context,
                title: 'Force bonding for 10 minutes?',
                message:
                    'This may be slower or less steady right now. Smart mode will stay off for 10 minutes before re-testing.',
                confirmLabel: l10n.actionForceBonding,
              );
              if (ok == true) {
                await ref.read(tunnelControllerProvider.notifier).forceBonding();
              }
            }
          },
          secondaryLabel: isBestSingle ? l10n.actionClose : null,
          onSecondary: isBestSingle ? () => Navigator.of(context).pop() : null,
        ),
      ),
    );
  }

  void _openTileChartSheet(BuildContext context, String metricTitle, String unit) {
    final hist = ref.read(linkHistoryRepositoryProvider).speedSeries('wifi-1');
    final values = hist.map((p) => p.downMbps).toList();
    unawaited(
      NfBottomSheet.show<void>(
        context,
        child: NfBottomSheet(
          title: '$metricTitle · Last 24 h',
          body: NfAreaChart(
            values: values,
            xLabels: const ['-24h', '-18h', '-12h', '-6h', 'Now'],
            semanticSummary: '$metricTitle trend over the last 24 hours in $unit.',
            height: 156,
          ),
          primaryLabel: 'Close',
          onPrimary: () => Navigator.of(context).pop(),
        ),
      ),
    );
  }

  void _openDebugScenariosSheet(BuildContext context) {
    if (!kDebugMode) return;
    final fake = ref.read(fakeBondHostApiProvider);
    unawaited(
      NfBottomSheet.show<void>(
        context,
        child: NfBottomSheet(
          title: 'Prototype QA Scenarios (P2–P7)',
          message: 'Simulate real network conditions on the scripted fake host.',
          body: Column(
            children: [
              NfListRow(
                title: 'P3 · Simulate Wi-Fi drop & failover',
                subtitle: 'Bonded → amber Degraded → recovery',
                showChevron: true,
                onTap: () {
                  Navigator.of(context).pop();
                  fake.simulateWifiLoss();
                },
              ),
              NfListRow(
                title: 'P4 · Simulate slow bonding (PERF-001)',
                subtitle: 'Smart mode picks best single link',
                showChevron: true,
                onTap: () {
                  Navigator.of(context).pop();
                  fake.simulateSlowBonding();
                },
              ),
              NfListRow(
                title: 'P5 · Simulate daily budget reached',
                subtitle: 'Cellular hits 100% and pauses',
                showChevron: true,
                onTap: () {
                  Navigator.of(context).pop();
                  fake.simulateBudgetReached();
                },
              ),
              NfListRow(
                title: 'P6 · Open 16-code Error & Component Gallery',
                subtitle: 'All tokens, hero lab, and error copy',
                showChevron: true,
                onTap: () {
                  Navigator.of(context).pop();
                  context.push('/gallery');
                },
              ),
              NfListRow(
                title: 'F6 · Attach USB-C Gigabit Ethernet',
                subtitle: 'Adds 3rd live Aggregate link',
                showChevron: true,
                onTap: () {
                  Navigator.of(context).pop();
                  fake.simulateUsbEthernetAttached();
                },
              ),
              NfListRow(
                title: 'Trigger SEC-001 security stop',
                subtitle: 'Static intensified coral warning',
                showChevron: true,
                onTap: () {
                  Navigator.of(context).pop();
                  fake.emitError('SEC-001');
                },
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final nf = context.nf;
    final l10n = AppLocalizations.of(context);
    final uiState = ref.watch(tunnelControllerProvider);
    final boot = ref.watch(bootStateProvider);
    final settings = ref.watch(appSettingsProvider);
    final unreadErrors = ref.watch(unreadErrorCountProvider);
    final snap = uiState.snapshot;
    final vm = homeVmFor(snap, l10n);
    final links = snap.links.whereType<LinkSnapshot>().toList();
    final collapse = heroProgress(_scrollOffset);
    final showCompactBar = collapse >= 0.96;
    final stale = uiState.freshness == Freshness.stale;
    final lostService = uiState.freshness == Freshness.lost;

    final mainValue = uiState.showUploadAxis ? snap.bondedUpMbps : snap.bondedDownMbps;
    final mainUnit = uiState.showUploadAxis ? 'Mbps up' : 'Mbps down';
    final isSmallPhone = MediaQuery.sizeOf(context).width <= 370;
    final textScale = MediaQuery.textScalerOf(context).scale(1.0);
    final singleColTiles = textScale >= 1.8;

    return Stack(
      children: [
        SingleChildScrollView(
          controller: _scroll,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Hero Glow Header Card
              NfGlowCard(
                kind: vm.glow,
                minHeight: isSmallPhone ? 360 : 408,
                bottomPadding: NfSpace.s40 + NfSpace.sm,
                topAppBar: NfAppBar.home(
                  title: l10n.appName,
                  subtitle: 'Sun, 29 Nov · ${snap.activeServerName ?? 'Chennai'}',
                  actions: [
                    if (boot.sampleDataMode)
                      Padding(
                        padding: const EdgeInsets.only(right: NfSpace.xs),
                        child: NfPill(
                          label: l10n.pillSampleData,
                          tone: NfPillTone.info,
                          showDot: false,
                        ),
                      ),
                    NfIconButton(
                      icon: NfIconData.bell,
                      semanticLabel: unreadErrors > 0
                          ? 'Error center, $unreadErrors new'
                          : 'Error center',
                      showBadge: unreadErrors > 0,
                      onPressed: () => context.push('/home/errors'),
                    ),
                    NfIconButton(
                      icon: NfIconData.sliders,
                      semanticLabel: 'Diagnostics and scenarios',
                      onPressed: () => kDebugMode
                          ? _openDebugScenariosSheet(context)
                          : context.push('/home/diagnostics'),
                    ),
                  ],
                ),
                child: Column(
                  children: [
                    const SizedBox(height: NfSpace.sm),
                    // Dark uses Tick Ring + Doto Numeral (REF-D1); Light uses Dotted Dial (REF-L1/L2)
                    if (vm.showSpeedRing && !nf.isDark)
                      NfDotDial(
                        diameter: isSmallPhone ? 236 : 272,
                        progress: (mainValue / (snap.peakDownMbps > 0 ? snap.peakDownMbps : 231)).clamp(0.0, 1.0),
                        valueText: mainValue.toStringAsFixed(1),
                        caption: mainUnit,
                        pillLabel: vm.pillText,
                        pillTone: vm.pillTone,
                        onTap: () => ref.read(tunnelControllerProvider.notifier).toggleRateAxis(),
                        onPillTap: () => _openWhyThisModeSheet(context, snap),
                      )
                    else
                      NfTickRing(
                        diameter: isSmallPhone ? 204 : 236,
                        value: vm.showSpeedRing ? mainValue : 0,
                        peak: snap.peakDownMbps > 0 ? snap.peakDownMbps : 231,
                        variant: NfTickRingVariant.arc,
                        activeColor: glowSpecs[vm.glow]!.accent,
                        onTap: vm.showSpeedRing
                            ? () => ref.read(tunnelControllerProvider.notifier).toggleRateAxis()
                            : null,
                        onLongPress: vm.showSpeedRing
                            ? () => setState(() => _showPeakTooltip = !_showPeakTooltip)
                            : null,
                        semanticLabel: vm.showSpeedRing
                            ? '${vm.pillText}, ${mainValue.round()} megabits per second'
                            : vm.pillText,
                        center: vm.showSpeedRing
                            ? Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  NfDotNumeral(
                                    value: mainValue.round().toString(),
                                    fontSize: isSmallPhone ? 60 : 72,
                                    semanticLabel: '${mainValue.round()} megabits per second',
                                  ),
                                  const SizedBox(height: 2),
                                  Text(mainUnit, style: NfType.labelMono(nf.textSecondary)),
                                  if (_showPeakTooltip)
                                    Padding(
                                      padding: const EdgeInsets.only(top: 4),
                                      child: Text(
                                        'Peak ${snap.peakDownMbps.round()} Mbps',
                                        style: NfType.chipMono(nf.mint),
                                      ),
                                    ),
                                ],
                              )
                            : NfConnectOrb(
                                phase: snap.phase,
                                showSlowHint: uiState.showSlowConnectHint,
                                progressCaption: switch (snap.phase) {
                                  TunnelPhase.discoveringLinks =>
                                    'Finding connections… ${links.length} found',
                                  TunnelPhase.handshaking => 'Securing tunnel…',
                                  TunnelPhase.reconnecting => 'Switching to next region…',
                                  _ => 'Preparing…',
                                },
                                onConnect: () => unawaited(
                                  ref
                                      .read(tunnelControllerProvider.notifier)
                                      .connect(settings.selectedServerId),
                                ),
                                onCancel: () => unawaited(
                                  ref.read(tunnelControllerProvider.notifier).disconnect(),
                                ),
                              ),
                      ),
                    if (nf.isDark || !vm.showSpeedRing) ...[
                      const SizedBox(height: NfSpace.md),
                      NfPill(
                        label: vm.pillText,
                        tone: vm.pillTone,
                        onTap: () => _openWhyThisModeSheet(context, snap),
                      ),
                    ],
                  ],
                ),
              ),

              // Stacked Sheet (24 dp overlap painting cleanly ON TOP of glow)
              NfStackedSheet(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    // Service lost banner (>10 s without snapshot)
                    if (lostService) ...[
                      NfBanner(
                        severity: NfBannerSeverity.warning,
                        title: l10n.bannerReconnectingService,
                        message: 'Waiting for a fresh status update from the background service.',
                        actionLabel: l10n.actionRetryNow,
                        onAction: () => unawaited(
                          ref.read(tunnelControllerProvider.notifier).reattachService(),
                        ),
                      ),
                      const SizedBox(height: NfSpace.md),
                    ],

                    // Contextual state banners (PERF-001, Degraded failover, NET-002)
                    if (snap.strategy == 'best-single' &&
                        snap.phase == TunnelPhase.bonded &&
                        !uiState.dismissedBanners.contains('PERF-001')) ...[
                      NfBanner(
                        severity: NfBannerSeverity.info,
                        title: l10n.errPerf001Title,
                        message: l10n.errPerf001Body,
                        actionLabel: l10n.actionWhy,
                        onAction: () => _openWhyThisModeSheet(context, snap),
                        secondaryLabel: l10n.actionForceBonding,
                        onSecondary: () => _openWhyThisModeSheet(context, snap),
                        onDismiss: () => ref
                            .read(tunnelControllerProvider.notifier)
                            .dismissBanner('PERF-001'),
                      ),
                      const SizedBox(height: NfSpace.md),
                    ] else if (snap.phase == TunnelPhase.degraded &&
                        !uiState.dismissedBanners.contains('DEGRADED')) ...[
                      NfBanner(
                        severity: NfBannerSeverity.warning,
                        title: 'Connection degraded',
                        message: snap.strategyReason ?? l10n.bannerLinkLostFailover,
                        onDismiss: () => ref
                            .read(tunnelControllerProvider.notifier)
                            .dismissBanner('DEGRADED'),
                      ),
                      const SizedBox(height: NfSpace.md),
                    ] else if (snap.phase == TunnelPhase.singlePath &&
                        !uiState.dismissedBanners.contains('NET-002')) ...[
                      NfBanner(
                        severity: NfBannerSeverity.info,
                        title: l10n.errNet002Title,
                        message: l10n.errNet002Body,
                        actionLabel: l10n.actionShowMeHow,
                        onAction: () => context.go('/links'),
                        onDismiss: () => ref
                            .read(tunnelControllerProvider.notifier)
                            .dismissBanner('NET-002'),
                      ),
                      const SizedBox(height: NfSpace.md),
                    ],

                    // Smart-mode inline summary line
                    if (vm.showSpeedRing) ...[
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              snap.strategyReason ?? 'Why: Both connections healthy',
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: NfType.bodyS(nf.textSecondary),
                            ),
                          ),
                          NfButton(
                            label: l10n.actionWhy,
                            size: NfButtonSize.small,
                            variant: NfButtonVariant.ghost,
                            trailingIcon: NfIconData.chevronRight,
                            onPressed: () => _openWhyThisModeSheet(context, snap),
                          ),
                        ],
                      ),
                      const SizedBox(height: NfSpace.sm),
                      // 2x2 Glass Stat Tile Grid (1-col at textScale >= 1.8 per NAV §8)
                      _StatTileGrid(
                        singleColumn: singleColTiles,
                        compact: isSmallPhone,
                        tiles: [
                          NfStatTile(
                            value: snap.bondedDownMbps.toStringAsFixed(0),
                            unit: 'Mbps',
                            label: 'Download',
                            stale: stale,
                            compact: isSmallPhone,
                            onTap: () => _openTileChartSheet(context, 'Download', 'Mbps'),
                            onKebabTap: () => _copyMetric('Download', '${snap.bondedDownMbps.toStringAsFixed(1)} Mbps'),
                          ),
                          NfStatTile(
                            value: snap.bondedUpMbps.toStringAsFixed(0),
                            unit: 'Mbps',
                            label: 'Upload',
                            stale: stale,
                            compact: isSmallPhone,
                            onTap: () => _openTileChartSheet(context, 'Upload', 'Mbps'),
                            onKebabTap: () => _copyMetric('Upload', '${snap.bondedUpMbps.toStringAsFixed(1)} Mbps'),
                          ),
                          NfStatTile(
                            value: '${snap.bondedRttMs}',
                            unit: 'ms',
                            label: 'Latency',
                            stale: stale,
                            compact: isSmallPhone,
                            onTap: () => _openTileChartSheet(context, 'Latency', 'ms'),
                            onKebabTap: () => _copyMetric('Latency', '${snap.bondedRttMs} ms'),
                          ),
                          NfStatTile(
                            value: snap.bondedLossPercent.toStringAsFixed(1),
                            unit: '%',
                            label: 'Packet loss',
                            stale: stale,
                            compact: isSmallPhone,
                            onTap: () => _openTileChartSheet(context, 'Packet loss', '%'),
                            onKebabTap: () => _copyMetric('Packet loss', '${snap.bondedLossPercent.toStringAsFixed(1)}%'),
                          ),
                        ],
                      ),
                      const SizedBox(height: NfSpace.xl),
                    ],

                    // Idle Ready & Last Session Summary (NAV §4.2)
                    if (vm.linksArea == HomeLinksAreaKind.readySummary) ...[
                      Container(
                        padding: const EdgeInsets.all(NfSpace.lg),
                        decoration: BoxDecoration(
                          color: nf.surface1,
                          borderRadius: NfRadius.brLg,
                          border: Border.all(color: nf.borderDefault),
                          boxShadow: nf.cardShadows,
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Ready: ${links.map((l) => l.displayName.split('·').first.trim()).join(' + ')} detected',
                              style: NfType.bodyM(nf.textPrimary, weight: FontWeight.w500),
                            ),
                            if (uiState.lastSession != null) ...[
                              const SizedBox(height: NfSpace.xs),
                              GestureDetector(
                                onTap: () => context.push('/home/summary'),
                                child: Text(
                                  'Last session: ${(uiState.lastSession!.durationSec / 60).round()} min · '
                                  '${formatBytesCompact(uiState.lastSession!.perLinkBytes.values.whereType<int>().fold(0, (a, b) => a + b))} · '
                                  '${uiState.lastSession!.avgDownMbps.round()} Mbps',
                                  style: NfType.labelMono(nf.textSecondary),
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                      const SizedBox(height: NfSpace.lg),
                    ],

                    // Skeleton while preparing
                    if (vm.linksArea == HomeLinksAreaKind.skeleton) ...[
                      const NfSkeleton(height: 92),
                      const SizedBox(height: NfSpace.sm),
                      const NfSkeleton(height: 92),
                      const SizedBox(height: NfSpace.lg),
                    ],

                    // Connections compact strip
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Expanded(
                          child: Text(
                            'Connections',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: NfType.titleM(nf.textPrimary),
                          ),
                        ),
                        NfButton(
                          label: l10n.actionViewAll,
                          size: NfButtonSize.small,
                          variant: NfButtonVariant.ghost,
                          onPressed: () => context.go('/links'),
                        ),
                      ],
                    ),
                    const SizedBox(height: NfSpace.xs),
                    for (final link in links) ...[
                      NfLinkCard(
                        link: link,
                        compact: true,
                        onTap: () => context.go('/links'),
                        onOpenDetail: () => context.go('/links/${link.id}'),
                      ),
                      const SizedBox(height: NfSpace.sm),
                    ],

                    const SizedBox(height: NfSpace.md),

                    // Primary actions under connections (NAV §4.1 & REF-L1 CTA)
                    Row(
                      children: [
                        if (vm.control == HomeControlKind.disconnect) ...[
                          Expanded(
                            child: NfButton(
                              label: l10n.actionDisconnect,
                              variant: NfButtonVariant.tonal,
                              onPressed: () async {
                                await ref
                                    .read(tunnelControllerProvider.notifier)
                                    .disconnect();
                                if (context.mounted) {
                                  unawaited(context.push('/home/summary'));
                                }
                              },
                            ),
                          ),
                          const SizedBox(width: NfSpace.sm),
                        ],
                        Expanded(
                          flex: 2,
                          child: NfButton(
                            label: l10n.actionInspectHealth,
                            variant: NfButtonVariant.pillAction,
                            leadingIcon: NfIconData.pulse,
                            onPressed: () => unawaited(context.push('/home/diagnostics')),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),

        // Collapsing Compact State Bar (>160 dp scroll, NAV §5.3)
        if (showCompactBar)
          Positioned(
            top: 0,
            left: 0,
            right: 0,
            child: Container(
              color: nf.isDark ? nf.surface1 : nf.surface1,
              child: SafeArea(
                bottom: false,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    SizedBox(
                      height: 56,
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: NfSpace.lg),
                        child: Row(
                          children: [
                            Container(
                              width: 8,
                              height: 8,
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                color: glowSpecs[vm.glow]!.accent,
                              ),
                            ),
                            const SizedBox(width: NfSpace.sm),
                            Text(
                              vm.showSpeedRing ? '${mainValue.round()} Mbps' : l10n.appName,
                              style: NfType.titleM(nf.textNumeral),
                            ),
                            const SizedBox(width: NfSpace.sm),
                            NfPill(label: vm.pillText, tone: vm.pillTone, showDot: false),
                            const Spacer(),
                            if (vm.control == HomeControlKind.disconnect)
                              NfIconButton(
                                icon: NfIconData.power,
                                semanticLabel: 'Disconnect',
                                onPressed: () => unawaited(
                                  ref.read(tunnelControllerProvider.notifier).disconnect(),
                                ),
                              ),
                          ],
                        ),
                      ),
                    ),
                    // 2 dp state glow hairline
                    Container(height: 2, color: glowSpecs[vm.glow]!.core),
                  ],
                ),
              ),
            ),
          ),

        // OB-12 One-Time Coach Marks Overlay
        if (boot.onboardingDone && !boot.coachMarksDone && !boot.sampleDataMode)
          Positioned.fill(
            child: GestureDetector(
              onTap: () {
                if (_coachStep < 2) {
                  setState(() => _coachStep++);
                } else {
                  unawaited(ref.read(bootStateProvider.notifier).markCoachMarksDone());
                }
              },
              child: Container(
                color: nf.scrim,
                padding: const EdgeInsets.all(NfSpace.xxl),
                alignment: _coachStep == 0
                    ? Alignment.center
                    : (_coachStep == 1 ? Alignment.bottomCenter : Alignment.topCenter),
                child: Container(
                  margin: const EdgeInsets.symmetric(vertical: NfSpace.s64),
                  padding: const EdgeInsets.all(NfSpace.xl),
                  decoration: BoxDecoration(
                    color: nf.surface4,
                    borderRadius: NfRadius.brXl,
                    border: Border.all(color: nf.primary),
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      NfPill(label: 'TIP ${_coachStep + 1} OF 3', tone: NfPillTone.info),
                      const SizedBox(height: NfSpace.sm),
                      Text(
                        switch (_coachStep) {
                          0 => 'Your combined speed, live.',
                          1 => 'Each connection, with its own controls.',
                          _ => 'Tap the state pill anytime for why NetFuse chose this mode.',
                        },
                        style: NfType.titleM(nf.textPrimary),
                      ),
                      const SizedBox(height: NfSpace.xs),
                      Text(
                        'Tap anywhere to continue',
                        style: NfType.bodyS(nf.textSecondary),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }

  void _copyMetric(String label, String value) {
    unawaited(Clipboard.setData(ClipboardData(text: '$label: $value')));
    ref.read(toastProvider.notifier).show('$label copied');
  }
}

class _StatTileGrid extends StatelessWidget {
  const _StatTileGrid({
    required this.tiles,
    required this.singleColumn,
    required this.compact,
  });

  final List<Widget> tiles;
  final bool singleColumn;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    if (singleColumn) {
      return Column(
        children: [
          for (var i = 0; i < tiles.length; i++) ...[
            tiles[i],
            if (i < tiles.length - 1) const SizedBox(height: NfSpace.sm),
          ],
        ],
      );
    }
    return Column(
      children: [
        Row(
          children: [
            Expanded(child: tiles[0]),
            const SizedBox(width: NfSpace.sm),
            Expanded(child: tiles[1]),
          ],
        ),
        const SizedBox(height: NfSpace.sm),
        Row(
          children: [
            Expanded(child: tiles[2]),
            const SizedBox(width: NfSpace.sm),
            Expanded(child: tiles[3]),
          ],
        ),
      ],
    );
  }
}

/// S-11 · Session Summary screen shown after disconnect (FLOW F2).
class SessionSummaryScreen extends ConsumerWidget {
  const SessionSummaryScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final nf = context.nf;
    final summary = ref.watch(tunnelControllerProvider).lastSession;
    final totalBytes = summary?.perLinkBytes.values
            .whereType<int>()
            .fold(0, (a, b) => a + b) ??
        0;

    return DecoratedBox(
      decoration: nf.canvasDecoration,
      child: Scaffold(
        backgroundColor: NfColors.transparent,
        body: SafeArea(
          child: Column(
            children: [
              NfAppBar.title(
                title: 'Session summary',
                onBack: () => context.pop(),
              ),
              Expanded(
                child: summary == null
                    ? NfEmptyState(
                        illustration: NfIllustrationKind.gaugeEmpty,
                        title: 'No sessions yet',
                        subtitle: 'Connect to combine links and your session stats will appear here.',
                        actionLabel: 'Back to Home',
                        onAction: () => context.go('/home'),
                      )
                    : SingleChildScrollView(
                        padding: const EdgeInsets.all(NfSpace.lg),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Row(
                              children: [
                                Expanded(
                                  child: NfStatCard(
                                    icon: NfIconData.clock,
                                    label: 'Duration',
                                    value: '${(summary.durationSec / 60).round()} min',
                                    deltaValue: '0 drops',
                                    deltaCaption: 'steady',
                                  ),
                                ),
                                const SizedBox(width: NfSpace.md),
                                Expanded(
                                  child: NfStatCard(
                                    icon: NfIconData.pulse,
                                    label: 'Avg speed',
                                    value: '${summary.avgDownMbps.toStringAsFixed(0)} Mbps',
                                    deltaValue: formatBytesCompact(totalBytes),
                                    deltaCaption: 'total',
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: NfSpace.lg),
                            NfKeyValueList(
                              entries: [
                                ('Average download', '${summary.avgDownMbps.toStringAsFixed(1)} Mbps'),
                                ('Average upload', '${summary.avgUpMbps.toStringAsFixed(1)} Mbps'),
                                for (final e in summary.perLinkBytes.entries)
                                  if (e.key != null && e.value != null)
                                    (e.key!, formatBytesCompact(e.value!)),
                              ],
                            ),
                            const SizedBox(height: NfSpace.xl),
                            NfButton(
                              label: 'Close',
                              size: NfButtonSize.large,
                              expand: true,
                              onPressed: () => context.pop(),
                            ),
                          ],
                        ),
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
