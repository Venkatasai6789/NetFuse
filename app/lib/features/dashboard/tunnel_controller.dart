import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/error/app_failure.dart';
import '../../core/l10n/app_localizations.dart';
import '../../core/theme/theme.dart';
import '../../core/widgets/nf_primitives.dart';
import '../../data/bridge/bond_api.g.dart';
import '../../data/bridge/bridge_providers.dart';
import '../../data/bridge/fake_bond_host_api.dart';
import '../errors/error_presenter_host.dart';

enum Freshness { live, stale, lost }

Freshness freshnessOf(Duration age) => age < NfTiming.staleThreshold
    ? Freshness.live
    : (age < NfTiming.lostThreshold ? Freshness.stale : Freshness.lost);

/// Pure collapsing-hero progress function (NAV §5.3):
/// 0..8 dp -> 0.0 (full hero); 8..160 dp -> 0.0..1.0; >=160 dp -> 1.0 (56 dp compact bar).
double heroProgress(double scrollOffset) =>
    ((scrollOffset - 8.0) / (160.0 - 8.0)).clamp(0.0, 1.0);

enum HomeControlKind { connect, cancel, disconnect, retry, none }

enum HomeLinksAreaKind { readySummary, skeleton, live, greyed }

@immutable
class HomeVm {
  const HomeVm({
    required this.pillText,
    required this.pillTone,
    required this.glow,
    required this.control,
    required this.linksArea,
    required this.showSpeedRing,
  });

  final String pillText;
  final NfPillTone pillTone;
  final GlowKind glow;
  final HomeControlKind control;
  final HomeLinksAreaKind linksArea;
  final bool showSpeedRing;
}

/// Exhaustive NAV §6 State Matrix switch over all 10 [TunnelPhase] values.
HomeVm homeVmFor(TunnelSnapshot s, AppLocalizations l10n) {
  final links = s.links.whereType<LinkSnapshot>().toList();
  final activeCount =
      links.where((l) => l.state == 'ready' && l.role != LinkRole.disabled).length;
  final totalCount = links.isEmpty ? 2 : links.length;
  final isSecurity = s.activeError?.code == 'SEC-001';
  final isSmartBestSingle =
      s.phase == TunnelPhase.bonded && s.strategy == 'best-single';

  return switch (s.phase) {
    TunnelPhase.idle => HomeVm(
        pillText: l10n.pillOffline,
        pillTone: NfPillTone.neutral,
        glow: GlowKind.idle,
        control: HomeControlKind.connect,
        linksArea: HomeLinksAreaKind.readySummary,
        showSpeedRing: false,
      ),
    TunnelPhase.preparing => HomeVm(
        pillText: l10n.pillConnecting,
        pillTone: NfPillTone.connecting,
        glow: GlowKind.connecting,
        control: HomeControlKind.cancel,
        linksArea: HomeLinksAreaKind.skeleton,
        showSpeedRing: false,
      ),
    TunnelPhase.discoveringLinks => HomeVm(
        pillText: l10n.pillFindingLinks,
        pillTone: NfPillTone.connecting,
        glow: GlowKind.connecting,
        control: HomeControlKind.cancel,
        linksArea: HomeLinksAreaKind.live,
        showSpeedRing: false,
      ),
    TunnelPhase.handshaking => HomeVm(
        pillText: l10n.pillSecuring,
        pillTone: NfPillTone.connecting,
        glow: GlowKind.connecting,
        control: HomeControlKind.cancel,
        linksArea: HomeLinksAreaKind.live,
        showSpeedRing: false,
      ),
    TunnelPhase.bonded => HomeVm(
        pillText: isSmartBestSingle
            ? l10n.pillBestLinkOnly
            : l10n.pillBonded(activeCount > 0 ? activeCount : 2),
        pillTone: isSmartBestSingle ? NfPillTone.info : NfPillTone.bonded,
        glow: isSmartBestSingle ? GlowKind.singlePath : GlowKind.bonded,
        control: HomeControlKind.disconnect,
        linksArea: HomeLinksAreaKind.live,
        showSpeedRing: true,
      ),
    TunnelPhase.degraded => HomeVm(
        pillText: l10n.pillDegraded(activeCount > 0 ? activeCount : 1, totalCount),
        pillTone: NfPillTone.degraded,
        glow: GlowKind.degraded,
        control: HomeControlKind.disconnect,
        linksArea: HomeLinksAreaKind.live,
        showSpeedRing: true,
      ),
    TunnelPhase.singlePath => HomeVm(
        pillText: l10n.pillOneLink,
        pillTone: NfPillTone.info,
        glow: GlowKind.singlePath,
        control: HomeControlKind.disconnect,
        linksArea: HomeLinksAreaKind.live,
        showSpeedRing: true,
      ),
    TunnelPhase.reconnecting => HomeVm(
        pillText: l10n.pillReconnecting,
        pillTone: NfPillTone.degraded,
        glow: GlowKind.reconnecting,
        control: HomeControlKind.cancel,
        linksArea: HomeLinksAreaKind.live,
        showSpeedRing: false,
      ),
    TunnelPhase.failed => HomeVm(
        pillText: l10n.pillFailed,
        pillTone: NfPillTone.failed,
        glow: isSecurity ? GlowKind.security : GlowKind.failed,
        control: HomeControlKind.retry,
        linksArea: HomeLinksAreaKind.greyed,
        showSpeedRing: false,
      ),
    TunnelPhase.disconnecting => HomeVm(
        pillText: l10n.pillDisconnecting,
        pillTone: NfPillTone.neutral,
        glow: GlowKind.idle,
        control: HomeControlKind.none,
        linksArea: HomeLinksAreaKind.greyed,
        showSpeedRing: false,
      ),
  };
}

@immutable
class TunnelUiState {
  const TunnelUiState({
    required this.snapshot,
    required this.lastUpdated,
    this.freshness = Freshness.live,
    this.showUploadAxis = false,
    this.showSlowConnectHint = false,
    this.lastSession,
    this.dismissedBanners = const {},
  });

  final TunnelSnapshot snapshot;
  final DateTime lastUpdated;
  final Freshness freshness;
  final bool showUploadAxis;
  final bool showSlowConnectHint;
  final SessionSummaryDto? lastSession;
  final Set<String> dismissedBanners;

  TunnelUiState copyWith({
    TunnelSnapshot? snapshot,
    DateTime? lastUpdated,
    Freshness? freshness,
    bool? showUploadAxis,
    bool? showSlowConnectHint,
    SessionSummaryDto? lastSession,
    Set<String>? dismissedBanners,
  }) =>
      TunnelUiState(
        snapshot: snapshot ?? this.snapshot,
        lastUpdated: lastUpdated ?? this.lastUpdated,
        freshness: freshness ?? this.freshness,
        showUploadAxis: showUploadAxis ?? this.showUploadAxis,
        showSlowConnectHint: showSlowConnectHint ?? this.showSlowConnectHint,
        lastSession: lastSession ?? this.lastSession,
        dismissedBanners: dismissedBanners ?? this.dismissedBanners,
      );
}

final tunnelClockProvider = Provider<DateTime Function()>((ref) => DateTime.now);

class TunnelController extends Notifier<TunnelUiState> {
  StreamSubscription<TunnelSnapshot>? _snapSub;
  StreamSubscription<ErrorEvent>? _errSub;
  Timer? _freshnessTimer;
  Timer? _slowConnectTimer;
  TunnelPhase? _prevPhase;

  @override
  TunnelUiState build() {
    final port = ref.watch(bondHostPortProvider);
    final now = ref.read(tunnelClockProvider)();
    _snapSub?.cancel();
    _errSub?.cancel();
    _freshnessTimer?.cancel();
    _slowConnectTimer?.cancel();

    _snapSub = port.snapshots.listen(_onSnapshot);
    _errSub = port.errors.listen(_onErrorEvent);

    unawaited(_syncInitial(port));
    _freshnessTimer = Timer.periodic(NfTiming.liveChartTick, (_) => checkFreshness());

    ref.onDispose(() {
      unawaited(_snapSub?.cancel());
      unawaited(_errSub?.cancel());
      _freshnessTimer?.cancel();
      _slowConnectTimer?.cancel();
    });

    return TunnelUiState(
      snapshot: FakeBondHostApi.buildIdleSnapshot(),
      lastUpdated: now,
    );
  }

  Future<void> _syncInitial(dynamic port) async {
    final snap = await ref.read(bondHostPortProvider).currentSnapshot();
    final session = await ref.read(bondHostPortProvider).getLastSessionSummary();
    state = state.copyWith(
      snapshot: snap,
      lastUpdated: ref.read(tunnelClockProvider)(),
      freshness: Freshness.live,
      lastSession: session,
    );
  }

  void _onSnapshot(TunnelSnapshot snap) {
    final now = ref.read(tunnelClockProvider)();
    final prev = _prevPhase;
    _prevPhase = snap.phase;

    if (snap.phase == TunnelPhase.bonded && prev != TunnelPhase.bonded) {
      unawaited(NfHaptics.bonded());
      _slowConnectTimer?.cancel();
      if (prev == TunnelPhase.degraded) {
        ref.read(toastProvider.notifier).show('Back to 2 connections');
      }
    } else if (snap.phase == TunnelPhase.degraded && prev == TunnelPhase.bonded) {
      unawaited(NfHaptics.linkLost());
    } else if (snap.phase == TunnelPhase.failed) {
      unawaited(NfHaptics.error());
      _slowConnectTimer?.cancel();
    }

    final isConnecting = snap.phase == TunnelPhase.preparing ||
        snap.phase == TunnelPhase.discoveringLinks ||
        snap.phase == TunnelPhase.handshaking;

    if (!isConnecting) {
      _slowConnectTimer?.cancel();
    }

    state = state.copyWith(
      snapshot: snap,
      lastUpdated: now,
      freshness: Freshness.live,
      showSlowConnectHint: isConnecting ? state.showSlowConnectHint : false,
    );
  }

  void _onErrorEvent(ErrorEvent evt) {
    final failure = failureFromCode(evt.code, rawContext: evt.context);
    ref.read(errorLogProvider.notifier).record(failure);
    if (failure is HandshakeRejected ||
        failure is NoUsableLinks ||
        failure is QuotaExceeded ||
        (failure is ServerUnreachable && failure.exhausted)) {
      ref.read(activeFailureProvider.notifier).state = failure;
    } else if (failure is ServerBusy) {
      ref.read(toastProvider.notifier).show('Switching to a faster server');
    } else if (failure is UsbAdapterNotRecognised) {
      ref.read(toastProvider.notifier).show('Adapter not recognised');
    }
  }

  /// Checks staleness against [tunnelClockProvider]. Exposed for deterministic fake-clock tests.
  void checkFreshness() {
    if (state.snapshot.phase == TunnelPhase.idle) return;
    final age = ref.read(tunnelClockProvider)().difference(state.lastUpdated);
    final next = freshnessOf(age);
    if (next != state.freshness) {
      state = state.copyWith(freshness: next);
      if (next == Freshness.lost) {
        unawaited(reattachService());
      }
    }
  }

  Future<void> reattachService() async {
    final snap = await ref.read(bondHostPortProvider).currentSnapshot();
    state = state.copyWith(
      snapshot: snap,
      lastUpdated: ref.read(tunnelClockProvider)(),
      freshness: Freshness.live,
    );
  }

  Future<void> connect(String serverId) async {
    _slowConnectTimer?.cancel();
    _slowConnectTimer = Timer(NfTiming.slowConnectHint, () {
      state = state.copyWith(showSlowConnectHint: true);
    });
    await ref.read(bondHostPortProvider).connect(serverId);
  }

  Future<void> disconnect() async {
    _slowConnectTimer?.cancel();
    await ref.read(bondHostPortProvider).disconnect();
    final summary = await ref.read(bondHostPortProvider).getLastSessionSummary();
    state = state.copyWith(lastSession: summary, showSlowConnectHint: false);
  }

  Future<void> forceBonding() async {
    await ref.read(bondHostPortProvider).forceBonding(10);
  }

  void toggleRateAxis() {
    unawaited(NfHaptics.detent());
    state = state.copyWith(showUploadAxis: !state.showUploadAxis);
  }

  void dismissBanner(String code) {
    ref.read(bannerCooldownProvider).recordDismiss(code);
    state = state.copyWith(
      dismissedBanners: {...state.dismissedBanners, code},
    );
  }

  void setVisible(bool visible) {
    ref.read(bondHostPortProvider).setUiVisible(visible);
    if (visible) {
      unawaited(reattachService());
    }
  }
}

final tunnelControllerProvider =
    NotifierProvider<TunnelController, TunnelUiState>(TunnelController.new);
