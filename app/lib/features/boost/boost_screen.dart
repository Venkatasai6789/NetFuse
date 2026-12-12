import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/theme/theme.dart';
import '../../core/widgets/widgets.dart';
import '../../data/bridge/bond_api.g.dart';
import '../../data/bridge/boost_api.g.dart';
import '../dashboard/tunnel_controller.dart';
import '../errors/error_presenter_host.dart';
import 'boost_controller.dart';
import 'widgets/boost_transfer_card.dart';

/// On-Device Multi-Link Downloader & Video Streamer screen (5th tab in `NfTabBar`).
class BoostScreen extends ConsumerStatefulWidget {
  const BoostScreen({super.key, this.scrollController});

  final ScrollController? scrollController;

  @override
  ConsumerState<BoostScreen> createState() => _BoostScreenState();
}

class _BoostScreenState extends ConsumerState<BoostScreen> {
  static const MethodChannel _diagChannel = MethodChannel(
    'com.netfuse.netfuse/platform_diagnostics',
  );

  final _urlCtrl = TextEditingController();
  final _refererCtrl = TextEditingController();
  final _cookieCtrl = TextEditingController();
  final _uaCtrl = TextEditingController();

  bool _showHeaders = false;
  Uint8List? _pickedTorrentBytes;
  String? _pickedTorrentName;
  String? _urlError;
  final Set<String> _pendingAutoStreamJobIds = <String>{};
  final Set<String> _pendingPickerJobIds = <String>{};

  @override
  void dispose() {
    _urlCtrl.dispose();
    _refererCtrl.dispose();
    _cookieCtrl.dispose();
    _uaCtrl.dispose();
    super.dispose();
  }

  Future<void> _pickTorrentFile() async {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) {
      ref
          .read(toastProvider.notifier)
          .show('Paste a magnet link or .torrent URL');
      return;
    }
    try {
      final res = await _diagChannel.invokeMapMethod<String, dynamic>(
        'pickTorrentFile',
      );
      if (res == null) return;
      final bytes = res['bytes'];
      final name = res['name'] as String?;
      if (bytes is Uint8List && bytes.isNotEmpty) {
        setState(() {
          _pickedTorrentBytes = bytes;
          _pickedTorrentName = name ?? 'selected.torrent';
          _urlCtrl.text = _pickedTorrentName!;
          _urlError = null;
        });
      }
    } catch (_) {
      ref.read(toastProvider.notifier).show('Could not read torrent file');
    }
  }

  Future<void> _startTransfer({required bool streamMode}) async {
    final raw = _urlCtrl.text.trim();
    final isTorrentBytes = _pickedTorrentBytes != null;
    final isMagnetOrTorrentUrl =
        raw.toLowerCase().startsWith('magnet:') ||
        raw.toLowerCase().endsWith('.torrent');
    final isHttp =
        raw.toLowerCase().startsWith('http://') ||
        raw.toLowerCase().startsWith('https://');

    if (!isTorrentBytes && !isMagnetOrTorrentUrl && !isHttp) {
      setState(
        () => _urlError =
            'Enter an http/https URL, magnet link, or .torrent file',
      );
      return;
    }
    setState(() => _urlError = null);

    // 1. Mode exclusivity confirmation if VPS / VPN is currently active
    final tunnelSnap = ref.read(tunnelControllerProvider).snapshot;
    final vpnActive =
        tunnelSnap.phase != TunnelPhase.idle &&
        tunnelSnap.phase != TunnelPhase.failed;
    if (vpnActive) {
      final ok = await NfBottomSheet.show<bool>(
        context,
        child: NfBottomSheet(
          title: 'Switch to On-Device Boost?',
          message: 'VPS / VPN mode is currently connected for external apps. Starting an on-device download or stream will disconnect the VPN.',
          primaryLabel: 'Disconnect VPN & start',
          onPrimary: () => Navigator.of(context, rootNavigator: true).pop(true),
          secondaryLabel: 'Cancel',
          onSecondary: () =>
              Navigator.of(context, rootNavigator: true).pop(false),
        ),
      );
      if (ok != true || !mounted) return;
    }

    // 2. Cellular Backup-only opt-in prompt
    var allowCellular = hasAggregateCellular(tunnelSnap);
    if (!allowCellular && hasBackupOnlyCellular(tunnelSnap)) {
      final cellChoice = await NfBottomSheet.show<bool>(
        context,
        child: NfBottomSheet(
          title: 'Use mobile data for this transfer?',
          message: 'Mobile data is set to Backup only. Combining Wi-Fi and mobile data speeds up this transfer while respecting your daily budget.',
          primaryLabel: 'Use Wi-Fi + Mobile',
          onPrimary: () => Navigator.of(context, rootNavigator: true).pop(true),
          secondaryLabel: 'Wi-Fi only',
          onSecondary: () =>
              Navigator.of(context, rootNavigator: true).pop(false),
        ),
      );
      if (cellChoice == null || !mounted) return;
      allowCellular = cellChoice;
    }

    final ctrl = ref.read(boostControllerProvider.notifier);
    if (isTorrentBytes || isMagnetOrTorrentUrl) {
      final job = await ctrl.startTorrent(
        magnetOrPath: isTorrentBytes ? '' : raw,
        torrentBytes: _pickedTorrentBytes,
        fileName: _pickedTorrentName,
        allowCellular: allowCellular,
        streamMode: streamMode,
      );
      _clearComposer();
      if (!mounted) return;
      if (job.status == BoostJobStatus.awaitingFileSelection) {
        await _openTorrentFilePicker(job);
      } else if (streamMode && job.streamUrl != null) {
        await _watchJob(job);
      } else {
        _pendingPickerJobIds.add(job.id);
        if (streamMode) {
          _pendingAutoStreamJobIds.add(job.id);
        }
      }
    } else {
      final headers = <String?, String?>{
        if (_refererCtrl.text.trim().isNotEmpty)
          'Referer': _refererCtrl.text.trim(),
        if (_cookieCtrl.text.trim().isNotEmpty)
          'Cookie': _cookieCtrl.text.trim(),
        if (_uaCtrl.text.trim().isNotEmpty) 'User-Agent': _uaCtrl.text.trim(),
      };
      await ctrl.startHttp(
        url: raw,
        headers: headers,
        allowCellular: allowCellular,
        streamMode: streamMode,
      );
      _clearComposer();
      if (streamMode && mounted) {
        unawaited(context.push('/boost/player'));
      }
    }
  }

  void _clearComposer() {
    setState(() {
      _urlCtrl.clear();
      _pickedTorrentBytes = null;
      _pickedTorrentName = null;
      _urlError = null;
    });
  }

  Future<void> _openTorrentFilePicker(BoostJobSnapshot job) async {
    final files = job.files.whereType<TorrentFileEntry>().toList();
    if (files.isEmpty) return;
    final selected = <int>{
      for (final f in files)
        if (f.selected) f.index,
    };
    if (selected.isEmpty) {
      selected.add(files.first.index);
    }
    var streamOnSelect = job.kind == BoostJobKind.torrentStream;

    final confirmed = await NfBottomSheet.show<bool>(
      context,
      child: StatefulBuilder(
        builder: (ctx, setSheetState) {
          final nf = ctx.nf;
          return NfBottomSheet(
            title: 'Select torrent files',
            message: job.title,
            body: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                ConstrainedBox(
                  constraints: const BoxConstraints(maxHeight: 240),
                  child: SingleChildScrollView(
                    child: Column(
                      children: [
                        for (final f in files)
                          Padding(
                            padding: const EdgeInsets.only(bottom: NfSpace.xs),
                            child: GestureDetector(
                              onTap: () => setSheetState(() {
                                if (selected.contains(f.index)) {
                                  selected.remove(f.index);
                                } else {
                                  selected.add(f.index);
                                }
                              }),
                              child: Container(
                                padding: const EdgeInsets.all(NfSpace.md),
                                decoration: BoxDecoration(
                                  color: selected.contains(f.index)
                                      ? nf.primaryContainer
                                      : nf.surface2,
                                  borderRadius: NfRadius.brMd,
                                  border: Border.all(
                                    color: selected.contains(f.index)
                                        ? nf.primary
                                        : nf.borderSubtle,
                                  ),
                                ),
                                child: Row(
                                  children: [
                                    NfIcon(
                                      selected.contains(f.index)
                                          ? NfIconData.check
                                          : (f.isVideo
                                                ? NfIconData.play
                                                : NfIconData.folder),
                                      size: 18,
                                      color: selected.contains(f.index)
                                          ? nf.primary
                                          : nf.textSecondary,
                                    ),
                                    const SizedBox(width: NfSpace.sm),
                                    Expanded(
                                      child: Text(
                                        f.path,
                                        maxLines: 2,
                                        overflow: TextOverflow.ellipsis,
                                        style: NfType.bodyS(nf.textPrimary),
                                      ),
                                    ),
                                    const SizedBox(width: NfSpace.sm),
                                    Text(
                                      _fmtMb(f.sizeBytes),
                                      style: NfType.labelMono(nf.textSecondary),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: NfSpace.sm),
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        'Stream immediately while downloading',
                        style: NfType.bodyS(nf.textSecondary),
                      ),
                    ),
                    NfSwitch(
                      value: streamOnSelect,
                      onChanged: (v) => setSheetState(() => streamOnSelect = v),
                    ),
                  ],
                ),
              ],
            ),
            primaryLabel: streamOnSelect
                ? 'Stream selected'
                : 'Download selected',
            onPrimary: selected.isEmpty
                ? null
                : () => Navigator.of(ctx, rootNavigator: true).pop(true),
            secondaryLabel: 'Cancel',
            onSecondary: () =>
                Navigator.of(ctx, rootNavigator: true).pop(false),
          );
        },
      ),
    );

    if (confirmed == true && mounted) {
      final ctrl = ref.read(boostControllerProvider.notifier);
      await ctrl.selectTorrentFiles(
        job.id,
        selected.toList(),
        startStream: streamOnSelect,
      );
      if (streamOnSelect && mounted) {
        final updated = ref
            .read(boostControllerProvider)
            .jobs
            .firstWhere((j) => j.id == job.id, orElse: () => job);
        final readyUrl = updated.streamUrl;
        if (readyUrl != null) {
          await _watchJob(updated);
        } else {
          _pendingAutoStreamJobIds.add(job.id);
        }
      }
    }
  }

  Future<void> _watchJob(BoostJobSnapshot job) async {
    final ctrl = ref.read(boostControllerProvider.notifier);
    final url =
        job.streamUrl ?? job.publicUri ?? job.localPath ?? job.sourceUrl;
    await ctrl.playSource(
      sourceUrl: url,
      title: job.title,
      allowCellular: job.allowCellular,
      jobId: job.id,
    );
    if (mounted) unawaited(context.push('/boost/player'));
  }

  @override
  Widget build(BuildContext context) {
    final nf = context.nf;
    final state = ref.watch(boostControllerProvider);
    ref.watch(tunnelControllerProvider);
    final ctrl = ref.read(boostControllerProvider.notifier);
    final bottomPad =
        NfSpace.scrollBottomClearance +
        NfSpace.s32 +
        MediaQuery.paddingOf(context).bottom;

    ref.listen<BoostUiState>(boostControllerProvider, (prev, next) {
      final share = next.pendingShare;
      if (share != null && share != prev?.pendingShare) {
        setState(() {
          _pickedTorrentBytes = share.torrentBytes;
          _pickedTorrentName = share.fileName;
          _urlCtrl.text = share.fileName ?? share.uriOrText;
        });
        ctrl.clearPendingShare();
      }
      for (final job in next.jobs) {
        if (job.status == BoostJobStatus.failed ||
            job.status == BoostJobStatus.cancelled) {
          _pendingPickerJobIds.remove(job.id);
          _pendingAutoStreamJobIds.remove(job.id);
          continue;
        }
        if (_pendingPickerJobIds.contains(job.id) &&
            job.status == BoostJobStatus.awaitingFileSelection) {
          _pendingPickerJobIds.remove(job.id);
          unawaited(_openTorrentFilePicker(job));
          continue;
        }
        if (_pendingAutoStreamJobIds.contains(job.id) &&
            job.streamUrl != null &&
            (job.status == BoostJobStatus.running ||
                job.status == BoostJobStatus.completed)) {
          _pendingPickerJobIds.remove(job.id);
          _pendingAutoStreamJobIds.remove(job.id);
          unawaited(_watchJob(job));
        }
      }
    });

    final jobs = state.filteredJobs;

    return DecoratedBox(
      decoration: nf.canvasDecoration,
      child: Scaffold(
        backgroundColor: NfColors.transparent,
        body: SafeArea(
          bottom: false,
          child: SingleChildScrollView(
            controller: widget.scrollController,
            padding: EdgeInsets.fromLTRB(
              NfSpace.screenPad,
              NfSpace.md,
              NfSpace.screenPad,
              bottomPad,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('Boost', style: NfType.titleL(nf.textPrimary)),
                          const SizedBox(height: 2),
                          Text(
                            'On-device downloader & video player · No VPS',
                            style: NfType.bodyS(nf.textSecondary),
                          ),
                        ],
                      ),
                    ),
                    NfPill(
                      label: state.mode == AppMode.onDeviceBoost
                          ? 'ON-DEVICE'
                          : 'VPS / VPN',
                      tone: state.mode == AppMode.onDeviceBoost
                          ? NfPillTone.bonded
                          : NfPillTone.info,
                      onTap: () => context.go('/home'),
                    ),
                  ],
                ),
                const SizedBox(height: NfSpace.lg),

                // Input & Launch Card
                Container(
                  padding: const EdgeInsets.all(NfSpace.lg),
                  decoration: BoxDecoration(
                    color: nf.surface1,
                    borderRadius: NfRadius.brXl,
                    border: Border.all(color: nf.borderDefault),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      NfTextField(
                        controller: _urlCtrl,
                        label: 'File URL, video stream (.m3u8/.mp4), or magnet',
                        hint: 'https://… or magnet:?xt=urn:btih:…',
                        errorText: _urlError,
                        onChanged: (_) {
                          if (_pickedTorrentBytes != null ||
                              _urlError != null) {
                            setState(() {
                              _pickedTorrentBytes = null;
                              _pickedTorrentName = null;
                              _urlError = null;
                            });
                          }
                        },
                      ),
                      const SizedBox(height: NfSpace.sm),
                      Row(
                        children: [
                          Expanded(
                            child: NfButton(
                              label: _pickedTorrentName ?? 'Pick .torrent file',
                              size: NfButtonSize.small,
                              variant: NfButtonVariant.tonal,
                              leadingIcon: NfIconData.folder,
                              onPressed: _pickTorrentFile,
                            ),
                          ),
                          const SizedBox(width: NfSpace.sm),
                          NfButton(
                            label: _showHeaders ? 'Hide headers' : 'Headers',
                            size: NfButtonSize.small,
                            variant: NfButtonVariant.ghost,
                            onPressed: () =>
                                setState(() => _showHeaders = !_showHeaders),
                          ),
                        ],
                      ),
                      if (_showHeaders) ...[
                        const SizedBox(height: NfSpace.md),
                        NfTextField(
                          controller: _refererCtrl,
                          label: 'Referer (optional)',
                          hint: 'https://example.com/',
                        ),
                        const SizedBox(height: NfSpace.sm),
                        NfTextField(
                          controller: _cookieCtrl,
                          label: 'Cookie (optional)',
                          hint: 'session=…',
                        ),
                        const SizedBox(height: NfSpace.sm),
                        NfTextField(
                          controller: _uaCtrl,
                          label: 'User-Agent (optional)',
                          hint: 'Mozilla/5.0 …',
                        ),
                      ],
                      const SizedBox(height: NfSpace.md),
                      Row(
                        children: [
                          Expanded(
                            child: NfButton(
                              label: 'Download',
                              variant: NfButtonVariant.primary,
                              leadingIcon: NfIconData.download,
                              expand: true,
                              onPressed: () =>
                                  unawaited(_startTransfer(streamMode: false)),
                            ),
                          ),
                          const SizedBox(width: NfSpace.sm),
                          Expanded(
                            child: NfButton(
                              label: 'Stream',
                              variant: NfButtonVariant.tonal,
                              leadingIcon: NfIconData.play,
                              expand: true,
                              onPressed: () =>
                                  unawaited(_startTransfer(streamMode: true)),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: NfSpace.lg),

                // Queue Filter
                NfSegmented<BoostFilter>(
                  selected: state.filter,
                  onChanged: ctrl.setFilter,
                  options: const [
                    NfSegmentOption(value: BoostFilter.all, label: 'All'),
                    NfSegmentOption(value: BoostFilter.active, label: 'Active'),
                    NfSegmentOption(value: BoostFilter.videos, label: 'Videos'),
                    NfSegmentOption(value: BoostFilter.files, label: 'Files'),
                  ],
                ),
                const SizedBox(height: NfSpace.md),

                if (jobs.isEmpty)
                  Container(
                    padding: const EdgeInsets.all(NfSpace.xxl),
                    decoration: BoxDecoration(
                      color: nf.surface1,
                      borderRadius: NfRadius.brXl,
                      border: Border.all(color: nf.borderSubtle),
                    ),
                    child: Column(
                      children: [
                        NfIcon(NfIconData.boost, size: 32, color: nf.mint),
                        const SizedBox(height: NfSpace.md),
                        Text(
                          'Ready to combine connections',
                          style: NfType.titleM(nf.textPrimary),
                          textAlign: TextAlign.center,
                        ),
                        const SizedBox(height: NfSpace.xs),
                        Text(
                          'Paste any download link, video stream, or magnet above. Wi-Fi and mobile data work together directly on your device—no VPS required.',
                          style: NfType.bodyS(nf.textSecondary),
                          textAlign: TextAlign.center,
                        ),
                      ],
                    ),
                  )
                else
                  Column(
                    children: [
                      for (final j in jobs) ...[
                        BoostTransferCard(
                          job: j,
                          onPause: () => unawaited(ctrl.pauseJob(j.id)),
                          onResume: () => unawaited(ctrl.resumeJob(j.id)),
                          onCancel: () => unawaited(
                            ctrl.cancelJob(
                              j.id,
                              deleteFiles:
                                  j.status == BoostJobStatus.completed ||
                                  j.status == BoostJobStatus.cancelled,
                            ),
                          ),
                          onStream: () => unawaited(_watchJob(j)),
                          onPickFiles: () =>
                              unawaited(_openTorrentFilePicker(j)),
                          onToggleCellular: (v) =>
                              unawaited(ctrl.setJobAllowCellular(j.id, v)),
                          onToggleSeedOnWifi: (v) =>
                              unawaited(ctrl.setSeedOnWifi(j.id, v)),
                          onToggleKeepOffline: (v) =>
                              unawaited(ctrl.setKeepOffline(j.id, v)),
                        ),
                        const SizedBox(height: NfSpace.md),
                      ],
                    ],
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  static String _fmtMb(int bytes) {
    final mb = bytes / (1024.0 * 1024.0);
    if (mb >= 1024) return '${(mb / 1024.0).toStringAsFixed(2)} GB';
    if (mb >= 1) return '${mb.toStringAsFixed(1)} MB';
    return '${(bytes / 1024.0).toStringAsFixed(0)} KB';
  }
}
