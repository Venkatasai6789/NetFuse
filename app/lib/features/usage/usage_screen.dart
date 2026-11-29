import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/theme/theme.dart';
import '../../core/widgets/widgets.dart';
import '../../data/bridge/bond_api.g.dart';
import '../../data/bridge/bridge_providers.dart';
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

/// Deterministic 30-day realistic usage dataset for the prototype & Usage screen.
List<NfUsageBarDay> buildUsageDays(int count) {
  final today = DateTime(2026, 11, 29);
  const weekLabels = ['M', 'T', 'W', 'T', 'F', 'S', 'S'];
  return List.generate(count, (i) {
    final dt = DateTime(today.year, today.month, today.day - (count - 1 - i));
    final iso =
        '${dt.year}-${dt.month.toString().padLeft(2, '0')}-${dt.day.toString().padLeft(2, '0')}';
    final wifi = 1.1 + ((i * 7 + 3) % 13) * 0.14;
    final cell = 0.25 + ((i * 5 + 2) % 9) * 0.08;
    final eth = (i % 3 == 0) ? 0.35 : 0.0;
    return NfUsageBarDay(
      isoDate: iso,
      shortLabel: count <= 7 ? weekLabels[dt.weekday - 1] : '${dt.day}',
      wifiGb: double.parse(wifi.toStringAsFixed(2)),
      cellularGb: double.parse(cell.toStringAsFixed(2)),
      ethernetGb: eth,
      isToday: i == count - 1,
    );
  });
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

  @override
  Widget build(BuildContext context) {
    final nf = context.nf;
    final snap = ref.watch(tunnelControllerProvider).snapshot;
    final links = snap.links.whereType<LinkSnapshot>().toList();
    final days = buildUsageDays(_range == '7 days' ? 7 : 30);
    final selectedDay = days[_selectedBarIdx ?? (days.length - 1)];
    final todayTotal = days.last.totalGb;
    final monthTotal = buildUsageDays(30).fold<double>(0, (s, d) => s + d.totalGb);
    final cellLink = links
        .where((l) => l.transport == LinkTransport.cellular)
        .firstOrNull;
    final cellUsedGb = (cellLink?.bytesUsedToday ?? 512 * 1024 * 1024) /
        (1024 * 1024 * 1024);
    final cellBudgetGb = (cellLink?.budgetMb ?? 1024) / 1024.0;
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
                        value: todayTotal.toStringAsFixed(1),
                        hero: false,
                        fontSize: 60,
                        semanticLabel: '${todayTotal.toStringAsFixed(1)} gigabytes today',
                      ),
                      const SizedBox(width: NfSpace.sm),
                      Text('GB', style: NfType.labelMono(nf.textSecondary)),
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
                            Text(
                              '${selectedDay.isoDate} · ${selectedDay.totalGb.toStringAsFixed(2)} GB',
                              style: NfType.bodyM(nf.textPrimary, weight: FontWeight.w500),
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
                      value: todayTotal.toStringAsFixed(1),
                      unit: 'GB',
                      label: 'Today',
                    ),
                    const SizedBox(height: NfSpace.sm),
                    NfStatTile(
                      value: monthTotal.toStringAsFixed(1),
                      unit: 'GB',
                      label: 'Last 30 days',
                    ),
                  ] else
                    Row(
                      children: [
                        Expanded(
                          child: NfStatTile(
                            value: todayTotal.toStringAsFixed(1),
                            unit: 'GB',
                            label: 'Today',
                          ),
                        ),
                        const SizedBox(width: NfSpace.sm),
                        Expanded(
                          child: NfStatTile(
                            value: monthTotal.toStringAsFixed(1),
                            unit: 'GB',
                            label: 'Last 30 days',
                          ),
                        ),
                      ],
                    ),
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
                            Text('Mobile data budget', style: NfType.titleM(nf.textPrimary)),
                            NfButton(
                              label: 'Adjust',
                              size: NfButtonSize.small,
                              variant: NfButtonVariant.ghost,
                              onPressed: () => context.go('/links'),
                            ),
                          ],
                        ),
                        const SizedBox(height: NfSpace.sm),
                        NfSegArc(
                          fraction: cellBudgetGb > 0 ? cellUsedGb / cellBudgetGb : 0,
                          primaryValue: '${(cellUsedGb * 1024).round()} MB',
                          subtitle: 'of ${cellBudgetGb.toStringAsFixed(1)} GB daily limit',
                        ),
                      ],
                    ),
                  ),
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

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final nf = context.nf;
    final day = buildUsageDays(30)
            .where((d) => d.isoDate == isoDay)
            .firstOrNull ??
        buildUsageDays(7).last;
    final sparkPoints = ref
        .read(linkHistoryRepositoryProvider)
        .speedSeries('wifi-1')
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
                        value: day.totalGb.toStringAsFixed(2),
                        unit: 'GB',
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
                              title: 'Home Wi-Fi 5 GHz',
                              subtitle: 'Unmetered · Aggregate',
                              trailingValue: '${day.wifiGb.toStringAsFixed(2)} GB',
                            ),
                            Container(height: 1, color: nf.borderSubtle),
                            NfListRow(
                              leadingIcon: NfIconData.cellular,
                              leadingTint: nf.linkCellular,
                              title: 'Jio 5G · Mobile data',
                              subtitle: 'Daily budget 1 GB',
                              trailingValue: '${day.cellularGb.toStringAsFixed(2)} GB',
                            ),
                            if (day.ethernetGb > 0) ...[
                              Container(height: 1, color: nf.borderSubtle),
                              NfListRow(
                                leadingIcon: NfIconData.ethernet,
                                leadingTint: nf.linkEthernet,
                                title: 'USB-C Gigabit Ethernet',
                                subtitle: 'Aggregate',
                                trailingValue: '${day.ethernetGb.toStringAsFixed(2)} GB',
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
