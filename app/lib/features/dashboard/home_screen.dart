import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/l10n/app_localizations.dart';
import '../../core/router/boot_state.dart';
import '../../core/theme/theme.dart';
import '../../core/widgets/widgets.dart';
import '../../data/bridge/bond_api.g.dart';
import '../../data/bridge/boost_api.g.dart';
import '../../data/bridge/bridge_providers.dart';
import '../../data/repositories/repositories.dart';
import '../boost/boost_controller.dart';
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
    final histRepo = ref.read(linkHistoryRepositoryProvider);
    final bondedSeries = histRepo
        .speedSeries(LinkHistoryRepository.tunnelSeriesId)
        .map((p) => p.downMbps)
        .toList();
    final bestSeries = histRepo
        .speedSeries(LinkHistoryRepository.bestSingleSeriesId)
        .map((p) => p.downMbps)
        .toList();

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
              NfDualChart(
                inbound: bondedSeries,
                outbound: bestSeries,
                inboundLabel: 'Bonded',
                outboundLabel: 'Best single',
                timeframeLabel: 'Live session',
                height: 120,
                semanticSummary: 'Comparison of live bonded speed versus best single connection.',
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
            Navigator.of(context, rootNavigator: true).pop();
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
          onSecondary: isBestSingle
              ? () => Navigator.of(context, rootNavigator: true).pop()
              : null,
        ),
      ),
    );
  }

  void _openTileChartSheet(
    BuildContext context,
    String metricTitle,
    String unit,
    double Function(SpeedHistoryPoint p) selector,
  ) {
    final hist = ref
        .read(linkHistoryRepositoryProvider)
        .speedSeries(LinkHistoryRepository.tunnelSeriesId);
    final values = hist.map(selector).toList();
    final firstTime = hist.first.timestamp;
    final lastTime = hist.last.timestamp;
    final midTime = firstTime.add(lastTime.difference(firstTime) ~/ 2);
    final xLabels = [
      DateFormat('HH:mm').format(firstTime),
      DateFormat('HH:mm').format(midTime),
      DateFormat('HH:mm:ss').format(lastTime),
    ];
    unawaited(
      NfBottomSheet.show<void>(
        context,
        child: NfBottomSheet(
          title: '$metricTitle · Live session',
          body: NfAreaChart(
            values: values,
            xLabels: xLabels,
            semanticSummary: '$metricTitle trend over the current session in $unit.',
            height: 156,
          ),
          primaryLabel: 'Close',
          onPrimary: () => Navigator.of(context, rootNavigator: true).pop(),
        ),
      ),
    );
  }

  Future<void> _handleModeSwitch(AppMode target) async {
    final boostCtrl = ref.read(boostControllerProvider.notifier);
    final boostState = ref.read(boostControllerProvider);
    if (boostState.mode == target) return;

    if (target == AppMode.onDeviceBoost) {
      final snap = ref.read(tunnelControllerProvider).snapshot;
      final vpnActive = snap.phase != TunnelPhase.idle && snap.phase != TunnelPhase.failed;
      if (vpnActive) {
        final ok = await NfBottomSheet.show<bool>(
          context,
          child: NfBottomSheet(
            title: 'Switch to On-Device Boost?',
            message:
                'VPS / VPN mode is currently active for external apps. Switching will disconnect the VPN cleanly.',
            primaryLabel: 'Disconnect VPN & switch',
            onPrimary: () => Navigator.of(context, rootNavigator: true).pop(true),
            secondaryLabel: 'Cancel',
            onSecondary: () => Navigator.of(context, rootNavigator: true).pop(false),
          ),
        );
        if (ok != true || !mounted) return;
      }
    } else if (boostState.activeCount > 0) {
      final ok = await NfBottomSheet.show<bool>(
        context,
        child: NfBottomSheet(
          title: 'Switch to VPS / VPN Mode?',
          message:
              '${boostState.activeCount} on-device transfer(s) are running. Switching will pause them while VPS / VPN is active.',
          primaryLabel: 'Pause Boost & switch',
          onPrimary: () => Navigator.of(context, rootNavigator: true).pop(true),
          secondaryLabel: 'Cancel',
          onSecondary: () => Navigator.of(context, rootNavigator: true).pop(false),
        ),
      );
      if (ok != true || !mounted) return;
    }

    await boostCtrl.setAppMode(target);
  }

  @override
  Widget build(BuildContext context) {
    final nf = context.nf;
    final l10n = AppLocalizations.of(context);
    final uiState = ref.watch(tunnelControllerProvider);
    final boostState = ref.watch(boostControllerProvider);
    final isOnDeviceMode = boostState.mode == AppMode.onDeviceBoost;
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

    final showUpload = !isOnDeviceMode && uiState.showUploadAxis;
    final mainValue = isOnDeviceMode
        ? boostState.totalDownMbps
        : (showUpload ? snap.bondedUpMbps : snap.bondedDownMbps);
    final mainFmt = formatLiveSpeed(mainValue);
    final downFmt = formatLiveSpeed(
      isOnDeviceMode ? boostState.totalDownMbps : snap.bondedDownMbps,
    );
    final upFmt = formatLiveSpeed(snap.bondedUpMbps);
    final mainUnit = showUpload ? '${mainFmt.unit} up' : '${mainFmt.unit} down';
    final companionText = isOnDeviceMode
        ? '${boostState.activeCount} active · No VPS'
        : (showUpload
            ? '↓ ${downFmt.value} ${downFmt.unit} down'
            : '↑ ${upFmt.value} ${upFmt.unit} up');
    final showBoostRing = isOnDeviceMode && boostState.activeCount > 0;
    final heroGlow = isOnDeviceMode
        ? (showBoostRing ? GlowKind.bonded : GlowKind.connecting)
        : vm.glow;
    final heroPillText = isOnDeviceMode
        ? (showBoostRing ? 'BOOSTING · ${links.length} LINKS' : 'ON-DEVICE · NO VPS')
        : vm.pillText;
    final heroPillTone = isOnDeviceMode
        ? (showBoostRing ? NfPillTone.bonded : NfPillTone.info)
        : vm.pillTone;
    final isSmallPhone = MediaQuery.sizeOf(context).width <= 370;
    final textScale = MediaQuery.textScalerOf(context).scale(1.0);
    final singleColTiles = textScale >= 1.8;
    final histPoints = ref
        .read(linkHistoryRepositoryProvider)
        .speedSeries(LinkHistoryRepository.tunnelSeriesId);
    final recentHist = histPoints.length > 24
        ? histPoints.sublist(histPoints.length - 24)
        : histPoints;
    final downSpark = recentHist.map((p) => p.downMbps).toList();
    final upSpark = recentHist.map((p) => p.upMbps).toList();
    final rttSpark = recentHist.map((p) => p.rttMs.toDouble()).toList();
    final lossSpark = recentHist.map((p) => p.lossPercent).toList();
    final combinedMbps = snap.bondedDownMbps + snap.bondedUpMbps;
    final heroActivity = vm.showSpeedRing
        ? (mainValue / math.max(10.0, snap.peakDownMbps)).clamp(0.0, 1.0)
        : 0.0;
    final totalActiveDown = links
        .where((l) => l.state == 'ready' && l.role != LinkRole.disabled)
        .fold<double>(0.0, (sum, l) => sum + l.downMbps);

    return Stack(
      children: [
        RefreshIndicator(
          color: nf.primary,
          backgroundColor: nf.surface3,
          onRefresh: () => ref.read(tunnelControllerProvider.notifier).reattachService(),
          child: SingleChildScrollView(
            controller: _scroll,
            physics: const AlwaysScrollableScrollPhysics(),
            child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Hero Glow Header Card
              NfGlowCard(
                kind: heroGlow,
                activity: isOnDeviceMode
                    ? (showBoostRing ? 0.75 : 0.15)
                    : heroActivity,
                speedMbps: isOnDeviceMode
                    ? (showBoostRing ? boostState.totalDownMbps : 0.0)
                    : (vm.showSpeedRing ? combinedMbps : 0.0),
                minHeight: isSmallPhone ? 364 : 412,
                bottomPadding: NfSpace.s40 + NfSpace.sm,
                topAppBar: NfAppBar.home(
                  title: l10n.appName,
                  subtitle: isOnDeviceMode
                      ? '${DateFormat('EEE, d MMM').format(DateTime.now())} · On-Device Boost (No VPS)'
                      : '${DateFormat('EEE, d MMM').format(DateTime.now())} · ${snap.activeServerName ?? 'Automatic'}',
                  actions: [
                    NfIconButton(
                      icon: NfIconData.bell,
                      semanticLabel: unreadErrors > 0
                          ? 'Error center, $unreadErrors new'
                          : 'Error center',
                      showBadge: unreadErrors > 0,
                      onPressed: () => context.push('/home/errors'),
                    ),
                  ],
                ),
                child: Column(
                  children: [
                    const SizedBox(height: NfSpace.sm),
                    // Dark uses Tick Ring + Doto Numeral (REF-D1); Light uses Dotted Dial (REF-L1/L2)
                    if (!isOnDeviceMode && vm.showSpeedRing && !nf.isDark)
                      NfDotDial(
                        diameter: isSmallPhone ? 236 : 272,
                        progress: (mainValue / math.max(10.0, snap.peakDownMbps)).clamp(0.0, 1.0),
                        valueText: mainFmt.value,
                        caption: mainUnit,
                        pillLabel: heroPillText,
                        pillTone: heroPillTone,
                        onTap: () => ref.read(tunnelControllerProvider.notifier).toggleRateAxis(),
                        onPillTap: () => _openWhyThisModeSheet(context, snap),
                      )
                    else
                      NfTickRing(
                        diameter: isSmallPhone ? 208 : 244,
                        value: (showBoostRing || (!isOnDeviceMode && vm.showSpeedRing)) ? mainValue : 0,
                        peak: math.max(mainValue, math.max(10.0, snap.peakDownMbps)),
                        variant: NfTickRingVariant.arc,
                        activeColor: glowSpecs[heroGlow]!.accent,
                        onLongPress: (!isOnDeviceMode && vm.showSpeedRing)
                            ? () => setState(() => _showPeakTooltip = !_showPeakTooltip)
                            : null,
                        semanticLabel: (showBoostRing || (!isOnDeviceMode && vm.showSpeedRing))
                            ? '$heroPillText, ${mainFmt.value} ${mainFmt.unit}'
                            : heroPillText,
                        center: isOnDeviceMode
                            ? (showBoostRing
                                ? Column(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      NfDotNumeral(
                                        value: mainFmt.value,
                                        fontSize: isSmallPhone ? 52 : 64,
                                        semanticLabel: '${mainFmt.value} ${mainFmt.unit}',
                                      ),
                                      const SizedBox(height: NfSpace.xs),
                                      Text('↓ $mainUnit', style: NfType.chipMono(nf.textPrimary)),
                                      const SizedBox(height: 5),
                                      Text(companionText, style: NfType.labelMono(nf.textSecondary)),
                                    ],
                                  )
                                : GestureDetector(
                                    behavior: HitTestBehavior.opaque,
                                    onTap: () => context.go('/boost'),
                                    child: Column(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        NfIcon(NfIconData.boost, size: 34, color: nf.mint),
                                        const SizedBox(height: NfSpace.sm),
                                        Text('Open Boost', style: NfType.titleM(nf.textPrimary)),
                                        const SizedBox(height: 2),
                                        Text(
                                          'Download & stream',
                                          style: NfType.labelMono(nf.textSecondary),
                                        ),
                                      ],
                                    ),
                                  ))
                            : (vm.showSpeedRing
                                ? Column(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      NfDotNumeral(
                                        value: mainFmt.value,
                                        fontSize: isSmallPhone ? 52 : 64,
                                        semanticLabel: '${mainFmt.value} ${mainFmt.unit}',
                                      ),
                                      const SizedBox(height: NfSpace.xs),
                                      Semantics(
                                        button: true,
                                        label: 'Switch speed axis, currently $mainUnit',
                                        child: GestureDetector(
                                          behavior: HitTestBehavior.opaque,
                                          onTap: () => ref
                                              .read(tunnelControllerProvider.notifier)
                                              .toggleRateAxis(),
                                          child: Container(
                                            padding: const EdgeInsets.symmetric(
                                              horizontal: NfSpace.md,
                                              vertical: 4,
                                            ),
                                            decoration: BoxDecoration(
                                              color: nf.surface2.withValues(alpha: 0.78),
                                              borderRadius: NfRadius.brPill,
                                              border: Border.all(
                                                color: glowSpecs[vm.glow]!.accent.withValues(alpha: 0.34),
                                              ),
                                            ),
                                            child: Text(
                                              showUpload ? '↑ $mainUnit' : '↓ $mainUnit',
                                              style: NfType.chipMono(nf.textPrimary),
                                            ),
                                          ),
                                        ),
                                      ),
                                      const SizedBox(height: 5),
                                      Text(
                                        companionText,
                                        style: NfType.labelMono(nf.textSecondary),
                                      ),
                                      if (_showPeakTooltip)
                                        Padding(
                                          padding: const EdgeInsets.only(top: 3),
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
                                  )),
                      ),
                    if (isOnDeviceMode || nf.isDark || !vm.showSpeedRing) ...[
                      const SizedBox(height: NfSpace.md),
                      NfPill(
                        label: heroPillText,
                        tone: heroPillTone,
                        onTap: isOnDeviceMode
                            ? () => context.go('/boost')
                            : () => _openWhyThisModeSheet(context, snap),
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
                    // Dual-Mode Switcher (On-Device Boost vs VPS / VPN)
                    NfSegmented<AppMode>(
                      selected: boostState.mode,
                      onChanged: (next) => unawaited(_handleModeSwitch(next)),
                      options: const [
                        NfSegmentOption(
                          value: AppMode.onDeviceBoost,
                          label: 'On-Device',
                          icon: NfIconData.boost,
                        ),
                        NfSegmentOption(
                          value: AppMode.vpsVpn,
                          label: 'VPS / VPN',
                          icon: NfIconData.shield,
                        ),
                      ],
                    ),
                    const SizedBox(height: NfSpace.md),

                    if (isOnDeviceMode) ...[
                      Container(
                        padding: const EdgeInsets.all(NfSpace.lg),
                        decoration: BoxDecoration(
                          color: nf.surface1,
                          borderRadius: NfRadius.brLg,
                          border: Border.all(color: nf.borderDefault),
                          boxShadow: nf.cardShadows,
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Text(
                              'In-app Downloader & Video Streamer',
                              style: NfType.titleM(nf.textPrimary),
                            ),
                            const SizedBox(height: NfSpace.xs),
                            Text(
                              boostState.activeCount > 0
                                  ? '${boostState.activeCount} active transfer(s) running at ${downFmt.value} ${downFmt.unit} without a VPS.'
                                  : 'Combines Wi-Fi and mobile data directly on your phone for HTTP files, torrents, and lag-free video—zero VPS needed.',
                              style: NfType.bodyS(nf.textSecondary),
                            ),
                            const SizedBox(height: NfSpace.md),
                            NfButton(
                              label: 'Open Downloader & Streamer',
                              variant: NfButtonVariant.primary,
                              leadingIcon: NfIconData.boost,
                              expand: true,
                              onPressed: () => context.go('/boost'),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: NfSpace.lg),
                    ] else ...[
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

                    // Smart-mode hairline status strip
                    if (vm.showSpeedRing) ...[
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: NfSpace.md,
                          vertical: NfSpace.xs,
                        ),
                        decoration: BoxDecoration(
                          color: nf.surface1,
                          borderRadius: NfRadius.brMd,
                          border: Border.all(color: nf.borderSubtle),
                        ),
                        child: Row(
                          children: [
                            Container(
                              width: 7,
                              height: 7,
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                color: glowSpecs[vm.glow]!.accent,
                              ),
                            ),
                            const SizedBox(width: NfSpace.sm),
                            Expanded(
                              child: Text(
                                snap.strategyReason ??
                                    (links.length >= 2
                                        ? '${links.length} connections healthy'
                                        : (links.length == 1
                                            ? 'Connected on ${links.first.displayName}'
                                            : 'Waiting for active connection')),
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
                      ),
                      const SizedBox(height: NfSpace.md),
                      // 2x2 Glass Stat Tile Grid (1-col at textScale >= 1.8 per NAV §8)
                      _StatTileGrid(
                        singleColumn: singleColTiles,
                        compact: isSmallPhone,
                        tiles: [
                          NfStatTile(
                            value: downFmt.value,
                            unit: downFmt.unit,
                            label: 'Download',
                            accentColor: nf.mint,
                            sparkline: NfSpark(
                              points: downSpark,
                              color: nf.mint,
                              stale: stale,
                            ),
                            stale: stale,
                            compact: isSmallPhone,
                            onTap: () => _openTileChartSheet(
                              context,
                              'Download',
                              'Mbps',
                              (p) => p.downMbps,
                            ),
                            onKebabTap: () => _copyMetric('Download', '${downFmt.value} ${downFmt.unit}'),
                          ),
                          NfStatTile(
                            value: upFmt.value,
                            unit: upFmt.unit,
                            label: 'Upload',
                            accentColor: nf.sky,
                            sparkline: NfSpark(
                              points: upSpark,
                              color: nf.sky,
                              stale: stale,
                            ),
                            stale: stale,
                            compact: isSmallPhone,
                            onTap: () => _openTileChartSheet(
                              context,
                              'Upload',
                              'Mbps',
                              (p) => p.upMbps,
                            ),
                            onKebabTap: () => _copyMetric('Upload', '${upFmt.value} ${upFmt.unit}'),
                          ),
                          NfStatTile(
                            value: '${snap.bondedRttMs}',
                            unit: 'ms',
                            label: 'Latency',
                            accentColor: snap.bondedRttMs <= 60 ? nf.mint : nf.amber,
                            sparkline: NfSpark(
                              points: rttSpark,
                              color: snap.bondedRttMs <= 60 ? nf.mint : nf.amber,
                              stale: stale,
                            ),
                            stale: stale,
                            compact: isSmallPhone,
                            onTap: () => _openTileChartSheet(
                              context,
                              'Latency',
                              'ms',
                              (p) => p.rttMs.toDouble(),
                            ),
                            onKebabTap: () => _copyMetric('Latency', '${snap.bondedRttMs} ms'),
                          ),
                          NfStatTile(
                            value: snap.bondedLossPercent.toStringAsFixed(1),
                            unit: '%',
                            label: 'Packet loss',
                            accentColor: snap.bondedLossPercent <= 1.0
                                ? nf.mint
                                : (snap.bondedLossPercent <= 3.0 ? nf.amber : nf.coral),
                            sparkline: NfSpark(
                              points: lossSpark,
                              color: snap.bondedLossPercent <= 1.0
                                  ? nf.mint
                                  : (snap.bondedLossPercent <= 3.0 ? nf.amber : nf.coral),
                              stale: stale,
                            ),
                            stale: stale,
                            compact: isSmallPhone,
                            onTap: () => _openTileChartSheet(
                              context,
                              'Packet loss',
                              '%',
                              (p) => p.lossPercent,
                            ),
                            onKebabTap: () => _copyMetric('Packet loss', '${snap.bondedLossPercent.toStringAsFixed(1)}%'),
                          ),
                        ],
                      ),
                      if (links.any(
                        (l) =>
                            l.transport == LinkTransport.cellular &&
                            l.role == LinkRole.backupOnly &&
                            l.state == 'ready',
                      )) ...[
                        const SizedBox(height: NfSpace.md),
                        NfButton(
                          label: 'Combine Mobile data + Wi-Fi',
                          variant: NfButtonVariant.tonal,
                          expand: true,
                          onPressed: () async {
                            final cell = links.firstWhere(
                              (l) => l.transport == LinkTransport.cellular,
                            );
                            final settingsNow = ref.read(appSettingsProvider);
                            if (!settingsNow.cellularBudgetPrompted) {
                              await ref
                                  .read(appSettingsProvider.notifier)
                                  .update((s) => s.copyWith(cellularBudgetPrompted: true));
                              if (!context.mounted) return;
                              final choice = await NfBottomSheet.show<String>(
                                context,
                                child: NfBottomSheet(
                                  title: 'Set a daily mobile budget?',
                                  message:
                                      'Combining mobile data uses your mobile allowance. Setting a daily budget pauses mobile data automatically when reached.',
                                  primaryLabel: 'Set 1 GB daily budget',
                                  onPrimary: () => Navigator.of(context, rootNavigator: true).pop('budget'),
                                  secondaryLabel: 'Continue without budget',
                                  onSecondary: () => Navigator.of(context, rootNavigator: true).pop('continue'),
                                ),
                              );
                              if (choice == null) return;
                              if (choice == 'budget') {
                                await ref
                                    .read(bondHostPortProvider)
                                    .setLinkBudgetMb(cell.id, 1000);
                              }
                            }
                            await ref
                                .read(bondHostPortProvider)
                                .setLinkRole(cell.id, LinkRole.aggregate);
                          },
                        ),
                      ],
                      const SizedBox(height: NfSpace.lg),
                    ],

                    // Idle Ready & Last Session Summary (NAV §4.2)
                    if (vm.linksArea == HomeLinksAreaKind.readySummary &&
                        (links.isNotEmpty || uiState.lastSession != null)) ...[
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
                            if (links.isNotEmpty)
                              Text(
                                'Ready: ${links.map((l) => l.displayName.split('·').first.trim()).join(' + ')} detected',
                                style: NfType.bodyM(nf.textPrimary, weight: FontWeight.w500),
                              ),
                            if (uiState.lastSession != null) ...[
                              if (links.isNotEmpty) const SizedBox(height: NfSpace.xs),
                              GestureDetector(
                                onTap: () => context.push('/home/summary'),
                                child: Text(
                                  'Last session: ${uiState.lastSession!.durationSec < 60 ? '${uiState.lastSession!.durationSec} sec' : '${(uiState.lastSession!.durationSec / 60).round()} min'} · '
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
                    ], // end else (VPS / VPN mode)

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
                    if (links.isEmpty)
                      Container(
                        padding: const EdgeInsets.all(NfSpace.lg),
                        decoration: BoxDecoration(
                          color: nf.surface1,
                          borderRadius: NfRadius.brLg,
                          border: Border.all(color: nf.borderDefault),
                          boxShadow: nf.cardShadows,
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Text(
                              'No network connections detected',
                              style: NfType.bodyM(nf.textPrimary, weight: FontWeight.w600),
                            ),
                            const SizedBox(height: NfSpace.xs),
                            Text(
                              'Turn on Wi-Fi or mobile data to connect and combine your internet.',
                              style: NfType.bodyS(nf.textSecondary),
                            ),
                            const SizedBox(height: NfSpace.md),
                            NfButton(
                              label: 'Connect to a network',
                              variant: NfButtonVariant.tonal,
                              expand: true,
                              onPressed: () => unawaited(
                                ref.read(bondHostPortProvider).openNetworkSettings(),
                              ),
                            ),
                          ],
                        ),
                      )
                    else
                      for (final link in links) ...[
                        NfLinkCard(
                          link: link,
                          compact: true,
                          shareFraction: vm.showSpeedRing
                              ? (totalActiveDown > 0.05
                                  ? (link.downMbps / totalActiveDown).clamp(0.0, 1.0)
                                  : 0.0)
                              : null,
                          onTap: () => context.go('/links'),
                          onOpenDetail: () => context.go('/links/${link.id}'),
                        ),
                        const SizedBox(height: NfSpace.sm),
                      ],

                    const SizedBox(height: NfSpace.md),

                    // Primary actions under connections (stacked to prevent label truncation)
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        NfButton(
                          label: l10n.actionInspectHealth,
                          variant: NfButtonVariant.pillAction,
                          leadingIcon: NfIconData.pulse,
                          expand: true,
                          onPressed: () => unawaited(context.push('/home/diagnostics')),
                        ),
                        if (vm.control == HomeControlKind.disconnect) ...[
                          const SizedBox(height: NfSpace.sm),
                          NfButton(
                            label: l10n.actionDisconnect,
                            variant: NfButtonVariant.tonal,
                            expand: true,
                            onPressed: () async {
                              await ref
                                  .read(tunnelControllerProvider.notifier)
                                  .disconnect();
                              if (context.mounted) {
                                unawaited(context.push('/home/summary'));
                              }
                            },
                          ),
                        ],
                      ],
                    ),
                    const SizedBox(height: NfSpace.s64),
                  ],
                ),
              ),
            ],
          ),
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
                              vm.showSpeedRing
                                  ? '${mainFmt.value} ${mainFmt.unit}'
                                  : l10n.appName,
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
        IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(child: tiles[0]),
              const SizedBox(width: NfSpace.sm),
              Expanded(child: tiles[1]),
            ],
          ),
        ),
        const SizedBox(height: NfSpace.sm),
        IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(child: tiles[2]),
              const SizedBox(width: NfSpace.sm),
              Expanded(child: tiles[3]),
            ],
          ),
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
    final uiState = ref.watch(tunnelControllerProvider);
    final summary = uiState.lastSession;
    final drops = uiState.sessionDropCount;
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
                            IntrinsicHeight(
                              child: Row(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  Expanded(
                                    child: NfStatCard(
                                      icon: NfIconData.clock,
                                      label: 'Duration',
                                      value: summary.durationSec < 60
                                          ? '${summary.durationSec} sec'
                                          : '${(summary.durationSec / 60).round()} min',
                                      deltaValue: '$drops drops',
                                      deltaCaption: drops == 0 ? 'steady' : 'recovered',
                                      positive: drops == 0,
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
                            ),
                            const SizedBox(height: NfSpace.lg),
                            NfKeyValueList(
                              entries: [
                                ('Average download', '${summary.avgDownMbps.toStringAsFixed(1)} Mbps'),
                                ('Average upload', '${summary.avgUpMbps.toStringAsFixed(1)} Mbps'),
                                for (final e in summary.perLinkBytes.entries)
                                  if (e.key != null && e.value != null)
                                    (
                                      uiState.snapshot.links
                                              .whereType<LinkSnapshot>()
                                              .where((l) => l.id == e.key)
                                              .firstOrNull
                                              ?.displayName ??
                                          e.key!,
                                      formatBytesCompact(e.value!),
                                    ),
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
