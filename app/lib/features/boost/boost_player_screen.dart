import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/theme/theme.dart';
import '../../core/widgets/widgets.dart';
import '../../data/bridge/bridge_providers.dart';
import 'boost_controller.dart';

/// Full-featured Media3 video player with NetFuse `Obsidian & Frost` controls,
/// quality/audio track selection, PiP trigger, and multi-link buffer status pill.
class BoostPlayerScreen extends ConsumerStatefulWidget {
  const BoostPlayerScreen({super.key, this.initialTitle});

  final String? initialTitle;

  @override
  ConsumerState<BoostPlayerScreen> createState() => _BoostPlayerScreenState();
}

class _BoostPlayerScreenState extends ConsumerState<BoostPlayerScreen> {
  bool _fullscreen = false;
  bool _showOverlay = true;
  double? _scrubMs;

  @override
  void dispose() {
    if (_fullscreen) {
      unawaited(SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge));
      unawaited(
        SystemChrome.setPreferredOrientations(DeviceOrientation.values),
      );
    }
    super.dispose();
  }

  void _toggleFullscreen() {
    setState(() => _fullscreen = !_fullscreen);
    if (_fullscreen) {
      unawaited(
        SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky),
      );
      unawaited(
        SystemChrome.setPreferredOrientations(const [
          DeviceOrientation.landscapeLeft,
          DeviceOrientation.landscapeRight,
        ]),
      );
    } else {
      unawaited(SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge));
      unawaited(
        SystemChrome.setPreferredOrientations(DeviceOrientation.values),
      );
    }
  }

  void _openTrackSheet({
    required BuildContext context,
    required String title,
    required List<String> tracks,
    required int selected,
    required ValueChanged<int> onPick,
  }) {
    final nf = context.nf;
    unawaited(
      NfBottomSheet.show<void>(
        context,
        child: NfBottomSheet(
          title: title,
          body: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (var i = 0; i < tracks.length; i++)
                Padding(
                  padding: const EdgeInsets.only(bottom: NfSpace.xs),
                  child: NfButton(
                    label: i == selected ? '${tracks[i]} · Active' : tracks[i],
                    variant: i == selected
                        ? NfButtonVariant.tonal
                        : NfButtonVariant.ghost,
                    expand: true,
                    onPressed: () {
                      Navigator.of(context, rootNavigator: true).pop();
                      onPick(i);
                    },
                  ),
                ),
              if (tracks.isEmpty)
                Text(
                  'Only one track available',
                  style: NfType.bodyS(nf.textSecondary),
                ),
            ],
          ),
          primaryLabel: 'Close',
          onPrimary: () => Navigator.of(context, rootNavigator: true).pop(),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final nf = context.nf;
    final state = ref.watch(boostControllerProvider);
    final player = state.playerState;
    final ctrl = ref.read(boostControllerProvider.notifier);

    final title = (player?.title.isNotEmpty ?? false)
        ? player!.title
        : (widget.initialTitle ?? 'Video Stream');
    final durationMs = (player?.durationMs ?? 0).clamp(0, 1 << 31);
    final posMs = (_scrubMs?.round() ?? player?.positionMs ?? 0).clamp(
      0,
      durationMs > 0 ? durationMs : 1,
    );
    final bufferedSec = ((player?.bufferedMs ?? 0) / 1000.0).round();
    final audioTracks =
        player?.audioTracks.whereType<String>().toList() ?? const <String>[];
    final qualityTracks =
        player?.qualityTracks.whereType<String>().toList() ?? const <String>[];
    final isAndroid = ref.watch(appFlavorProvider) == 'device' &&
        !kIsWeb &&
        defaultTargetPlatform == TargetPlatform.android;

    return Scaffold(
      backgroundColor: NfColors.pureInk,
      body: SafeArea(
        top: !_fullscreen,
        bottom: !_fullscreen,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: () => setState(() => _showOverlay = !_showOverlay),
          child: Stack(
            children: [
              Center(
                child: AspectRatio(
                  aspectRatio:
                      (player != null && player.width > 0 && player.height > 0)
                      ? player.width / player.height
                      : 16 / 9,
                  child: isAndroid
                      ? const AndroidView(viewType: 'netfuse/boost_player')
                      : Container(
                          color: nf.surface1,
                          alignment: Alignment.bottomLeft,
                          padding: const EdgeInsets.all(NfSpace.md),
                          child: Text(
                            'Media3 video surface',
                            style: NfType.labelMono(nf.textSecondary),
                          ),
                        ),
                ),
              ),
              if (_showOverlay) ...[
                Positioned(
                  top: 0,
                  left: 0,
                  right: 0,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: NfSpace.md,
                      vertical: NfSpace.sm,
                    ),
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [
                          NfColors.pureInk.withValues(alpha: 0.85),
                          NfColors.transparent,
                        ],
                      ),
                    ),
                    child: Row(
                      children: [
                        NfIconButton(
                          icon: NfIconData.back,
                          semanticLabel: 'Back',
                          onPressed: () {
                            if (context.canPop()) context.pop();
                          },
                        ),
                        const SizedBox(width: NfSpace.sm),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                title,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: NfType.titleM(NfColors.pureWhite),
                              ),
                              const SizedBox(height: 2),
                              NfPill(
                                label:
                                    'Buffer ${bufferedSec}s · ${player?.activeLinksLabel ?? 'Wi-Fi'}',
                                tone: NfPillTone.bonded,
                                inline: true,
                              ),
                            ],
                          ),
                        ),
                        NfIconButton(
                          icon: NfIconData.pip,
                          semanticLabel: 'Picture in picture',
                          onPressed: () => unawaited(ctrl.enterPip()),
                        ),
                        const SizedBox(width: NfSpace.xs),
                        NfIconButton(
                          icon: NfIconData.fullscreen,
                          semanticLabel: 'Toggle fullscreen',
                          onPressed: _toggleFullscreen,
                        ),
                      ],
                    ),
                  ),
                ),
                Center(
                  child: GestureDetector(
                    onTap: () {
                      if (player?.playing == true) {
                        unawaited(ctrl.pausePlayer());
                      } else {
                        unawaited(ctrl.resumePlayer());
                      }
                    },
                    child: Container(
                      width: 64,
                      height: 64,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: NfColors.pureInk.withValues(alpha: 0.72),
                        border: Border.all(
                          color: nf.mint.withValues(alpha: 0.65),
                        ),
                      ),
                      alignment: Alignment.center,
                      child: NfIcon(
                        player?.playing == true
                            ? NfIconData.pause
                            : NfIconData.play,
                        size: 28,
                        color: NfColors.pureWhite,
                      ),
                    ),
                  ),
                ),
                Positioned(
                  left: 0,
                  right: 0,
                  bottom: 0,
                  child: Container(
                    padding: const EdgeInsets.fromLTRB(
                      NfSpace.lg,
                      NfSpace.xl,
                      NfSpace.lg,
                      NfSpace.lg,
                    ),
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.bottomCenter,
                        end: Alignment.topCenter,
                        colors: [
                          NfColors.pureInk.withValues(alpha: 0.90),
                          NfColors.transparent,
                        ],
                      ),
                    ),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Row(
                          children: [
                            Text(
                              _fmtClock(posMs),
                              style: NfType.labelMono(NfColors.pureWhite),
                            ),
                            const SizedBox(width: NfSpace.sm),
                            Expanded(
                              child: _BoostSeekBar(
                                fraction: durationMs > 0
                                    ? (posMs / durationMs).clamp(0.0, 1.0)
                                    : 0.0,
                                onChanged: (v) {
                                  if (durationMs > 0) {
                                    setState(() => _scrubMs = v * durationMs);
                                  }
                                },
                                onChangeEnd: (v) {
                                  if (durationMs > 0) {
                                    final target = (v * durationMs).round();
                                    setState(() => _scrubMs = null);
                                    unawaited(ctrl.seekPlayerTo(target));
                                  }
                                },
                              ),
                            ),
                            const SizedBox(width: NfSpace.sm),
                            Text(
                              _fmtClock(durationMs),
                              style: NfType.labelMono(nf.textSecondary),
                            ),
                          ],
                        ),
                        const SizedBox(height: NfSpace.sm),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.end,
                          children: [
                            NfButton(
                              label: 'Quality',
                              size: NfButtonSize.small,
                              variant: NfButtonVariant.tonal,
                              onPressed: () => _openTrackSheet(
                                context: context,
                                title: 'Video quality',
                                tracks: qualityTracks,
                                selected: player?.selectedQualityTrack ?? 0,
                                onPick: (i) =>
                                    unawaited(ctrl.setQualityTrack(i)),
                              ),
                            ),
                            const SizedBox(width: NfSpace.sm),
                            NfButton(
                              label: 'Audio',
                              size: NfButtonSize.small,
                              variant: NfButtonVariant.tonal,
                              onPressed: () => _openTrackSheet(
                                context: context,
                                title: 'Audio track',
                                tracks: audioTracks,
                                selected: player?.selectedAudioTrack ?? 0,
                                onPick: (i) => unawaited(ctrl.setAudioTrack(i)),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  static String _fmtClock(int ms) {
    final totalSec = (ms / 1000).floor().clamp(0, 86400);
    final h = totalSec ~/ 3600;
    final m = (totalSec % 3600) ~/ 60;
    final s = totalSec % 60;
    if (h > 0) {
      return '$h:${m.toString().padLeft(2, '0')}:${s.toString().padLeft(2, '0')}';
    }
    return '${m.toString().padLeft(2, '0')}:${s.toString().padLeft(2, '0')}';
  }
}

class _BoostSeekBar extends StatelessWidget {
  const _BoostSeekBar({
    required this.fraction,
    required this.onChanged,
    required this.onChangeEnd,
  });

  final double fraction;
  final ValueChanged<double> onChanged;
  final ValueChanged<double> onChangeEnd;

  @override
  Widget build(BuildContext context) {
    final nf = context.nf;
    return LayoutBuilder(
      builder: (context, constraints) {
        final w = constraints.maxWidth.clamp(1.0, double.infinity);
        double pctFor(double dx) => (dx / w).clamp(0.0, 1.0);
        return GestureDetector(
          behavior: HitTestBehavior.opaque,
          onHorizontalDragUpdate: (d) => onChanged(pctFor(d.localPosition.dx)),
          onHorizontalDragEnd: (d) => onChangeEnd(pctFor(d.localPosition.dx)),
          onTapDown: (d) => onChangeEnd(pctFor(d.localPosition.dx)),
          child: SizedBox(
            height: 28,
            child: Center(
              child: ClipRRect(
                borderRadius: NfRadius.brPill,
                child: SizedBox(
                  height: 5,
                  width: double.infinity,
                  child: Stack(
                    children: [
                      Positioned.fill(child: ColoredBox(color: nf.surface2)),
                      FractionallySizedBox(
                        widthFactor: fraction.clamp(0.0, 1.0),
                        child: ColoredBox(color: nf.mint),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}
