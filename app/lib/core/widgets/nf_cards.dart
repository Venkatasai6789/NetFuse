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
      LinkTransport.cellular => (
        nf.linkCellular,
        NfIconData.cellular,
        'Mobile data',
      ),
      LinkTransport.ethernet => (
        nf.linkEthernet,
        NfIconData.ethernet,
        'Ethernet',
      ),
      LinkTransport.bluetooth => (
        nf.linkBluetooth,
        NfIconData.bluetooth,
        'Bluetooth',
      ),
    };

String formatBytesCompact(int bytes) {
  if (bytes <= 0) return '0 KB';
  if (bytes < 1024) return '$bytes B';
  final kb = bytes / 1024;
  if (kb < 1024) {
    return '${kb.toStringAsFixed(kb < 10 ? 1 : 0)} KB';
  }
  final mb = bytes / (1024 * 1024);
  if (mb < 1024) {
    return '${mb < 10 ? mb.toStringAsFixed(2) : mb.toStringAsFixed(1)} MB';
  }
  final gb = bytes / (1024 * 1024 * 1024);
  return '${gb.toStringAsFixed(gb >= 10 ? 1 : 2)} GB';
}

({String value, String unit}) formatBytesSplit(int bytes) {
  if (bytes <= 0) return (value: '0', unit: 'KB');
  if (bytes < 1024) return (value: '$bytes', unit: 'B');
  final kb = bytes / 1024;
  if (kb < 1024) {
    return (value: kb.toStringAsFixed(kb < 10 ? 1 : 0), unit: 'KB');
  }
  final mb = bytes / (1024 * 1024);
  if (mb < 1024) {
    return (
      value: mb < 10 ? mb.toStringAsFixed(2) : mb.toStringAsFixed(1),
      unit: 'MB',
    );
  }
  final gb = bytes / (1024 * 1024 * 1024);
  return (value: gb.toStringAsFixed(gb >= 10 ? 1 : 2), unit: 'GB');
}

({String value, String unit}) formatLiveSpeed(double mbps) {
  if (mbps <= 0.0005) return (value: '0', unit: 'Mbps');
  if (mbps < 1.0) {
    final kbps = (mbps * 1000).round().clamp(1, 999);
    return (value: '$kbps', unit: 'Kbps');
  }
  if (mbps < 100.0) {
    return (value: mbps.toStringAsFixed(1), unit: 'Mbps');
  }
  return (value: mbps.round().toString(), unit: 'Mbps');
}

/// NF-20 · Glass stat tile (176x100 dp grid tile, superscript units, kebab, optional delta/spark, stale & skeleton).
/// Styled from REF-D1 & REF-D2 Sleep/Heart tiles.
class NfStatTile extends StatefulWidget {
  const NfStatTile({
    super.key,
    required this.value,
    required this.unit,
    required this.label,
    this.accentColor,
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
  final Color? accentColor;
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
    final accent = widget.stale ? nf.textTertiary : widget.accentColor;
    final deltaColor = widget.deltaPositive == true ? nf.mint : nf.coral;
    final deltaPrefix = widget.deltaPositive == true ? '▲ ' : '▼ ';
    final semanticDelta = widget.deltaText != null
        ? ', ${widget.deltaPositive == true ? 'up' : 'down'} ${widget.deltaText}'
        : '';

    return Semantics(
      button: widget.onTap != null,
      label:
          '${widget.label}, ${widget.value} ${widget.unit}$semanticDelta${widget.stale ? ', stale data' : ''}',
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapDown: widget.onTap != null
            ? (_) => setState(() => _pressed = true)
            : null,
        onTapUp: widget.onTap != null
            ? (_) => setState(() => _pressed = false)
            : null,
        onTapCancel: widget.onTap != null
            ? () => setState(() => _pressed = false)
            : null,
        onTap: widget.onTap,
        child: AnimatedScale(
          scale: _pressed ? 0.975 : 1.0,
          duration: NfMotion.effective(context, NfMotion.instant),
          curve: NfMotion.standard,
          child: AnimatedContainer(
            duration: NfMotion.effective(context, NfMotion.instant),
            constraints: BoxConstraints(minHeight: widget.compact ? 94 : 112),
            decoration: BoxDecoration(
              color: _pressed ? nf.surface3 : nf.surface2,
              borderRadius: NfRadius.brLg,
              border: Border.all(
                color: _pressed && accent != null
                    ? accent.withValues(alpha: 0.45)
                    : nf.borderDefault,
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
                                    textScaler: NfType.clampedNumeralScaler(
                                      context,
                                    ),
                                    style: NfType.numberXl(
                                      valColor,
                                      size: widget.compact ? 26 : 30,
                                    ),
                                  ),
                                ),
                                if (widget.unit.isNotEmpty) ...[
                                  const SizedBox(width: 3),
                                  Padding(
                                    padding: const EdgeInsets.only(top: 3),
                                    child: Text(
                                      widget.unit,
                                      maxLines: 1,
                                      textScaler: NfType.clampedNumeralScaler(
                                        context,
                                      ),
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
                              child: NfIcon(
                                NfIconData.clock,
                                size: 14,
                                color: nf.textTertiary,
                              ),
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
                                    semanticLabel:
                                        'More options for ${widget.label}',
                                  ),
                                ),
                              ),
                            ),
                        ],
                      ),
                      if (widget.sparkline != null) ...[
                        const SizedBox(height: NfSpace.sm),
                        SizedBox(height: 26, child: widget.sparkline!),
                      ],
                      const SizedBox(height: NfSpace.sm),
                      Row(
                        children: [
                          if (accent != null) ...[
                            Container(
                              width: 6,
                              height: 6,
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                color: accent,
                              ),
                            ),
                            const SizedBox(width: 6),
                          ],
                          Expanded(
                            child: Text(
                              widget.label,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: NfType.bodyS(
                                nf.textSecondary,
                                weight: FontWeight.w500,
                              ),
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
      label:
          '$label, $value, ${positive ? 'up' : 'down'} $deltaValue $deltaCaption',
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
                      style: NfType.bodyS(
                        nf.textSecondary,
                        weight: FontWeight.w500,
                      ),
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
                    positive
                        ? NfIconData.arrowUpRight
                        : NfIconData.arrowDownRight,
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
    this.shareFraction,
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
  final double? shareFraction;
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
      'ready' =>
        link.role == LinkRole.backupOnly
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
    final (accent, glyph, transportWord) = linkTransportMeta(
      nf,
      link.transport,
    );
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
    final isTransferring =
        !isDisabled && !isLost && (link.downMbps > 0.01 || link.upMbps > 0.01);
    final downFmt = formatLiveSpeed(link.downMbps);
    final upFmt = formatLiveSpeed(link.upMbps);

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
                        : (isTransferring
                              ? accent.withValues(alpha: 0.30)
                              : nf.borderDefault),
                  ),
            gradient: nf.isDark ? nf.glassTopHighlight : null,
            boxShadow: nf.cardShadows,
          ),
          clipBehavior: Clip.antiAlias,
          child: Padding(
            padding: EdgeInsets.fromLTRB(
              NfSpace.lg,
              compact ? NfSpace.md : NfSpace.lg,
              NfSpace.lg,
              NfSpace.md,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Header row: transport emblem + live transfer dot + name/signal + status pill
                Row(
                  children: [
                    Stack(
                      clipBehavior: Clip.none,
                      children: [
                        Container(
                          width: 40,
                          height: 40,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: accent.withValues(alpha: 0.14),
                            border: Border.all(
                              color: (isBlocked ? nf.amber : accent).withValues(
                                alpha: 0.34,
                              ),
                            ),
                          ),
                          child: Center(
                            child: link.state == 'probing'
                                ? SizedBox(
                                    width: 18,
                                    height: 18,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                      valueColor: AlwaysStoppedAnimation<Color>(
                                        nf.violet,
                                      ),
                                    ),
                                  )
                                : NfIcon(
                                    isBlocked ? NfIconData.lock : glyph,
                                    size: 19,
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
                    const SizedBox(width: NfSpace.md),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            link.displayName,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: NfType.bodyM(
                              nf.textPrimary,
                              weight: FontWeight.w600,
                            ),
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

                // Precision 4-column instrument telemetry bay (replaces inline wrap)
                _TelemetryBay(
                  downText: '${downFmt.value} ${downFmt.unit}',
                  downActive: link.downMbps > 0.01,
                  upText: '${upFmt.value} ${upFmt.unit}',
                  upActive: link.upMbps > 0.01,
                  pingText: link.rttMs > 0 ? '${link.rttMs} ms' : '— ms',
                  pingHealthy: link.rttMs > 0 && link.rttMs <= 60,
                  lossText: '${link.lossPercent.toStringAsFixed(1)}%',
                  lossWarn: link.lossPercent > 2.0,
                ),

                if (compact && !isDisabled && !isLost) ...[
                  const SizedBox(height: NfSpace.sm),
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          isBackup
                              ? 'Standby backup'
                              : (shareFraction != null && shareFraction! > 0.005
                                    ? '${(shareFraction! * 100).round()}% traffic share'
                                    : 'Ready · Idle'),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: NfType.labelMono(
                            isBackup ? nf.amber : nf.textTertiary,
                          ),
                        ),
                      ),
                      const SizedBox(width: NfSpace.sm),
                      Text(
                        '${formatBytesCompact(link.bytesUsedToday)} today',
                        maxLines: 1,
                        style: NfType.labelMono(nf.textSecondary),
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
                        widthFactor: isBackup
                            ? 0.0
                            : (shareFraction != null && shareFraction! > 0.005
                                  ? shareFraction!.clamp(0.04, 1.0)
                                  : (link.bytesUsedToday > 0 ? 0.06 : 0.0)),
                        child: Container(
                          decoration: BoxDecoration(
                            borderRadius: NfRadius.brPill,
                            color: accent,
                          ),
                        ),
                      ),
                    ),
                  ),
                ],

                if (!compact) ...[
                  const SizedBox(height: NfSpace.md),
                  // Data used caption + honest budget progress bar (only drawn when a cap exists)
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text('Data today', style: NfType.bodyS(nf.textTertiary)),
                      const SizedBox(width: NfSpace.sm),
                      Flexible(
                        child: Text(
                          link.budgetMb != null && link.budgetMb! > 0
                              ? '${formatBytesCompact(link.bytesUsedToday)} of ${formatBytesCompact(link.budgetMb! * 1024 * 1024)}'
                              : '${formatBytesCompact(link.bytesUsedToday)} · No limit',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: NfType.labelMono(
                            (isBudgetHit ||
                                    (link.budgetMb != null &&
                                        link.budgetMb! > 0 &&
                                        budgetFraction >= 0.8))
                                ? nf.amber
                                : nf.textSecondary,
                          ),
                        ),
                      ),
                    ],
                  ),
                  if (link.budgetMb != null && link.budgetMb! > 0) ...[
                    const SizedBox(height: 6),
                    ClipRRect(
                      borderRadius: NfRadius.brPill,
                      child: Container(
                        height: 4,
                        width: double.infinity,
                        color: nf.track,
                        alignment: Alignment.centerLeft,
                        child: FractionallySizedBox(
                          widthFactor: link.bytesUsedToday <= 0
                              ? 0.0
                              : budgetFraction.clamp(0.02, 1.0),
                          child: Container(
                            decoration: BoxDecoration(
                              color: (isBudgetHit || budgetFraction >= 0.8)
                                  ? nf.amber
                                  : accent,
                              borderRadius: NfRadius.brPill,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],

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
                        NfSegmentOption(value: LinkRole.disabled, label: 'Off'),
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
                        supportingText:
                            'Pause this connection on roaming networks.',
                        onChanged: onAvoidRoamingChanged,
                      ),
                    ],
                  ],
                ],
              ],
            ),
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

    return Semantics(label: semantic, child: cardBody);
  }
}

class _TelemetryBay extends StatelessWidget {
  const _TelemetryBay({
    required this.downText,
    required this.downActive,
    required this.upText,
    required this.upActive,
    required this.pingText,
    required this.pingHealthy,
    required this.lossText,
    required this.lossWarn,
  });

  final String downText;
  final bool downActive;
  final String upText;
  final bool upActive;
  final String pingText;
  final bool pingHealthy;
  final String lossText;
  final bool lossWarn;

  @override
  Widget build(BuildContext context) {
    final nf = context.nf;
    final useGrid = MediaQuery.textScalerOf(context).scale(1.0) >= 1.5;

    final downCell = _TelemetryCell(
      caption: 'DOWN',
      value: downText,
      valueColor: downActive ? nf.textNumeral : nf.textSecondary,
      emphasized: downActive,
    );
    final upCell = _TelemetryCell(
      caption: 'UP',
      value: upText,
      valueColor: upActive ? nf.textPrimary : nf.textSecondary,
      emphasized: upActive,
    );
    final pingCell = _TelemetryCell(
      caption: 'PING',
      value: pingText,
      valueColor: pingHealthy ? nf.mint : nf.textSecondary,
    );
    final lossCell = _TelemetryCell(
      caption: 'LOSS',
      value: lossText,
      valueColor: lossWarn ? nf.amber : nf.textSecondary,
    );

    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: NfSpace.md,
        vertical: NfSpace.sm,
      ),
      decoration: BoxDecoration(
        color: nf.surface2,
        borderRadius: NfRadius.brMd,
        border: Border.all(color: nf.borderSubtle),
      ),
      child: useGrid
          ? Column(
              children: [
                Row(
                  children: [
                    Expanded(child: downCell),
                    const SizedBox(width: NfSpace.sm),
                    Expanded(child: upCell),
                  ],
                ),
                const SizedBox(height: NfSpace.sm),
                Row(
                  children: [
                    Expanded(child: pingCell),
                    const SizedBox(width: NfSpace.sm),
                    Expanded(child: lossCell),
                  ],
                ),
              ],
            )
          : IntrinsicHeight(
              child: Row(
                children: [
                  Expanded(flex: 3, child: downCell),
                  _bayDivider(nf),
                  Expanded(flex: 3, child: upCell),
                  _bayDivider(nf),
                  Expanded(flex: 2, child: pingCell),
                  _bayDivider(nf),
                  Expanded(flex: 2, child: lossCell),
                ],
              ),
            ),
    );
  }

  Widget _bayDivider(NfColors nf) => Container(
    width: 1,
    margin: const EdgeInsets.symmetric(horizontal: NfSpace.sm, vertical: 2),
    color: nf.borderSubtle,
  );
}

class _TelemetryCell extends StatelessWidget {
  const _TelemetryCell({
    required this.caption,
    required this.value,
    required this.valueColor,
    this.emphasized = false,
  });

  final String caption;
  final String value;
  final Color valueColor;
  final bool emphasized;

  @override
  Widget build(BuildContext context) {
    final nf = context.nf;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          caption,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: NfType.chipMono(nf.textTertiary).copyWith(fontSize: 10),
        ),
        const SizedBox(height: 2),
        FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.centerLeft,
          child: Text(
            value,
            maxLines: 1,
            style: NfType.labelMono(valueColor).copyWith(
              fontWeight: emphasized ? FontWeight.w600 : FontWeight.w500,
            ),
          ),
        ),
      ],
    );
  }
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
    this.monoValues = false,
    this.statusDots = const {},
  });

  final List<(String label, String value)> entries;
  final bool monoValues;
  final Map<String, Color> statusDots;

  @override
  Widget build(BuildContext context) {
    final nf = context.nf;
    return Container(
      decoration: BoxDecoration(
        color: nf.surface1,
        borderRadius: NfRadius.brLg,
        border: Border.all(color: nf.borderDefault),
        gradient: nf.isDark ? nf.glassTopHighlight : null,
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
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  Expanded(
                    flex: 4,
                    child: Text(
                      entries[i].$1,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: NfType.bodyS(
                        nf.textSecondary,
                        weight: FontWeight.w500,
                      ),
                    ),
                  ),
                  const SizedBox(width: NfSpace.md),
                  Expanded(
                    flex: 6,
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.end,
                      children: [
                        if (statusDots.containsKey(entries[i].$1)) ...[
                          Container(
                            width: 7,
                            height: 7,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: statusDots[entries[i].$1],
                            ),
                          ),
                          const SizedBox(width: 6),
                        ],
                        Flexible(
                          child: Text(
                            entries[i].$2,
                            textAlign: TextAlign.end,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: monoValues
                                ? NfType.labelMono(nf.textPrimary)
                                : NfType.bodyM(
                                    nf.textPrimary,
                                    weight: FontWeight.w500,
                                  ),
                          ),
                        ),
                      ],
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
      label:
          '$title${subtitle != null ? ', $subtitle' : ''}${statusLabel != null ? ', $statusLabel' : ''}',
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
                      color: (leadingTint ?? nf.primary).withValues(
                        alpha: 0.14,
                      ),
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
                        style: NfType.bodyM(
                          nf.textPrimary,
                          weight: FontWeight.w500,
                        ),
                      ),
                      if (subtitle != null) ...[
                        const SizedBox(height: 2),
                        Text(subtitle!, style: NfType.bodyS(nf.textSecondary)),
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
                        style: NfType.bodyS(
                          statusColor,
                          weight: FontWeight.w500,
                        ),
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
                  NfIcon(
                    NfIconData.chevronRight,
                    size: 16,
                    color: nf.textTertiary,
                  ),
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
                colors: [accent.withValues(alpha: 0.14), nf.surface1],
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
    canvas.drawCircle(
      Offset(cx, cy),
      64,
      dim..color = muted.withValues(alpha: 0.25),
    );

    switch (transport) {
      case LinkTransport.wifi:
        // Minimal router silhouette + radio waves
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromCenter(center: Offset(cx, cy + 16), width: 70, height: 22),
            const Radius.circular(6),
          ),
          stroke,
        );
        canvas.drawLine(
          Offset(cx - 18, cy + 5),
          Offset(cx - 22, cy - 18),
          stroke,
        );
        canvas.drawLine(
          Offset(cx + 18, cy + 5),
          Offset(cx + 22, cy - 18),
          stroke,
        );
        canvas.drawArc(
          Rect.fromCenter(center: Offset(cx, cy - 14), width: 34, height: 26),
          -math.pi * 0.8,
          math.pi * 0.6,
          false,
          stroke,
        );
        canvas.drawArc(
          Rect.fromCenter(center: Offset(cx, cy - 16), width: 52, height: 40),
          -math.pi * 0.8,
          math.pi * 0.6,
          false,
          stroke,
        );
      case LinkTransport.cellular:
        // Phone outline + rising 5G signal arcs
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromCenter(center: Offset(cx, cy + 2), width: 42, height: 70),
            const Radius.circular(9),
          ),
          stroke,
        );
        for (var i = 0; i < 4; i++) {
          final h = 10.0 + i * 7;
          canvas.drawLine(
            Offset(cx - 12 + i * 8, cy + 18),
            Offset(cx - 12 + i * 8, cy + 18 - h),
            stroke,
          );
        }
      case LinkTransport.ethernet:
        // USB-C to RJ45 adapter diagram
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromCenter(center: Offset(cx, cy), width: 64, height: 34),
            const Radius.circular(8),
          ),
          stroke,
        );
        canvas.drawLine(Offset(cx - 32, cy), Offset(cx - 56, cy), stroke);
        canvas.drawLine(Offset(cx + 32, cy), Offset(cx + 56, cy), stroke);
        for (var i = -1; i <= 1; i++) {
          canvas.drawLine(
            Offset(cx + i * 10, cy - 10),
            Offset(cx + i * 10, cy + 10),
            stroke,
          );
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
