import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/l10n/app_localizations.dart';
import '../../core/router/boot_state.dart';
import '../../core/theme/theme.dart';
import '../../core/widgets/widgets.dart';
import '../../data/bridge/bond_api.g.dart';
import '../../data/bridge/bridge_providers.dart';
import '../../data/bridge/fake_bond_host_api.dart';
import '../../data/repositories/repositories.dart';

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

class _OnboardingScreenState extends ConsumerState<OnboardingScreen> {
  // OB-02 pager
  final PageController _howPageCtrl = PageController();
  int _howPage = 0;

  // OB-03 telemetry opt-in (off by default)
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
  bool _serversFailed = false;

  // OB-10 self-test
  final Map<String, SelfTestStepEvent> _selfTestResults = {};
  StreamSubscription<SelfTestStepEvent>? _selfTestSub;
  bool _selfTestStarted = false;

  // OB-11 first connect
  bool _connectTapped = false;

  int get _stepIndex {
    final idx = onboardingStepOrder.indexOf(widget.step);
    return idx < 0 ? 0 : idx;
  }

  @override
  void initState() {
    super.initState();
    _enterStep(widget.step);
  }

  @override
  void didUpdateWidget(OnboardingScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.step != widget.step) {
      _enterStep(widget.step);
    }
  }

  void _enterStep(String step) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      unawaited(ref.read(bootStateProvider.notifier).setOnboardingStep(step));
      if (step == 'server') {
        unawaited(_loadServers());
      }
      if (step == 'self-test' && !_selfTestStarted) {
        _startSelfTest();
      }
    });
  }

  Future<void> _loadServers() async {
    final repo = ref.read(serverRepositoryProvider);
    try {
      final list = await repo.fetchServers();
      if (mounted) setState(() => _servers = list);
    } on Object {
      if (mounted) {
        setState(() {
          _serversFailed = true;
          _servers = repo.cachedServers();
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
    final next = _nextStepAfter(widget.step);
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
    final prev = _prevStepBefore(widget.step);
    if (prev == null) {
      unawaited(SystemNavigator.pop());
    } else {
      context.go('/onboarding/$prev');
    }
  }

  GlowKind _glowForStep() {
    if (_stepIndex <= 1) return GlowKind.connecting;
    if (_stepIndex <= 5) return GlowKind.idle;
    if (_stepIndex <= 8) return GlowKind.connecting;
    return GlowKind.bonded;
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
              'Without this, NetFuse can’t combine connections. You can still explore with realistic sample data.',
          illustration: NfIllustrationKind.key,
          supportCode: 'VPN-001',
          primaryLabel: l10n.actionTryAgain,
          onPrimary: () {
            Navigator.of(context).pop();
            unawaited(_handleVpnRequest());
          },
          secondaryLabel: l10n.actionExploreSampleData,
          onSecondary: () async {
            Navigator.of(context).pop();
            await ref
                .read(bootStateProvider.notifier)
                .completeOnboarding(sampleData: true);
            if (mounted) context.go('/home');
          },
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final nf = context.nf;
    final l10n = AppLocalizations.of(context);
    final isSkippable = skippableOnboardingSteps.contains(widget.step);
    final stepNum = (_stepIndex + 1).clamp(1, 10);
    final stepLabel = '${stepNum.toString().padLeft(2, '0')} / 10';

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
              // Shared onboarding top bar + glow hero
              NfGlowCard(
                kind: _glowForStep(),
                minHeight: widget.step == 'welcome' || widget.step == 'first-connect'
                    ? 340
                    : 220,
                bottomPadding: NfSpace.s32 + NfSpace.xs,
                topAppBar: SafeArea(
                  bottom: false,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: NfSpace.md),
                    child: SizedBox(
                      height: 56,
                      child: Row(
                        children: [
                          if (widget.step != 'welcome')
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
                                label: 'Step $stepNum of 10',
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
                              label: widget.step == 'how-it-works'
                                  ? l10n.actionSkipIntro
                                  : l10n.actionSkip,
                              size: NfButtonSize.small,
                              variant: NfButtonVariant.ghost,
                              onPressed: () {
                                if (widget.step == 'protect-data') {
                                  unawaited(_applyDataDefaultsAndContinue());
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
                  ),
                ),
                child: _buildHeroContent(nf, l10n),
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
                    child: _buildBodyContent(nf, l10n),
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
                  child: _buildPrimaryCta(l10n),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildHeroContent(NfColors nf, AppLocalizations l10n) {
    return switch (widget.step) {
      'welcome' => Column(
          children: [
            const SizedBox(height: NfSpace.md),
            TweenAnimationBuilder<double>(
              tween: Tween(
                begin: MediaQuery.disableAnimationsOf(context) ? 186 : 0,
                end: 186,
              ),
              duration: NfMotion.effective(context, NfMotion.ring),
              builder: (_, val, _) => NfDotNumeral(
                value: val.round().toString(),
                fontSize: 78,
                semanticLabel: '186 megabits per second example',
              ),
            ),
            const SizedBox(height: NfSpace.sm),
            const NfLogoMark(size: 46),
            const SizedBox(height: NfSpace.sm),
            const NfPill(label: 'WI-FI + MOBILE', tone: NfPillTone.connecting),
          ],
        ),
      'how-it-works' => Column(
          children: [
            const SizedBox(height: NfSpace.sm),
            NfIcon(
              switch (_howPage) {
                0 => NfIconData.links,
                1 => NfIconData.shield,
                _ => NfIconData.sparkle,
              },
              size: 44,
              color: nf.primary,
            ),
            const SizedBox(height: NfSpace.md),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                for (var i = 0; i < 3; i++)
                  Container(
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
                    Text('NetFuse · Bonded', style: NfType.bodyS(nf.textPrimary, weight: FontWeight.w500)),
                    Text('Wi-Fi + Mobile · 186 Mbps', style: NfType.labelMono(nf.textSecondary)),
                  ],
                ),
              ),
              const NfPill(label: 'DISCONNECT', tone: NfPillTone.neutral, showDot: false),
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
      'first-connect' => _buildFirstConnectHero(nf, l10n),
      _ => const Column(
          children: [
            SizedBox(height: NfSpace.md),
            NfLogoMark(size: 52, withBadge: true),
          ],
        ),
    };
  }

  Widget _buildFirstConnectHero(NfColors nf, AppLocalizations l10n) {
    final snapAsync = ref.watch(tunnelSnapshotStreamProvider);
    final snap = snapAsync.valueOrNull ?? FakeBondHostApi.buildIdleSnapshot();
    final isBonded = snap.phase == TunnelPhase.bonded;
    final isSingle = snap.phase == TunnelPhase.singlePath;

    return Column(
      children: [
        const SizedBox(height: NfSpace.sm),
        NfTickRing(
          diameter: 210,
          value: isBonded || isSingle ? snap.bondedDownMbps : 0,
          peak: 231,
          activeColor: isBonded ? nf.mint : nf.sky,
          center: isBonded || isSingle
              ? Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    NfDotNumeral(
                      value: snap.bondedDownMbps.round().toString(),
                      fontSize: 58,
                    ),
                    Text('Mbps down', style: NfType.labelMono(nf.textSecondary)),
                  ],
                )
              : NfConnectOrb(
                  phase: snap.phase,
                  onConnect: () {
                    setState(() => _connectTapped = true);
                    unawaited(ref.read(bondHostPortProvider).connect(_selectedServer));
                  },
                  onCancel: () => ref.read(bondHostPortProvider).disconnect(),
                  progressCaption: switch (snap.phase) {
                    TunnelPhase.discoveringLinks => 'Finding connections… 2 found',
                    TunnelPhase.handshaking => 'Securing tunnel…',
                    _ => 'Preparing…',
                  },
                ),
        ),
        const SizedBox(height: NfSpace.md),
        NfPill(
          label: isBonded
              ? l10n.pillBonded(2)
              : (isSingle ? l10n.pillOneLink : snap.phase.name.toUpperCase()),
          tone: isBonded
              ? NfPillTone.bonded
              : (isSingle ? NfPillTone.info : NfPillTone.connecting),
        ),
      ],
    );
  }

  Widget _buildBodyContent(NfColors nf, AppLocalizations l10n) {
    final boot = ref.watch(bootStateProvider);

    return switch (widget.step) {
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
            onPageChanged: (i) => setState(() => _howPage = i),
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
            const NfChecklistItem(title: 'Encrypted on every connection', status: NfCheckStatus.done),
            const NfChecklistItem(title: 'No browsing logs kept', status: NfCheckStatus.done),
            const NfChecklistItem(title: 'Usage totals kept for data allowance only', status: NfCheckStatus.done),
            const SizedBox(height: NfSpace.md),
            NfSwitch(
              value: _telemetryOptIn,
              label: l10n.obPrivacyTelemetryToggle,
              supportingText: 'Off by default. Aggregate health metrics only.',
              onChanged: (v) {
                setState(() => _telemetryOptIn = v);
                unawaited(
                  ref
                      .read(appSettingsProvider.notifier)
                      .update((s) => s.copyWith(telemetryOptIn: v)),
                );
              },
            ),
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
              label: 'Use mobile data only when Wi-Fi is slow',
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
            Text(l10n.obChooseServerTitle, style: NfType.titleL(nf.textPrimary)),
            const SizedBox(height: NfSpace.sm),
            if (_serversFailed) ...[
              const NfBanner(
                severity: NfBannerSeverity.warning,
                title: 'Couldn’t load servers',
                message: 'Using the last known region list.',
              ),
              const SizedBox(height: NfSpace.md),
            ],
            for (final s in _servers) ...[
              NfRadioCard(
                title: s.name,
                subtitle: s.country,
                trailingMono: '${s.rttMs} ms',
                loadFraction: s.loadPercent / 100.0,
                selected: _selectedServer == s.id,
                onTap: () => setState(() => _selectedServer = s.id),
              ),
              const SizedBox(height: NfSpace.sm),
            ],
          ],
        ),
      'self-test' => _buildSelfTestBody(nf, l10n),
      'first-connect' => Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              _connectTapped ? l10n.obFirstConnectTitle : 'Ready for your first connection',
              style: NfType.titleL(nf.textPrimary),
            ),
            const SizedBox(height: NfSpace.sm),
            Text(
              l10n.obFirstConnectBody,
              style: NfType.bodyM(nf.textSecondary),
            ),
          ],
        ),
      _ => const SizedBox.shrink(),
    };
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
        NfPill(label: guide.displayName, tone: NfPillTone.info),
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
    final snap = ref.watch(tunnelSnapshotStreamProvider).valueOrNull ??
        FakeBondHostApi.buildIdleSnapshot();
    final links = snap.links.whereType<LinkSnapshot>().toList();
    final hasWifi = links.any((l) => l.transport == LinkTransport.wifi);
    final hasCell = links.any((l) => l.transport == LinkTransport.cellular);
    final hasEth = links.any((l) => l.transport == LinkTransport.ethernet);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(l10n.obFindLinksTitle, style: NfType.titleL(nf.textPrimary)),
        const SizedBox(height: NfSpace.xs),
        if (links.length >= 2)
          Text(
            l10n.obFindLinksReadyMulti(links.length),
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
          subtitle: hasWifi ? 'Home Wi-Fi 5 GHz · Ready' : 'Not detected',
          status: hasWifi ? NfCheckStatus.done : NfCheckStatus.pending,
        ),
        NfChecklistItem(
          title: 'Mobile data',
          subtitle: hasCell ? 'Jio 5G · Ready (Backup default)' : 'Not detected',
          status: hasCell ? NfCheckStatus.done : NfCheckStatus.pending,
        ),
        NfChecklistItem(
          title: 'USB Ethernet',
          subtitle: hasEth ? 'USB-C Gigabit · Ready' : 'Optional. Plug in an adapter to add it.',
          status: hasEth ? NfCheckStatus.done : NfCheckStatus.pending,
        ),
        const NfChecklistItem(
          title: 'Bluetooth',
          subtitle: 'Experimental. Low speed. Used as backup.',
          status: NfCheckStatus.pending,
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

  Widget _buildPrimaryCta(AppLocalizations l10n) {
    return switch (widget.step) {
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
              onPressed: _goNext,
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
            NfButton(
              label: l10n.actionOpenBatterySettings,
              size: NfButtonSize.large,
              expand: true,
              onPressed: () async {
                await ref.read(bondHostPortProvider).openBatterySettings();
                await ref.read(bootStateProvider.notifier).refreshNativeFlags();
                _goNext();
              },
            ),
            const SizedBox(height: NfSpace.xs),
            NfButton(
              label: l10n.actionSkipForNow,
              variant: NfButtonVariant.ghost,
              expand: true,
              onPressed: _goNext,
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
      'first-connect' => NfButton(
          label: l10n.actionGoToHome,
          size: NfButtonSize.large,
          expand: true,
          onPressed: _goNext,
        ),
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
