import 'package:flutter/widgets.dart';

import '../../../core/theme/theme.dart';
import '../../../core/widgets/widgets.dart';
import '../../../data/bridge/boost_api.g.dart';

/// Professional transfer card matching NetFuse's hardware-instrument aesthetic (`NfLinkCard`).
class BoostTransferCard extends StatefulWidget {
  const BoostTransferCard({
    super.key,
    required this.job,
    this.onPause,
    this.onResume,
    this.onCancel,
    this.onStream,
    this.onPickFiles,
    this.onToggleCellular,
    this.onToggleSeedOnWifi,
    this.onToggleKeepOffline,
  });

  final BoostJobSnapshot job;
  final VoidCallback? onPause;
  final VoidCallback? onResume;
  final VoidCallback? onCancel;
  final VoidCallback? onStream;
  final VoidCallback? onPickFiles;
  final ValueChanged<bool>? onToggleCellular;
  final ValueChanged<bool>? onToggleSeedOnWifi;
  final ValueChanged<bool>? onToggleKeepOffline;

  @override
  State<BoostTransferCard> createState() => _BoostTransferCardState();
}

class _BoostTransferCardState extends State<BoostTransferCard> {
  bool _expanded = false;

  @override
  Widget build(BuildContext context) {
    final nf = context.nf;
    final j = widget.job;
    final isRunning = j.status == BoostJobStatus.running;
    final isTorrent =
        j.kind == BoostJobKind.torrentDownload ||
        j.kind == BoostJobKind.torrentStream;
    final progress = j.totalBytes > 0
        ? (j.downloadedBytes / j.totalBytes).clamp(0.0, 1.0)
        : 0.0;

    final (pillLabel, pillTone) = switch (j.status) {
      BoostJobStatus.running => ('BOOSTING', NfPillTone.bonded),
      BoostJobStatus.queued => ('QUEUED', NfPillTone.info),
      BoostJobStatus.resolvingMetadata => ('METADATA', NfPillTone.info),
      BoostJobStatus.awaitingFileSelection => (
        'PICK FILES',
        NfPillTone.degraded,
      ),
      BoostJobStatus.paused => ('PAUSED', NfPillTone.neutral),
      BoostJobStatus.completed => ('SAVED', NfPillTone.bonded),
      BoostJobStatus.failed => (j.errorCode ?? 'FAILED', NfPillTone.failed),
      BoostJobStatus.cancelled => ('CANCELLED', NfPillTone.neutral),
    };

    final kindLabel = switch (j.kind) {
      BoostJobKind.httpDownload => 'HTTP',
      BoostJobKind.httpStream => 'STREAM',
      BoostJobKind.torrentDownload => 'TORRENT',
      BoostJobKind.torrentStream => 'TORRENT STREAM',
    };

    final rateEntries = j.linkRatesMbps.entries
        .where((e) => e.key != null && (e.value ?? 0) > 0)
        .toList();

    return Container(
      padding: const EdgeInsets.all(NfSpace.lg),
      decoration: BoxDecoration(
        color: nf.surface1,
        borderRadius: NfRadius.brLg,
        border: Border.all(
          color: isRunning ? nf.mint.withValues(alpha: 0.36) : nf.borderSubtle,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: NfSpace.sm,
                  vertical: 3,
                ),
                decoration: BoxDecoration(
                  color: nf.surface2,
                  borderRadius: NfRadius.brXs,
                  border: Border.all(color: nf.borderSubtle),
                ),
                child: Text(
                  kindLabel,
                  style: NfType.chipMono(nf.textSecondary),
                ),
              ),
              const SizedBox(width: NfSpace.sm),
              NfPill(label: pillLabel, tone: pillTone, inline: true),
              const Spacer(),
              if (isRunning)
                Text(
                  '${j.downMbps.toStringAsFixed(1)} Mbps',
                  style: NfType.bodyM(nf.mint, weight: FontWeight.w600),
                ),
              if (isTorrent)
                GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: () => setState(() => _expanded = !_expanded),
                  child: Padding(
                    padding: const EdgeInsets.only(left: NfSpace.sm),
                    child: NfIcon(
                      _expanded ? NfIconData.chevronDown : NfIconData.sliders,
                      size: 18,
                      color: nf.textSecondary,
                      semanticLabel: 'Torrent options',
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: NfSpace.sm),
          Text(
            j.title,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: NfType.titleM(nf.textPrimary),
          ),
          const SizedBox(height: NfSpace.xs),
          Text(
            _subtitleForJob(j, progress),
            style: NfType.labelMono(nf.textSecondary),
          ),
          if (j.totalBytes > 0 || isRunning) ...[
            const SizedBox(height: NfSpace.sm),
            ClipRRect(
              borderRadius: NfRadius.brPill,
              child: SizedBox(
                height: 6,
                child: Stack(
                  children: [
                    Positioned.fill(child: ColoredBox(color: nf.surface2)),
                    FractionallySizedBox(
                      widthFactor: progress,
                      child: ColoredBox(
                        color: j.status == BoostJobStatus.failed
                            ? nf.coral
                            : nf.mint,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
          if (rateEntries.isNotEmpty) ...[
            const SizedBox(height: NfSpace.sm),
            Container(
              padding: const EdgeInsets.symmetric(
                horizontal: NfSpace.md,
                vertical: NfSpace.sm,
              ),
              decoration: BoxDecoration(
                color: nf.surface2,
                borderRadius: NfRadius.brSm,
                border: Border.all(color: nf.borderSubtle),
              ),
              child: Wrap(
                spacing: NfSpace.lg,
                runSpacing: NfSpace.xs,
                children: [
                  for (final entry in rateEntries)
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Container(
                          width: 6,
                          height: 6,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: entry.key!.contains('cell')
                                ? nf.sky
                                : nf.mint,
                          ),
                        ),
                        const SizedBox(width: 6),
                        Text(
                          '${_friendlyLinkName(entry.key!)}: ${(entry.value ?? 0).toStringAsFixed(1)} Mbps',
                          style: NfType.labelMono(nf.textSecondary),
                        ),
                      ],
                    ),
                ],
              ),
            ),
          ],
          const SizedBox(height: NfSpace.md),
          Wrap(
            spacing: NfSpace.sm,
            runSpacing: NfSpace.sm,
            children: [
              if (j.status == BoostJobStatus.awaitingFileSelection &&
                  widget.onPickFiles != null)
                NfButton(
                  label: 'Choose files',
                  size: NfButtonSize.small,
                  variant: NfButtonVariant.primary,
                  onPressed: widget.onPickFiles,
                ),
              if (widget.onStream != null &&
                  (j.streamUrl != null ||
                      j.publicUri != null ||
                      j.localPath != null ||
                      j.kind == BoostJobKind.httpStream))
                NfButton(
                  label: 'Watch',
                  size: NfButtonSize.small,
                  variant: NfButtonVariant.tonal,
                  leadingIcon: NfIconData.play,
                  onPressed: widget.onStream,
                ),
              if (isRunning && widget.onPause != null)
                NfButton(
                  label: 'Pause',
                  size: NfButtonSize.small,
                  variant: NfButtonVariant.tonal,
                  leadingIcon: NfIconData.pause,
                  onPressed: widget.onPause,
                ),
              if ((j.status == BoostJobStatus.paused ||
                      j.status == BoostJobStatus.failed) &&
                  widget.onResume != null)
                NfButton(
                  label: 'Resume',
                  size: NfButtonSize.small,
                  variant: NfButtonVariant.primary,
                  onPressed: widget.onResume,
                ),
              if (j.status != BoostJobStatus.cancelled &&
                  widget.onCancel != null)
                NfButton(
                  label: j.status == BoostJobStatus.completed
                      ? 'Remove'
                      : 'Cancel',
                  size: NfButtonSize.small,
                  variant: NfButtonVariant.ghost,
                  onPressed: widget.onCancel,
                ),
            ],
          ),
          if (_expanded && isTorrent) ...[
            const SizedBox(height: NfSpace.md),
            Container(
              padding: const EdgeInsets.all(NfSpace.md),
              decoration: BoxDecoration(
                color: nf.surface2,
                borderRadius: NfRadius.brMd,
                border: Border.all(color: nf.borderSubtle),
              ),
              child: Column(
                children: [
                  if (widget.onToggleCellular != null)
                    _ToggleRow(
                      label: 'Use mobile data',
                      value: j.allowCellular,
                      onChanged: widget.onToggleCellular!,
                    ),
                  if (widget.onToggleSeedOnWifi != null)
                    _ToggleRow(
                      label: 'Seed on Wi-Fi',
                      value: j.seedOnWifi,
                      onChanged: widget.onToggleSeedOnWifi!,
                    ),
                  if (widget.onToggleKeepOffline != null)
                    _ToggleRow(
                      label: 'Keep offline',
                      value: j.keepOffline,
                      onChanged: widget.onToggleKeepOffline!,
                    ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }

  String _subtitleForJob(BoostJobSnapshot j, double progress) {
    final dl = _fmtBytes(j.downloadedBytes);
    final tot = j.totalBytes > 0 ? _fmtBytes(j.totalBytes) : 'Unknown size';
    final pct = (progress * 100).round();
    final eta = j.etaSeconds != null && j.etaSeconds! > 0
        ? ' · ${_fmtEta(j.etaSeconds!)}'
        : '';
    return '$dl / $tot ($pct%)$eta';
  }

  String _friendlyLinkName(String id) {
    final lower = id.toLowerCase();
    if (lower.contains('cell')) return 'Mobile';
    if (lower.contains('eth')) return 'USB / Eth';
    if (lower.contains('bt') || lower.contains('blue')) return 'Bluetooth';
    return 'Wi-Fi';
  }

  static String _fmtBytes(int bytes) {
    if (bytes <= 0) return '0 B';
    const kb = 1024.0;
    const mb = kb * 1024.0;
    const gb = mb * 1024.0;
    if (bytes >= gb) return '${(bytes / gb).toStringAsFixed(2)} GB';
    if (bytes >= mb) return '${(bytes / mb).toStringAsFixed(1)} MB';
    if (bytes >= kb) return '${(bytes / kb).toStringAsFixed(0)} KB';
    return '$bytes B';
  }

  static String _fmtEta(int sec) {
    if (sec < 60) return '${sec}s left';
    final m = sec ~/ 60;
    final s = sec % 60;
    return '${m}m ${s}s left';
  }
}

class _ToggleRow extends StatelessWidget {
  const _ToggleRow({
    required this.label,
    required this.value,
    required this.onChanged,
  });

  final String label;
  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    final nf = context.nf;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: [
          Expanded(child: Text(label, style: NfType.bodyS(nf.textSecondary))),
          NfSwitch(value: value, onChanged: onChanged),
        ],
      ),
    );
  }
}
