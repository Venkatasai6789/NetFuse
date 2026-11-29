import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../data/bridge/bond_api.g.dart';
import '../theme/theme.dart';
import 'nf_controls.dart';
import 'nf_icons.dart';
import 'nf_primitives.dart';

/// Helper returning semantic accent color & custom glyph for each [LinkTransport].
(Color, NfIconData, String) linkTransportMeta(NfColors nf, LinkTransport t) =>
    switch (t) {
      LinkTransport.wifi => (nf.linkWifi, NfIconData.wifi, 'Wi-Fi'),
      LinkTransport.cellular => (nf.linkCellular, NfIconData.cellular, 'Mobile data'),
      LinkTransport.ethernet => (nf.linkEthernet, NfIconData.ethernet, 'Ethernet'),
      LinkTransport.bluetooth => (nf.linkBluetooth, NfIconData.bluetooth, 'Bluetooth'),
    };

String formatBytesCompact(int bytes) {
  if (bytes <= 0) return '0 MB';
  final gb = bytes / (1024 * 1024 * 1024);
  if (gb >= 1.0) return '${gb.toStringAsFixed(gb >= 10 ? 1 : 2)} GB';
  final mb = bytes / (1024 * 1024);
  return '${mb.round()} MB';
}

/// NF-20 · Glass stat tile (176x100 dp grid tile, superscript units, kebab, optional delta/spark, stale & skeleton).
/// Styled from REF-D1 & REF-D2 Sleep/Heart tiles.
class NfStatTile extends StatefulWidget {
  const NfStatTile({
    super.key,
    required this.value,
    required this.unit,
    required this.label,
    this.deltaText,
    this.deltaPositive,
    this.sparkline,
    this.loading = false,
    this.stale = false,
    this.compact = false,
    this.onTap,
    this.onKebabTap,
  });

  final String value;
  final String unit;
  final String label;
  final String? deltaText;
  final bool? deltaPositive;
  final Widget? sparkline;
  final bool loading;
  final bool stale;
  final bool compact;
  final VoidCallback? onTap;
  final VoidCallback? onKebabTap;

  @override
  State<NfStatTile> createState() => _NfStatTileState();
}

class _NfStatTileState extends State<NfStatTile> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    final nf = context.nf;
    final valColor = widget.stale ? nf.textTertiary : nf.textNumeral;
    final deltaColor = widget.deltaPositive == true ? nf.mint : nf.coral;
    final deltaPrefix = widget.deltaPositive == true ? '▲ ' : '▼ ';
    final semanticDelta = widget.deltaText != null
        ? ', ${widget.deltaPositive == true ? 'up' : 'down'} ${widget.deltaText}'
        : '';

    return Semantics(
      button: widget.onTap != null,
      label: '${widget.label}, ${widget.value} ${widget.unit}$semanticDelta${widget.stale ? ', stale data' : ''}',
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapDown: widget.onTap != null ? (_) => setState(() => _pressed = true) : null,
        onTapUp: widget.onTap != null ? (_) => setState(() => _pressed = false) : null,
        onTapCancel: widget.onTap != null ? () => setState(() => _pressed = false) : null,
        onTap: widget.onTap,
        child: AnimatedContainer(
          duration: NfMotion.effective(context, NfMotion.instant),
          constraints: BoxConstraints(minHeight: widget.compact ? 88 : 104),
          decoration: BoxDecoration(
            color: _pressed ? nf.surface3 : nf.surface2,
            borderRadius: NfRadius.brLg,
            border: Border.all(
              color: nf.isDark ? nf.borderDefault : nf.borderDefault,
            ),
            gradient: nf.isDark ? nf.glassTopHighlight : null,
            boxShadow: nf.cardShadows,
          ),
          padding: const EdgeInsets.all(NfSpace.lg),
          child: widget.loading
              ? _TileSkeleton(nf: nf)
              : Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Flexible(
                                child: Text(
                                  widget.value,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  textScaler: NfType.clampedNumeralScaler(context),
                                  style: NfType.numberXl(valColor, size: widget.compact ? 26 : 30),
                                ),
                              ),
                              if (widget.unit.isNotEmpty) ...[
                                const SizedBox(width: 3),
                                Padding(
                                  padding: const EdgeInsets.only(top: 3),
                                  child: Text(
                                    widget.unit,
                                    maxLines: 1,
                                    textScaler: NfType.clampedNumeralScaler(context),
                                    style: NfType.unitSup(nf.textSecondary),
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ),
                        if (widget.stale)
                          Padding(
                            padding: const EdgeInsets.only(right: 4, top: 2),
                            child: NfIcon(NfIconData.clock, size: 14, color: nf.textTertiary),
                          ),
                        if (widget.onKebabTap != null)
                          GestureDetector(
                            behavior: HitTestBehavior.opaque,
                            onTap: widget.onKebabTap,
                            child: SizedBox(
                              width: 28,
                              height: 28,
                              child: Center(
                                child: NfIcon(
                                  NfIconData.kebab,
                                  size: 16,
                                  color: nf.textSecondary,
                                  semanticLabel: 'More options for ${widget.label}',
                                ),
                              ),
                            ),
                          ),
                      ],
                    ),
                    if (widget.sparkline != null) ...[
                      const SizedBox(height: NfSpace.xs),
                      SizedBox(height: 22, child: widget.sparkline!),
                    ],
                    const SizedBox(height: NfSpace.sm),
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            widget.label,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: NfType.bodyS(nf.textSecondary),
                          ),
                        ),
                        if (widget.deltaText != null)
                          Text(
                            '$deltaPrefix${widget.deltaText}',
                            maxLines: 1,
                            style: NfType.labelMono(deltaColor),
                          ),
                      ],
                    ),
                  ],
                ),
        ),
      ),
    );
  }
}

class _TileSkeleton extends StatelessWidget {
  const _TileSkeleton({required this.nf});
  final NfColors nf;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Container(
          width: 74,
          height: 28,
          decoration: BoxDecoration(
            color: nf.violet.withValues(alpha: 0.14),
            borderRadius: NfRadius.brXs,
          ),
        ),
        const SizedBox(height: NfSpace.lg),
        Container(
          width: 58,
          height: 14,
          decoration: BoxDecoration(
            color: nf.surface3,
            borderRadius: NfRadius.brXs,
          ),
        ),
      ],
    );
  }
}

/// NF-21 · Icon stat card with monospace delta (REF-L1/L2 "Request success" & "Overall Uptime").
class NfStatCard extends StatelessWidget {
  const NfStatCard({
    super.key,
    required this.icon,
    required this.label,
    required this.value,
    required this.deltaValue,
    required this.deltaCaption,
    this.positive = true,
    this.onTap,
  });

  final NfIconData icon;
  final String label;
  final String value;
  final String deltaValue;
  final String deltaCaption;
  final bool positive;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final nf = context.nf;
    final deltaColor = positive ? nf.primary : nf.coral;
    return Semantics(
      button: onTap != null,
      label: '$label, $value, ${positive ? 'up' : 'down'} $deltaValue $deltaCaption',
      child: GestureDetector(
        onTap: onTap,
        child: Container(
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
                children: [
                  Container(
                    width: 30,
                    height: 30,
                    decoration: BoxDecoration(
                      color: nf.primaryContainer,
                      borderRadius: NfRadius.brXs,
                    ),
                    child: Center(
                      child: NfIcon(icon, size: 16, color: nf.primary),
                    ),
                  ),
                  const SizedBox(width: NfSpace.sm),
                  Expanded(
                    child: Text(
                      label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: NfType.bodyS(nf.textSecondary, weight: FontWeight.w500),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: NfSpace.lg),
              Text(
                value,
                maxLines: 1,
                textScaler: NfType.clampedNumeralScaler(context),
                style: NfType.numberL(nf.textNumeral),
              ),
              const SizedBox(height: NfSpace.xs),
              Row(
                children: [
                  NfIcon(
                    positive ? NfIconData.arrowUpRight : NfIconData.arrowDownRight,
                    size: 13,
                    color: deltaColor,
                  ),
                  const SizedBox(width: 3),
                  Text(deltaValue, style: NfType.labelMono(deltaColor)),
                  const SizedBox(width: 4),
                  Expanded(
                    child: Text(
                      deltaCaption,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: NfType.labelMono(nf.textTertiary),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// NF-22 · Core NetFuse Link Card (collapsed 132 dp, expanded 220+ dp, all 8 states, swipe-left Disable).
/// Takes immutable [LinkSnapshot] data only — never reads providers directly.
class NfLinkCard extends StatelessWidget {
  const NfLinkCard({
    super.key,
    required this.link,
    this.compact = false,
    this.expanded = false,
    this.pendingRole,
    this.onTap,
    this.onOpenDetail,
    this.onLongPress,
    this.onRoleChanged,
    this.onBudgetChanged,
    this.onAvoidRoamingChanged,
    this.onSwipeDisable,
    this.onSignInPortal,
    this.onRaiseBudget,
    this.onSupportedAdapters,
  });

  final LinkSnapshot link;
  final bool compact;
  final bool expanded;
  final LinkRole? pendingRole;
  final VoidCallback? onTap;
  final VoidCallback? onOpenDetail;
  final VoidCallback? onLongPress;
  final ValueChanged<LinkRole>? onRoleChanged;
  final ValueChanged<int?>? onBudgetChanged;
  final ValueChanged<bool>? onAvoidRoamingChanged;
  final VoidCallback? onSwipeDisable;
  final VoidCallback? onSignInPortal;
  final VoidCallback? onRaiseBudget;
  final VoidCallback? onSupportedAdapters;

  (String, NfPillTone) _stateBadge() {
    if (link.role == LinkRole.disabled) return ('OFF', NfPillTone.neutral);
    return switch (link.state) {
      'ready' => link.role == LinkRole.backupOnly
          ? ('BACKUP', NfPillTone.degraded)
          : ('READY', NfPillTone.bonded),
      'probing' => ('CHECKING', NfPillTone.connecting),
      'blocked' => ('SIGN IN', NfPillTone.degraded),
      'lost' => ('LOST', NfPillTone.neutral),
      'budgetReached' => ('BUDGET HIT', NfPillTone.degraded),
      'unsupported' => ('UNSUPPORTED', NfPillTone.failed),
      _ => ('READY', NfPillTone.bonded),
    };
  }

  @override
  Widget build(BuildContext context) {
    final nf = context.nf;
    final (accent, glyph, transportWord) = linkTransportMeta(nf, link.transport);
    final (pillText, pillTone) = _stateBadge();
    final isDisabled = link.role == LinkRole.disabled;
    final isLost = link.state == 'lost';
    final isBlocked = link.state == 'blocked';
    final isBudgetHit = link.state == 'budgetReached';
    final isUnsupported = link.state == 'unsupported';
    final isBackup = link.role == LinkRole.backupOnly && !isDisabled;

    final effectiveRole = pendingRole ?? link.role;
    final usedMb = link.bytesUsedToday / (1024 * 1024);
    final budgetFraction = (link.budgetMb != null && link.budgetMb! > 0)
        ? (usedMb / link.budgetMb!).clamp(0.0, 1.0)
        : (usedMb / 2048).clamp(0.06, 0.85);

    final semantic =
        '$transportWord, ${link.state}, ${link.downMbps.round()} down, '
        '${link.upMbps.round()} up, ${link.rttMs} milliseconds';

    Widget cardBody = Opacity(
      opacity: isDisabled ? 0.48 : (isLost ? 0.65 : 1.0),
      child: CustomPaint(
        foregroundPainter: isBackup
            ? _DashedBorderPainter(
                color: nf.amber.withValues(alpha: 0.55),
                radius: NfRadius.lg,
              )
            : null,
        child: AnimatedContainer(
          duration: NfMotion.effective(context, NfMotion.base),
          curve: NfMotion.standard,
          decoration: BoxDecoration(
            color: nf.surface1,
            borderRadius: NfRadius.brLg,
            border: isBackup
                ? null
                : Border.all(
                    color: (isBlocked || isBudgetHit)
                        ? nf.amber.withValues(alpha: 0.55)
                        : nf.borderDefault,
                  ),
            boxShadow: nf.cardShadows,
          ),
          clipBehavior: Clip.antiAlias,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Subtle 3 dp link-colour top accent strip
              Container(
                height: 3,
                width: 88,
                decoration: BoxDecoration(
                  color: isDisabled || isLost ? nf.textDisabled : accent,
                  borderRadius: const BorderRadius.only(
                    bottomRight: Radius.circular(NfRadius.xs),
                  ),
                ),
              ),
              Padding(
                padding: EdgeInsets.fromLTRB(
                  NfSpace.lg,
                  compact ? NfSpace.md : NfSpace.md,
                  NfSpace.lg,
                  NfSpace.md,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Header row
                    Row(
                      children: [
                        Container(
                          width: 40,
                          height: 40,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: accent.withValues(alpha: 0.16),
                          ),
                          child: Center(
                            child: link.state == 'probing'
                                ? SizedBox(
                                    width: 18,
                                    height: 18,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                      valueColor: AlwaysStoppedAnimation<Color>(nf.violet),
                                    ),
                                  )
                                : NfIcon(
                                    isBlocked ? NfIconData.lock : glyph,
                                    size: 19,
                                    color: isBlocked ? nf.amber : accent,
                                  ),
                          ),
                        ),
                        const SizedBox(width: NfSpace.md),
                        Expanded(
                          child: GestureDetector(
                            behavior: HitTestBehavior.opaque,
                            onTap: onOpenDetail ?? onTap,
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  link.displayName,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: NfType.bodyM(nf.textPrimary, weight: FontWeight.w500),
                                ),
                                if (link.signalLabel != null)
                                  Text(
                                    link.signalLabel!,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: NfType.bodyS(nf.textSecondary),
                                  ),
                              ],
                            ),
                          ),
                        ),
                        const SizedBox(width: NfSpace.sm),
                        NfPill(label: pillText, tone: pillTone),
                        if (onOpenDetail != null) ...[
                          const SizedBox(width: 2),
                          NfIconButton(
                            icon: NfIconData.chevronRight,
                            semanticLabel: 'Open details for ${link.displayName}',
                            backgroundColor: NfColors.transparent,
                            onPressed: onOpenDetail,
                          ),
                        ],
                      ],
                    ),

                    // Compatibility mode info chip (failure #5 / UDP fallback)
                    if (link.compatibilityMode) ...[
                      const SizedBox(height: NfSpace.sm),
                      const NfPill(
                        label: 'COMPATIBILITY MODE',
                        tone: NfPillTone.info,
                      ),
                    ],

                    const SizedBox(height: NfSpace.md),

                    // Live metrics row (tabular mono)
                    Wrap(
                      spacing: NfSpace.md,
                      runSpacing: NfSpace.xs,
                      children: [
                        _MiniMetric(
                          text: '${link.downMbps.toStringAsFixed(1)} ↓',
                          color: nf.textPrimary,
                        ),
                        _MiniMetric(
                          text: '${link.upMbps.toStringAsFixed(1)} ↑',
                          color: nf.textSecondary,
                        ),
                        _MiniMetric(
                          text: link.rttMs > 0 ? '${link.rttMs} ms' : '— ms',
                          color: nf.textSecondary,
                        ),
                        _MiniMetric(
                          text: '${link.lossPercent.toStringAsFixed(1)}% loss',
                          color: link.lossPercent > 2 ? nf.amber : nf.textTertiary,
                        ),
                      ],
                    ),

                    if (!compact) ...[
                      const SizedBox(height: NfSpace.md),
                      // Data used progress bar
                      Row(
                        children: [
                          Expanded(
                            child: ClipRRect(
                              borderRadius: NfRadius.brPill,
                              child: Container(
                                height: 4,
                                color: nf.track,
                                alignment: Alignment.centerLeft,
                                child: FractionallySizedBox(
                                  widthFactor: budgetFraction,
                                  child: Container(
                                    color: (isBudgetHit || budgetFraction >= 0.8)
                                        ? nf.amber
                                        : accent,
                                  ),
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: NfSpace.md),
                          Text(
                            link.budgetMb != null
                                ? '${formatBytesCompact(link.bytesUsedToday)} of ${formatBytesCompact(link.budgetMb! * 1024 * 1024)}'
                                : '${formatBytesCompact(link.bytesUsedToday)} today',
                            style: NfType.labelMono(nf.textSecondary),
                          ),
                        ],
                      ),

                      // State-specific inline actions (NET-003, Budget hit, USB-001)
                      if (isBlocked) ...[
                        const SizedBox(height: NfSpace.md),
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                'No internet on this connection — sign in may be required.',
                                style: NfType.bodyS(nf.amber),
                              ),
                            ),
                            if (onSignInPortal != null)
                              NfButton(
                                label: 'Sign in',
                                size: NfButtonSize.small,
                                variant: NfButtonVariant.tonal,
                                onPressed: onSignInPortal,
                              ),
                          ],
                        ),
                      ],

                      if (isBudgetHit) ...[
                        const SizedBox(height: NfSpace.md),
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                'Daily budget reached. Connection paused.',
                                style: NfType.bodyS(nf.amber),
                              ),
                            ),
                            if (onRaiseBudget != null)
                              NfButton(
                                label: 'Raise budget',
                                size: NfButtonSize.small,
                                variant: NfButtonVariant.tonal,
                                onPressed: onRaiseBudget,
                              ),
                          ],
                        ),
                      ],

                      if (isUnsupported && onSupportedAdapters != null) ...[
                        const SizedBox(height: NfSpace.md),
                        NfButton(
                          label: 'Show supported adapters',
                          size: NfButtonSize.small,
                          variant: NfButtonVariant.ghost,
                          onPressed: onSupportedAdapters,
                        ),
                      ],

                      if (onRoleChanged != null && !isUnsupported) ...[
                        const SizedBox(height: NfSpace.md),
                        NfSegmented<LinkRole>(
                          selected: effectiveRole,
                          pending: pendingRole != null,
                          onChanged: onRoleChanged,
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
                      ],

                      // Expanded drawer: budget slider & policies (DS NF-22)
                      if (expanded) ...[
                        const SizedBox(height: NfSpace.lg),
                        Container(height: 1, color: nf.borderSubtle),
                        const SizedBox(height: NfSpace.md),
                        if (onBudgetChanged != null)
                          NfSlider(
                            valueMb: link.budgetMb,
                            onChanged: (_) {},
                            onChangeEnd: onBudgetChanged,
                          ),
                        if (onAvoidRoamingChanged != null) ...[
                          const SizedBox(height: NfSpace.md),
                          NfSwitch(
                            value: link.avoidRoaming,
                            label: 'Avoid while roaming',
                            supportingText: 'Pause this connection on roaming networks.',
                            onChanged: onAvoidRoamingChanged,
                          ),
                        ],
                      ],
                    ],
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );

    if (onTap != null || onLongPress != null) {
      cardBody = GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        onLongPress: onLongPress,
        child: cardBody,
      );
    }

    if (onSwipeDisable != null && !compact && !isDisabled) {
      cardBody = Dismissible(
        key: ValueKey<String>('swipe-${link.id}'),
        direction: DismissDirection.endToStart,
        confirmDismiss: (_) async {
          onSwipeDisable!();
          return false; // State updates authoritatively from service
        },
        background: Container(
          alignment: Alignment.centerRight,
          padding: const EdgeInsets.symmetric(horizontal: NfSpace.xl),
          decoration: BoxDecoration(
            color: nf.dangerFill.withValues(alpha: 0.2),
            borderRadius: NfRadius.brLg,
          ),
          child: Text('Disable', style: NfType.button(nf.coral)),
        ),
        child: cardBody,
      );
    }

    return Semantics(
      label: semantic,
      child: cardBody,
    );
  }
}

class _MiniMetric extends StatelessWidget {
  const _MiniMetric({required this.text, required this.color});
  final String text;
  final Color color;

  @override
  Widget build(BuildContext context) => Text(text, style: NfType.labelMono(color));
}

class _DashedBorderPainter extends CustomPainter {
  const _DashedBorderPainter({required this.color, required this.radius});
  final Color color;
  final double radius;

  @override
  void paint(Canvas canvas, Size size) {
    final rrect = RRect.fromRectAndRadius(
      Offset.zero & size,
      Radius.circular(radius),
    );
    final path = Path()..addRRect(rrect);
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.4;
    for (final metric in path.computeMetrics()) {
      double dist = 0;
      while (dist < metric.length) {
        final next = math.min(dist + 8, metric.length);
        canvas.drawPath(metric.extractPath(dist, next), paint);
        dist += 14;
      }
    }
  }

  @override
  bool shouldRepaint(_DashedBorderPainter old) => old.color != color;
}

/// NF-23 · Key-value spec list (REF-L1 Primary Node Overview).
class NfKeyValueList extends StatelessWidget {
  const NfKeyValueList({
    super.key,
    required this.entries,
  });

  final List<(String label, String value)> entries;

  @override
  Widget build(BuildContext context) {
    final nf = context.nf;
    return Container(
      decoration: BoxDecoration(
        color: nf.surface1,
        borderRadius: NfRadius.brLg,
        border: Border.all(color: nf.borderDefault),
        boxShadow: nf.cardShadows,
      ),
      child: Column(
        children: [
          for (var i = 0; i < entries.length; i++) ...[
            Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: NfSpace.lg,
                vertical: NfSpace.md,
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SizedBox(
                    width: 118,
                    child: Text(
                      entries[i].$1,
                      style: NfType.bodyM(nf.primary, weight: FontWeight.w500),
                    ),
                  ),
                  Text(' :  ', style: NfType.bodyM(nf.textTertiary)),
                  Expanded(
                    child: Text(
                      entries[i].$2,
                      style: NfType.bodyM(nf.textPrimary),
                    ),
                  ),
                ],
              ),
            ),
            if (i < entries.length - 1)
              Container(
                height: 1,
                margin: const EdgeInsets.symmetric(horizontal: NfSpace.lg),
                color: nf.borderSubtle,
              ),
          ],
        ],
      ),
    );
  }
}

/// NF-24 · Data list row (56 dp min height, leading icon tile, dot+word status or chevron).
/// Zero stock Material ListTile.
enum NfRowStatusTone { normal, degraded, critical, info }

class NfListRow extends StatelessWidget {
  const NfListRow({
    super.key,
    required this.title,
    this.subtitle,
    this.leadingIcon,
    this.leadingTint,
    this.trailingValue,
    this.statusLabel,
    this.statusTone,
    this.showChevron = false,
    this.trailingWidget,
    this.onTap,
  });

  final String title;
  final String? subtitle;
  final NfIconData? leadingIcon;
  final Color? leadingTint;
  final String? trailingValue;
  final String? statusLabel;
  final NfRowStatusTone? statusTone;
  final bool showChevron;
  final Widget? trailingWidget;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final nf = context.nf;
    final Color? statusColor = switch (statusTone) {
      NfRowStatusTone.normal => nf.mint,
      NfRowStatusTone.degraded => nf.amber,
      NfRowStatusTone.critical => nf.coral,
      NfRowStatusTone.info => nf.sky,
      null => null,
    };

    return Semantics(
      button: onTap != null,
      label: '$title${subtitle != null ? ', $subtitle' : ''}${statusLabel != null ? ', $statusLabel' : ''}',
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 56),
          child: Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: NfSpace.lg,
              vertical: NfSpace.md,
            ),
            child: Row(
              children: [
                if (leadingIcon != null) ...[
                  Container(
                    width: 34,
                    height: 34,
                    decoration: BoxDecoration(
                      color: (leadingTint ?? nf.primary).withValues(alpha: 0.14),
                      borderRadius: NfRadius.brXs,
                    ),
                    child: Center(
                      child: NfIcon(
                        leadingIcon!,
                        size: 17,
                        color: leadingTint ?? nf.primary,
                      ),
                    ),
                  ),
                  const SizedBox(width: NfSpace.md),
                ],
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text(
                        title,
                        style: NfType.bodyM(nf.textPrimary, weight: FontWeight.w500),
                      ),
                      if (subtitle != null) ...[
                        const SizedBox(height: 2),
                        Text(
                          subtitle!,
                          style: NfType.bodyS(nf.textSecondary),
                        ),
                      ],
                    ],
                  ),
                ),
                if (trailingValue != null) ...[
                  const SizedBox(width: NfSpace.sm),
                  Text(trailingValue!, style: NfType.labelMono(nf.textPrimary)),
                ],
                if (statusLabel != null && statusColor != null) ...[
                  const SizedBox(width: NfSpace.sm),
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        width: 7,
                        height: 7,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: statusColor,
                        ),
                      ),
                      const SizedBox(width: 6),
                      Text(
                        statusLabel!,
                        style: NfType.bodyS(statusColor, weight: FontWeight.w500),
                      ),
                    ],
                  ),
                ],
                if (trailingWidget != null) ...[
                  const SizedBox(width: NfSpace.sm),
                  trailingWidget!,
                ],
                if (showChevron) ...[
                  const SizedBox(width: NfSpace.xs),
                  NfIcon(NfIconData.chevronRight, size: 16, color: nf.textTertiary),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// NF-25 · 160 dp Transport Device Hero Card (REF-L1 Primary Node Overview product panel).
class NfDeviceCard extends StatelessWidget {
  const NfDeviceCard({
    super.key,
    required this.transport,
    required this.caption,
  });

  final LinkTransport transport;
  final String caption;

  @override
  Widget build(BuildContext context) {
    final nf = context.nf;
    final (accent, _, label) = linkTransportMeta(nf, transport);
    return Container(
      height: 164,
      width: double.infinity,
      decoration: BoxDecoration(
        color: nf.surface1,
        borderRadius: NfRadius.brXl,
        border: Border.all(color: nf.borderDefault),
        gradient: nf.isDark
            ? RadialGradient(
                center: Alignment.center,
                radius: 0.9,
                colors: [
                  accent.withValues(alpha: 0.14),
                  nf.surface1,
                ],
              )
            : null,
        boxShadow: nf.cardShadows,
      ),
      child: Stack(
        alignment: Alignment.center,
        children: [
          CustomPaint(
            size: const Size(220, 120),
            painter: _TransportIllustrationPainter(
              transport: transport,
              accent: accent,
              muted: nf.borderStrong,
            ),
          ),
          Positioned(
            bottom: NfSpace.md,
            child: Text(
              '$label · $caption',
              style: NfType.labelMono(nf.textSecondary),
            ),
          ),
        ],
      ),
    );
  }
}

class _TransportIllustrationPainter extends CustomPainter {
  const _TransportIllustrationPainter({
    required this.transport,
    required this.accent,
    required this.muted,
  });

  final LinkTransport transport;
  final Color accent;
  final Color muted;

  @override
  void paint(Canvas canvas, Size size) {
    final cx = size.width / 2;
    final cy = size.height / 2 - 8;
    final stroke = Paint()
      ..color = accent
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.0
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    final dim = Paint()
      ..color = muted.withValues(alpha: 0.5)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.4;

    // Subtle concentric instrument circles
    canvas.drawCircle(Offset(cx, cy), 46, dim);
    canvas.drawCircle(Offset(cx, cy), 64, dim..color = muted.withValues(alpha: 0.25));

    switch (transport) {
      case LinkTransport.wifi:
        // Minimal router silhouette + radio waves
        canvas.drawRRect(
          RRect.fromRectAndRadius(Rect.fromCenter(center: Offset(cx, cy + 16), width: 70, height: 22), const Radius.circular(6)),
          stroke,
        );
        canvas.drawLine(Offset(cx - 18, cy + 5), Offset(cx - 22, cy - 18), stroke);
        canvas.drawLine(Offset(cx + 18, cy + 5), Offset(cx + 22, cy - 18), stroke);
        canvas.drawArc(Rect.fromCenter(center: Offset(cx, cy - 14), width: 34, height: 26), -math.pi * 0.8, math.pi * 0.6, false, stroke);
        canvas.drawArc(Rect.fromCenter(center: Offset(cx, cy - 16), width: 52, height: 40), -math.pi * 0.8, math.pi * 0.6, false, stroke);
      case LinkTransport.cellular:
        // Phone outline + rising 5G signal arcs
        canvas.drawRRect(
          RRect.fromRectAndRadius(Rect.fromCenter(center: Offset(cx, cy + 2), width: 42, height: 70), const Radius.circular(9)),
          stroke,
        );
        for (var i = 0; i < 4; i++) {
          final h = 10.0 + i * 7;
          canvas.drawLine(Offset(cx - 12 + i * 8, cy + 18), Offset(cx - 12 + i * 8, cy + 18 - h), stroke);
        }
      case LinkTransport.ethernet:
        // USB-C to RJ45 adapter diagram
        canvas.drawRRect(
          RRect.fromRectAndRadius(Rect.fromCenter(center: Offset(cx, cy), width: 64, height: 34), const Radius.circular(8)),
          stroke,
        );
        canvas.drawLine(Offset(cx - 32, cy), Offset(cx - 56, cy), stroke);
        canvas.drawLine(Offset(cx + 32, cy), Offset(cx + 56, cy), stroke);
        for (var i = -1; i <= 1; i++) {
          canvas.drawLine(Offset(cx + i * 10, cy - 10), Offset(cx + i * 10, cy + 10), stroke);
        }
      case LinkTransport.bluetooth:
        final p = Path()
          ..moveTo(cx - 14, cy - 16)
          ..lineTo(cx + 14, cy + 12)
          ..lineTo(cx, cy + 26)
          ..lineTo(cx, cy - 26)
          ..lineTo(cx + 14, cy - 12)
          ..lineTo(cx - 14, cy + 16);
        canvas.drawPath(p, stroke);
    }
  }

  @override
  bool shouldRepaint(_TransportIllustrationPainter old) =>
      old.transport != transport || old.accent != accent;
}
