import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:permission_handler/permission_handler.dart';

import '../../core/l10n/app_localizations.dart';
import '../../core/router/boot_state.dart';
import '../../core/theme/theme.dart';
import '../../core/widgets/widgets.dart';
import '../../data/bridge/bond_api.g.dart';
import '../../data/bridge/bridge_providers.dart';
import '../../data/diagnostics/diagnostics_sync_service.dart';
import '../../data/repositories/repositories.dart';
import '../dashboard/tunnel_controller.dart';
import '../errors/error_presenter_host.dart';

String _onboardingAssetPath(BuildContext context, String fileName) {
  final folder = context.nf.isDark ? 'dark' : 'light';
  return 'assets/images/onboarding/$folder/$fileName';
}

/// OB-00 · Splash screen: sculpted NetFuse mark on Obsidian/Frost canvas, <= 1.2 s cap.
class SplashScreen extends ConsumerStatefulWidget {
  const SplashScreen({super.key});

  @override
  ConsumerState<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends ConsumerState<SplashScreen>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl;
  Timer? _capTimer;

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(vsync: this, duration: NfMotion.ring);
    unawaited(_ctrl.forward());
    unawaited(_boot());
  }

  Future<void> _boot() async {
    final sw = Stopwatch()..start();
    await ref.read(bootStateProvider.notifier).initialize();
    final boot = ref.read(bootStateProvider);
    // Skip animation immediately if native service is already alive (FLOW OB-00).
    if (!boot.serviceAlive && mounted) {
      final remaining = NfMotion.splashCap - sw.elapsed;
      if (remaining > Duration.zero) {
        final wait = remaining < NfMotion.ring ? remaining : NfMotion.ring;
        await Future<void>.delayed(wait);
      }
    }
    if (!mounted) return;
    final next = resolveAppRedirect(ref.read(bootStateProvider), '/splash') ?? '/home';
    context.go(next);
  }

  @override
  void dispose() {
    _capTimer?.cancel();
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final nf = context.nf;
    final reduce = MediaQuery.disableAnimationsOf(context);
    final progress = reduce ? 1.0 : _ctrl.value;
    return DecoratedBox(
      decoration: nf.canvasDecoration,
      child: Scaffold(
        backgroundColor: NfColors.transparent,
        body: Center(
          child: AnimatedBuilder(
            animation: _ctrl,
            builder: (_, child) {
              final scale = reduce ? 1.0 : (0.92 + 0.08 * Curves.easeOutCubic.transform(progress));
              final opacity = reduce ? 1.0 : progress.clamp(0.0, 1.0);
              return Opacity(
                opacity: opacity,
                child: Transform.scale(scale: scale, child: child),
              );
            },
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                SizedBox(
                  width: 220,
                  height: 165,
                  child: _DissolvingHeroImage(
                    assetPath: _onboardingAssetPath(context, 'ob00_splash.png'),
                    radialFeather: true,
                    fallback: const Center(
                      child: NfLogoMark(size: 84, withBadge: true),
                    ),
                  ),
                ),
                const SizedBox(height: NfSpace.md),
                Text(
                  'NetFuse',
                  style: NfType.numberL(nf.textPrimary, size: 28),
                ),
                const SizedBox(height: NfSpace.xs),
                Text(
                  'Multi-link internet bonding',
                  style: NfType.bodyM(nf.textSecondary),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// OB-01 to OB-11 · Redesigned editorial onboarding flow (FLOW §4 + Dribbble pacing).
class OnboardingScreen extends ConsumerStatefulWidget {
  const OnboardingScreen({super.key, required this.step});

  final String step;

  @override
  ConsumerState<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends ConsumerState<OnboardingScreen>
    with WidgetsBindingObserver, TickerProviderStateMixin {
  // OB-02 pager
  final PageController _howPageCtrl = PageController();
  int _howPage = 0;

  // OB-03 telemetry opt-in (persisted from settings)
  bool _telemetryOptIn = false;

  // OB-08 cost-safe defaults (FLOW OB-08)
  LinkRole _cellRole = LinkRole.backupOnly;
  int? _cellBudgetMb = 1000;
  bool _avoidRoaming = true;
  bool _onlyWhenWifiSlow = false;
  int _wifiSlowMbps = 15;

  // OB-09 server choice
  String _selectedServer = 'auto';
  List<ServerRegion> _servers = const [];
  bool _serversLoading = false;
  bool _serversFailed = false;

  // OB-10 self-test
  final Map<String, SelfTestStepEvent> _selfTestResults = {};
  StreamSubscription<SelfTestStepEvent>? _selfTestSub;
  bool _selfTestStarted = false;

  // OB-07 link scan feedback
  bool _refreshingLinks = false;

  // OB-11 first connect
  bool _connectTapped = false;

  String get _normalizedStep => normalizeOnboardingStep(widget.step);

  bool get _isStoryStep =>
      _normalizedStep == 'welcome' ||
      _normalizedStep == 'how-it-works' ||
      _normalizedStep == 'notifications';

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    final settings = ref.read(appSettingsProvider);
    _telemetryOptIn = settings.telemetryOptIn;
    _selectedServer = settings.selectedServerId;
    _enterStep(_normalizedStep);
  }

  @override
  void didUpdateWidget(OnboardingScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.step != widget.step) {
      _enterStep(_normalizedStep);
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && mounted) {
      unawaited(ref.read(bootStateProvider.notifier).refreshNativeFlags());
      if (_normalizedStep == 'connections' || _normalizedStep == 'first-connect') {
        unawaited(_discoverLinks());
      }
    }
  }

  void _enterStep(String step) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      unawaited(ref.read(bootStateProvider.notifier).setOnboardingStep(step));
      if (step == 'connections' || step == 'welcome') {
        unawaited(_discoverLinks());
      }
      if (step == 'server') {
        unawaited(_loadServers(forceRefresh: true));
      }
      if (step == 'self-test' && !_selfTestStarted) {
        _startSelfTest();
      }
      if (step == 'first-connect') {
        unawaited(_discoverLinks());
      }
    });
  }

  Future<void> _discoverLinks() async {
    if (_refreshingLinks) return;
    if (mounted) setState(() => _refreshingLinks = true);
    try {
      await ref.read(bondHostPortProvider).discoverLinksNow();
    } on Object {
      // Safe no-op in tests.
    } finally {
      if (mounted) setState(() => _refreshingLinks = false);
    }
  }

  Future<void> _loadServers({bool forceRefresh = false}) async {
    if (mounted) setState(() => _serversLoading = true);
    final repo = ref.read(serverRepositoryProvider);
    try {
      final list = await repo.fetchServers(forceRefresh: forceRefresh);
      if (mounted) {
        setState(() {
          _servers = list;
          _serversFailed = false;
          _serversLoading = false;
        });
      }
    } on Object {
      if (mounted) {
        setState(() {
          _serversFailed = true;
          _servers = repo.cachedServers();
          _serversLoading = false;
        });
      }
    }
  }

  void _startSelfTest() {
    _selfTestStarted = true;
    _selfTestResults.clear();
    final port = ref.read(bondHostPortProvider);
    _selfTestSub?.cancel();
    _selfTestSub = port.selfTestSteps.listen((evt) {
      if (mounted) {
        setState(() => _selfTestResults[evt.stepId] = evt);
      }
    });
    unawaited(port.startSelfTest());
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _howPageCtrl.dispose();
    unawaited(_selfTestSub?.cancel());
    super.dispose();
  }

  String? _nextStepAfter(String current) {
    final idx = onboardingStepOrder.indexOf(current);
    if (idx < 0 || idx >= onboardingStepOrder.length - 1) return null;
    var nextIdx = idx + 1;
    final sdk = ref.read(bootStateProvider).androidSdkInt;
    // Auto-skip OB-04 Notifications below Android 13 (API 33) per FLOW OB-04.
    if (onboardingStepOrder[nextIdx] == 'notifications' && sdk < 33) {
      nextIdx++;
    }
    return nextIdx < onboardingStepOrder.length
        ? onboardingStepOrder[nextIdx]
        : null;
  }

  String? _prevStepBefore(String current) {
    final idx = onboardingStepOrder.indexOf(current);
    if (idx <= 0) return null;
    var prevIdx = idx - 1;
    final sdk = ref.read(bootStateProvider).androidSdkInt;
    if (onboardingStepOrder[prevIdx] == 'notifications' && sdk < 33) {
      prevIdx--;
    }
    return prevIdx >= 0 ? onboardingStepOrder[prevIdx] : null;
  }

  void _goNext() {
    final next = _nextStepAfter(_normalizedStep);
    if (next == null) {
      unawaited(
        ref.read(bootStateProvider.notifier).completeOnboarding().then((_) {
          if (mounted) context.go('/home');
        }),
      );
    } else {
      context.go('/onboarding/$next');
    }
  }

  void _goBack() {
    final prev = _prevStepBefore(_normalizedStep);
    if (prev == null) {
      unawaited(SystemNavigator.pop());
    } else {
      context.go('/onboarding/$prev');
    }
  }

  Future<void> _requestNotificationPermission() async {
    try {
      await Permission.notification.request();
    } on Object {
      // Test environment / unsupported platform: proceed smoothly.
    }
    if (!mounted) return;
    ref.read(toastProvider.notifier).show('Notification preference saved');
    _goNext();
  }

  Future<void> _applyServerAndContinue(String serverId) async {
    await ref
        .read(appSettingsProvider.notifier)
        .update((s) => s.copyWith(selectedServerId: serverId));
    await ref.read(bondHostPortProvider).switchServerRegion(serverId);
    if (mounted) _goNext();
  }

  Future<void> _applyDataDefaultsAndContinue() async {
    final port = ref.read(bondHostPortProvider);
    await port.setLinkRole('cell-1', _cellRole);
    await port.setLinkBudgetMb('cell-1', _cellBudgetMb);
    await port.setLinkPolicy(
      LinkPolicyUpdate(
        linkId: 'cell-1',
        avoidRoaming: _avoidRoaming,
        wifiFallbackThresholdMbps: _onlyWhenWifiSlow ? _wifiSlowMbps : null,
      ),
    );
    _goNext();
  }

  Future<void> _handleVpnRequest() async {
    final port = ref.read(bondHostPortProvider);
    await port.requestVpnPermission();
    await ref.read(bootStateProvider.notifier).refreshNativeFlags();
    final granted = await port.isVpnPermissionGranted();
    if (!mounted) return;
    if (granted) {
      unawaited(NfHaptics.bonded());
      _goNext();
    } else {
      final l10n = AppLocalizations.of(context);
      await NfBottomSheet.show<void>(
        context,
        child: NfBottomSheet(
          title: l10n.errVpn001Title,
          message:
              'Without Android VPN permission, NetFuse cannot create a bonded tunnel.',
          illustration: NfIllustrationKind.key,
          supportCode: 'VPN-001',
          primaryLabel: l10n.actionTryAgain,
          onPrimary: () {
            Navigator.of(context, rootNavigator: true).pop();
            unawaited(_handleVpnRequest());
          },
          secondaryLabel: l10n.actionCancel,
          onSecondary: () => Navigator.of(context, rootNavigator: true).pop(),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final nf = context.nf;
    final l10n = AppLocalizations.of(context);
    final boot = ref.watch(bootStateProvider);
    final snap = ref.watch(tunnelControllerProvider).snapshot;
    final visibleSteps = onboardingStepOrder
        .where((s) => !(s == 'notifications' && boot.androidSdkInt < 33))
        .toList();
    final visIdx = visibleSteps.indexOf(_normalizedStep).clamp(0, visibleSteps.length - 1);
    final isSkippable = skippableOnboardingSteps.contains(_normalizedStep);

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _goBack();
      },
      child: DecoratedBox(
        decoration: nf.canvasDecoration,
        child: Scaffold(
          backgroundColor: NfColors.transparent,
          body: LayoutBuilder(
            builder: (context, constraints) {
              final heroHeight = _heroHeightFor(constraints.maxHeight);
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Expanded(
                    child: LayoutBuilder(
                      builder: (context, scrollBox) => SingleChildScrollView(
                        child: ConstrainedBox(
                          constraints: BoxConstraints(minHeight: scrollBox.maxHeight),
                          child: Column(
                            mainAxisAlignment: _normalizedStep == 'vpn'
                                ? MainAxisAlignment.start
                                : MainAxisAlignment.start,
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              _buildTopAndHero(
                                context,
                                nf: nf,
                                l10n: l10n,
                                snap: snap,
                                visibleSteps: visibleSteps,
                                visIdx: visIdx,
                                isSkippable: isSkippable,
                                heroHeight: heroHeight,
                              ),
                              SizedBox(
                                height: _isStoryStep ? NfSpace.sm : NfSpace.xs,
                              ),
                              Center(
                                child: ConstrainedBox(
                                  constraints: const BoxConstraints(
                                    maxWidth: NfSpace.maxContentWidth,
                                  ),
                                  child: Padding(
                                    padding: EdgeInsets.fromLTRB(
                                      _isStoryStep ? NfSpace.xxl : NfSpace.xl,
                                      0,
                                      _isStoryStep ? NfSpace.xxl : NfSpace.xl,
                                      NfSpace.lg,
                                    ),
                                    child: _buildBodySection(nf, l10n, boot, snap),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                  SafeArea(
                    top: false,
                    child: Center(
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(
                          maxWidth: NfSpace.maxContentWidth,
                        ),
                        child: Padding(
                          padding: EdgeInsets.fromLTRB(
                            _isStoryStep ? NfSpace.s32 : NfSpace.xl,
                            NfSpace.sm,
                            _isStoryStep ? NfSpace.s32 : NfSpace.xl,
                            NfSpace.lg,
                          ),
                          child: _buildPrimaryCta(l10n, boot, snap),
                        ),
                      ),
                    ),
                  ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }

  double _heroHeightFor(double viewportH) {
    if (_normalizedStep == 'welcome') {
      return (viewportH * 0.48).clamp(220.0, 390.0);
    }
    if (_normalizedStep == 'how-it-works') {
      return (viewportH * 0.45).clamp(210.0, 360.0);
    }
    if (_normalizedStep == 'notifications') {
      return (viewportH * 0.41).clamp(200.0, 330.0);
    }
    if (_normalizedStep == 'vpn') {
      return (viewportH * 0.34).clamp(190.0, 270.0);
    }
    if (_normalizedStep == 'first-connect') {
      return (viewportH * 0.31).clamp(220.0, 260.0);
    }
    if (_normalizedStep == 'protect-data' ||
        _normalizedStep == 'connections' ||
        _normalizedStep == 'server') {
      return (viewportH * 0.22).clamp(140.0, 184.0);
    }
    return (viewportH * 0.26).clamp(160.0, 214.0);
  }

  Widget _buildTopAndHero(
    BuildContext context, {
    required NfColors nf,
    required AppLocalizations l10n,
    required TunnelSnapshot snap,
    required List<String> visibleSteps,
    required int visIdx,
    required bool isSkippable,
    required double heroHeight,
  }) {
    final topBar = SafeArea(
      bottom: false,
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: NfSpace.maxContentWidth),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(NfSpace.lg, NfSpace.sm, NfSpace.lg, 0),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                _OnboardingProgressBar(
                  visibleSteps: visibleSteps,
                  currentIndex: visIdx,
                  onSelectStep: (slug) => context.go('/onboarding/$slug'),
                ),
                const SizedBox(height: NfSpace.xs),
                SizedBox(
                  height: NfSpace.minTapTarget,
                  child: Row(
                    children: [
                      if (_normalizedStep != 'welcome')
                        NfIconButton(
                          icon: NfIconData.back,
                          semanticLabel: 'Back',
                          onPressed: _goBack,
                        )
                      else
                        const SizedBox(width: NfSpace.minTapTarget),
                      const Spacer(),
                      if (isSkippable)
                        NfButton(
                          label: _normalizedStep == 'how-it-works'
                              ? l10n.actionSkipIntro
                              : l10n.actionSkip,
                          size: NfButtonSize.small,
                          variant: NfButtonVariant.ghost,
                          onPressed: () {
                            if (_normalizedStep == 'protect-data') {
                              unawaited(_applyDataDefaultsAndContinue());
                            } else if (_normalizedStep == 'server') {
                              unawaited(_applyServerAndContinue('auto'));
                            } else {
                              _goNext();
                            }
                          },
                        )
                      else
                        const SizedBox(width: NfSpace.minTapTarget),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );

    if (_normalizedStep == 'first-connect') {
      return Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          topBar,
          const SizedBox(height: NfSpace.sm),
          _buildFirstConnectHero(nf, l10n, snap),
        ],
      );
    }

    // Editorial top hero bleed with top chrome overlaid cleanly on the atmospheric wash
    return Stack(
      children: [
        Padding(
          padding: EdgeInsets.only(top: _isStoryStep ? 40 : 48),
          child: SizedBox(
            height: heroHeight,
            width: double.infinity,
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: NfSpace.maxContentWidth),
                child: _buildStepHeroArtwork(context, nf),
              ),
            ),
          ),
        ),
        Positioned(
          top: 0,
          left: 0,
          right: 0,
          child: topBar,
        ),
      ],
    );
  }

  Widget _buildStepHeroArtwork(BuildContext context, NfColors nf) {
    final reduce = MediaQuery.disableAnimationsOf(context);
    if (_normalizedStep == 'how-it-works') {
      final file = switch (_howPage) {
        0 => 'ob02a_combine.png',
        1 => 'ob02b_failover.png',
        _ => 'ob02c_smart.png',
      };
      return AnimatedSwitcher(
        duration: reduce ? NfMotion.quick : NfMotion.base,
        switchInCurve: NfMotion.standard,
        switchOutCurve: NfMotion.standard,
        child: _DissolvingHeroImage(
          key: ValueKey('${nf.isDark}_$file'),
          assetPath: _onboardingAssetPath(context, file),
        ),
      );
    }

    if (_normalizedStep == 'self-test') {
      final allPassed = _selfTestResults.length >= 5 &&
          !_selfTestResults.values.any((e) => e.status == 'fail');
      if (allPassed) {
        return _DissolvingHeroImage(
          assetPath: _onboardingAssetPath(context, 'ob10_selftest.png'),
        );
      }
      return Center(
        child: NfTickRing(
          diameter: 152,
          value: _selfTestResults.length.toDouble(),
          peak: 5,
          scanning: _selfTestResults.length < 5,
          activeColor: _selfTestResults.values.any((e) => e.status == 'fail')
              ? nf.coral
              : nf.mint,
          center: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              NfDotNumeral(
                value: '${_selfTestResults.length}',
                hero: false,
                fontSize: 40,
              ),
              Text('of 5', style: NfType.labelMono(nf.textSecondary)),
            ],
          ),
        ),
      );
    }

    final file = switch (_normalizedStep) {
      'welcome' => 'ob01_welcome.png',
      'privacy' => 'ob03_privacy.png',
      'notifications' => 'ob04_notifications.png',
      'vpn' => 'ob05_vpn.png',
      'keep-running' => 'ob06_keep_running.png',
      'connections' => 'ob07_connections.png',
      'protect-data' => 'ob08_protect_data.png',
      'server' => 'ob09_server.png',
      _ => 'ob00_splash.png',
    };

    return _DissolvingHeroImage(
      assetPath: _onboardingAssetPath(context, file),
    );
  }

  Widget _buildFirstConnectHero(NfColors nf, AppLocalizations l10n, TunnelSnapshot snap) {
    final links = snap.links.whereType<LinkSnapshot>().toList();
    final readyLinks = links
        .where((l) => l.state == 'ready' && l.role != LinkRole.disabled)
        .toList();
    final activeCarriers = readyLinks.where((l) => l.downMbps > 0).length;
    final isBonded = snap.phase == TunnelPhase.bonded;
    final isSingle = snap.phase == TunnelPhase.singlePath;
    final isDegraded = snap.phase == TunnelPhase.degraded;
    final isConnected = isBonded || isSingle || isDegraded;
    final isConnecting = snap.phase == TunnelPhase.preparing ||
        snap.phase == TunnelPhase.discoveringLinks ||
        snap.phase == TunnelPhase.handshaking ||
        snap.phase == TunnelPhase.reconnecting;
    final isBestSingle = isBonded && snap.strategy == 'best-single';

    final String pillLabel;
    final NfPillTone pillTone;
    if (isBonded && !isBestSingle) {
      final count = activeCarriers >= 2 ? activeCarriers : readyLinks.length.clamp(2, 4);
      pillLabel = l10n.pillBonded(count);
      pillTone = NfPillTone.bonded;
    } else if (isBestSingle) {
      pillLabel = l10n.pillBestLinkOnly;
      pillTone = NfPillTone.info;
    } else if (isDegraded) {
      pillLabel = l10n.pillDegraded(
        activeCarriers > 0 ? activeCarriers : 1,
        links.length.clamp(1, 4),
      );
      pillTone = NfPillTone.degraded;
    } else if (isSingle) {
      pillLabel = l10n.pillOneLink;
      pillTone = NfPillTone.info;
    } else if (isConnecting) {
      pillLabel = snap.phase == TunnelPhase.discoveringLinks
          ? l10n.pillFindingLinks
          : (snap.phase == TunnelPhase.handshaking ? l10n.pillSecuring : l10n.pillConnecting);
      pillTone = NfPillTone.connecting;
    } else if (snap.phase == TunnelPhase.failed) {
      pillLabel = l10n.pillFailed;
      pillTone = NfPillTone.failed;
    } else {
      pillLabel = l10n.pillOffline;
      pillTone = NfPillTone.neutral;
    }

    final glow = glowSpecs[glowFor(
      snap.phase,
      smartModeBestSingle: isBestSingle,
    )]!;
    final displayPeak = snap.peakDownMbps > 0
        ? snap.peakDownMbps
        : (snap.bondedDownMbps > 10 ? snap.bondedDownMbps * 1.4 : 100.0);
    final rttLabel = snap.bondedRttMs > 0
        ? '${snap.bondedRttMs} ms latency'
        : (snap.activeServerRttMs != null && snap.activeServerRttMs! > 0
            ? '${snap.activeServerRttMs} ms server'
            : 'Live tunnel');

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(vertical: NfSpace.sm),
      decoration: BoxDecoration(
        gradient: RadialGradient(
          center: Alignment.center,
          radius: 0.56,
          colors: [
            (nf.isDark ? glow.core : glow.lightWash).withValues(alpha: nf.isDark ? 0.26 : 0.72),
            (nf.isDark ? glow.mid : glow.lightWash).withValues(alpha: nf.isDark ? 0.10 : 0.25),
            NfColors.transparent,
          ],
          stops: const [0.0, 0.52, 1.0],
        ),
      ),
      child: Column(
        children: [
          NfTickRing(
            diameter: 196,
            value: isConnected ? snap.bondedDownMbps : 0,
            peak: displayPeak,
            scanning: isConnecting,
            activeColor: isDegraded
                ? nf.amber
                : (isBonded && !isBestSingle ? nf.mint : nf.sky),
            center: isConnected
                ? Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      NfDotNumeral(
                        value: snap.bondedDownMbps >= 10 || snap.bondedDownMbps == 0
                            ? snap.bondedDownMbps.round().toString()
                            : snap.bondedDownMbps.toStringAsFixed(1),
                        fontSize: 52,
                      ),
                      Text('Mbps down', style: NfType.labelMono(nf.textSecondary)),
                      const SizedBox(height: NfSpace.xxs),
                      Text(rttLabel, style: NfType.chipMono(nf.mint)),
                    ],
                  )
                : NfConnectOrb(
                    phase: snap.phase,
                    onConnect: () {
                      setState(() => _connectTapped = true);
                      unawaited(
                        ref.read(tunnelControllerProvider.notifier).connect(_selectedServer),
                      );
                    },
                    onCancel: () => ref.read(tunnelControllerProvider.notifier).disconnect(),
                    progressCaption: switch (snap.phase) {
                      TunnelPhase.discoveringLinks =>
                        'Finding connections… ${links.length} found',
                      TunnelPhase.handshaking =>
                        'Measuring ${snap.activeServerName ?? 'server'}…',
                      _ => 'Preparing…',
                    },
                  ),
          ),
          const SizedBox(height: NfSpace.md),
          NfPill(label: pillLabel, tone: pillTone),
        ],
      ),
    );
  }

  Widget _buildBodySection(
    NfColors nf,
    AppLocalizations l10n,
    AppBootState boot,
    TunnelSnapshot snap,
  ) {
    final links = snap.links.whereType<LinkSnapshot>().toList();
    final readyCount = links.where((l) => l.state == 'ready').length;
    final syncState = ref.watch(diagnosticsSyncProvider);

    return switch (_normalizedStep) {
      'welcome' => _buildWelcomeBody(nf, l10n, readyCount),
      'how-it-works' => _buildHowItWorksBody(nf, l10n),
      'notifications' => _buildNotificationsBody(nf, l10n, readyCount),
      'privacy' => _buildPrivacyBody(nf, l10n, syncState),
      'vpn' => _buildVpnBody(nf, l10n),
      'keep-running' => _buildKeepRunningBody(nf, l10n, boot),
      'connections' => _buildFindConnectionsBody(nf, l10n, boot),
      'protect-data' => _buildProtectDataBody(nf, l10n),
      'server' => _buildServerBody(nf, l10n),
      'self-test' => _buildSelfTestBody(nf, l10n),
      'first-connect' => _buildFirstConnectBody(nf, l10n, snap),
      _ => const SizedBox.shrink(),
    };
  }

  Widget _buildWelcomeBody(NfColors nf, AppLocalizations l10n, int readyCount) {
    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        NfPill(
          label: readyCount >= 2
              ? '$readyCount CONNECTIONS READY'
              : (readyCount == 1 ? '1 CONNECTION READY' : 'MULTI-LINK BONDING'),
          tone: readyCount >= 2 ? NfPillTone.bonded : NfPillTone.info,
        ),
        const SizedBox(height: NfSpace.lg),
        Text(
          l10n.obWelcomeTitle,
          textAlign: TextAlign.center,
          style: _editorialHeadlineStyle(nf),
        ),
        const SizedBox(height: NfSpace.md),
        ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 320),
          child: Text(
            l10n.obWelcomeBody,
            textAlign: TextAlign.center,
            style: _editorialBodyStyle(nf),
          ),
        ),
      ],
    );
  }

  Widget _buildHowItWorksBody(NfColors nf, AppLocalizations l10n) {
    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        // Pager dots cleanly anchored between artwork fade & editorial headline
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            for (var i = 0; i < 3; i++)
              GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () => unawaited(
                  _howPageCtrl.animateToPage(
                    i,
                    duration: NfMotion.effective(context, NfMotion.base),
                    curve: NfMotion.standard,
                  ),
                ),
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 6),
                  child: AnimatedContainer(
                    duration: NfMotion.effective(context, NfMotion.quick),
                    width: i == _howPage ? 22 : 6,
                    height: 6,
                    decoration: BoxDecoration(
                      color: i == _howPage ? nf.primary : nf.borderStrong,
                      borderRadius: NfRadius.brPill,
                    ),
                  ),
                ),
              ),
          ],
        ),
        const SizedBox(height: NfSpace.md),
        SizedBox(
          height: (164 * MediaQuery.textScalerOf(context).scale(1.0)).clamp(164.0, 340.0),
          child: PageView(
            controller: _howPageCtrl,
            onPageChanged: (i) => setState(() => _howPage = i),
            children: [
              _EditorialSlideCopy(
                title: l10n.obHowCard1Title,
                body: l10n.obHowCard1Body,
              ),
              _EditorialSlideCopy(
                title: l10n.obHowCard2Title,
                body: l10n.obHowCard2Body,
              ),
              _EditorialSlideCopy(
                title: l10n.obHowCard3Title,
                body: l10n.obHowCard3Body,
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildNotificationsBody(NfColors nf, AppLocalizations l10n, int readyCount) {
    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Text(
          l10n.obNotifTitle,
          textAlign: TextAlign.center,
          style: _editorialHeadlineStyle(nf),
        ),
        const SizedBox(height: NfSpace.md),
        ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 320),
          child: Text(
            l10n.obNotifBody,
            textAlign: TextAlign.center,
            style: _editorialBodyStyle(nf),
          ),
        ),
        const SizedBox(height: NfSpace.lg),
        _OnboardingSurfaceCard(
          padding: const EdgeInsets.symmetric(
            horizontal: NfSpace.lg,
            vertical: NfSpace.md,
          ),
          child: Row(
            children: [
              const NfLogoMark(size: 24),
              const SizedBox(width: NfSpace.md),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'NetFuse · Active protection',
                      style: NfType.bodyS(nf.textPrimary, weight: FontWeight.w500),
                    ),
                    Text(
                      '$readyCount ${readyCount == 1 ? 'connection' : 'connections'} · 1-tap disconnect',
                      style: NfType.labelMono(nf.textSecondary),
                    ),
                  ],
                ),
              ),
              const NfPill(label: 'LIVE', tone: NfPillTone.bonded),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildPrivacyBody(
    NfColors nf,
    AppLocalizations l10n,
    DiagnosticsSyncState syncState,
  ) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(l10n.obPrivacyTitle, style: _sectionHeadlineStyle(nf)),
        const SizedBox(height: NfSpace.xs),
        Text(l10n.obPrivacyBody, style: NfType.bodyM(nf.textSecondary)),
        const SizedBox(height: NfSpace.md),
        const _OnboardingSurfaceCard(
          padding: EdgeInsets.symmetric(
            horizontal: NfSpace.lg,
            vertical: NfSpace.xs,
          ),
          child: Column(
            children: [
              NfChecklistItem(
                title: 'Encrypted on every connection',
                status: NfCheckStatus.done,
              ),
              NfChecklistItem(
                title: 'No browsing logs kept',
                status: NfCheckStatus.done,
              ),
              NfChecklistItem(
                title: 'Usage totals kept for data allowance only',
                status: NfCheckStatus.done,
              ),
            ],
          ),
        ),
        const SizedBox(height: NfSpace.md),
        _OnboardingSurfaceCard(
          padding: const EdgeInsets.symmetric(
            horizontal: NfSpace.lg,
            vertical: NfSpace.sm,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              NfSwitch(
                value: _telemetryOptIn,
                label: l10n.obPrivacyTelemetryToggle,
                supportingText: _telemetryOptIn
                    ? syncState.statusMessage
                    : 'Off by default. Shares app errors and service logs only when opted in.',
                onChanged: (v) async {
                  setState(() => _telemetryOptIn = v);
                  await ref
                      .read(appSettingsProvider.notifier)
                      .update((s) => s.copyWith(telemetryOptIn: v));
                  await ref.read(diagnosticsSyncProvider.notifier).setEnabled(v);
                  if (mounted && v) {
                    final synced = ref.read(diagnosticsSyncProvider).phase ==
                        DiagnosticsSyncPhase.shared;
                    ref.read(toastProvider.notifier).show(
                          synced
                              ? 'Diagnostics shared to localhost'
                              : 'Diagnostics enabled (waiting for localhost :8787)',
                        );
                  }
                },
              ),
              if (_telemetryOptIn) ...[
                const SizedBox(height: NfSpace.sm),
                Wrap(
                  spacing: NfSpace.sm,
                  runSpacing: NfSpace.xs,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    NfPill(
                      label: syncState.phase == DiagnosticsSyncPhase.shared
                          ? 'LOCALHOST SYNCED'
                          : (syncState.phase == DiagnosticsSyncPhase.syncing
                              ? 'SHARING…'
                              : 'QUEUED FOR :8787'),
                      tone: syncState.phase == DiagnosticsSyncPhase.shared
                          ? NfPillTone.bonded
                          : NfPillTone.info,
                    ),
                    NfButton(
                      label: 'Sync now',
                      size: NfButtonSize.small,
                      variant: NfButtonVariant.tonal,
                      onPressed: () async {
                        final ok = await ref
                            .read(diagnosticsSyncProvider.notifier)
                            .syncNow(eventType: 'manual_sync');
                        if (mounted) {
                          ref.read(toastProvider.notifier).show(
                                ok
                                    ? 'Diagnostics sent to localhost'
                                    : 'Start diag_receiver.py on localhost:8787',
                              );
                        }
                      },
                    ),
                  ],
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildVpnBody(NfColors nf, AppLocalizations l10n) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Text(l10n.obVpnTitle, style: _sectionHeadlineStyle(nf)),
        const SizedBox(height: NfSpace.sm),
        Text(l10n.obVpnBody, style: _editorialBodyStyle(nf)),
        const SizedBox(height: NfSpace.lg),
        const NfBanner(
          severity: NfBannerSeverity.info,
          title: 'One VPN at a time',
          message:
              'Android allows one active VPN. Starting NetFuse switches any other VPN off.',
        ),
      ],
    );
  }

  Widget _buildKeepRunningBody(
    NfColors nf,
    AppLocalizations l10n,
    AppBootState boot,
  ) {
    final guide = ref.read(oemGuideRepositoryProvider).forBrand(boot.deviceBrand);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(l10n.obKeepRunningTitle, style: _sectionHeadlineStyle(nf)),
        const SizedBox(height: NfSpace.xs),
        Text(l10n.obKeepRunningBody, style: NfType.bodyM(nf.textSecondary)),
        const SizedBox(height: NfSpace.md),
        Wrap(
          spacing: NfSpace.sm,
          runSpacing: NfSpace.xs,
          children: [
            NfPill(label: guide.displayName, tone: NfPillTone.info),
            NfPill(
              label: boot.batteryOptimizationExempt ? 'UNRESTRICTED' : 'ACTION NEEDED',
              tone: boot.batteryOptimizationExempt
                  ? NfPillTone.bonded
                  : NfPillTone.degraded,
            ),
          ],
        ),
        const SizedBox(height: NfSpace.md),
        _OnboardingSurfaceCard(
          padding: const EdgeInsets.symmetric(
            horizontal: NfSpace.lg,
            vertical: NfSpace.xs,
          ),
          child: Column(
            children: [
              for (var i = 0; i < guide.steps.length; i++)
                NfChecklistItem(
                  title: 'Step ${i + 1}',
                  subtitle: guide.steps[i],
                  status: boot.batteryOptimizationExempt
                      ? NfCheckStatus.done
                      : NfCheckStatus.attention,
                ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildFindConnectionsBody(
    NfColors nf,
    AppLocalizations l10n,
    AppBootState boot,
  ) {
    final snap = ref.watch(tunnelControllerProvider).snapshot;
    final links = snap.links.whereType<LinkSnapshot>().toList();
    final wifi = links.where((l) => l.transport == LinkTransport.wifi).firstOrNull;
    final cell = links.where((l) => l.transport == LinkTransport.cellular).firstOrNull;
    final eth = links.where((l) => l.transport == LinkTransport.ethernet).firstOrNull;
    final bt = links.where((l) => l.transport == LinkTransport.bluetooth).firstOrNull;

    String roleWord(LinkSnapshot l) => switch (l.role) {
          LinkRole.aggregate => 'Aggregate',
          LinkRole.backupOnly => 'Backup default',
          LinkRole.disabled => 'Off',
        };

    String describeLink(LinkSnapshot l) {
      final stateWord = l.state == 'ready' ? 'Ready' : l.state;
      final rttPart = l.rttMs > 0 ? ' · ${l.rttMs} ms' : '';
      return '${l.displayName} · $stateWord (${roleWord(l)})$rttPart';
    }

    NfCheckStatus statusFor(LinkSnapshot? l) {
      if (l == null) return NfCheckStatus.pending;
      if (l.state == 'ready' && l.role != LinkRole.disabled) return NfCheckStatus.done;
      if (l.state == 'blocked' || l.state == 'lost') return NfCheckStatus.attention;
      return NfCheckStatus.inProgress;
    }

    final readyCount = links.where((l) => l.state == 'ready').length;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(l10n.obFindLinksTitle, style: _sectionHeadlineStyle(nf)),
            ),
            NfButton(
              label: _refreshingLinks ? 'Scanning…' : 'Rescan',
              size: NfButtonSize.small,
              variant: NfButtonVariant.ghost,
              onPressed: _refreshingLinks ? null : () => unawaited(_discoverLinks()),
            ),
          ],
        ),
        const SizedBox(height: NfSpace.xs),
        if (readyCount >= 2)
          Text(
            l10n.obFindLinksReadyMulti(readyCount),
            style: NfType.bodyM(nf.mint, weight: FontWeight.w500),
          )
        else
          NfBanner(
            severity: NfBannerSeverity.info,
            title: l10n.errNet002Title,
            message: l10n.errNet002Body,
          ),
        if (!boot.simultaneousWifiCellular) ...[
          const SizedBox(height: NfSpace.sm),
          const NfBanner(
            severity: NfBannerSeverity.warning,
            title: 'One link at a time on this phone',
            message:
                'Your phone can’t keep both on at the same time. NetFuse will use the best one and switch automatically.',
          ),
        ],
        const SizedBox(height: NfSpace.md),
        _OnboardingSurfaceCard(
          padding: const EdgeInsets.symmetric(
            horizontal: NfSpace.lg,
            vertical: NfSpace.xs,
          ),
          child: Column(
            children: [
              NfChecklistItem(
                title: 'Wi-Fi',
                subtitle: wifi != null ? describeLink(wifi) : 'Not detected',
                status: statusFor(wifi),
              ),
              NfChecklistItem(
                title: 'Mobile data',
                subtitle: cell != null ? describeLink(cell) : 'Not detected',
                status: statusFor(cell),
              ),
              NfChecklistItem(
                title: 'USB Ethernet',
                subtitle: eth != null
                    ? describeLink(eth)
                    : 'Optional. Plug in an adapter to add it.',
                status: statusFor(eth),
              ),
              NfChecklistItem(
                title: 'Bluetooth',
                subtitle: bt != null
                    ? describeLink(bt)
                    : 'Optional. Low speed backup link.',
                status: statusFor(bt),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildProtectDataBody(NfColors nf, AppLocalizations l10n) {
    final budgetText = _cellBudgetMb == null
        ? 'No daily limit'
        : (_cellBudgetMb! >= 1000
            ? '${(_cellBudgetMb! / 1000).toStringAsFixed(1)} GB'
            : '$_cellBudgetMb MB');

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(l10n.obProtectDataTitle, style: _sectionHeadlineStyle(nf)),
            ),
            NfPill(label: budgetText, tone: NfPillTone.info),
          ],
        ),
        const SizedBox(height: NfSpace.md),
        NfSegmented<LinkRole>(
          selected: _cellRole,
          onChanged: (r) => setState(() => _cellRole = r),
          options: const [
            NfSegmentOption(value: LinkRole.backupOnly, label: 'Backup'),
            NfSegmentOption(value: LinkRole.aggregate, label: 'Aggregate'),
            NfSegmentOption(value: LinkRole.disabled, label: 'Off'),
          ],
        ),
        const SizedBox(height: NfSpace.md),
        _OnboardingSurfaceCard(
          padding: const EdgeInsets.all(NfSpace.lg),
          child: NfSlider(
            valueMb: _cellBudgetMb,
            onChanged: (v) => setState(() => _cellBudgetMb = v),
          ),
        ),
        const SizedBox(height: NfSpace.md),
        _OnboardingSurfaceCard(
          padding: const EdgeInsets.symmetric(
            horizontal: NfSpace.lg,
            vertical: NfSpace.xs,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              NfSwitch(
                value: _avoidRoaming,
                label: 'Don’t use mobile data while roaming',
                onChanged: (v) => setState(() => _avoidRoaming = v),
              ),
              Divider(height: 1, color: nf.borderSubtle),
              NfSwitch(
                value: _onlyWhenWifiSlow,
                label: 'Use mobile data only when Wi-Fi is slower than',
                supportingText: _onlyWhenWifiSlow
                    ? 'Active when Wi-Fi drops below $_wifiSlowMbps Mbps'
                    : 'Off by default',
                onChanged: (v) => setState(() => _onlyWhenWifiSlow = v),
              ),
              if (_onlyWhenWifiSlow) ...[
                const SizedBox(height: NfSpace.sm),
                Row(
                  children: [
                    NfButton(
                      label: '-5 Mbps',
                      size: NfButtonSize.small,
                      variant: NfButtonVariant.tonal,
                      onPressed: () => setState(
                        () => _wifiSlowMbps = (_wifiSlowMbps - 5).clamp(5, 100),
                      ),
                    ),
                    const SizedBox(width: NfSpace.md),
                    Text('$_wifiSlowMbps Mbps', style: NfType.labelMono(nf.textPrimary)),
                    const SizedBox(width: NfSpace.md),
                    NfButton(
                      label: '+5 Mbps',
                      size: NfButtonSize.small,
                      variant: NfButtonVariant.tonal,
                      onPressed: () => setState(
                        () => _wifiSlowMbps = (_wifiSlowMbps + 5).clamp(5, 100),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: NfSpace.sm),
              ],
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildServerBody(NfColors nf, AppLocalizations l10n) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(l10n.obChooseServerTitle, style: _sectionHeadlineStyle(nf)),
            ),
            NfButton(
              label: _serversLoading ? 'Probing…' : 'Refresh',
              size: NfButtonSize.small,
              variant: NfButtonVariant.ghost,
              onPressed: _serversLoading
                  ? null
                  : () => unawaited(_loadServers(forceRefresh: true)),
            ),
          ],
        ),
        const SizedBox(height: NfSpace.sm),
        if (_serversFailed) ...[
          NfBanner(
            severity: _servers.isEmpty
                ? NfBannerSeverity.actionable
                : NfBannerSeverity.warning,
            title: _servers.isEmpty ? 'Servers unreachable' : 'Couldn’t load servers',
            message: _servers.isEmpty
                ? 'Check your internet connection and retry measuring region latency.'
                : 'Using the last known region list.',
            actionLabel: 'Retry',
            onAction: () => unawaited(_loadServers(forceRefresh: true)),
          ),
          const SizedBox(height: NfSpace.md),
        ],
        if (_servers.isEmpty && !_serversFailed)
          const NfSkeleton(height: 200)
        else
          for (final s in _servers) ...[
            NfRadioCard(
              title: s.name,
              subtitle: s.country,
              trailingMono: s.rttMs > 0 ? '${s.rttMs} ms' : 'Offline',
              loadFraction: s.loadPercent / 100.0,
              selected: _selectedServer == s.id,
              onTap: () => setState(() => _selectedServer = s.id),
            ),
            const SizedBox(height: NfSpace.sm),
          ],
      ],
    );
  }

  Widget _buildSelfTestBody(NfColors nf, AppLocalizations l10n) {
    const specs = [
      ('links', 'Each connection reaches the internet'),
      ('server', 'Server reachable'),
      ('handshake', 'Encrypted handshake works'),
      ('dns_ipv6', 'DNS and IPv6 safe'),
      ('mtu', 'Best packet size found'),
    ];
    final allPassed = _selfTestResults.length >= 5 &&
        !_selfTestResults.values.any((e) => e.status == 'fail');

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(l10n.obSelfTestTitle, style: _sectionHeadlineStyle(nf)),
            ),
            NfPill(
              label: allPassed ? '5 OF 5 READY' : '${_selfTestResults.length} OF 5',
              tone: allPassed ? NfPillTone.bonded : NfPillTone.connecting,
            ),
          ],
        ),
        const SizedBox(height: NfSpace.md),
        _OnboardingSurfaceCard(
          padding: const EdgeInsets.symmetric(
            horizontal: NfSpace.lg,
            vertical: NfSpace.xs,
          ),
          child: Column(
            children: [
              for (final (id, title) in specs)
                NfChecklistItem(
                  title: title,
                  subtitle: _selfTestResults[id]?.valueText ?? 'Checking…',
                  status: switch (_selfTestResults[id]?.status) {
                    'pass' => NfCheckStatus.done,
                    'partial' => NfCheckStatus.attention,
                    'fail' => NfCheckStatus.failed,
                    _ => NfCheckStatus.inProgress,
                  },
                ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildFirstConnectBody(
    NfColors nf,
    AppLocalizations l10n,
    TunnelSnapshot snap,
  ) {
    final links = snap.links.whereType<LinkSnapshot>().toList();
    final readyLinks = links
        .where((l) => l.state == 'ready' && l.role != LinkRole.disabled)
        .toList();
    final isBonded = snap.phase == TunnelPhase.bonded;
    final isBestSingle = isBonded && snap.strategy == 'best-single';
    final isConnected = isBonded ||
        snap.phase == TunnelPhase.singlePath ||
        snap.phase == TunnelPhase.degraded;
    final isConnecting = snap.phase == TunnelPhase.preparing ||
        snap.phase == TunnelPhase.discoveringLinks ||
        snap.phase == TunnelPhase.handshaking ||
        snap.phase == TunnelPhase.reconnecting;

    final String title;
    final String subtitle;
    if (isBonded && !isBestSingle) {
      title = l10n.obFirstConnectTitle;
      subtitle = snap.strategyReason ?? l10n.obFirstConnectBody;
    } else if (isBestSingle) {
      title = 'Connected & protected.';
      subtitle = snap.strategyReason ??
          'Your primary link is active while Mobile data is ready as instant backup.';
    } else if (snap.phase == TunnelPhase.singlePath) {
      title = 'Connected on one link.';
      subtitle = snap.strategyReason ?? l10n.obFirstConnectSingleBody;
    } else if (snap.phase == TunnelPhase.degraded) {
      title = 'Failover active.';
      subtitle = snap.strategyReason ?? 'Your backup connection is keeping you online.';
    } else if (isConnecting) {
      title = 'Establishing tunnel…';
      subtitle = 'Binding your networks and measuring live server latency.';
    } else {
      title = _connectTapped ? l10n.obFirstConnectTitle : 'Ready for your first connection';
      subtitle = 'Tap Connect to start the tunnel and view live latency and link telemetry.';
    }

    final latencyValue = snap.bondedRttMs > 0
        ? '${snap.bondedRttMs}'
        : (snap.activeServerRttMs != null && snap.activeServerRttMs! > 0
            ? '${snap.activeServerRttMs}'
            : '—');
    final serverRtt = snap.activeServerRttMs != null && snap.activeServerRttMs! > 0
        ? '${snap.activeServerRttMs}'
        : latencyValue;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(title, style: _sectionHeadlineStyle(nf)),
        const SizedBox(height: NfSpace.xs),
        Text(subtitle, style: NfType.bodyM(nf.textSecondary)),
        const SizedBox(height: NfSpace.md),
        Row(
          children: [
            Expanded(
              child: NfStatTile(
                value: latencyValue,
                unit: latencyValue == '—' ? '' : 'ms',
                label: 'Internet latency',
                compact: true,
              ),
            ),
            const SizedBox(width: NfSpace.sm),
            Expanded(
              child: NfStatTile(
                value: serverRtt,
                unit: serverRtt == '—' ? '' : 'ms',
                label: snap.activeServerName ?? 'Server',
                compact: true,
              ),
            ),
          ],
        ),
        const SizedBox(height: NfSpace.sm),
        Row(
          children: [
            Expanded(
              child: NfStatTile(
                value: isConnected ? snap.bondedUpMbps.toStringAsFixed(1) : '0.0',
                unit: 'Mbps',
                label: 'Upload',
                compact: true,
              ),
            ),
            const SizedBox(width: NfSpace.sm),
            Expanded(
              child: NfStatTile(
                value: snap.bondedLossPercent.toStringAsFixed(1),
                unit: '%',
                label: 'Packet loss',
                compact: true,
              ),
            ),
          ],
        ),
        if (readyLinks.isNotEmpty) ...[
          const SizedBox(height: NfSpace.md),
          Text('Active connections', style: NfType.bodyS(nf.textSecondary, weight: FontWeight.w500)),
          const SizedBox(height: NfSpace.xs),
          for (final l in readyLinks) ...[
            NfLinkCard(
              link: l,
              compact: true,
            ),
            const SizedBox(height: NfSpace.xs),
          ],
        ],
      ],
    );
  }

  Widget _buildPrimaryCta(
    AppLocalizations l10n,
    AppBootState boot,
    TunnelSnapshot snap,
  ) {
    return switch (_normalizedStep) {
      'welcome' => _centeredStoryCta(
          NfButton(
            label: l10n.actionGetStarted,
            size: NfButtonSize.large,
            expand: true,
            onPressed: _goNext,
          ),
        ),
      'how-it-works' => _centeredStoryCta(
          NfButton(
            label: _howPage < 2 ? l10n.actionNext : l10n.actionContinue,
            size: NfButtonSize.large,
            expand: true,
            onPressed: () {
              if (_howPage < 2) {
                unawaited(
                  _howPageCtrl.nextPage(
                    duration: NfMotion.effective(context, NfMotion.base),
                    curve: NfMotion.standard,
                  ),
                );
              } else {
                _goNext();
              }
            },
          ),
        ),
      'privacy' => NfButton(
          label: l10n.actionIUnderstand,
          size: NfButtonSize.large,
          expand: true,
          onPressed: _goNext,
        ),
      'notifications' => Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            _centeredStoryCta(
              NfButton(
                label: l10n.actionAllowNotifications,
                size: NfButtonSize.large,
                expand: true,
                onPressed: () => unawaited(_requestNotificationPermission()),
              ),
            ),
            const SizedBox(height: NfSpace.xs),
            NfButton(
              label: l10n.actionNotNow,
              variant: NfButtonVariant.ghost,
              expand: true,
              onPressed: _goNext,
            ),
          ],
        ),
      'vpn' => NfButton(
          label: l10n.actionContinue,
          size: NfButtonSize.large,
          expand: true,
          onPressed: () => unawaited(_handleVpnRequest()),
        ),
      'keep-running' => Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (boot.batteryOptimizationExempt)
              NfButton(
                label: l10n.actionContinue,
                size: NfButtonSize.large,
                expand: true,
                onPressed: _goNext,
              )
            else
              NfButton(
                label: l10n.actionOpenBatterySettings,
                size: NfButtonSize.large,
                expand: true,
                onPressed: () async {
                  await ref.read(bondHostPortProvider).openBatterySettings();
                  await ref.read(bootStateProvider.notifier).refreshNativeFlags();
                },
              ),
            const SizedBox(height: NfSpace.xs),
            NfButton(
              label: boot.batteryOptimizationExempt
                  ? l10n.actionOpenBatterySettings
                  : l10n.actionSkipForNow,
              variant: NfButtonVariant.ghost,
              expand: true,
              onPressed: boot.batteryOptimizationExempt
                  ? () => unawaited(ref.read(bondHostPortProvider).openBatterySettings())
                  : _goNext,
            ),
          ],
        ),
      'protect-data' => Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            NfButton(
              label: l10n.actionSaveAndContinue,
              size: NfButtonSize.large,
              expand: true,
              onPressed: () => unawaited(_applyDataDefaultsAndContinue()),
            ),
            const SizedBox(height: NfSpace.xs),
            NfButton(
              label: l10n.actionUseRecommended,
              variant: NfButtonVariant.ghost,
              expand: true,
              onPressed: () {
                setState(() {
                  _cellRole = LinkRole.backupOnly;
                  _cellBudgetMb = 1000;
                  _avoidRoaming = true;
                });
                unawaited(_applyDataDefaultsAndContinue());
              },
            ),
          ],
        ),
      'server' => NfButton(
          label: l10n.actionContinue,
          size: NfButtonSize.large,
          expand: true,
          onPressed: () => unawaited(_applyServerAndContinue(_selectedServer)),
        ),
      'self-test' => NfButton(
          label: _selfTestResults.values.any((e) => e.status == 'fail')
              ? l10n.actionRetry
              : l10n.actionConnectNow,
          size: NfButtonSize.large,
          expand: true,
          onPressed: () {
            if (_selfTestResults.values.any((e) => e.status == 'fail')) {
              _startSelfTest();
            } else {
              _goNext();
            }
          },
        ),
      'first-connect' => () {
          final phase = snap.phase;
          final isConnected = phase == TunnelPhase.bonded ||
              phase == TunnelPhase.singlePath ||
              phase == TunnelPhase.degraded;
          final isConnecting = phase == TunnelPhase.preparing ||
              phase == TunnelPhase.discoveringLinks ||
              phase == TunnelPhase.handshaking ||
              phase == TunnelPhase.reconnecting;
          return NfButton(
            label: isConnected
                ? l10n.actionGoToHome
                : (isConnecting ? 'Connecting…' : l10n.actionConnectNow),
            size: NfButtonSize.large,
            loading: isConnecting,
            expand: true,
            onPressed: () async {
              if (isConnected) {
                _goNext();
                return;
              }
              setState(() => _connectTapped = true);
              await ref.read(tunnelControllerProvider.notifier).connect(_selectedServer);
            },
          );
        }(),
      _ => NfButton(
          label: l10n.actionContinue,
          size: NfButtonSize.large,
          expand: true,
          onPressed: _goNext,
        ),
    };
  }

  Widget _centeredStoryCta(Widget child) => Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 264),
          child: child,
        ),
      );

  TextStyle _editorialHeadlineStyle(NfColors nf) => NfType.numberL(
        nf.textPrimary,
        size: 26,
      ).copyWith(
        fontWeight: FontWeight.w600,
        height: 1.18,
        letterSpacing: -0.5,
      );

  TextStyle _sectionHeadlineStyle(NfColors nf) => NfType.numberL(
        nf.textPrimary,
        size: 22,
      ).copyWith(
        fontWeight: FontWeight.w600,
        height: 1.22,
        letterSpacing: -0.35,
      );

  TextStyle _editorialBodyStyle(NfColors nf) => NfType.bodyM(
        nf.textSecondary,
      ).copyWith(
        fontSize: 15,
        height: 1.45,
      );
}

/// Sleek 3 px segmented horizontal progress bar matching the Dribbble reference pacing.
class _OnboardingProgressBar extends StatelessWidget {
  const _OnboardingProgressBar({
    required this.visibleSteps,
    required this.currentIndex,
    required this.onSelectStep,
  });

  final List<String> visibleSteps;
  final int currentIndex;
  final ValueChanged<String> onSelectStep;

  @override
  Widget build(BuildContext context) {
    final nf = context.nf;
    final total = visibleSteps.length;
    final activeStep = currentIndex + 1;
    final inactiveColor = nf.isDark ? nf.surface4 : nf.borderDefault;

    return Semantics(
      label: 'Step $activeStep of $total',
      child: Row(
        children: [
          for (var i = 0; i < total; i++) ...[
            Expanded(
              flex: i == currentIndex ? 2 : 1,
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: i < currentIndex ? () => onSelectStep(visibleSteps[i]) : null,
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 6),
                  child: AnimatedContainer(
                    duration: NfMotion.effective(context, NfMotion.quick),
                    height: 3,
                    decoration: BoxDecoration(
                      color: i < currentIndex
                          ? nf.mint
                          : (i == currentIndex ? nf.primary : inactiveColor),
                      borderRadius: NfRadius.brPill,
                    ),
                  ),
                ),
              ),
            ),
            if (i < total - 1) const SizedBox(width: 4),
          ],
        ],
      ),
    );
  }
}

/// Renders an onboarding 3D hero PNG with smooth 4-edge dissolve into `nf.canvas`.
class _DissolvingHeroImage extends StatelessWidget {
  const _DissolvingHeroImage({
    super.key,
    required this.assetPath,
    this.radialFeather = false,
    this.fallback,
  });

  final String assetPath;
  final bool radialFeather;
  final Widget? fallback;

  @override
  Widget build(BuildContext context) {
    final nf = context.nf;
    final img = Image.asset(
      assetPath,
      fit: BoxFit.cover,
      filterQuality: FilterQuality.high,
      errorBuilder: (_, _, _) => fallback ?? const SizedBox.shrink(),
    );

    // Feather strictly on the exact 4:3 image rect so no rectangular border ever shows.
    final feathered = Center(
      child: AspectRatio(
        aspectRatio: 4 / 3,
        child: ShaderMask(
          blendMode: BlendMode.dstIn,
          shaderCallback: (rect) {
            if (radialFeather) {
              return const RadialGradient(
                center: Alignment.center,
                radius: 0.54,
                colors: [
                  NfColors.pureWhite,
                  NfColors.pureWhite,
                  NfColors.transparent,
                ],
                stops: [0.0, 0.65, 1.0],
              ).createShader(rect);
            }
            return const LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [
                NfColors.transparent,
                NfColors.pureWhite,
                NfColors.pureWhite,
                NfColors.transparent,
              ],
              stops: [0.0, 0.14, 0.72, 1.0],
            ).createShader(rect);
          },
          child: ShaderMask(
            blendMode: BlendMode.dstIn,
            shaderCallback: (rect) => const LinearGradient(
              begin: Alignment.centerLeft,
              end: Alignment.centerRight,
              colors: [
                NfColors.transparent,
                NfColors.pureWhite,
                NfColors.pureWhite,
                NfColors.transparent,
              ],
              stops: [0.0, 0.14, 0.86, 1.0],
            ).createShader(rect),
            child: img,
          ),
        ),
      ),
    );

    if (nf.isDark) {
      return Stack(
        fit: StackFit.expand,
        children: [
          Positioned.fill(child: feathered),
          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            height: 44,
            child: IgnorePointer(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [
                      NfColors.transparent,
                      nf.canvas.withValues(alpha: 0.96),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      );
    }

    return feathered;
  }
}

class _EditorialSlideCopy extends StatelessWidget {
  const _EditorialSlideCopy({
    required this.title,
    required this.body,
  });

  final String title;
  final String body;

  @override
  Widget build(BuildContext context) {
    final nf = context.nf;
    return Center(
      child: SingleChildScrollView(
        physics: const NeverScrollableScrollPhysics(),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(
              title,
              textAlign: TextAlign.center,
              maxLines: 3,
              overflow: TextOverflow.ellipsis,
              style: NfType.numberL(nf.textPrimary, size: 25).copyWith(
                fontWeight: FontWeight.w600,
                height: 1.18,
                letterSpacing: -0.45,
              ),
            ),
            const SizedBox(height: NfSpace.sm),
            ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 320),
              child: Text(
                body,
                textAlign: TextAlign.center,
                maxLines: 5,
                overflow: TextOverflow.ellipsis,
                style: NfType.bodyM(nf.textSecondary).copyWith(
                  fontSize: 15,
                  height: 1.45,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// NetFuse Obsidian glass-edge / Frost elevated card container (DS §3.3).
class _OnboardingSurfaceCard extends StatelessWidget {
  const _OnboardingSurfaceCard({
    required this.child,
    this.padding = const EdgeInsets.all(NfSpace.lg),
  });

  final Widget child;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    final nf = context.nf;
    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        color: nf.surface1,
        borderRadius: NfRadius.brLg,
        border: Border.all(color: nf.borderDefault),
        gradient: nf.isDark ? nf.glassTopHighlight : null,
        boxShadow: nf.cardShadows,
      ),
      child: Padding(
        padding: padding,
        child: child,
      ),
    );
  }
}
