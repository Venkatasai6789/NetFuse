import 'dart:async';
import 'dart:math' as math;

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

/// OB-00 · Splash screen: neutral glow + animated NetFuse merging logo, <= 1.2 s cap.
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
    return DecoratedBox(
      decoration: nf.canvasDecoration,
      child: Scaffold(
        backgroundColor: NfColors.transparent,
        body: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              AnimatedBuilder(
                animation: _ctrl,
                builder: (_, _) => NfLogoMark(
                  size: 84,
                  progress: reduce ? 1.0 : _ctrl.value,
                  withBadge: true,
                ),
              ),
              const SizedBox(height: NfSpace.lg),
              Text(
                'NetFuse',
                style: NfType.titleL(nf.textPrimary),
              ),
              const SizedBox(height: NfSpace.xs),
              Text(
                'MULTI-LINK BONDING',
                style: NfType.chipMono(nf.textSecondary),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// OB-01 to OB-11 · Full guided onboarding experience (FLOW §4).
class OnboardingScreen extends ConsumerStatefulWidget {
  const OnboardingScreen({super.key, required this.step});

  final String step;

  @override
  ConsumerState<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends ConsumerState<OnboardingScreen>
    with WidgetsBindingObserver, TickerProviderStateMixin {
  // OB-01 / OB-02 / OB-11 instrument animations
  late final AnimationController _heroAnimCtrl;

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

  int get _stepIndex {
    final idx = onboardingStepOrder.indexOf(_normalizedStep);
    return idx < 0 ? 0 : idx;
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _heroAnimCtrl = AnimationController(
      vsync: this,
      duration: NfMotion.shimmer,
    );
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
      final reduce = MediaQuery.disableAnimationsOf(context);
      unawaited(ref.read(bootStateProvider.notifier).setOnboardingStep(step));

      if (!reduce && (step == 'welcome' || step == 'how-it-works')) {
        _heroAnimCtrl
          ..reset()
          ..forward();
      } else {
        _heroAnimCtrl.value = 1.0;
      }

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
    _heroAnimCtrl.dispose();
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

  GlowKind _glowForStep(TunnelPhase phase) {
    if (_normalizedStep == 'first-connect') {
      return switch (phase) {
        TunnelPhase.bonded => GlowKind.bonded,
        TunnelPhase.singlePath => GlowKind.singlePath,
        TunnelPhase.degraded => GlowKind.degraded,
        TunnelPhase.failed => GlowKind.failed,
        TunnelPhase.preparing ||
        TunnelPhase.discoveringLinks ||
        TunnelPhase.handshaking ||
        TunnelPhase.reconnecting =>
          GlowKind.connecting,
        _ => GlowKind.idle,
      };
    }
    if (_stepIndex <= 1) return GlowKind.connecting;
    if (_stepIndex <= 5) return GlowKind.idle;
    if (_stepIndex <= 9) return GlowKind.connecting;
    return GlowKind.connecting;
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
    final totalSteps = visibleSteps.length;
    final stepNum = visIdx + 1;
    final isSkippable = skippableOnboardingSteps.contains(_normalizedStep);
    final stepLabel = '${stepNum.toString().padLeft(2, '0')} / $totalSteps';

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _goBack();
      },
      child: DecoratedBox(
        decoration: nf.canvasDecoration,
        child: Scaffold(
          backgroundColor: NfColors.transparent,
          body: Column(
            children: [
              // Shared onboarding top bar + precision step map + glow hero
              NfGlowCard(
                kind: _glowForStep(snap.phase),
                minHeight: _normalizedStep == 'welcome' || _normalizedStep == 'first-connect'
                    ? 320
                    : 212,
                bottomPadding: NfSpace.s32 + NfSpace.xs,
                topAppBar: SafeArea(
                  bottom: false,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: NfSpace.md),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        SizedBox(
                          height: 52,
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
                              Expanded(
                                child: Center(
                                  child: Semantics(
                                    label: 'Step $stepNum of $totalSteps',
                                    excludeSemantics: true,
                                    child: Text(
                                      stepLabel,
                                      style: NfType.displayMetric(nf.textSecondary, size: 18),
                                    ),
                                  ),
                                ),
                              ),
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
                        // Precision 11-step instrument progress map (tappable for completed steps)
                        Padding(
                          padding: const EdgeInsets.fromLTRB(NfSpace.xl, 2, NfSpace.xl, NfSpace.xs),
                          child: Row(
                            children: [
                              for (var i = 0; i < totalSteps; i++) ...[
                                Expanded(
                                  flex: i == visIdx ? 2 : 1,
                                  child: GestureDetector(
                                    behavior: HitTestBehavior.opaque,
                                    onTap: i < visIdx
                                        ? () => context.go('/onboarding/${visibleSteps[i]}')
                                        : null,
                                    child: Semantics(
                                      label: 'Step ${i + 1} of $totalSteps',
                                      selected: i == visIdx,
                                      child: Padding(
                                        padding: const EdgeInsets.symmetric(vertical: 6),
                                        child: AnimatedContainer(
                                          duration: NfMotion.effective(context, NfMotion.quick),
                                          height: 3,
                                          decoration: BoxDecoration(
                                            color: i < visIdx
                                                ? nf.mint
                                                : (i == visIdx ? nf.primary : nf.borderDefault),
                                            borderRadius: NfRadius.brPill,
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                                if (i < totalSteps - 1) const SizedBox(width: 4),
                              ],
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                child: _buildHeroContent(nf, l10n, snap),
              ),
              Expanded(
                child: NfStackedSheet(
                  padding: const EdgeInsets.fromLTRB(
                    NfSpace.xl,
                    NfSpace.xl,
                    NfSpace.xl,
                    NfSpace.md,
                  ),
                  child: SingleChildScrollView(
                    child: _buildBodyContent(nf, l10n, snap),
                  ),
                ),
              ),
              SafeArea(
                top: false,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(
                    NfSpace.xl,
                    NfSpace.sm,
                    NfSpace.xl,
                    NfSpace.lg,
                  ),
                  child: _buildPrimaryCta(l10n, boot, snap),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildHeroContent(NfColors nf, AppLocalizations l10n, TunnelSnapshot snap) {
    final links = snap.links.whereType<LinkSnapshot>().toList();
    final readyCount = links.where((l) => l.state == 'ready').length;
    final reduce = MediaQuery.disableAnimationsOf(context);
    return switch (_normalizedStep) {
      'welcome' => Column(
          children: [
            const SizedBox(height: NfSpace.md),
            AnimatedBuilder(
              animation: _heroAnimCtrl,
              builder: (_, _) => NfLogoMark(
                size: 76,
                progress: reduce ? 1.0 : _heroAnimCtrl.value.clamp(0.15, 1.0),
                withBadge: true,
              ),
            ),
            const SizedBox(height: NfSpace.lg),
            Text('NetFuse', style: NfType.titleL(nf.textPrimary)),
            const SizedBox(height: NfSpace.sm),
            NfPill(
              label: readyCount >= 2
                  ? '$readyCount CONNECTIONS DETECTED'
                  : (readyCount == 1
                      ? '1 CONNECTION DETECTED'
                      : 'MULTI-LINK BONDING'),
              tone: readyCount >= 2 ? NfPillTone.bonded : NfPillTone.connecting,
            ),
          ],
        ),
      'how-it-works' => Column(
          children: [
            const SizedBox(height: NfSpace.xs),
            AnimatedBuilder(
              animation: _heroAnimCtrl,
              builder: (_, _) => _HowItWorksDiagram(
                page: _howPage,
                progress: reduce ? 1.0 : _heroAnimCtrl.value,
              ),
            ),
            const SizedBox(height: NfSpace.sm),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                for (var i = 0; i < 3; i++)
                  AnimatedContainer(
                    duration: NfMotion.effective(context, NfMotion.quick),
                    width: i == _howPage ? 20 : 6,
                    height: 6,
                    margin: const EdgeInsets.symmetric(horizontal: 3),
                    decoration: BoxDecoration(
                      color: i == _howPage ? nf.primary : nf.borderStrong,
                      borderRadius: NfRadius.brPill,
                    ),
                  ),
              ],
            ),
          ],
        ),
      'privacy' => const Column(
          children: [
            SizedBox(height: NfSpace.sm),
            NfIllustration(kind: NfIllustrationKind.key, size: 108),
          ],
        ),
      'notifications' => Container(
          margin: const EdgeInsets.only(top: NfSpace.sm),
          padding: const EdgeInsets.all(NfSpace.md),
          decoration: BoxDecoration(
            color: nf.surface2,
            borderRadius: NfRadius.brMd,
            border: Border.all(color: nf.borderDefault),
          ),
          child: Row(
            children: [
              const NfLogoMark(size: 28),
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
                      '$readyCount ${readyCount == 1 ? 'connection' : 'connections'} monitored',
                      style: NfType.labelMono(nf.textSecondary),
                    ),
                  ],
                ),
              ),
              const NfPill(label: 'STATUS', tone: NfPillTone.neutral, showDot: false),
            ],
          ),
        ),
      'vpn' => const Column(
          children: [
            SizedBox(height: NfSpace.sm),
            NfIllustration(kind: NfIllustrationKind.key, size: 108),
          ],
        ),
      'keep-running' => const Column(
          children: [
            SizedBox(height: NfSpace.sm),
            NfIllustration(kind: NfIllustrationKind.battery, size: 108),
          ],
        ),
      'protect-data' => Center(
          child: NfSegArc(
            diameter: 170,
            fraction: 0.0,
            primaryValue: '0 MB',
            subtitle: _cellBudgetMb == null
                ? 'No daily limit'
                : 'of ${_cellBudgetMb! >= 1000 ? '${(_cellBudgetMb! / 1000).toStringAsFixed(1)} GB' : '$_cellBudgetMb MB'}',
          ),
        ),
      'self-test' => Center(
          child: NfTickRing(
            diameter: 156,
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
                  fontSize: 42,
                ),
                Text('of 5', style: NfType.labelMono(nf.textSecondary)),
              ],
            ),
          ),
        ),
      'first-connect' => _buildFirstConnectHero(nf, l10n, snap),
      _ => const Column(
          children: [
            SizedBox(height: NfSpace.md),
            NfLogoMark(size: 52, withBadge: true),
          ],
        ),
    };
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

    final displayPeak = snap.peakDownMbps > 0
        ? snap.peakDownMbps
        : (snap.bondedDownMbps > 10 ? snap.bondedDownMbps * 1.4 : 100.0);
    final rttLabel = snap.bondedRttMs > 0
        ? '${snap.bondedRttMs} ms latency'
        : (snap.activeServerRttMs != null && snap.activeServerRttMs! > 0
            ? '${snap.activeServerRttMs} ms server'
            : 'Live tunnel');

    return Column(
      children: [
        const SizedBox(height: NfSpace.sm),
        NfTickRing(
          diameter: 204,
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
                      fontSize: 54,
                    ),
                    Text('Mbps down', style: NfType.labelMono(nf.textSecondary)),
                    const SizedBox(height: 2),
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
    );
  }

  Widget _buildBodyContent(NfColors nf, AppLocalizations l10n, TunnelSnapshot snap) {
    final boot = ref.watch(bootStateProvider);
    final syncState = ref.watch(diagnosticsSyncProvider);

    return switch (_normalizedStep) {
      'welcome' => Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(l10n.obWelcomeTitle, style: NfType.titleL(nf.textPrimary)),
            const SizedBox(height: NfSpace.sm),
            Text(l10n.obWelcomeBody, style: NfType.bodyM(nf.textSecondary)),
          ],
        ),
      'how-it-works' => SizedBox(
          height: 170,
          child: PageView(
            controller: _howPageCtrl,
            onPageChanged: (i) {
              setState(() => _howPage = i);
              if (!MediaQuery.disableAnimationsOf(context)) {
                _heroAnimCtrl
                  ..reset()
                  ..forward();
              }
            },
            children: [
              _HowCard(title: l10n.obHowCard1Title, body: l10n.obHowCard1Body),
              _HowCard(title: l10n.obHowCard2Title, body: l10n.obHowCard2Body),
              _HowCard(title: l10n.obHowCard3Title, body: l10n.obHowCard3Body),
            ],
          ),
        ),
      'privacy' => Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(l10n.obPrivacyTitle, style: NfType.titleL(nf.textPrimary)),
            const SizedBox(height: NfSpace.sm),
            Text(l10n.obPrivacyBody, style: NfType.bodyM(nf.textSecondary)),
            const SizedBox(height: NfSpace.lg),
            const NfChecklistItem(
              title: 'Encrypted on every connection',
              status: NfCheckStatus.done,
            ),
            const NfChecklistItem(
              title: 'No browsing logs kept',
              status: NfCheckStatus.done,
            ),
            const NfChecklistItem(
              title: 'Usage totals kept for data allowance only',
              status: NfCheckStatus.done,
            ),
            const SizedBox(height: NfSpace.md),
            NfSwitch(
              value: _telemetryOptIn,
              label: l10n.obPrivacyTelemetryToggle,
              supportingText: _telemetryOptIn
                  ? syncState.statusMessage
                  : 'Off by default. Shares app errors, device name/IP, and service logs to localhost when enabled.',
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
      'notifications' => Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(l10n.obNotifTitle, style: NfType.titleL(nf.textPrimary)),
            const SizedBox(height: NfSpace.sm),
            Text(l10n.obNotifBody, style: NfType.bodyM(nf.textSecondary)),
          ],
        ),
      'vpn' => Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(l10n.obVpnTitle, style: NfType.titleL(nf.textPrimary)),
            const SizedBox(height: NfSpace.sm),
            Text(l10n.obVpnBody, style: NfType.bodyM(nf.textSecondary)),
            const SizedBox(height: NfSpace.lg),
            const NfBanner(
              severity: NfBannerSeverity.info,
              title: 'One VPN at a time',
              message:
                  'Android allows one active VPN. Starting NetFuse switches any other VPN off.',
            ),
          ],
        ),
      'keep-running' => _buildKeepRunningBody(nf, l10n, boot),
      'connections' => _buildFindConnectionsBody(nf, l10n, boot),
      'protect-data' => Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(l10n.obProtectDataTitle, style: NfType.titleL(nf.textPrimary)),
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
            const SizedBox(height: NfSpace.lg),
            NfSlider(
              valueMb: _cellBudgetMb,
              onChanged: (v) => setState(() => _cellBudgetMb = v),
            ),
            const SizedBox(height: NfSpace.md),
            NfSwitch(
              value: _avoidRoaming,
              label: 'Don’t use mobile data while roaming',
              onChanged: (v) => setState(() => _avoidRoaming = v),
            ),
            const SizedBox(height: NfSpace.sm),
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
                    onPressed: () =>
                        setState(() => _wifiSlowMbps = (_wifiSlowMbps - 5).clamp(5, 100)),
                  ),
                  const SizedBox(width: NfSpace.md),
                  Text('$_wifiSlowMbps Mbps', style: NfType.labelMono(nf.textPrimary)),
                  const SizedBox(width: NfSpace.md),
                  NfButton(
                    label: '+5 Mbps',
                    size: NfButtonSize.small,
                    variant: NfButtonVariant.tonal,
                    onPressed: () =>
                        setState(() => _wifiSlowMbps = (_wifiSlowMbps + 5).clamp(5, 100)),
                  ),
                ],
              ),
            ],
          ],
        ),
      'server' => Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(l10n.obChooseServerTitle, style: NfType.titleL(nf.textPrimary)),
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
        ),
      'self-test' => _buildSelfTestBody(nf, l10n),
      'first-connect' => _buildFirstConnectBody(nf, l10n, snap),
      _ => const SizedBox.shrink(),
    };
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
        Text(title, style: NfType.titleL(nf.textPrimary)),
        const SizedBox(height: NfSpace.xs),
        Text(subtitle, style: NfType.bodyM(nf.textSecondary)),
        const SizedBox(height: NfSpace.lg),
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
          const SizedBox(height: NfSpace.lg),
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

  Widget _buildKeepRunningBody(NfColors nf, AppLocalizations l10n, AppBootState boot) {
    final guide = ref.read(oemGuideRepositoryProvider).forBrand(boot.deviceBrand);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(l10n.obKeepRunningTitle, style: NfType.titleL(nf.textPrimary)),
        const SizedBox(height: NfSpace.xs),
        Text(l10n.obKeepRunningBody, style: NfType.bodyM(nf.textSecondary)),
        const SizedBox(height: NfSpace.md),
        Row(
          children: [
            NfPill(label: guide.displayName, tone: NfPillTone.info),
            const SizedBox(width: NfSpace.sm),
            NfPill(
              label: boot.batteryOptimizationExempt ? 'UNRESTRICTED' : 'ACTION NEEDED',
              tone: boot.batteryOptimizationExempt
                  ? NfPillTone.bonded
                  : NfPillTone.degraded,
            ),
          ],
        ),
        const SizedBox(height: NfSpace.md),
        for (var i = 0; i < guide.steps.length; i++)
          NfChecklistItem(
            title: 'Step ${i + 1}',
            subtitle: guide.steps[i],
            status: boot.batteryOptimizationExempt
                ? NfCheckStatus.done
                : NfCheckStatus.attention,
          ),
      ],
    );
  }

  Widget _buildFindConnectionsBody(NfColors nf, AppLocalizations l10n, AppBootState boot) {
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
              child: Text(l10n.obFindLinksTitle, style: NfType.titleL(nf.textPrimary)),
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
            style: NfType.bodyM(nf.mint),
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
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(l10n.obSelfTestTitle, style: NfType.titleL(nf.textPrimary)),
        const SizedBox(height: NfSpace.md),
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
    );
  }

  Widget _buildPrimaryCta(
    AppLocalizations l10n,
    AppBootState boot,
    TunnelSnapshot snap,
  ) {
    return switch (_normalizedStep) {
      'welcome' => NfButton(
          label: l10n.actionGetStarted,
          size: NfButtonSize.large,
          expand: true,
          onPressed: _goNext,
        ),
      'how-it-works' => NfButton(
          label: _howPage < 2 ? l10n.actionNext : l10n.actionContinue,
          size: NfButtonSize.large,
          expand: true,
          onPressed: () {
            if (_howPage < 2) {
              unawaited(
                _howPageCtrl.nextPage(
                  duration: NfMotion.base,
                  curve: NfMotion.standard,
                ),
              );
            } else {
              _goNext();
            }
          },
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
            NfButton(
              label: l10n.actionAllowNotifications,
              size: NfButtonSize.large,
              expand: true,
              onPressed: () => unawaited(_requestNotificationPermission()),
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
}

class _HowCard extends StatelessWidget {
  const _HowCard({required this.title, required this.body});
  final String title;
  final String body;

  @override
  Widget build(BuildContext context) {
    final nf = context.nf;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(title, style: NfType.titleL(nf.textPrimary)),
        const SizedBox(height: NfSpace.sm),
        Text(body, style: NfType.bodyM(nf.textSecondary)),
      ],
    );
  }
}

/// Precision geometric instrument diagram for OB-02 (no generic Material icons).
class _HowItWorksDiagram extends StatelessWidget {
  const _HowItWorksDiagram({required this.page, required this.progress});

  final int page;
  final double progress;

  @override
  Widget build(BuildContext context) {
    final nf = context.nf;
    return ExcludeSemantics(
      child: RepaintBoundary(
        child: CustomPaint(
          size: const Size(220, 96),
          painter: _HowItWorksPainter(
            page: page,
            progress: progress.clamp(0.0, 1.0),
            primary: nf.primary,
            mint: nf.mint,
            amber: nf.amber,
            coral: nf.coral,
            muted: nf.borderStrong,
          ),
        ),
      ),
    );
  }
}

class _HowItWorksPainter extends CustomPainter {
  const _HowItWorksPainter({
    required this.page,
    required this.progress,
    required this.primary,
    required this.mint,
    required this.amber,
    required this.coral,
    required this.muted,
  });

  final int page;
  final double progress;
  final Color primary;
  final Color mint;
  final Color amber;
  final Color coral;
  final Color muted;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;

    final trackPaint = Paint()
      ..color = muted.withValues(alpha: 0.35)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.0
      ..strokeCap = StrokeCap.round;

    if (page == 0) {
      // Three connections converging smoothly into one bonded stream
      for (var i = 0; i < 3; i++) {
        final y0 = h * (0.24 + i * 0.26);
        final p = Path()
          ..moveTo(w * 0.10, y0)
          ..cubicTo(w * 0.35, y0, w * 0.42, h * 0.50, w * 0.58, h * 0.50)
          ..lineTo(w * 0.90, h * 0.50);
        canvas.drawPath(p, trackPaint);
        final active = Paint()
          ..color = i == 0 ? primary : (i == 1 ? mint : amber)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.6
          ..strokeCap = StrokeCap.round;
        for (final m in p.computeMetrics()) {
          canvas.drawPath(m.extractPath(0, m.length * progress), active);
        }
      }
      canvas.drawCircle(Offset(w * 0.90, h * 0.50), 4.5, Paint()..color = mint);
    } else if (page == 1) {
      // One line breaks while backup line carries traffic seamlessly
      canvas.drawLine(
        Offset(w * 0.12, h * 0.30),
        Offset(w * 0.44, h * 0.30),
        Paint()
          ..color = coral.withValues(alpha: 0.7)
          ..strokeWidth = 2.4
          ..strokeCap = StrokeCap.round,
      );
      canvas.drawLine(
        Offset(w * 0.42, h * 0.22),
        Offset(w * 0.50, h * 0.38),
        Paint()
          ..color = coral
          ..strokeWidth = 2.4
          ..strokeCap = StrokeCap.round,
      );
      final reroute = Path()
        ..moveTo(w * 0.12, h * 0.70)
        ..cubicTo(w * 0.40, h * 0.70, w * 0.54, h * 0.52, w * 0.88, h * 0.52);
      canvas.drawPath(reroute, trackPaint);
      for (final m in reroute.computeMetrics()) {
        canvas.drawPath(
          m.extractPath(0, m.length * progress),
          Paint()
            ..color = mint
            ..style = PaintingStyle.stroke
            ..strokeWidth = 3.0
            ..strokeCap = StrokeCap.round,
        );
      }
    } else {
      // Precision Smart-mode arc settling on optimal choice
      final center = Offset(w / 2, h * 0.80);
      const radius = 54.0;
      const total = 24;
      final lit = (progress * 17).round();
      for (var i = 0; i < total; i++) {
        final a = math.pi + (math.pi * i / (total - 1));
        final p1 = Offset(center.dx + math.cos(a) * (radius - 10), center.dy + math.sin(a) * (radius - 10));
        final p2 = Offset(center.dx + math.cos(a) * radius, center.dy + math.sin(a) * radius);
        canvas.drawLine(
          p1,
          p2,
          Paint()
            ..color = i < lit ? mint : muted.withValues(alpha: 0.35)
            ..strokeWidth = 2.4
            ..strokeCap = StrokeCap.round,
        );
      }
      final needleAngle = math.pi + (math.pi * (lit / total));
      canvas.drawLine(
        center,
        Offset(center.dx + math.cos(needleAngle) * 34, center.dy + math.sin(needleAngle) * 34),
        Paint()
          ..color = primary
          ..strokeWidth = 2.6
          ..strokeCap = StrokeCap.round,
      );
      canvas.drawCircle(center, 4, Paint()..color = primary);
    }
  }

  @override
  bool shouldRepaint(_HowItWorksPainter old) =>
      old.page != page || old.progress != progress;
}
