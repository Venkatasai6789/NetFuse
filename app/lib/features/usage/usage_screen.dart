import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/theme/theme.dart';
import '../../core/widgets/widgets.dart';
import '../../data/bridge/bond_api.g.dart';
import '../../data/bridge/bridge_providers.dart';
import '../../data/repositories/repositories.dart';
import '../dashboard/tunnel_controller.dart';

/// Budget threshold alert emitted at most once per link per local calendar day (Prompt 12).
enum BudgetAlertLevel { warning80, reached100 }

@immutable
class BudgetAlertEvent {
  const BudgetAlertEvent({
    required this.linkId,
    required this.level,
    required this.dayKey,
  });

  final String linkId;
  final BudgetAlertLevel level;
  final String dayKey;
}

class BudgetWatcher {
  BudgetWatcher({DateTime Function()? clock}) : _clock = clock ?? DateTime.now;

  final DateTime Function() _clock;
  final Set<String> _emittedKeys = {};

  String _dayKey(DateTime dt) =>
      '${dt.year}-${dt.month.toString().padLeft(2, '0')}-${dt.day.toString().padLeft(2, '0')}';

  /// Evaluates [usedBytes] against [budgetMb] and returns any newly crossed threshold.
  List<BudgetAlertEvent> evaluate({
    required String linkId,
    required int usedBytes,
    required int? budgetMb,
  }) {
    if (budgetMb == null || budgetMb <= 0) return const [];
    final budgetBytes = budgetMb * 1024 * 1024;
    final ratio = usedBytes / budgetBytes;
    final day = _dayKey(_clock());
    final out = <BudgetAlertEvent>[];

    if (ratio >= 0.80) {
      final k80 = '$linkId:$day:80';
      if (_emittedKeys.add(k80)) {
        out.add(BudgetAlertEvent(
          linkId: linkId,
          level: BudgetAlertLevel.warning80,
          dayKey: day,
        ));
      }
    }
    if (ratio >= 1.0) {
      final k100 = '$linkId:$day:100';
      if (_emittedKeys.add(k100)) {
        out.add(BudgetAlertEvent(
          linkId: linkId,
          level: BudgetAlertLevel.reached100,
          dayKey: day,
        ));
      }
    }
    return out;
  }
}

/// S-30 · Usage tab (NAV §4.5): violet hero with Doto total, 7d/30d stacked bars,
/// link filter chips, Today & Month glass tiles, and per-link segmented budget arcs.
class UsageScreen extends ConsumerStatefulWidget {
  const UsageScreen({super.key, this.scrollController});

  final ScrollController? scrollController;

  @override
  ConsumerState<UsageScreen> createState() => _UsageScreenState();
}

class _UsageScreenState extends ConsumerState<UsageScreen> {
  String _range = '7 days';
  String? _filterTransport;
  int? _selectedBarIdx;

  String _formatVolume(double gb) {
    final bytes = (gb * 1024 * 1024 * 1024).round();
    return formatBytesCompact(bytes);
  }

  @override
  Widget build(BuildContext context) {
    final nf = context.nf;
    final snap = ref.watch(tunnelControllerProvider).snapshot;
    ref.watch(usageLedgerProvider);
    final ledger = ref.read(usageLedgerProvider.notifier);
    final links = snap.links.whereType<LinkSnapshot>().toList();

    final days = ledger.buildDays(_range == '7 days' ? 7 : 30);
    final selectedDay = days[_selectedBarIdx ?? (days.length - 1)];
    final todayBytes = ledger.todayTotalBytes();
    final monthBytes = ledger.totalBytesForDays(30);
    final heroSplit = formatBytesSplit(todayBytes);
    final todaySplit = formatBytesSplit(todayBytes);
    final monthSplit = formatBytesSplit(monthBytes);
    final totalLinksBytes = links.fold<int>(0, (s, l) => s + l.bytesUsedToday);
    final cellLink = links
        .where((l) => l.transport == LinkTransport.cellular)
        .firstOrNull;
    final cellUsedBytes = cellLink?.bytesUsedToday ?? 0;
    final cellUsedGb = cellUsedBytes / (1024 * 1024 * 1024);
    final cellBudgetMb = cellLink?.budgetMb;
    final cellBudgetGb = cellBudgetMb != null ? cellBudgetMb / 1024.0 : 0.0;
    final heroVal = heroSplit.value;
    final heroUnit = heroSplit.unit;
    final textScale = MediaQuery.textScalerOf(context).scale(1.0);
    final singleCol = textScale >= 1.8;

    return RefreshIndicator(
      color: nf.primary,
      backgroundColor: nf.surface3,
      onRefresh: () async {
        await ref.read(tunnelControllerProvider.notifier).reattachService();
      },
      child: SingleChildScrollView(
        controller: widget.scrollController,
        physics: const AlwaysScrollableScrollPhysics(),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            NfTabHero(
              kind: GlowKind.connecting,
              title: 'Usage',
              trailing: NfRangePill(
                selected: _range,
                options: const ['7 days', '30 days'],
                onSelected: (v) => setState(() {
                  _range = v;
                  _selectedBarIdx = null;
                }),
              ),
              centerWidget: Column(
                children: [
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.baseline,
                    textBaseline: TextBaseline.alphabetic,
                    children: [
                      NfDotNumeral(
                        value: heroVal,
                        hero: false,
                        fontSize: 60,
                        semanticLabel: '$heroVal $heroUnit used today',
                      ),
                      const SizedBox(width: NfSpace.sm),
                      Text(heroUnit, style: NfType.labelMono(nf.textSecondary)),
                    ],
                  ),
                  Text('used today across connections', style: NfType.bodyS(nf.textSecondary)),
                ],
              ),
            ),
            NfStackedSheet(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // Filter chips
                  Wrap(
                    spacing: NfSpace.sm,
                    runSpacing: NfSpace.xs,
                    children: [
                      NfPill(
                        label: 'All',
                        tone: _filterTransport == null ? NfPillTone.info : NfPillTone.neutral,
                        showDot: false,
                        onTap: () => setState(() => _filterTransport = null),
                      ),
                      NfPill(
                        label: 'Wi-Fi',
                        tone: _filterTransport == 'wifi' ? NfPillTone.info : NfPillTone.neutral,
                        onTap: () => setState(() => _filterTransport = 'wifi'),
                      ),
                      NfPill(
                        label: 'Mobile',
                        tone: _filterTransport == 'cellular' ? NfPillTone.connecting : NfPillTone.neutral,
                        onTap: () => setState(() => _filterTransport = 'cellular'),
                      ),
                      NfPill(
                        label: 'Ethernet',
                        tone: _filterTransport == 'ethernet' ? NfPillTone.bonded : NfPillTone.neutral,
                        onTap: () => setState(() => _filterTransport = 'ethernet'),
                      ),
                    ],
                  ),
                  const SizedBox(height: NfSpace.md),
                  // Stacked bar chart card (NF-33)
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
                            Expanded(
                              child: Text(
                                '${selectedDay.isoDate} · ${_formatVolume(selectedDay.totalGb)}',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: NfType.bodyM(nf.textPrimary, weight: FontWeight.w500),
                              ),
                            ),
                            NfButton(
                              label: 'View day',
                              size: NfButtonSize.small,
                              variant: NfButtonVariant.ghost,
                              onPressed: () => context.push('/usage/${selectedDay.isoDate}'),
                            ),
                          ],
                        ),
                        const SizedBox(height: NfSpace.md),
                        NfUsageBars(
                          days: days,
                          selectedIndex: _selectedBarIdx,
                          filterTransport: _filterTransport,
                          onSelectDay: (i) => setState(() => _selectedBarIdx = i),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: NfSpace.md),
                  // Today & Month glass stat tiles (1 col at 2.0 text scale)
                  if (singleCol) ...[
                    NfStatTile(
                      value: todaySplit.value,
                      unit: todaySplit.unit,
                      label: 'Today',
                      accentColor: nf.primary,
                    ),
                    const SizedBox(height: NfSpace.sm),
                    NfStatTile(
                      value: monthSplit.value,
                      unit: monthSplit.unit,
                      label: 'Last 30 days',
                      accentColor: nf.violet,
                    ),
                  ] else
                    IntrinsicHeight(
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Expanded(
                            child: NfStatTile(
                              value: todaySplit.value,
                              unit: todaySplit.unit,
                              label: 'Today',
                              accentColor: nf.primary,
                            ),
                          ),
                          const SizedBox(width: NfSpace.sm),
                          Expanded(
                            child: NfStatTile(
                              value: monthSplit.value,
                              unit: monthSplit.unit,
                              label: 'Last 30 days',
                              accentColor: nf.violet,
                            ),
                          ),
                        ],
                      ),
                    ),
                  if (links.isNotEmpty) ...[
                    const SizedBox(height: NfSpace.md),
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
                              Expanded(
                                child: Text(
                                  'Live usage by connection',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: NfType.titleM(nf.textPrimary),
                                ),
                              ),
                              Text(
                                'Real-time',
                                style: NfType.labelMono(nf.mint),
                              ),
                            ],
                          ),
                          const SizedBox(height: NfSpace.md),
                          for (var i = 0; i < links.length; i++) ...[
                            _LiveConnectionUsageRow(
                              link: links[i],
                              totalBytes: math.max(1, totalLinksBytes),
                              onTap: () => context.go('/links/${links[i].id}'),
                            ),
                            if (i < links.length - 1) const SizedBox(height: NfSpace.md),
                          ],
                        ],
                      ),
                    ),
                  ],
                  if (cellLink != null) ...[
                    const SizedBox(height: NfSpace.md),
                    // Mobile data budget segmented arc (NF-12, REF-L1 Resource Usage)
                    Container(
                      padding: const EdgeInsets.all(NfSpace.lg),
                      decoration: BoxDecoration(
                        color: nf.surface1,
                        borderRadius: NfRadius.brLg,
                        border: Border.all(color: nf.borderDefault),
                        boxShadow: nf.cardShadows,
                      ),
                      child: Column(
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Expanded(
                                child: Text(
                                  'Mobile data budget',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: NfType.titleM(nf.textPrimary),
                                ),
                              ),
                              NfButton(
                                label: 'Adjust',
                                size: NfButtonSize.small,
                                variant: NfButtonVariant.ghost,
                                onPressed: () => context.go('/links/${cellLink.id}'),
                              ),
                            ],
                          ),
                          const SizedBox(height: NfSpace.sm),
                          if (cellBudgetMb != null && cellBudgetMb > 0)
                            NfSegArc(
                              fraction: cellBudgetGb > 0 ? cellUsedGb / cellBudgetGb : 0,
                              primaryValue: formatBytesCompact(cellUsedBytes),
                              subtitle: 'of ${cellBudgetGb.toStringAsFixed(1)} GB daily limit',
                            )
                          else
                            NfSegArc(
                              fraction: 0,
                              primaryValue: formatBytesCompact(cellUsedBytes),
                              subtitle: 'No daily limit set',
                            ),
                        ],
                      ),
                    ),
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

/// S-31 · Single day usage breakdown (`/usage/:day`).
class DayDetailScreen extends ConsumerWidget {
  const DayDetailScreen({super.key, required this.isoDay});

  final String isoDay;

  String _fmtVol(double gb) =>
      formatBytesCompact((gb * 1024 * 1024 * 1024).round());

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final nf = context.nf;
    final snap = ref.watch(tunnelControllerProvider).snapshot;
    ref.watch(usageLedgerProvider);
    final ledger = ref.read(usageLedgerProvider.notifier);
    final days30 = ledger.buildDays(30);
    final day = days30.where((d) => d.isoDate == isoDay).firstOrNull ?? days30.last;
    final daySplit = formatBytesSplit((day.totalGb * 1024 * 1024 * 1024).round());
    final links = snap.links.whereType<LinkSnapshot>().toList();
    final wifi = links.where((l) => l.transport == LinkTransport.wifi).firstOrNull;
    final cell = links.where((l) => l.transport == LinkTransport.cellular).firstOrNull;
    final eth = links.where((l) => l.transport == LinkTransport.ethernet).firstOrNull;
    final sparkPoints = ref
        .read(linkHistoryRepositoryProvider)
        .speedSeries(LinkHistoryRepository.tunnelSeriesId)
        .map((p) => p.downMbps)
        .toList();

    return DecoratedBox(
      decoration: nf.canvasDecoration,
      child: Scaffold(
        backgroundColor: NfColors.transparent,
        body: SafeArea(
          child: Column(
            children: [
              NfAppBar.title(
                title: isoDay,
                onBack: () => context.pop(),
              ),
              Expanded(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.all(NfSpace.lg),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      NfStatTile(
                        value: daySplit.value,
                        unit: daySplit.unit,
                        label: 'Total across all connections',
                        sparkline: NfSpark(points: sparkPoints),
                      ),
                      const SizedBox(height: NfSpace.md),
                      Container(
                        decoration: BoxDecoration(
                          color: nf.surface1,
                          borderRadius: NfRadius.brLg,
                          border: Border.all(color: nf.borderDefault),
                        ),
                        child: Column(
                          children: [
                            NfListRow(
                              leadingIcon: NfIconData.wifi,
                              leadingTint: nf.linkWifi,
                              title: wifi?.displayName ?? 'Wi-Fi',
                              subtitle: wifi != null
                                  ? 'Unmetered · ${wifi.role.name}'
                                  : 'Unmetered',
                              trailingValue: _fmtVol(day.wifiGb),
                            ),
                            Container(height: 1, color: nf.borderSubtle),
                            NfListRow(
                              leadingIcon: NfIconData.cellular,
                              leadingTint: nf.linkCellular,
                              title: cell?.displayName ?? 'Mobile data',
                              subtitle: cell?.budgetMb != null
                                  ? 'Daily budget ${cell!.budgetMb! >= 1000 ? '${(cell.budgetMb! / 1000).toStringAsFixed(1)} GB' : '${cell.budgetMb} MB'}'
                                  : 'No daily limit',
                              trailingValue: _fmtVol(day.cellularGb),
                            ),
                            if (day.ethernetGb > 0 || eth != null) ...[
                              Container(height: 1, color: nf.borderSubtle),
                              NfListRow(
                                leadingIcon: NfIconData.ethernet,
                                leadingTint: nf.linkEthernet,
                                title: eth?.displayName ?? 'Ethernet',
                                subtitle: eth?.role.name ?? 'Aggregate',
                                trailingValue: _fmtVol(day.ethernetGb),
                              ),
                            ],
                          ],
                        ),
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

class _LiveConnectionUsageRow extends StatelessWidget {
  const _LiveConnectionUsageRow({
    required this.link,
    required this.totalBytes,
    required this.onTap,
  });

  final LinkSnapshot link;
  final int totalBytes;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final nf = context.nf;
    final (accent, glyph, _) = linkTransportMeta(nf, link.transport);
    final share = (link.bytesUsedToday / totalBytes).clamp(0.0, 1.0);
    final downFmt = formatLiveSpeed(link.downMbps);
    final upFmt = formatLiveSpeed(link.upMbps);
    final isMoving = link.downMbps > 0.005 || link.upMbps > 0.005;

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 32,
                height: 32,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: accent.withValues(alpha: 0.14),
                  border: Border.all(color: accent.withValues(alpha: 0.30)),
                ),
                child: Center(
                  child: NfIcon(glyph, size: 15, color: accent),
                ),
              ),
              const SizedBox(width: NfSpace.md),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      link.displayName,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: NfType.bodyM(nf.textPrimary, weight: FontWeight.w500),
                    ),
                    Text(
                      isMoving
                          ? '↓ ${downFmt.value} ${downFmt.unit} · ↑ ${upFmt.value} ${upFmt.unit}'
                          : (link.state == 'ready' ? 'Idle · Ready' : link.state),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: NfType.labelMono(isMoving ? nf.mint : nf.textTertiary),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: NfSpace.sm),
              Text(
                formatBytesCompact(link.bytesUsedToday),
                style: NfType.labelMono(nf.textPrimary),
              ),
            ],
          ),
          const SizedBox(height: 6),
          ClipRRect(
            borderRadius: NfRadius.brPill,
            child: Container(
              height: 4,
              width: double.infinity,
              color: nf.track,
              alignment: Alignment.centerLeft,
              child: FractionallySizedBox(
                widthFactor: link.bytesUsedToday <= 0 ? 0.0 : share.clamp(0.04, 1.0),
                child: Container(color: accent),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
