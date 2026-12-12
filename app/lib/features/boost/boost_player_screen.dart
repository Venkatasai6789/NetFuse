import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/theme/theme.dart';
import '../../core/widgets/widgets.dart';
import '../../data/bridge/boost_api.g.dart';
import '../../data/bridge/bridge_providers.dart';
import 'boost_controller.dart';

/// Landscape-first Media3 video player with NetFuse `Obsidian & Frost` controls,
/// buffered timeline scrubber, double-tap ±10s skip, lock mode, PiP, and
/// multi-link buffer telemetry.
class BoostPlayerScreen extends ConsumerStatefulWidget {
  const BoostPlayerScreen({super.key, this.initialTitle});

  final String? initialTitle;

  @override
  ConsumerState<BoostPlayerScreen> createState() => _BoostPlayerScreenState();
}

class _BoostPlayerScreenState extends ConsumerState<BoostPlayerScreen> {
  bool _isLandscape = true;
  bool _showOverlay = true;
  bool _controlsLocked = false;
  double? _scrubMs;
  int? _seekFeedbackDeltaSec;
  Offset? _lastDoubleTapLocal;
  Timer? _autoHideTimer;
  Timer? _seekFeedbackTimer;

  @override
  void initState() {
    super.initState();
    _applyOrientation(landscape: true);
  }

  @override
  void dispose() {
    _autoHideTimer?.cancel();
    _seekFeedbackTimer?.cancel();
    unawaited(SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge));
    unawaited(SystemChrome.setPreferredOrientations(DeviceOrientation.values));
    super.dispose();
  }

  void _applyOrientation({required bool landscape}) {
    if (landscape) {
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
        SystemChrome.setPreferredOrientations(const [
          DeviceOrientation.portraitUp,
        ]),
      );
    }
  }

  void _toggleOrientation() {
    unawaited(NfHaptics.detent());
    setState(() => _isLandscape = !_isLandscape);
    _applyOrientation(landscape: _isLandscape);
    _scheduleAutoHide();
  }

  void _scheduleAutoHide() {
    _autoHideTimer?.cancel();
    if (!_showOverlay || _controlsLocked || _scrubMs != null) return;
    final playing =
        ref.read(boostControllerProvider).playerState?.playing ?? false;
    if (!playing) return;
    _autoHideTimer = Timer(NfTiming.toastShort, () {
      if (mounted && _scrubMs == null) {
        setState(() => _showOverlay = false);
      }
    });
  }

  void _skipBy(
    int deltaMs,
    int currentPosMs,
    int durationMs,
    BoostController ctrl,
  ) {
    if (durationMs <= 0) return;
    unawaited(NfHaptics.detent());
    final target = (currentPosMs + deltaMs).clamp(0, durationMs);
    unawaited(ctrl.seekPlayerTo(target));
    _seekFeedbackTimer?.cancel();
    setState(() {
      _seekFeedbackDeltaSec = (deltaMs / 1000).round();
    });
    _seekFeedbackTimer = Timer(NfTiming.scrubReleaseHold, () {
      if (mounted) {
        setState(() => _seekFeedbackDeltaSec = null);
      }
    });
    _scheduleAutoHide();
  }

  void _openTrackSheet({
    required BuildContext context,
    required String title,
    required List<String> tracks,
    required int selected,
    required ValueChanged<int> onPick,
  }) {
    _autoHideTimer?.cancel();
    final nf = context.nf;
    final maxListHeight = (MediaQuery.sizeOf(context).height * 0.44).clamp(
      140.0,
      280.0,
    );
    unawaited(
      NfBottomSheet.show<void>(
        context,
        child: NfBottomSheet(
          title: title,
          body: tracks.isEmpty
              ? Text(
                  'Only one track available',
                  style: NfType.bodyS(nf.textSecondary),
                )
              : ConstrainedBox(
                  constraints: BoxConstraints(maxHeight: maxListHeight),
                  child: SingleChildScrollView(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        for (var i = 0; i < tracks.length; i++)
                          Padding(
                            padding: const EdgeInsets.only(bottom: NfSpace.xs),
                            child: NfButton(
                              label: i == selected
                                  ? '${tracks[i]} · Active'
                                  : tracks[i],
                              leadingIcon: i == selected
                                  ? NfIconData.check
                                  : null,
                              variant: i == selected
                                  ? NfButtonVariant.tonal
                                  : NfButtonVariant.ghost,
                              expand: true,
                              onPressed: () {
                                Navigator.of(
                                  context,
                                  rootNavigator: true,
                                ).pop();
                                onPick(i);
                              },
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
          primaryLabel: 'Close',
          onPrimary: () => Navigator.of(context, rootNavigator: true).pop(),
        ),
      ).whenComplete(() {
        if (mounted) _scheduleAutoHide();
      }),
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
    final bufferedMs = (player?.bufferedMs ?? 0).clamp(0, 1 << 31);
    final bufferedSec = (bufferedMs / 1000.0).round();
    final audioTracks =
        player?.audioTracks.whereType<String>().toList() ?? const <String>[];
    final qualityTracks =
        player?.qualityTracks.whereType<String>().toList() ?? const <String>[];
    final isAndroid =
        ref.watch(appFlavorProvider) == 'device' &&
        !kIsWeb &&
        defaultTargetPlatform == TargetPlatform.android;
    final inPip = player?.inPip ?? false;
    final isPlaying = player?.playing ?? false;
    final isBuffering = player?.buffering ?? false;

    BoostJobSnapshot? activeJob;
    if (player?.jobId != null) {
      for (final j in state.jobs) {
        if (j.id == player!.jobId) {
          activeJob = j;
          break;
        }
      }
    }

    final videoAspect =
        (player != null && player.width > 0 && player.height > 0)
        ? player.width / player.height
        : 16 / 9;
    final resolutionTag = _resolutionLabel(
      player?.width ?? 0,
      player?.height ?? 0,
    );

    return Scaffold(
      backgroundColor: NfColors.pureInk,
      body: LayoutBuilder(
        builder: (context, constraints) {
          return Stack(
            fit: StackFit.expand,
            children: [
              // 1. Video Surface + Stage Tap/Double-Tap Gesture Layer
              Positioned.fill(
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: () {
                    setState(() => _showOverlay = !_showOverlay);
                    _scheduleAutoHide();
                  },
                  onDoubleTapDown: (d) => _lastDoubleTapLocal = d.localPosition,
                  onDoubleTap: () {
                    if (_controlsLocked || inPip) return;
                    final tapX =
                        _lastDoubleTapLocal?.dx ?? constraints.maxWidth / 2;
                    final width = constraints.maxWidth.clamp(
                      1.0,
                      double.infinity,
                    );
                    if (tapX < width * 0.38 && durationMs > 0) {
                      _skipBy(-10000, posMs, durationMs, ctrl);
                    } else if (tapX > width * 0.62 && durationMs > 0) {
                      _skipBy(10000, posMs, durationMs, ctrl);
                    } else {
                      unawaited(NfHaptics.detent());
                      if (isPlaying) {
                        unawaited(ctrl.pausePlayer());
                      } else {
                        unawaited(ctrl.resumePlayer());
                      }
                    }
                  },
                  child: Center(
                    child: AspectRatio(
                      aspectRatio: videoAspect,
                      child: isAndroid
                          ? const AndroidView(viewType: 'netfuse/boost_player')
                          : _CinemaStageBackdrop(
                              mint: nf.mint,
                              surface1: nf.surface1,
                              borderSubtle: nf.borderSubtle,
                            ),
                    ),
                  ),
                ),
              ),

              // 2. Double-tap seek feedback indicator
              if (_seekFeedbackDeltaSec != null && !inPip)
                Align(
                  alignment: _seekFeedbackDeltaSec! < 0
                      ? Alignment.centerLeft
                      : Alignment.centerRight,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: NfSpace.s48,
                    ),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: NfSpace.lg,
                        vertical: NfSpace.md,
                      ),
                      decoration: BoxDecoration(
                        color: NfColors.pureInk.withValues(alpha: 0.76),
                        borderRadius: NfRadius.brPill,
                        border: Border.all(
                          color: nf.mint.withValues(alpha: 0.55),
                        ),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          NfIcon(
                            _seekFeedbackDeltaSec! < 0
                                ? NfIconData.replay10
                                : NfIconData.forward10,
                            size: 20,
                            color: nf.mint,
                          ),
                          const SizedBox(width: NfSpace.xs),
                          Text(
                            _seekFeedbackDeltaSec! < 0 ? '-10s' : '+10s',
                            style: NfType.labelMono(NfColors.pureWhite),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),

              // 3. Playback Error Card
              if (player?.errorCode != null && !inPip)
                Center(
                  child: Padding(
                    padding: const EdgeInsets.all(NfSpace.xl),
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 420),
                      child: Container(
                        padding: const EdgeInsets.all(NfSpace.xl),
                        decoration: BoxDecoration(
                          color: NfColors.pureInk.withValues(alpha: 0.90),
                          borderRadius: NfRadius.brLg,
                          border: Border.all(
                            color: nf.coral.withValues(alpha: 0.55),
                          ),
                        ),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            NfIcon(
                              NfIconData.warning,
                              size: 28,
                              color: nf.coral,
                            ),
                            const SizedBox(height: NfSpace.sm),
                            Text(
                              'Playback paused · ${player!.errorCode}',
                              textAlign: TextAlign.center,
                              style: NfType.titleM(NfColors.pureWhite),
                            ),
                            const SizedBox(height: NfSpace.xs),
                            Text(
                              'Check your connection or retry the stream.',
                              textAlign: TextAlign.center,
                              style: NfType.bodyS(
                                NfColors.pureWhite.withValues(alpha: 0.72),
                              ),
                            ),
                            const SizedBox(height: NfSpace.lg),
                            Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                NfButton(
                                  label: 'Back',
                                  size: NfButtonSize.small,
                                  variant: NfButtonVariant.ghost,
                                  onPressed: () {
                                    if (context.canPop()) context.pop();
                                  },
                                ),
                                const SizedBox(width: NfSpace.sm),
                                NfButton(
                                  label: 'Retry',
                                  size: NfButtonSize.small,
                                  variant: NfButtonVariant.primary,
                                  onPressed: () {
                                    final url = player.url;
                                    if (url != null && url.isNotEmpty) {
                                      unawaited(
                                        ctrl.playSource(
                                          sourceUrl: url,
                                          title: title,
                                          jobId: player.jobId,
                                        ),
                                      );
                                    } else {
                                      unawaited(ctrl.resumePlayer());
                                    }
                                  },
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),

              // 4. Controls Locked Unlock Pill
              if (_controlsLocked && _showOverlay && !inPip)
                Positioned(
                  bottom: NfSpace.xxl,
                  left: 0,
                  right: 0,
                  child: SafeArea(
                    top: false,
                    child: Center(
                      child: _PlayerHudPill(
                        icon: NfIconData.unlock,
                        label: 'Controls locked · Tap to unlock',
                        accentColor: nf.mint,
                        onPressed: () {
                          unawaited(NfHaptics.detent());
                          setState(() {
                            _controlsLocked = false;
                            _showOverlay = true;
                          });
                          _scheduleAutoHide();
                        },
                      ),
                    ),
                  ),
                ),

              // 5. Full Cinema HUD Overlay
              if (_showOverlay && !_controlsLocked && !inPip) ...[
                // Top gradient + bar
                Positioned(
                  top: 0,
                  left: 0,
                  right: 0,
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [
                          NfColors.pureInk.withValues(alpha: 0.88),
                          NfColors.pureInk.withValues(alpha: 0.45),
                          NfColors.transparent,
                        ],
                        stops: const [0.0, 0.55, 1.0],
                      ),
                    ),
                    child: SafeArea(
                      bottom: false,
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(
                          NfSpace.md,
                          NfSpace.sm,
                          NfSpace.md,
                          NfSpace.lg,
                        ),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.center,
                          children: [
                            _PlayerCircleButton(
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
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Text(
                                    title,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: NfType.titleM(NfColors.pureWhite),
                                  ),
                                  const SizedBox(height: NfSpace.xs),
                                  Wrap(
                                    spacing: NfSpace.sm,
                                    runSpacing: NfSpace.xs,
                                    crossAxisAlignment:
                                        WrapCrossAlignment.center,
                                    children: [
                                      NfPill(
                                        label:
                                            'Buffer ${bufferedSec}s · ${player?.activeLinksLabel ?? 'Wi-Fi'}',
                                        tone: NfPillTone.bonded,
                                        inline: true,
                                      ),
                                      if (activeJob != null &&
                                          activeJob.downMbps > 0)
                                        NfPill(
                                          label:
                                              '${activeJob.downMbps.toStringAsFixed(1)} Mbps',
                                          tone: NfPillTone.info,
                                          inline: true,
                                        ),
                                    ],
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(width: NfSpace.xs),
                            _PlayerCircleButton(
                              icon: NfIconData.lock,
                              semanticLabel: 'Lock controls',
                              tooltip: 'Lock controls',
                              onPressed: () {
                                unawaited(NfHaptics.detent());
                                _autoHideTimer?.cancel();
                                setState(() => _controlsLocked = true);
                              },
                            ),
                            _PlayerCircleButton(
                              icon: NfIconData.pip,
                              semanticLabel: 'Picture in picture',
                              tooltip: 'Picture in picture',
                              onPressed: () {
                                unawaited(NfHaptics.detent());
                                unawaited(ctrl.enterPip());
                              },
                            ),
                            _PlayerCircleButton(
                              icon: _isLandscape
                                  ? NfIconData.fullscreenExit
                                  : NfIconData.fullscreen,
                              semanticLabel: _isLandscape
                                  ? 'Switch to portrait'
                                  : 'Switch to landscape',
                              tooltip: _isLandscape ? 'Portrait' : 'Landscape',
                              onPressed: _toggleOrientation,
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),

                // Center transport controls
                if (player?.errorCode == null)
                  Center(
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: [
                        _PlayerCircleButton(
                          icon: NfIconData.replay10,
                          circleSize: 48,
                          iconSize: 22,
                          semanticLabel: 'Rewind 10 seconds',
                          onPressed: durationMs > 0
                              ? () => _skipBy(-10000, posMs, durationMs, ctrl)
                              : null,
                        ),
                        const SizedBox(width: NfSpace.xxl),
                        _HeroPlayButton(
                          playing: isPlaying,
                          buffering: isBuffering,
                          onPressed: () {
                            unawaited(NfHaptics.detent());
                            if (isPlaying) {
                              unawaited(ctrl.pausePlayer());
                            } else {
                              unawaited(ctrl.resumePlayer());
                            }
                            _scheduleAutoHide();
                          },
                        ),
                        const SizedBox(width: NfSpace.xxl),
                        _PlayerCircleButton(
                          icon: NfIconData.forward10,
                          circleSize: 48,
                          iconSize: 22,
                          semanticLabel: 'Forward 10 seconds',
                          onPressed: durationMs > 0
                              ? () => _skipBy(10000, posMs, durationMs, ctrl)
                              : null,
                        ),
                      ],
                    ),
                  ),

                // Bottom gradient + scrubber + track dock
                Positioned(
                  left: 0,
                  right: 0,
                  bottom: 0,
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.bottomCenter,
                        end: Alignment.topCenter,
                        colors: [
                          NfColors.pureInk.withValues(alpha: 0.92),
                          NfColors.pureInk.withValues(alpha: 0.55),
                          NfColors.transparent,
                        ],
                        stops: const [0.0, 0.58, 1.0],
                      ),
                    ),
                    child: SafeArea(
                      top: false,
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(
                          NfSpace.lg,
                          NfSpace.xl,
                          NfSpace.lg,
                          NfSpace.md,
                        ),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Row(
                              crossAxisAlignment: CrossAxisAlignment.center,
                              children: [
                                Text(
                                  _fmtClock(posMs),
                                  textScaler: NfType.clampedNumeralScaler(
                                    context,
                                  ),
                                  style: NfType.labelMono(NfColors.pureWhite),
                                ),
                                const SizedBox(width: NfSpace.md),
                                Expanded(
                                  child: _BoostSeekBar(
                                    playedFraction: durationMs > 0
                                        ? (posMs / durationMs).clamp(0.0, 1.0)
                                        : 0.0,
                                    bufferedFraction: durationMs > 0
                                        ? ((posMs + bufferedMs) / durationMs)
                                              .clamp(0.0, 1.0)
                                        : 0.0,
                                    scrubLabel: _scrubMs != null
                                        ? _fmtClock(posMs)
                                        : null,
                                    onChanged: (v) {
                                      if (durationMs > 0) {
                                        _autoHideTimer?.cancel();
                                        setState(
                                          () => _scrubMs = v * durationMs,
                                        );
                                      }
                                    },
                                    onChangeEnd: (v) {
                                      if (durationMs > 0) {
                                        final target = (v * durationMs).round();
                                        setState(() => _scrubMs = null);
                                        unawaited(ctrl.seekPlayerTo(target));
                                        _scheduleAutoHide();
                                      }
                                    },
                                  ),
                                ),
                                const SizedBox(width: NfSpace.md),
                                Text(
                                  _fmtClock(durationMs),
                                  textScaler: NfType.clampedNumeralScaler(
                                    context,
                                  ),
                                  style: NfType.labelMono(
                                    NfColors.pureWhite.withValues(alpha: 0.72),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: NfSpace.xs),
                            Row(
                              crossAxisAlignment: CrossAxisAlignment.center,
                              children: [
                                Expanded(
                                  child: Text(
                                    _streamMetaSummary(
                                      resolutionTag: resolutionTag,
                                      qualityTracks: qualityTracks,
                                      selectedQuality:
                                          player?.selectedQualityTrack ?? 0,
                                      audioTracks: audioTracks,
                                      selectedAudio:
                                          player?.selectedAudioTrack ?? 0,
                                    ),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    textScaler: NfType.clampedNumeralScaler(
                                      context,
                                    ),
                                    style: NfType.chipMono(
                                      NfColors.pureWhite.withValues(
                                        alpha: 0.68,
                                      ),
                                    ),
                                  ),
                                ),
                                const SizedBox(width: NfSpace.sm),
                                _PlayerHudPill(
                                  icon: NfIconData.sliders,
                                  label: 'Quality',
                                  active:
                                      (player?.selectedQualityTrack ?? 0) > 0,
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
                                _PlayerHudPill(
                                  icon: NfIconData.audioTrack,
                                  label: 'Audio',
                                  active: audioTracks.length > 1,
                                  onPressed: () => _openTrackSheet(
                                    context: context,
                                    title: 'Audio track',
                                    tracks: audioTracks,
                                    selected: player?.selectedAudioTrack ?? 0,
                                    onPick: (i) =>
                                        unawaited(ctrl.setAudioTrack(i)),
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ],
          );
        },
      ),
    );
  }

  static String _resolutionLabel(int width, int height) {
    if (width <= 0 || height <= 0) return '';
    if (height >= 2100 || width >= 3800) return '4K UHD';
    if (height >= 1400) return '1440P';
    if (height >= 1000) return '1080P HD';
    if (height >= 700) return '720P';
    return '${height}P';
  }

  static String _streamMetaSummary({
    required String resolutionTag,
    required List<String> qualityTracks,
    required int selectedQuality,
    required List<String> audioTracks,
    required int selectedAudio,
  }) {
    final parts = <String>[];
    if (resolutionTag.isNotEmpty) parts.add(resolutionTag);
    if (selectedQuality >= 0 && selectedQuality < qualityTracks.length) {
      parts.add(qualityTracks[selectedQuality]);
    }
    if (selectedAudio >= 0 && selectedAudio < audioTracks.length) {
      parts.add(audioTracks[selectedAudio]);
    }
    if (parts.isEmpty) return 'MULTI-LINK STREAM';
    return parts.join(' · ');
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

class _CinemaStageBackdrop extends StatelessWidget {
  const _CinemaStageBackdrop({
    required this.mint,
    required this.surface1,
    required this.borderSubtle,
  });

  final Color mint;
  final Color surface1;
  final Color borderSubtle;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: RadialGradient(
          center: Alignment.center,
          radius: 0.90,
          colors: [
            Color.lerp(surface1, mint, 0.05)!,
            surface1,
            NfColors.pureInk,
          ],
          stops: const [0.0, 0.55, 1.0],
        ),
        border: Border.all(color: borderSubtle),
      ),
      child: const SizedBox.expand(),
    );
  }
}

class _PlayerCircleButton extends StatefulWidget {
  const _PlayerCircleButton({
    required this.icon,
    required this.semanticLabel,
    required this.onPressed,
    this.tooltip,
    this.circleSize = 40,
    this.iconSize = 20,
  });

  final NfIconData icon;
  final String semanticLabel;
  final VoidCallback? onPressed;
  final String? tooltip;
  final double circleSize;
  final double iconSize;

  @override
  State<_PlayerCircleButton> createState() => _PlayerCircleButtonState();
}

class _PlayerCircleButtonState extends State<_PlayerCircleButton> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    final enabled = widget.onPressed != null;
    final tapSize = widget.circleSize < NfSpace.minTapTarget
        ? NfSpace.minTapTarget
        : widget.circleSize;

    final button = Semantics(
      button: true,
      enabled: enabled,
      label: widget.semanticLabel,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapDown: enabled ? (_) => setState(() => _pressed = true) : null,
        onTapUp: enabled ? (_) => setState(() => _pressed = false) : null,
        onTapCancel: enabled ? () => setState(() => _pressed = false) : null,
        onTap: widget.onPressed,
        child: SizedBox(
          width: tapSize,
          height: tapSize,
          child: Center(
            child: AnimatedScale(
              scale: _pressed ? 0.94 : 1.0,
              duration: NfMotion.effective(context, NfMotion.instant),
              curve: NfMotion.linear,
              child: Opacity(
                opacity: enabled ? 1.0 : 0.40,
                child: Container(
                  width: widget.circleSize,
                  height: widget.circleSize,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: NfColors.pureInk.withValues(
                      alpha: _pressed ? 0.80 : 0.62,
                    ),
                    border: Border.all(
                      color: NfColors.pureWhite.withValues(alpha: 0.18),
                    ),
                  ),
                  child: Center(
                    child: NfIcon(
                      widget.icon,
                      size: widget.iconSize,
                      color: NfColors.pureWhite,
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );

    if (widget.tooltip != null) {
      return Tooltip(message: widget.tooltip!, child: button);
    }
    return button;
  }
}

class _HeroPlayButton extends StatefulWidget {
  const _HeroPlayButton({
    required this.playing,
    required this.buffering,
    required this.onPressed,
  });

  final bool playing;
  final bool buffering;
  final VoidCallback onPressed;

  @override
  State<_HeroPlayButton> createState() => _HeroPlayButtonState();
}

class _HeroPlayButtonState extends State<_HeroPlayButton> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    final nf = context.nf;
    final ringColor = widget.playing
        ? nf.mint.withValues(alpha: 0.72)
        : NfColors.pureWhite.withValues(alpha: 0.60);
    return Semantics(
      button: true,
      label: widget.playing ? 'Pause' : 'Play',
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapDown: (_) => setState(() => _pressed = true),
        onTapUp: (_) => setState(() => _pressed = false),
        onTapCancel: () => setState(() => _pressed = false),
        onTap: widget.onPressed,
        child: AnimatedScale(
          scale: _pressed ? 0.94 : 1.0,
          duration: NfMotion.effective(context, NfMotion.instant),
          curve: NfMotion.linear,
          child: Container(
            width: 68,
            height: 68,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: NfColors.pureInk.withValues(alpha: 0.72),
              border: Border.all(color: ringColor, width: 1.5),
            ),
            alignment: Alignment.center,
            child: widget.buffering
                ? SizedBox(
                    width: 28,
                    height: 28,
                    child: CircularProgressIndicator(
                      strokeWidth: 2.5,
                      valueColor: AlwaysStoppedAnimation<Color>(nf.mint),
                    ),
                  )
                : NfIcon(
                    widget.playing ? NfIconData.pause : NfIconData.play,
                    size: 30,
                    color: NfColors.pureWhite,
                  ),
          ),
        ),
      ),
    );
  }
}

class _PlayerHudPill extends StatefulWidget {
  const _PlayerHudPill({
    required this.icon,
    required this.label,
    required this.onPressed,
    this.active = false,
    this.accentColor,
  });

  final NfIconData icon;
  final String label;
  final VoidCallback onPressed;
  final bool active;
  final Color? accentColor;

  @override
  State<_PlayerHudPill> createState() => _PlayerHudPillState();
}

class _PlayerHudPillState extends State<_PlayerHudPill> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    final nf = context.nf;
    final border = widget.accentColor != null
        ? widget.accentColor!.withValues(alpha: 0.55)
        : (widget.active
              ? nf.mint.withValues(alpha: 0.45)
              : NfColors.pureWhite.withValues(alpha: 0.18));

    return Semantics(
      button: true,
      label: widget.label,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapDown: (_) => setState(() => _pressed = true),
        onTapUp: (_) => setState(() => _pressed = false),
        onTapCancel: () => setState(() => _pressed = false),
        onTap: () {
          unawaited(NfHaptics.detent());
          widget.onPressed();
        },
        child: ConstrainedBox(
          constraints: const BoxConstraints(
            minHeight: NfSpace.minTapTarget,
            minWidth: NfSpace.minTapTarget,
          ),
          child: Center(
            widthFactor: 1.0,
            heightFactor: 1.0,
            child: AnimatedScale(
              scale: _pressed ? 0.96 : 1.0,
              duration: NfMotion.effective(context, NfMotion.instant),
              curve: NfMotion.linear,
              child: Container(
                height: 36,
                padding: const EdgeInsets.symmetric(horizontal: NfSpace.md),
                decoration: BoxDecoration(
                  color: NfColors.pureInk.withValues(
                    alpha: _pressed ? 0.85 : 0.68,
                  ),
                  borderRadius: NfRadius.brPill,
                  border: Border.all(color: border),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    NfIcon(
                      widget.icon,
                      size: 16,
                      color:
                          widget.accentColor ??
                          (widget.active ? nf.mint : NfColors.pureWhite),
                    ),
                    const SizedBox(width: 6),
                    Text(
                      widget.label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      textScaler: NfType.clampedNumeralScaler(context),
                      style: NfType.bodyS(
                        NfColors.pureWhite,
                        weight: FontWeight.w500,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _BoostSeekBar extends StatefulWidget {
  const _BoostSeekBar({
    required this.playedFraction,
    required this.bufferedFraction,
    required this.onChanged,
    required this.onChangeEnd,
    this.scrubLabel,
  });

  final double playedFraction;
  final double bufferedFraction;
  final ValueChanged<double> onChanged;
  final ValueChanged<double> onChangeEnd;
  final String? scrubLabel;

  @override
  State<_BoostSeekBar> createState() => _BoostSeekBarState();
}

class _BoostSeekBarState extends State<_BoostSeekBar> {
  bool _dragging = false;

  @override
  Widget build(BuildContext context) {
    final nf = context.nf;
    final played = widget.playedFraction.clamp(0.0, 1.0);
    final buffered = widget.bufferedFraction.clamp(played, 1.0);
    final trackHeight = _dragging ? 6.0 : 4.0;
    final thumbDiameter = _dragging ? 18.0 : 14.0;

    return LayoutBuilder(
      builder: (context, constraints) {
        final totalW = constraints.maxWidth.clamp(1.0, double.infinity);
        const thumbPad = 9.0;
        final usableW = (totalW - thumbPad * 2).clamp(1.0, double.infinity);
        final thumbCenterX = thumbPad + played * usableW;
        double pctFor(double dx) => ((dx - thumbPad) / usableW).clamp(0.0, 1.0);

        return GestureDetector(
          behavior: HitTestBehavior.opaque,
          onHorizontalDragStart: (d) {
            setState(() => _dragging = true);
            widget.onChanged(pctFor(d.localPosition.dx));
          },
          onHorizontalDragUpdate: (d) =>
              widget.onChanged(pctFor(d.localPosition.dx)),
          onHorizontalDragEnd: (d) {
            setState(() => _dragging = false);
            widget.onChangeEnd(pctFor(d.localPosition.dx));
          },
          onHorizontalDragCancel: () => setState(() => _dragging = false),
          onTapDown: (d) => widget.onChangeEnd(pctFor(d.localPosition.dx)),
          child: SizedBox(
            height: NfSpace.minTapTarget,
            width: double.infinity,
            child: Stack(
              clipBehavior: Clip.none,
              alignment: Alignment.centerLeft,
              children: [
                Positioned(
                  left: thumbPad,
                  right: thumbPad,
                  child: ClipRRect(
                    borderRadius: NfRadius.brPill,
                    child: SizedBox(
                      height: trackHeight,
                      child: Stack(
                        children: [
                          Positioned.fill(
                            child: ColoredBox(
                              color: NfColors.pureWhite.withValues(alpha: 0.22),
                            ),
                          ),
                          FractionallySizedBox(
                            widthFactor: buffered,
                            child: ColoredBox(
                              color: NfColors.pureWhite.withValues(alpha: 0.42),
                            ),
                          ),
                          FractionallySizedBox(
                            widthFactor: played,
                            child: ColoredBox(color: nf.mint),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                Positioned(
                  left: thumbCenterX - thumbDiameter / 2,
                  child: AnimatedContainer(
                    duration: NfMotion.effective(context, NfMotion.instant),
                    width: thumbDiameter,
                    height: thumbDiameter,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: NfColors.pureWhite,
                      border: Border.all(color: nf.mint, width: 2),
                    ),
                  ),
                ),
                if (widget.scrubLabel != null)
                  Positioned(
                    left: (thumbCenterX - 30).clamp(0.0, totalW - 60),
                    top: -20,
                    child: Container(
                      width: 60,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 6,
                        vertical: 2,
                      ),
                      decoration: BoxDecoration(
                        color: NfColors.pureInk.withValues(alpha: 0.90),
                        borderRadius: NfRadius.brXs,
                        border: Border.all(
                          color: nf.mint.withValues(alpha: 0.55),
                        ),
                      ),
                      alignment: Alignment.center,
                      child: Text(
                        widget.scrubLabel!,
                        maxLines: 1,
                        style: NfType.chipMono(NfColors.pureWhite),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        );
      },
    );
  }
}
