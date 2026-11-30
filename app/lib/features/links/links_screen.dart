import 'dart:async';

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
import '../dashboard/tunnel_controller.dart';
import '../errors/error_presenter_host.dart';

/// Cost-safe default role helper (Constitution + Prompt 11).
LinkRole defaultRoleForTransport(LinkTransport t) => switch (t) {
  LinkTransport.ethernet => LinkRole.aggregate,
  LinkTransport.bluetooth => LinkRole.backupOnly,
  LinkTransport.cellular => LinkRole.backupOnly,
  LinkTransport.wifi => LinkRole.aggregate,
};

/// Tracks pending authoritative role changes (reverts if service rejects or is silent > 500 ms).
class LinkPolicyPendingNotifier extends StateNotifier<Map<String, LinkRole>> {
  LinkPolicyPendingNotifier(this._ref) : super(const {});

  final Ref _ref;

  Future<bool> setRole({
    required String linkId,
    required LinkRole previous,
    required LinkRole next,
    required String changedToast,
    required String rejectedToast,
    required String undoLabel,
  }) async {
    state = {...state, linkId: next};
    try {
      await _ref
          .read(bondHostPortProvider)
          .setLinkRole(linkId, next)
          .timeout(NfTiming.bridgeReplyTimeout);
      final updated = Map<String, LinkRole>.of(state)..remove(linkId);
      state = updated;
      _ref
          .read(toastProvider.notifier)
          .show(
            changedToast,
            undoLabel: undoLabel,
            onUndo: () => unawaited(
              setRole(
                linkId: linkId,
                previous: next,
                next: previous,
                changedToast: changedToast,
                rejectedToast: rejectedToast,
                undoLabel: undoLabel,
              ),
            ),
          );
      return true;
    } on Object {
      final reverted = Map<String, LinkRole>.of(state)..remove(linkId);
      state = reverted;
      _ref.read(toastProvider.notifier).show(rejectedToast);
      return false;
    }
  }
}

final linkPolicyPendingProvider =
    StateNotifierProvider<LinkPolicyPendingNotifier, Map<String, LinkRole>>(
      (ref) => LinkPolicyPendingNotifier(ref),
    );

/// S-20 · Links tab: live list of connections with authoritative controls, expand-in-place,
/// swipe-left Disable, budget protection prompt, and Add connection sheet (S-22).
class LinksScreen extends ConsumerStatefulWidget {
  const LinksScreen({super.key, this.scrollController});

  final ScrollController? scrollController;

  @override
  ConsumerState<LinksScreen> createState() => _LinksScreenState();
}

class _LinksScreenState extends ConsumerState<LinksScreen> {
  static const MethodChannel _controlChannel = MethodChannel(
    'com.netfuse.netfuse/platform_diagnostics',
  );

  final Set<String> _expandedIds = {};
  bool _measuringCombined = false;
  Map<String, dynamic>? _combinedSpeedReport;

  Future<void> _runCombinedSpeedTest() async {
    if (_measuringCombined) return;
    setState(() => _measuringCombined = true);
    try {
      final raw = await _controlChannel.invokeMethod<Map<Object?, Object?>>(
        'runCombinedSpeedTest',
      );
      if (!mounted) return;
      unawaited(NfHaptics.detent());
      final mapped = <String, dynamic>{};
      raw?.forEach((k, v) {
        if (k != null) mapped[k.toString()] = v;
      });
      setState(() {
        _measuringCombined = false;
        _combinedSpeedReport = mapped.isEmpty ? null : mapped;
      });
    } on MissingPluginException {
      if (!mounted) return;
      setState(() => _measuringCombined = false);
      ref
          .read(toastProvider.notifier)
          .show('Speed measurement is available on physical Android devices');
    } on Object {
      if (!mounted) return;
      setState(() => _measuringCombined = false);
      ref.read(toastProvider.notifier).show('Could not measure speeds right now');
    }
  }

  Future<void> _changeRole(LinkSnapshot link, LinkRole next) async {
    final l10n = AppLocalizations.of(context);
    final settings = ref.read(appSettingsProvider);

    // One-time cellular Aggregate cost protection sheet (FLOW F3)
    if (link.transport == LinkTransport.cellular &&
        next == LinkRole.aggregate &&
        !settings.cellularBudgetPrompted) {
      await ref
          .read(appSettingsProvider.notifier)
          .update((s) => s.copyWith(cellularBudgetPrompted: true));
      if (!mounted) return;
      final choice = await NfBottomSheet.show<String>(
        context,
        child: NfBottomSheet(
          title: 'Set a daily mobile budget?',
          message: 'Combining mobile data can use your daily allowance quickly. Setting a budget pauses mobile data automatically when reached.',
          primaryLabel: 'Set 1 GB daily budget',
          onPrimary: () =>
              Navigator.of(context, rootNavigator: true).pop('budget'),
          secondaryLabel: 'Continue without budget',
          onSecondary: () =>
              Navigator.of(context, rootNavigator: true).pop('continue'),
        ),
      );
      if (choice == 'budget') {
        await ref.read(bondHostPortProvider).setLinkBudgetMb(link.id, 1000);
      }
      if (choice == null) return;
    }

    await ref
        .read(linkPolicyPendingProvider.notifier)
        .setRole(
          linkId: link.id,
          previous: link.role,
          next: next,
          changedToast: l10n.toastRoleChanged,
          rejectedToast: l10n.toastRoleRejected,
          undoLabel: l10n.actionUndo,
        );
  }

  void _openAddConnectionSheet() {
    final l10n = AppLocalizations.of(context);
    unawaited(
      NfBottomSheet.show<void>(
        context,
        child: NfBottomSheet(
          title: l10n.actionAddConnection,
          message: 'Add another internet source to combine throughput or improve failover.',
          body: Column(
            children: [
              NfListRow(
                leadingIcon: NfIconData.ethernet,
                leadingTint: context.nf.linkEthernet,
                title: 'USB Ethernet',
                subtitle:
                    'Plug in a USB-C Ethernet adapter. Defaults to Aggregate.',
                showChevron: true,
                onTap: () {
                  Navigator.of(context, rootNavigator: true).pop();
                  unawaited(
                    ref
                        .read(bondHostPortProvider)
                        .probeNewLink(LinkTransport.ethernet),
                  );
                  ref
                      .read(toastProvider.notifier)
                      .show('Checking USB Ethernet adapter…');
                },
              ),
              NfListRow(
                leadingIcon: NfIconData.bluetooth,
                leadingTint: context.nf.linkBluetooth,
                title: 'Bluetooth PAN',
                subtitle: 'Experimental. Low speed. Used as backup only.',
                showChevron: true,
                onTap: () {
                  Navigator.of(context, rootNavigator: true).pop();
                  unawaited(
                    ref
                        .read(bondHostPortProvider)
                        .probeNewLink(LinkTransport.bluetooth),
                  );
                  ref
                      .read(toastProvider.notifier)
                      .show('Checking Bluetooth PAN relay…');
                },
              ),
              NfListRow(
                leadingIcon: NfIconData.relayPhone,
                leadingTint: context.nf.linkCellular,
                title: 'Another phone',
                subtitle: 'Use a second phone’s SIM via USB tethering or Wi-Fi hotspot.',
                showChevron: true,
                onTap: () {
                  Navigator.of(context, rootNavigator: true).pop();
                  unawaited(
                    ref
                        .read(bondHostPortProvider)
                        .probeNewLink(LinkTransport.cellular),
                  );
                  ref
                      .read(toastProvider.notifier)
                      .show('Checking tethered connection…');
                },
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _openLongPressMenu(LinkSnapshot link) {
    unawaited(
      NfBottomSheet.show<void>(
        context,
        child: NfBottomSheet(
          title: link.displayName,
          body: Column(
            children: [
              NfListRow(
                leadingIcon: NfIconData.pulse,
                title: 'Test connection',
                onTap: () async {
                  Navigator.of(context, rootNavigator: true).pop();
                  final res = await ref
                      .read(bondHostPortProvider)
                      .testLink(link.id);
                  ref
                      .read(toastProvider.notifier)
                      .show(
                        res.reachable
                            ? '${link.displayName}: ${_formatLinkTestResultDetails(res)}'
                            : '${link.displayName} could not reach the internet',
                      );
                },
              ),
              NfListRow(
                leadingIcon: NfIconData.sliders,
                title: 'Open details',
                showChevron: true,
                onTap: () {
                  Navigator.of(context, rootNavigator: true).pop();
                  context.push('/links/${link.id}');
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
    final pendingRoles = ref.watch(linkPolicyPendingProvider);
    final snap = uiState.snapshot;
    final vm = homeVmFor(snap, l10n);
    final links = snap.links.whereType<LinkSnapshot>().toList();

    return RefreshIndicator(
      color: nf.primary,
      backgroundColor: nf.surface3,
      onRefresh: () =>
          ref.read(tunnelControllerProvider.notifier).reattachService(),
      child: SingleChildScrollView(
        controller: widget.scrollController,
        physics: const AlwaysScrollableScrollPhysics(),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            NfTabHero(
              kind: vm.glow,
              title: 'Connections',
              trailing: NfIconButton(
                icon: NfIconData.plus,
                semanticLabel: 'Add a connection',
                onPressed: _openAddConnectionSheet,
              ),
              subtitleWidget: NfPill(label: vm.pillText, tone: vm.pillTone),
            ),
            NfStackedSheet(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (links.isEmpty)
                    NfEmptyState(
                      illustration: NfIllustrationKind.offline,
                      title: 'No connections detected',
                      subtitle: 'Turn on Wi-Fi or mobile data, or plug in a USB adapter.',
                      actionLabel: l10n.actionOpenNetworkSettings,
                      onAction: () => unawaited(
                        ref.read(bondHostPortProvider).openNetworkSettings(),
                      ),
                    )
                  else ...[
                    if (links.length == 1) ...[
                      NfBanner(
                        severity: NfBannerSeverity.info,
                        title: l10n.errNet002Title,
                        message: l10n.errNet002Body,
                        actionLabel: l10n.actionAddConnection,
                        onAction: _openAddConnectionSheet,
                      ),
                      const SizedBox(height: NfSpace.md),
                    ],
                    for (final link in links) ...[
                      NfLinkCard(
                        link: link,
                        expanded: _expandedIds.contains(link.id),
                        pendingRole: pendingRoles[link.id],
                        onTap: () => setState(() {
                          if (!_expandedIds.remove(link.id)) {
                            _expandedIds.add(link.id);
                          }
                        }),
                        onOpenDetail: () => context.push('/links/${link.id}'),
                        onLongPress: () => _openLongPressMenu(link),
                        onRoleChanged: (r) => unawaited(_changeRole(link, r)),
                        onBudgetChanged: (mb) => unawaited(() async {
                          await ref
                              .read(bondHostPortProvider)
                              .setLinkBudgetMb(link.id, mb);
                          if (!mounted) return;
                          ref
                              .read(toastProvider.notifier)
                              .show(
                                mb == null
                                    ? 'Daily data budget saved: No limit'
                                    : 'Daily data budget saved: ${_formatBudgetMbLabel(mb)}',
                              );
                        }()),
                        onAvoidRoamingChanged: (avoid) => unawaited(
                          ref
                              .read(bondHostPortProvider)
                              .setLinkPolicy(
                                LinkPolicyUpdate(
                                  linkId: link.id,
                                  avoidRoaming: avoid,
                                  wifiFallbackThresholdMbps:
                                      link.wifiThresholdMbps,
                                ),
                              ),
                        ),
                        onSwipeDisable: () =>
                            unawaited(_changeRole(link, LinkRole.disabled)),
                        onSignInPortal: () {
                          ref
                              .read(toastProvider.notifier)
                              .show('Opening captive-portal sign in…');
                          unawaited(
                            ref
                                .read(bondHostPortProvider)
                                .openCaptivePortal(link.id),
                          );
                        },
                        onRaiseBudget: () => unawaited(() async {
                          final nextMb = (link.budgetMb ?? 1000) + 1000;
                          await ref
                              .read(bondHostPortProvider)
                              .setLinkBudgetMb(link.id, nextMb);
                          if (!mounted) return;
                          ref
                              .read(toastProvider.notifier)
                              .show(
                                'Daily data budget saved: ${_formatBudgetMbLabel(nextMb)}',
                              );
                        }()),
                        onSupportedAdapters: () => ref
                            .read(toastProvider.notifier)
                            .show(
                              'ASIX AX88179 and Realtek RTL8153 USB-C adapters supported',
                            ),
                      ),
                      const SizedBox(height: NfSpace.md),
                    ],
                  ],
                  // Dashed "+ Add a connection" card (NAV §4.3)
                  GestureDetector(
                    onTap: _openAddConnectionSheet,
                    child: Container(
                      height: 64,
                      decoration: BoxDecoration(
                        color: nf.surface1.withValues(alpha: 0.6),
                        borderRadius: NfRadius.brLg,
                        border: Border.all(color: nf.borderStrong),
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          NfIcon(NfIconData.plus, size: 18, color: nf.primary),
                          const SizedBox(width: NfSpace.sm),
                          Text(
                            l10n.actionAddConnection,
                            style: NfType.button(nf.primary),
                          ),
                        ],
                      ),
                    ),
                  ),
                  if (links.isNotEmpty) ...[
                    const SizedBox(height: NfSpace.md),
                    NfButton(
                      label: links.length >= 2
                          ? 'Measure individual & combined speeds'
                          : 'Measure connection speed',
                      leadingIcon: NfIconData.pulse,
                      variant: NfButtonVariant.tonal,
                      loading: _measuringCombined,
                      expand: true,
                      onPressed: () => unawaited(_runCombinedSpeedTest()),
                    ),
                    if (_combinedSpeedReport != null) ...[
                      const SizedBox(height: NfSpace.md),
                      NfBanner(
                        severity: (_combinedSpeedReport!['completed'] as bool? ?? false)
                            ? NfBannerSeverity.info
                            : NfBannerSeverity.warning,
                        title: _combinedSpeedBannerTitle(_combinedSpeedReport!),
                        message: _combinedSpeedBannerBody(_combinedSpeedReport!),
                        onDismiss: () => setState(() => _combinedSpeedReport = null),
                      ),
                    ],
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

String _formatRateCompact(double mbps) {
  final fmt = formatLiveSpeed(mbps);
  return '${fmt.value} ${fmt.unit}';
}

String _formatLinkTestResultDetails(LinkTestResult res) {
  final parts = res.summaryCode.split('|');
  if (parts.length >= 3 && parts[0] == 'OK') {
    final dl = double.tryParse(parts[1]);
    final ul = double.tryParse(parts[2]);
    if (dl != null && ul != null) {
      return 'Down ${_formatRateCompact(dl)} · Up ${_formatRateCompact(ul)} · '
          'RTT ${res.rttMs} ms · MTU ${res.mtu} bytes';
    }
  }
  return 'RTT ${res.rttMs} ms · Loss ${res.lossPercent.toStringAsFixed(1)}% · MTU ${res.mtu} bytes';
}

String _combinedSpeedBannerTitle(Map<String, dynamic> report) {
  final ok = report['completed'] as bool? ?? false;
  if (!ok) return 'Could not reach speed test server';
  final dl = (report['totalDownMbps'] as num?)?.toDouble() ?? 0.0;
  final ul = (report['totalUpMbps'] as num?)?.toDouble() ?? 0.0;
  final rawLinks = report['links'] as List<Object?>? ?? const [];
  final prefix = rawLinks.length >= 2 ? 'Merged live speed' : 'Measured speed';
  return '$prefix: ↓ ${_formatRateCompact(dl)} · ↑ ${_formatRateCompact(ul)}';
}

String _combinedSpeedBannerBody(Map<String, dynamic> report) {
  final rawLinks = report['links'] as List<Object?>? ?? const [];
  if (rawLinks.isEmpty) {
    return 'No active internet connections available to measure.';
  }
  final segments = <String>[];
  for (final item in rawLinks) {
    if (item is! Map<Object?, Object?>) continue;
    final name = item['name']?.toString() ?? 'Connection';
    final dl = (item['downMbps'] as num?)?.toDouble() ?? 0.0;
    final ul = (item['upMbps'] as num?)?.toDouble() ?? 0.0;
    final rtt = (item['rttMs'] as num?)?.toInt() ?? 0;
    final rttText = rtt > 0 ? ' ($rtt ms)' : '';
    segments.add('$name$rttText: ↓ ${_formatRateCompact(dl)} / ↑ ${_formatRateCompact(ul)}');
  }
  return segments.join(' · ');
}

String _formatBudgetMbLabel(int? mb) {
  if (mb == null) return 'No limit';
  if (mb >= 1000) {
    final gb = mb / 1000.0;
    return '${gb.toStringAsFixed(gb == gb.roundToDouble() ? 0 : 1)} GB';
  }
  return '$mb MB';
}

(String, NfPillTone, GlowKind) _detailStateMeta(LinkSnapshot link) {
  if (link.role == LinkRole.disabled) {
    return ('OFF', NfPillTone.neutral, GlowKind.idle);
  }
  return switch (link.state) {
    'ready' =>
      link.role == LinkRole.backupOnly
          ? ('BACKUP', NfPillTone.degraded, GlowKind.degraded)
          : ('READY', NfPillTone.bonded, GlowKind.bonded),
    'probing' => ('CHECKING', NfPillTone.connecting, GlowKind.connecting),
    'blocked' => ('SIGN IN', NfPillTone.degraded, GlowKind.degraded),
    'lost' => ('LOST', NfPillTone.neutral, GlowKind.idle),
    'budgetReached' => ('BUDGET HIT', NfPillTone.degraded, GlowKind.degraded),
    'unsupported' => ('UNSUPPORTED', NfPillTone.failed, GlowKind.failed),
    _ => ('READY', NfPillTone.bonded, GlowKind.bonded),
  };
}

/// S-21 · Link Detail screen: precision single-connection telemetry overview with
/// state-driven Glow Header + 24 dp Stacked Sheet, 2x2 glass telemetry bento grid,
/// unified Connection Mode & Daily Data Budget controls, interactive dual-series chart,
/// stability timeline with Y-axis rail, and grouped technical specifications.
class LinkDetailScreen extends ConsumerStatefulWidget {
  const LinkDetailScreen({super.key, required this.linkId});

  final String linkId;

  @override
  ConsumerState<LinkDetailScreen> createState() => _LinkDetailScreenState();
}

class _LinkDetailScreenState extends ConsumerState<LinkDetailScreen> {
  String _range = 'Live';
  LinkTestResult? _testResult;
  bool _testing = false;
  int? _draftBudgetMb;
  bool _hasDraftBudget = false;
  bool _savingBudget = false;
  int? _lastSavedBudgetMb;
  bool _showSavedBadge = false;

  static const List<int?> _budgetPresets = <int?>[
    500,
    1000,
    2000,
    5000,
    10000,
    null,
  ];

  Future<void> _saveBudget(LinkSnapshot link, int? nextMb) async {
    if (_savingBudget && _draftBudgetMb == nextMb) return;
    setState(() {
      _draftBudgetMb = nextMb;
      _hasDraftBudget = true;
      _savingBudget = true;
      _showSavedBadge = false;
    });
    try {
      await ref
          .read(bondHostPortProvider)
          .setLinkBudgetMb(link.id, nextMb)
          .timeout(NfTiming.bridgeReplyTimeout);
      if (!mounted) return;
      unawaited(NfHaptics.detent());
      setState(() {
        _savingBudget = false;
        _hasDraftBudget = false;
        _lastSavedBudgetMb = nextMb;
        _showSavedBadge = true;
      });
      ref
          .read(toastProvider.notifier)
          .show(
            nextMb == null
                ? 'Daily data budget saved: No limit'
                : 'Daily data budget saved: ${_formatBudgetMbLabel(nextMb)}',
          );
    } on Object {
      if (!mounted) return;
      setState(() {
        _savingBudget = false;
        _hasDraftBudget = false;
      });
      ref.read(toastProvider.notifier).show('Could not save daily data budget');
    }
  }

  Future<void> _runLinkTest(LinkSnapshot link) async {
    if (_testing) return;
    setState(() => _testing = true);
    try {
      final res = await ref.read(bondHostPortProvider).testLink(link.id);
      if (!mounted) return;
      unawaited(NfHaptics.detent());
      setState(() {
        _testing = false;
        _testResult = res;
      });
    } on Object {
      if (!mounted) return;
      setState(() => _testing = false);
      ref
          .read(toastProvider.notifier)
          .show('Could not test ${link.displayName}');
    }
  }

  @override
  Widget build(BuildContext context) {
    final nf = context.nf;
    final l10n = AppLocalizations.of(context);
    final uiState = ref.watch(tunnelControllerProvider);
    final snap = uiState.snapshot;
    final link = snap.links
        .whereType<LinkSnapshot>()
        .where((l) => l.id == widget.linkId)
        .firstOrNull;

    if (link == null) {
      if (uiState.telemetryVersion == 0) {
        return DecoratedBox(
          decoration: nf.canvasDecoration,
          child: const Scaffold(
            backgroundColor: NfColors.transparent,
            body: SafeArea(
              child: Padding(
                padding: EdgeInsets.all(NfSpace.lg),
                child: NfSkeleton(height: 180),
              ),
            ),
          ),
        );
      }
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (context.mounted) {
          ref.read(toastProvider.notifier).show(l10n.toastLinkMissing);
          GoRouter.maybeOf(context)?.go('/links');
        }
      });
      return const SizedBox.shrink();
    }

    final histRepo = ref.read(linkHistoryRepositoryProvider);
    final series = histRepo.speedSeries(link.id, range: _range);
    final states = histRepo.stateHistory(link.id);
    final pendingRole = ref.watch(linkPolicyPendingProvider)[link.id];
    final activeBudgetMb = _hasDraftBudget ? _draftBudgetMb : link.budgetMb;
    final isBudgetDirty = _hasDraftBudget && _draftBudgetMb != link.budgetMb;
    final (accent, glyph, transportWord) = linkTransportMeta(
      nf,
      link.transport,
    );
    final (pillText, pillTone, glowKind) = _detailStateMeta(link);
    final bottomPad =
        NfSpace.scrollBottomClearance +
        NfSpace.s32 +
        MediaQuery.paddingOf(context).bottom;

    final inboundSeries = series.isNotEmpty
        ? series.map((p) => p.downMbps).toList()
        : <double>[link.downMbps, link.downMbps];
    final outboundSeries = series.isNotEmpty
        ? series.map((p) => p.upMbps).toList()
        : <double>[link.upMbps, link.upMbps];

    final isDisabled = link.role == LinkRole.disabled;
    final isLost = link.state == 'lost';
    final isBlocked = link.state == 'blocked';
    final isBudgetHit = link.state == 'budgetReached';
    final isTransferring =
        !isDisabled && !isLost && (link.downMbps > 0.01 || link.upMbps > 0.01);

    final downFmt = formatLiveSpeed(link.downMbps);
    final upFmt = formatLiveSpeed(link.upMbps);
    final recentSeries = series.length > 24
        ? series.sublist(series.length - 24)
        : series;
    final downSpark = recentSeries.map((p) => p.downMbps).toList();
    final upSpark = recentSeries.map((p) => p.upMbps).toList();
    final usedSplit = formatBytesSplit(link.bytesUsedToday);

    final textScale = MediaQuery.textScalerOf(context).scale(1.0);
    final isCompactScreen = MediaQuery.sizeOf(context).width <= 370;
    final singleColTiles = textScale >= 1.8;

    final usedMb = link.bytesUsedToday / (1024 * 1024);
    final hasBudgetCap = activeBudgetMb != null && activeBudgetMb > 0;
    final budgetFraction = hasBudgetCap
        ? (usedMb / activeBudgetMb).clamp(0.0, 1.0)
        : 0.0;
    final isNearCap = isBudgetHit || (hasBudgetCap && budgetFraction >= 0.85);

    final currentLevelLabel = switch (link.state) {
      'lost' => 'Disconnected',
      'blocked' => 'Sign in required',
      'budgetReached' => 'Paused · budget hit',
      _ =>
        isDisabled
            ? 'Disabled'
            : isTransferring
            ? 'Active · live flow'
            : (link.role == LinkRole.backupOnly
                  ? 'Standby backup'
                  : 'Ready · idle'),
    };
    final pingHealthy = link.rttMs > 0 && link.rttMs <= 60;
    final pingWarn = link.rttMs > 120;
    final lossWarn = link.lossPercent > 1.5;

    final gatewayStatus = isBlocked
        ? 'Sign in required'
        : (isLost ? 'Unreachable' : 'Reachable');

    return DecoratedBox(
      decoration: nf.canvasDecoration,
      child: Scaffold(
        backgroundColor: NfColors.transparent,
        body: SingleChildScrollView(
          padding: EdgeInsets.only(bottom: bottomPad),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // 1. State-driven Glow Header Card (PALETTE §7.1, DS §1.5)
              NfGlowCard(
                kind: glowKind,
                speedMbps: isTransferring ? (link.downMbps + link.upMbps) : 0.0,
                minHeight: isCompactScreen ? 248 : 272,
                bottomPadding: NfSpace.s40 + NfSpace.xs,
                topAppBar: NfAppBar.title(
                  title: link.displayName,
                  onBack: () => context.pop(),
                  trailing: NfIconButton(
                    icon: NfIconData.pulse,
                    semanticLabel: l10n.actionTestConnection,
                    tooltip: l10n.actionTestConnection,
                    onPressed: _testing
                        ? null
                        : () => unawaited(_runLinkTest(link)),
                  ),
                ),
                child: Column(
                  children: [
                    const SizedBox(height: NfSpace.xs),
                    // Transport emblem + live transfer dot + subtitle
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Stack(
                          clipBehavior: Clip.none,
                          children: [
                            Container(
                              width: 36,
                              height: 36,
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                color: accent.withValues(
                                  alpha: nf.isDark ? 0.18 : 0.14,
                                ),
                                border: Border.all(
                                  color: accent.withValues(
                                    alpha: nf.isDark ? 0.40 : 0.28,
                                  ),
                                ),
                              ),
                              child: Center(
                                child: NfIcon(
                                  isBlocked ? NfIconData.lock : glyph,
                                  size: 18,
                                  color: isBlocked ? nf.amber : accent,
                                ),
                              ),
                            ),
                            if (isTransferring)
                              Positioned(
                                right: -1,
                                bottom: -1,
                                child: Container(
                                  width: 10,
                                  height: 10,
                                  decoration: BoxDecoration(
                                    shape: BoxShape.circle,
                                    color: nf.mint,
                                    border: Border.all(
                                      color: nf.surface1,
                                      width: 1.8,
                                    ),
                                  ),
                                ),
                              ),
                          ],
                        ),
                        const SizedBox(width: NfSpace.sm),
                        Flexible(
                          child: Text(
                            '$transportWord · ${link.signalLabel ?? 'Ready'}',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: NfType.bodyM(
                              nf.textSecondary,
                              weight: FontWeight.w500,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: NfSpace.md),
                    // Hero live throughput readout (one primary figure + unit + state pill)
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.baseline,
                        textBaseline: TextBaseline.alphabetic,
                        children: [
                          NfDotNumeral(
                            value: downFmt.value,
                            hero: false,
                            fontSize: isCompactScreen ? 52 : 60,
                            semanticLabel:
                                '${downFmt.value} ${downFmt.unit} download',
                          ),
                          const SizedBox(width: NfSpace.sm),
                          Text(
                            '${downFmt.unit} down',
                            style: NfType.labelMono(nf.textSecondary),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: NfSpace.xs),
                    Text(
                      '↑ ${upFmt.value} ${upFmt.unit} up · '
                      '${link.rttMs > 0 ? '${link.rttMs} ms' : '— ms'} · '
                      '${link.lossPercent.toStringAsFixed(1)}% loss',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: NfType.labelMono(nf.textSecondary),
                    ),
                    const SizedBox(height: NfSpace.md),
                    NfPill(label: pillText, tone: pillTone),
                  ],
                ),
              ),

              // 2. Stacked Sheet (24 dp overlap over hero glow)
              NfStackedSheet(
                padding: const EdgeInsets.fromLTRB(
                  NfSpace.screenPad,
                  NfSpace.xl,
                  NfSpace.screenPad,
                  NfSpace.sm,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (isBudgetHit) ...[
                      NfBanner(
                        severity: NfBannerSeverity.warning,
                        title: 'Daily budget reached',
                        message: 'Traffic on this connection is paused until tomorrow or until you raise the cap.',
                        actionLabel: 'Set No limit',
                        onAction: () => unawaited(_saveBudget(link, null)),
                      ),
                      const SizedBox(height: NfSpace.md),
                    ] else if (isBlocked) ...[
                      NfBanner(
                        severity: NfBannerSeverity.warning,
                        title: 'Sign in required',
                        message: 'This network has a captive portal blocking internet access.',
                        actionLabel: 'Sign in',
                        onAction: () {
                          ref
                              .read(toastProvider.notifier)
                              .show('Opening captive-portal sign in…');
                          unawaited(
                            ref
                                .read(bondHostPortProvider)
                                .openCaptivePortal(link.id),
                          );
                        },
                      ),
                      const SizedBox(height: NfSpace.md),
                    ],

                    if (_testResult != null) ...[
                      NfBanner(
                        severity: _testResult!.reachable
                            ? NfBannerSeverity.info
                            : NfBannerSeverity.warning,
                        title: _testResult!.reachable
                            ? 'Connection test passed'
                            : 'Connection test failed',
                        message: _formatLinkTestResultDetails(_testResult!),
                        onDismiss: () => setState(() => _testResult = null),
                      ),
                      const SizedBox(height: NfSpace.md),
                    ],

                    // 2x2 Glass Telemetry Grid (matching HomeScreen NF-20 craft)
                    _DetailBentoGrid(
                      singleColumn: singleColTiles,
                      tiles: [
                        NfStatTile(
                          value: downFmt.value,
                          unit: downFmt.unit,
                          label: 'Download',
                          accentColor: nf.inbound,
                          compact: isCompactScreen,
                          sparkline: downSpark.length >= 2
                              ? NfSpark(points: downSpark, color: nf.inbound)
                              : null,
                        ),
                        NfStatTile(
                          value: upFmt.value,
                          unit: upFmt.unit,
                          label: 'Upload',
                          accentColor: nf.outbound,
                          compact: isCompactScreen,
                          sparkline: upSpark.length >= 2
                              ? NfSpark(points: upSpark, color: nf.outbound)
                              : null,
                        ),
                        NfStatTile(
                          value: link.rttMs > 0 ? '${link.rttMs}' : '—',
                          unit: link.rttMs > 0 ? 'ms' : '',
                          label:
                              'Latency · ${link.lossPercent.toStringAsFixed(1)}% loss',
                          accentColor: pingWarn || lossWarn
                              ? nf.amber
                              : (pingHealthy ? nf.mint : nf.textSecondary),
                          compact: isCompactScreen,
                        ),
                        NfStatTile(
                          value: usedSplit.value,
                          unit: usedSplit.unit,
                          label: hasBudgetCap
                              ? 'Used of ${_formatBudgetMbLabel(activeBudgetMb)}'
                              : 'Used today · No limit',
                          accentColor: isNearCap ? nf.amber : accent,
                          compact: isCompactScreen,
                        ),
                      ],
                    ),
                    const SizedBox(height: NfSpace.md),

                    // 3. Speed Interactive Chart Card (NF-32)
                    _SectionCard(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Expanded(
                                child: Text(
                                  'Speed',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: NfType.titleM(nf.textPrimary),
                                ),
                              ),
                              const SizedBox(width: NfSpace.sm),
                              NfRangePill(
                                selected: _range,
                                options: const ['Live', '1 h', 'Today'],
                                onSelected: (v) => setState(() => _range = v),
                              ),
                            ],
                          ),
                          const SizedBox(height: NfSpace.md),
                          NfDualChart(
                            inbound: inboundSeries,
                            outbound: outboundSeries,
                            timeframeLabel: _range,
                            semanticSummary:
                                'Speed history for ${link.displayName} over $_range.',
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: NfSpace.md),

                    // 4. Connection Mode & Daily Data Budget Control Card
                    _SectionCard(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Row(
                            children: [
                              Expanded(
                                child: Text(
                                  'Connection mode',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: NfType.titleM(nf.textPrimary),
                                ),
                              ),
                              const SizedBox(width: NfSpace.sm),
                              Text(switch (pendingRole ?? link.role) {
                                LinkRole.aggregate => 'Combines speed',
                                LinkRole.backupOnly => 'Failover only',
                                LinkRole.disabled => 'Paused',
                              }, style: NfType.labelMono(nf.textTertiary)),
                            ],
                          ),
                          const SizedBox(height: NfSpace.md),
                          NfSegmented<LinkRole>(
                            selected: pendingRole ?? link.role,
                            pending: pendingRole != null,
                            onChanged: (r) => unawaited(
                              ref
                                  .read(linkPolicyPendingProvider.notifier)
                                  .setRole(
                                    linkId: link.id,
                                    previous: link.role,
                                    next: r,
                                    changedToast: l10n.toastRoleChanged,
                                    rejectedToast: l10n.toastRoleRejected,
                                    undoLabel: l10n.actionUndo,
                                  ),
                            ),
                            options: const [
                              NfSegmentOption(
                                value: LinkRole.aggregate,
                                label: 'Aggregate',
                              ),
                              NfSegmentOption(
                                value: LinkRole.backupOnly,
                                label: 'Backup',
                              ),
                              NfSegmentOption(
                                value: LinkRole.disabled,
                                label: 'Off',
                              ),
                            ],
                          ),
                          const SizedBox(height: NfSpace.lg),
                          Container(height: 1, color: nf.borderSubtle),
                          const SizedBox(height: NfSpace.lg),
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.center,
                            children: [
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      'Daily data budget',
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: NfType.titleM(nf.textPrimary),
                                    ),
                                    const SizedBox(height: 2),
                                    Text(
                                      hasBudgetCap
                                          ? '${formatBytesCompact(link.bytesUsedToday)} used of ${_formatBudgetMbLabel(activeBudgetMb)}'
                                          : '${formatBytesCompact(link.bytesUsedToday)} used today · uncapped',
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: NfType.bodyS(
                                        isNearCap ? nf.amber : nf.textSecondary,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(width: NfSpace.sm),
                              AnimatedContainer(
                                duration: NfMotion.effective(
                                  context,
                                  NfMotion.quick,
                                ),
                                padding: const EdgeInsets.symmetric(
                                  horizontal: NfSpace.md,
                                  vertical: 6,
                                ),
                                decoration: BoxDecoration(
                                  color: nf.surface2,
                                  borderRadius: NfRadius.brSm,
                                  border: Border.all(
                                    color: isBudgetDirty
                                        ? nf.amber.withValues(alpha: 0.6)
                                        : nf.borderDefault,
                                  ),
                                ),
                                child: Text(
                                  _formatBudgetMbLabel(activeBudgetMb),
                                  style: NfType.labelMono(
                                    activeBudgetMb == null
                                        ? nf.primary
                                        : nf.textNumeral,
                                  ).copyWith(fontWeight: FontWeight.w600),
                                ),
                              ),
                            ],
                          ),
                          if (hasBudgetCap) ...[
                            const SizedBox(height: NfSpace.sm),
                            ClipRRect(
                              borderRadius: NfRadius.brPill,
                              child: Container(
                                height: 4,
                                color: nf.track,
                                alignment: Alignment.centerLeft,
                                child: FractionallySizedBox(
                                  widthFactor: link.bytesUsedToday <= 0
                                      ? 0.0
                                      : budgetFraction.clamp(0.02, 1.0),
                                  child: Container(
                                    decoration: BoxDecoration(
                                      color: isNearCap ? nf.amber : accent,
                                      borderRadius: NfRadius.brPill,
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ],
                          const SizedBox(height: NfSpace.sm),
                          NfSlider(
                            valueMb: activeBudgetMb,
                            minMb: 100,
                            maxMb: 10000,
                            stepMb: 100,
                            allowNoLimit: true,
                            showHeader: false,
                            onChanged: (mb) => setState(() {
                              _draftBudgetMb = mb;
                              _hasDraftBudget = true;
                              _showSavedBadge = false;
                            }),
                            onChangeEnd: (mb) =>
                                unawaited(_saveBudget(link, mb)),
                          ),
                          const SizedBox(height: NfSpace.md),
                          Wrap(
                            spacing: NfSpace.sm,
                            runSpacing: NfSpace.sm,
                            children: [
                              for (final preset in _budgetPresets)
                                _BudgetPresetPill(
                                  label: _formatBudgetMbLabel(preset),
                                  selected: activeBudgetMb == preset,
                                  onTap: () =>
                                      unawaited(_saveBudget(link, preset)),
                                ),
                            ],
                          ),
                          const SizedBox(height: NfSpace.md),
                          Row(
                            children: [
                              Container(
                                width: 7,
                                height: 7,
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  color: _savingBudget
                                      ? nf.primary
                                      : (isBudgetDirty ? nf.amber : nf.mint),
                                ),
                              ),
                              const SizedBox(width: NfSpace.sm),
                              Expanded(
                                child: Text(
                                  _savingBudget
                                      ? 'Saving daily budget…'
                                      : (isBudgetDirty
                                            ? 'Unsaved · ${_formatBudgetMbLabel(activeBudgetMb)}'
                                            : (_showSavedBadge
                                                  ? 'Saved · ${_formatBudgetMbLabel(_lastSavedBudgetMb)}'
                                                  : 'Active limit · ${_formatBudgetMbLabel(link.budgetMb)}')),
                                  style: NfType.labelMono(
                                    isBudgetDirty
                                        ? nf.amber
                                        : (_showSavedBadge
                                              ? nf.mint
                                              : nf.textSecondary),
                                  ),
                                ),
                              ),
                              if (isBudgetDirty)
                                NfButton(
                                  label: 'Save budget',
                                  size: NfButtonSize.small,
                                  variant: NfButtonVariant.primary,
                                  loading: _savingBudget,
                                  onPressed: () => unawaited(
                                    _saveBudget(link, activeBudgetMb),
                                  ),
                                ),
                            ],
                          ),
                          if (link.transport == LinkTransport.cellular) ...[
                            const SizedBox(height: NfSpace.lg),
                            Container(height: 1, color: nf.borderSubtle),
                            const SizedBox(height: NfSpace.md),
                            NfSwitch(
                              value: link.avoidRoaming,
                              label: 'Avoid while roaming',
                              supportingText: 'Automatically pause mobile data when roaming.',
                              onChanged: (avoid) => unawaited(
                                ref
                                    .read(bondHostPortProvider)
                                    .setLinkPolicy(
                                      LinkPolicyUpdate(
                                        linkId: link.id,
                                        avoidRoaming: avoid,
                                        wifiFallbackThresholdMbps:
                                            link.wifiThresholdMbps,
                                      ),
                                    ),
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                    const SizedBox(height: NfSpace.md),

                    // 5. Connection Stability Timeline (NF-30 with integrated Y-axis tier rail)
                    _SectionCard(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Expanded(
                                child: Text(
                                  'Connection stability',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: NfType.titleM(nf.textPrimary),
                                ),
                              ),
                              const SizedBox(width: NfSpace.sm),
                              Flexible(
                                child: NfPill(
                                  label: currentLevelLabel,
                                  tone: isLost
                                      ? NfPillTone.neutral
                                      : (isBlocked || isBudgetHit
                                            ? NfPillTone.degraded
                                            : (isTransferring
                                                  ? NfPillTone.bonded
                                                  : NfPillTone.info)),
                                  inline: true,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: NfSpace.md),
                          NfStepChart(
                            levels: states
                                .map((s) => s.level.toDouble())
                                .toList(),
                            xLabels: states.map((s) => s.label).toList(),
                            levelLabels: const [
                              'Offline',
                              'Ready',
                              'Active',
                              'Bonded',
                            ],
                            showEndMarkers: false,
                            height: 120,
                            accentColor: accent,
                            semanticSummary:
                                'Connection stability timeline for ${link.displayName}.',
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: NfSpace.md),

                    // 6. Connection Technical Specs (NF-23 with monospace values & status dot)
                    Padding(
                      padding: const EdgeInsets.only(
                        left: NfSpace.xs,
                        bottom: NfSpace.sm,
                      ),
                      child: Text(
                        'Connection details',
                        style: NfType.titleM(nf.textPrimary),
                      ),
                    ),
                    NfKeyValueList(
                      monoValues: true,
                      statusDots: {
                        'Gateway': isBlocked || isLost ? nf.amber : nf.mint,
                      },
                      entries: [
                        ('Interface', link.displayName),
                        ('Type', transportWord),
                        ('Signal', link.signalLabel ?? 'Ready'),
                        ('Gateway', gatewayStatus),
                        ('MTU', '${_testResult?.mtu ?? 1280} bytes'),
                        (
                          'Latency',
                          '${link.rttMs} ms · ${link.lossPercent.toStringAsFixed(1)}% loss',
                        ),
                        ('Used today', formatBytesCompact(link.bytesUsedToday)),
                        ('Daily budget', _formatBudgetMbLabel(link.budgetMb)),
                      ],
                    ),
                    const SizedBox(height: NfSpace.lg),

                    // 7. Test Connection Action (clears NfTabBar via 152 dp+ bottom padding)
                    NfButton(
                      label: l10n.actionTestConnection,
                      leadingIcon: NfIconData.pulse,
                      variant: NfButtonVariant.tonal,
                      loading: _testing,
                      expand: true,
                      onPressed: () => unawaited(_runLinkTest(link)),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SectionCard extends StatelessWidget {
  const _SectionCard({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final nf = context.nf;
    return Container(
      padding: const EdgeInsets.all(NfSpace.lg),
      decoration: BoxDecoration(
        color: nf.surface1,
        borderRadius: NfRadius.brLg,
        border: Border.all(color: nf.borderDefault),
        gradient: nf.isDark ? nf.glassTopHighlight : null,
        boxShadow: nf.cardShadows,
      ),
      child: child,
    );
  }
}

class _DetailBentoGrid extends StatelessWidget {
  const _DetailBentoGrid({required this.tiles, required this.singleColumn});

  final List<Widget> tiles;
  final bool singleColumn;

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
        for (var i = 0; i < tiles.length; i += 2) ...[
          IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(child: tiles[i]),
                if (i + 1 < tiles.length) ...[
                  const SizedBox(width: NfSpace.sm),
                  Expanded(child: tiles[i + 1]),
                ],
              ],
            ),
          ),
          if (i + 2 < tiles.length) const SizedBox(height: NfSpace.sm),
        ],
      ],
    );
  }
}

class _BudgetPresetPill extends StatefulWidget {
  const _BudgetPresetPill({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  State<_BudgetPresetPill> createState() => _BudgetPresetPillState();
}

class _BudgetPresetPillState extends State<_BudgetPresetPill> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    final nf = context.nf;
    return Semantics(
      button: true,
      selected: widget.selected,
      label: 'Set daily budget to ${widget.label}',
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapDown: (_) => setState(() => _pressed = true),
        onTapUp: (_) => setState(() => _pressed = false),
        onTapCancel: () => setState(() => _pressed = false),
        onTap: () {
          unawaited(NfHaptics.detent());
          widget.onTap();
        },
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 40),
          child: AnimatedScale(
            scale: _pressed ? 0.96 : 1.0,
            duration: NfMotion.effective(context, NfMotion.instant),
            curve: NfMotion.standard,
            child: AnimatedContainer(
              duration: NfMotion.effective(context, NfMotion.quick),
              curve: NfMotion.standard,
              padding: const EdgeInsets.symmetric(
                horizontal: NfSpace.md,
                vertical: 9,
              ),
              decoration: BoxDecoration(
                color: widget.selected ? nf.primaryContainer : nf.surface2,
                borderRadius: NfRadius.brPill,
                border: Border.all(
                  color: widget.selected ? nf.primary : nf.borderDefault,
                ),
              ),
              child: Text(
                widget.label,
                style:
                    NfType.labelMono(
                      widget.selected ? nf.primary : nf.textSecondary,
                    ).copyWith(
                      fontWeight: widget.selected
                          ? FontWeight.w600
                          : FontWeight.w500,
                    ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
