import 'dart:async';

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
      _ref.read(toastProvider.notifier).show(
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
  final Set<String> _expandedIds = {};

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
          message:
              'Combining mobile data can use your daily allowance quickly. Setting a budget pauses mobile data automatically when reached.',
          primaryLabel: 'Set 1 GB daily budget',
          onPrimary: () => Navigator.of(context).pop('budget'),
          secondaryLabel: 'Continue without budget',
          onSecondary: () => Navigator.of(context).pop('continue'),
        ),
      );
      if (choice == 'budget') {
        await ref.read(bondHostPortProvider).setLinkBudgetMb(link.id, 1000);
      }
      if (choice == null) return;
    }

    await ref.read(linkPolicyPendingProvider.notifier).setRole(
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
                subtitle: 'Plug in a USB-C Ethernet adapter. Defaults to Aggregate.',
                showChevron: true,
                onTap: () {
                  Navigator.of(context).pop();
                  ref.read(fakeBondHostApiProvider).simulateUsbEthernetAttached();
                  ref.read(toastProvider.notifier).show('USB-C Gigabit Ethernet detected');
                },
              ),
              NfListRow(
                leadingIcon: NfIconData.bluetooth,
                leadingTint: context.nf.linkBluetooth,
                title: 'Bluetooth PAN',
                subtitle: 'Experimental. Low speed. Used as backup only.',
                showChevron: true,
                onTap: () {
                  Navigator.of(context).pop();
                  unawaited(ref.read(bondHostPortProvider).openNetworkSettings());
                },
              ),
              NfListRow(
                leadingIcon: NfIconData.relayPhone,
                leadingTint: context.nf.linkCellular,
                title: 'Another phone',
                subtitle: 'Use a second phone’s SIM via USB tethering or Wi-Fi hotspot.',
                showChevron: true,
                onTap: () {
                  Navigator.of(context).pop();
                  unawaited(ref.read(bondHostPortProvider).openNetworkSettings());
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
                  Navigator.of(context).pop();
                  final res = await ref.read(bondHostPortProvider).testLink(link.id);
                  ref.read(toastProvider.notifier).show(
                        res.reachable
                            ? '${link.displayName}: ${res.rttMs} ms · MTU ${res.mtu}'
                            : '${link.displayName} could not reach the internet',
                      );
                },
              ),
              NfListRow(
                leadingIcon: NfIconData.sliders,
                title: 'Open details',
                showChevron: true,
                onTap: () {
                  Navigator.of(context).pop();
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

    return SingleChildScrollView(
      controller: widget.scrollController,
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
                    onAction: () => unawaited(ref.read(bondHostPortProvider).openNetworkSettings()),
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
                      onBudgetChanged: (mb) => unawaited(
                        ref.read(bondHostPortProvider).setLinkBudgetMb(link.id, mb),
                      ),
                      onAvoidRoamingChanged: (avoid) => unawaited(
                        ref.read(bondHostPortProvider).setLinkPolicy(
                              LinkPolicyUpdate(
                                linkId: link.id,
                                avoidRoaming: avoid,
                                wifiFallbackThresholdMbps: link.wifiThresholdMbps,
                              ),
                            ),
                      ),
                      onSwipeDisable: () => unawaited(_changeRole(link, LinkRole.disabled)),
                      onSignInPortal: () => unawaited(
                        ref.read(bondHostPortProvider).openCaptivePortal(link.id),
                      ),
                      onRaiseBudget: () => unawaited(
                        ref.read(bondHostPortProvider).setLinkBudgetMb(
                              link.id,
                              (link.budgetMb ?? 1000) + 500,
                            ),
                      ),
                      onSupportedAdapters: () => ref
                          .read(toastProvider.notifier)
                          .show('ASIX AX88179 and Realtek RTL8153 USB-C adapters supported'),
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
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// S-21 · Link Detail screen (REF-L1 Primary Node Overview + REF-D2 Stepped History).
class LinkDetailScreen extends ConsumerStatefulWidget {
  const LinkDetailScreen({super.key, required this.linkId});

  final String linkId;

  @override
  ConsumerState<LinkDetailScreen> createState() => _LinkDetailScreenState();
}

class _LinkDetailScreenState extends ConsumerState<LinkDetailScreen> {
  String _range = '1 h';
  LinkTestResult? _testResult;
  bool _testing = false;

  @override
  Widget build(BuildContext context) {
    final nf = context.nf;
    final l10n = AppLocalizations.of(context);
    final snap = ref.watch(tunnelControllerProvider).snapshot;
    final link = snap.links
        .whereType<LinkSnapshot>()
        .where((l) => l.id == widget.linkId)
        .firstOrNull;

    if (link == null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (context.mounted) {
          ref.read(toastProvider.notifier).show(l10n.toastLinkMissing);
          context.go('/links');
        }
      });
      return const SizedBox.shrink();
    }

    final histRepo = ref.read(linkHistoryRepositoryProvider);
    final series = histRepo.speedSeries(link.id, range: _range);
    final states = histRepo.stateHistory(link.id);
    final pendingRole = ref.watch(linkPolicyPendingProvider)[link.id];

    return DecoratedBox(
      decoration: nf.canvasDecoration,
      child: Scaffold(
        backgroundColor: NfColors.transparent,
        body: SafeArea(
          child: Column(
            children: [
              NfAppBar.title(
                title: link.displayName,
                onBack: () => context.pop(),
              ),
              Expanded(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(
                    NfSpace.lg,
                    NfSpace.sm,
                    NfSpace.lg,
                    NfSpace.s48,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      NfDeviceCard(
                        transport: link.transport,
                        caption: link.signalLabel ?? link.state,
                      ),
                      const SizedBox(height: NfSpace.md),
                      NfKeyValueList(
                        entries: [
                          ('Connection', link.displayName),
                          ('Signal', link.signalLabel ?? 'Good'),
                          ('Gateway', link.state == 'blocked' ? 'Sign in required' : 'Reachable'),
                          ('MTU', '${_testResult?.mtu ?? 1280} bytes'),
                          ('Latency', '${link.rttMs} ms · ${link.lossPercent.toStringAsFixed(1)}% loss'),
                        ],
                      ),
                      const SizedBox(height: NfSpace.lg),
                      // Speed chart card (NF-32)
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
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Text('Speed', style: NfType.titleM(nf.textPrimary)),
                                NfRangePill(
                                  selected: _range,
                                  options: const ['Live', '1 h', 'Today'],
                                  onSelected: (v) => setState(() => _range = v),
                                ),
                              ],
                            ),
                            const SizedBox(height: NfSpace.md),
                            NfDualChart(
                              inbound: series.map((p) => p.downMbps).toList(),
                              outbound: series.map((p) => p.upMbps).toList(),
                              timeframeLabel: _range,
                              semanticSummary: 'Speed history for ${link.displayName} over $_range.',
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: NfSpace.md),
                      // Stepped state history card (NF-30)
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
                            Text('State history', style: NfType.titleM(nf.textPrimary)),
                            const SizedBox(height: NfSpace.md),
                            NfStepChart(
                              levels: states.map((s) => s.level.toDouble()).toList(),
                              xLabels: states.map((s) => s.label).toList(),
                              semanticSummary: 'Connection stability timeline for ${link.displayName}.',
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: NfSpace.lg),
                      NfSegmented<LinkRole>(
                        selected: pendingRole ?? link.role,
                        pending: pendingRole != null,
                        onChanged: (r) => unawaited(
                          ref.read(linkPolicyPendingProvider.notifier).setRole(
                                linkId: link.id,
                                previous: link.role,
                                next: r,
                                changedToast: l10n.toastRoleChanged,
                                rejectedToast: l10n.toastRoleRejected,
                                undoLabel: l10n.actionUndo,
                              ),
                        ),
                        options: const [
                          NfSegmentOption(value: LinkRole.aggregate, label: 'Aggregate'),
                          NfSegmentOption(value: LinkRole.backupOnly, label: 'Backup'),
                          NfSegmentOption(value: LinkRole.disabled, label: 'Off'),
                        ],
                      ),
                      const SizedBox(height: NfSpace.lg),
                      NfSlider(
                        valueMb: link.budgetMb,
                        onChanged: (_) {},
                        onChangeEnd: (mb) => unawaited(
                          ref.read(bondHostPortProvider).setLinkBudgetMb(link.id, mb),
                        ),
                      ),
                      const SizedBox(height: NfSpace.lg),
                      if (_testResult != null) ...[
                        NfBanner(
                          severity: _testResult!.reachable
                              ? NfBannerSeverity.info
                              : NfBannerSeverity.warning,
                          title: _testResult!.reachable
                              ? 'Connection test passed'
                              : 'Connection test failed',
                          message:
                              'RTT ${_testResult!.rttMs} ms · Loss ${_testResult!.lossPercent}% · MTU ${_testResult!.mtu}',
                        ),
                        const SizedBox(height: NfSpace.md),
                      ],
                      NfButton(
                        label: l10n.actionTestConnection,
                        variant: NfButtonVariant.tonal,
                        loading: _testing,
                        expand: true,
                        onPressed: () async {
                          setState(() => _testing = true);
                          final res =
                              await ref.read(bondHostPortProvider).testLink(link.id);
                          if (mounted) {
                            setState(() {
                              _testing = false;
                              _testResult = res;
                            });
                          }
                        },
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
