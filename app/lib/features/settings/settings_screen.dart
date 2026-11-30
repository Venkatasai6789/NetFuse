import 'dart:async';

import 'package:flutter/foundation.dart';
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
import '../../data/diagnostics/diagnostics_sync_service.dart';
import '../../data/repositories/repositories.dart';
import '../dashboard/tunnel_controller.dart';
import '../errors/error_presenter_host.dart';

/// Hidden placeholder flag for per-app routing (ADR-0001 D6).
const bool kPerAppRoutingEnabled = false;

/// S-50 · Settings tab root.
class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key, this.scrollController});

  final ScrollController? scrollController;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final nf = context.nf;
    final l10n = AppLocalizations.of(context);
    final uiState = ref.watch(tunnelControllerProvider);
    final boot = ref.watch(bootStateProvider);
    final settings = ref.watch(appSettingsProvider);
    final vm = homeVmFor(uiState.snapshot, l10n);

    return SingleChildScrollView(
      controller: scrollController,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          NfTabHero(
            kind: vm.glow,
            title: l10n.tabSettings,
            subtitleWidget: NfPill(label: vm.pillText, tone: vm.pillTone),
          ),
          NfStackedSheet(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (!boot.vpnPermissionGranted) ...[
                  NfBanner(
                    severity: NfBannerSeverity.actionable,
                    title: 'VPN permission missing',
                    message: 'Grant Android VPN permission so NetFuse can combine your connections.',
                    actionLabel: l10n.actionGrantPermission,
                    onAction: () async {
                      await ref.read(bondHostPortProvider).requestVpnPermission();
                      await ref.read(bootStateProvider.notifier).refreshNativeFlags();
                      if (context.mounted && ref.read(bootStateProvider).vpnPermissionGranted) {
                        ref.read(toastProvider.notifier).show('VPN permission granted');
                      }
                    },
                  ),
                  const SizedBox(height: NfSpace.md),
                ],
                _SettingsGroup(
                  title: 'Connection',
                  children: [
                    NfListRow(
                      leadingIcon: NfIconData.server,
                      title: 'Server region',
                      subtitle: uiState.snapshot.activeServerName ?? 'Automatic',
                      trailingValue: uiState.snapshot.activeServerRttMs != null
                          ? '${uiState.snapshot.activeServerRttMs} ms'
                          : null,
                      showChevron: true,
                      onTap: () => context.push('/settings/region'),
                    ),
                    NfListRow(
                      leadingIcon: NfIconData.shield,
                      title: 'Failure mode',
                      subtitle: settings.strictFailMode
                          ? 'Strict privacy (block traffic)'
                          : 'Keep me online (default)',
                      showChevron: true,
                      onTap: () => context.push('/settings/failure-mode'),
                    ),
                    NfListRow(
                      leadingIcon: NfIconData.battery,
                      title: 'Keep NetFuse running',
                      subtitle: boot.batteryOptimizationExempt
                          ? 'Background access allowed'
                          : '${boot.deviceBrand} battery guide',
                      statusLabel: boot.batteryOptimizationExempt ? 'Ready' : 'Review',
                      statusTone: boot.batteryOptimizationExempt
                          ? NfRowStatusTone.normal
                          : NfRowStatusTone.degraded,
                      showChevron: true,
                      onTap: () => context.push('/settings/keep-running'),
                    ),
                    Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: NfSpace.lg,
                        vertical: NfSpace.sm,
                      ),
                      child: NfSwitch(
                        value: settings.reconnectOnBoot,
                        label: 'Reconnect on restart',
                        supportingText: 'Automatically restore your tunnel after phone reboot.',
                        onChanged: (v) async {
                          await ref
                              .read(appSettingsProvider.notifier)
                              .update((s) => s.copyWith(reconnectOnBoot: v));
                          await ref.read(bondHostPortProvider).setReconnectOnBoot(v);
                        },
                      ),
                    ),
                    if (kPerAppRoutingEnabled)
                      const NfListRow(
                        leadingIcon: NfIconData.sliders,
                        title: 'Per-app routing',
                        subtitle: 'Coming in a future release',
                        showChevron: true,
                      ),
                  ],
                ),
                const SizedBox(height: NfSpace.lg),
                _SettingsGroup(
                  title: 'Preferences',
                  children: [
                    NfListRow(
                      leadingIcon: nf.isDark ? NfIconData.moon : NfIconData.sun,
                      title: 'Appearance and language',
                      subtitle:
                          '${settings.themeMode.name.toUpperCase()} · ${settings.localeCode.toUpperCase()}',
                      showChevron: true,
                      onTap: () => context.push('/settings/appearance'),
                    ),
                    NfListRow(
                      leadingIcon: NfIconData.lock,
                      title: 'Privacy and telemetry',
                      subtitle: settings.telemetryOptIn
                          ? 'Anonymous diagnostics enabled'
                          : 'Telemetry off',
                      showChevron: true,
                      onTap: () => context.push('/settings/privacy'),
                    ),
                    NfListRow(
                      leadingIcon: NfIconData.pulse,
                      title: 'Diagnostics',
                      subtitle: 'Self-test links, MTU, DNS and IPv6',
                      showChevron: true,
                      onTap: () => context.push('/home/diagnostics'),
                    ),
                  ],
                ),
                const SizedBox(height: NfSpace.lg),
                _SettingsGroup(
                  title: 'Device',
                  children: [
                    NfListRow(
                      leadingIcon: NfIconData.relayPhone,
                      title: 'Device and account',
                      subtitle: 'Manage this registered device',
                      showChevron: true,
                      onTap: () => context.push('/settings/device'),
                    ),
                    NfListRow(
                      leadingIcon: NfIconData.info,
                      title: 'About NetFuse',
                      subtitle: 'v0.1.0-beta · Licences & support lookup',
                      showChevron: true,
                      onTap: () => context.push('/settings/about'),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _SettingsGroup extends StatelessWidget {
  const _SettingsGroup({required this.title, required this.children});

  final String title;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final nf = context.nf;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(left: NfSpace.xs, bottom: NfSpace.sm),
          child: Text(title, style: NfType.bodyS(nf.textSecondary, weight: FontWeight.w500)),
        ),
        Container(
          decoration: BoxDecoration(
            color: nf.surface1,
            borderRadius: NfRadius.brLg,
            border: Border.all(color: nf.borderDefault),
            boxShadow: nf.cardShadows,
          ),
          child: Column(
            children: [
              for (var i = 0; i < children.length; i++) ...[
                children[i],
                if (i < children.length - 1)
                  Container(
                    height: 1,
                    margin: const EdgeInsets.symmetric(horizontal: NfSpace.lg),
                    color: nf.borderSubtle,
                  ),
              ],
            ],
          ),
        ),
      ],
    );
  }
}

/// S-51 · Server region picker with live RTT & active-session switch confirmation (FLOW F8).
class ServerRegionScreen extends ConsumerStatefulWidget {
  const ServerRegionScreen({super.key});

  @override
  ConsumerState<ServerRegionScreen> createState() => _ServerRegionScreenState();
}

enum _ExitServerStatus { local, checking, verified, unreachable, invalid }

class _ServerRegionScreenState extends ConsumerState<ServerRegionScreen> {
  static const MethodChannel _diagChannel =
      MethodChannel('com.netfuse.netfuse/platform_diagnostics');

  List<ServerRegion> _servers = const [];
  bool _failed = false;
  bool _refreshing = false;
  bool _hasInputText = false;
  bool _endpointFocused = false;
  String _customEndpoint = '';
  _ExitServerStatus _exitStatus = _ExitServerStatus.local;
  String? _statusDetail;
  int _verifiedRttMs = 0;
  List<String> _reachableLinks = const [];
  List<String> _unreachableLinks = const [];
  bool _isPrivateLanHost = false;
  final TextEditingController _endpointCtrl = TextEditingController();
  final FocusNode _endpointFocus = FocusNode();

  @override
  void initState() {
    super.initState();
    _endpointCtrl.addListener(_onEndpointChanged);
    _endpointFocus.addListener(_onFocusChanged);
    unawaited(_load());
    unawaited(_loadCustomEndpoint());
  }

  @override
  void dispose() {
    _endpointCtrl.removeListener(_onEndpointChanged);
    _endpointFocus.removeListener(_onFocusChanged);
    _endpointCtrl.dispose();
    _endpointFocus.dispose();
    super.dispose();
  }

  void _onEndpointChanged() {
    final text = _endpointCtrl.text.trim();
    final has = text.isNotEmpty;
    if (mounted) {
      final changedFromVerified =
          _exitStatus == _ExitServerStatus.verified && text != _customEndpoint;
      if (has != _hasInputText || changedFromVerified) {
        setState(() {
          _hasInputText = has;
          if (changedFromVerified) {
            _exitStatus = _ExitServerStatus.local;
            _statusDetail = 'Tap Verify & save to test this server before using it.';
          }
        });
      }
    }
  }

  void _onFocusChanged() {
    if (mounted && _endpointFocus.hasFocus != _endpointFocused) {
      setState(() => _endpointFocused = _endpointFocus.hasFocus);
    }
  }

  Future<void> _loadCustomEndpoint() async {
    try {
      final saved = await _diagChannel.invokeMethod<String>('getCustomBondServer');
      final trimmed = (saved ?? '').trim();
      if (!mounted) return;
      if (trimmed.isEmpty) {
        setState(() {
          _customEndpoint = '';
          _endpointCtrl.text = '';
          _hasInputText = false;
          _exitStatus = _ExitServerStatus.local;
          _statusDetail = null;
        });
        return;
      }
      setState(() {
        _customEndpoint = trimmed;
        _endpointCtrl.text = trimmed;
        _hasInputText = true;
        _exitStatus = _ExitServerStatus.checking;
        _statusDetail = 'Checking live connection to $trimmed…';
      });
      await _verifyEndpoint(trimmed, persistIfReachable: false);
    } on Object {
      // Safe no-op in non-Android test environments.
    }
  }

  String _reasonMessage(String reasonCode, String host) {
    return switch (reasonCode) {
      'invalid_format' =>
        'Invalid address format. Enter a valid IPv4 address (e.g. 192.168.31.101) or URL.',
      'dns_failed' =>
        'Could not resolve "$host". Check the hostname or IP address.',
      'not_netfuse_api' =>
        'Host responded, but it is not running a NetFuse API server on port 8080.',
      'tunnel_port_closed' =>
        'API responded, but NetFuse tunnel port 8443/51820 is closed or blocked by firewall.',
      _ =>
        'Could not reach NetFuse server at $host. Check the IP, Docker containers, and firewall.',
    };
  }

  String _verifiedLinksDetail(
    List<String> reachable,
    List<String> unreachable,
    int rttMs,
    bool isPrivateLan,
  ) {
    final rttLabel = rttMs > 0 ? ' ($rttMs ms)' : '';
    final okPart = reachable.isEmpty
        ? 'Verified$rttLabel'
        : 'Reachable on ${reachable.join(' + ')}$rttLabel';
    if (unreachable.isEmpty) {
      return '$okPart · ready to merge external app traffic.';
    }
    final lanNote = isPrivateLan
        ? ' (private LAN IP is not routable on mobile data)'
        : ' (could not reach server)';
    return '$okPart · ${unreachable.join(', ')} unavailable$lanNote.';
  }

  Future<void> _verifyEndpoint(
    String val, {
    required bool persistIfReachable,
  }) async {
    try {
      final raw = await _diagChannel.invokeMethod<dynamic>(
        persistIfReachable ? 'setCustomBondServer' : 'verifyCustomBondServer',
        {'endpoint': val},
      );
      if (!mounted) return;
      final map = raw is Map ? Map<String, dynamic>.from(raw) : const <String, dynamic>{};
      final validSyntax = map['validSyntax'] as bool? ?? false;
      final reachable = map['reachable'] as bool? ?? false;
      final reasonCode = (map['reasonCode'] as String?) ?? 'api_unreachable';
      final host = (map['host'] as String?)?.isNotEmpty == true ? map['host'] as String : val;
      final rttMs = (map['rttMs'] as num?)?.toInt() ?? 0;
      final reachableLinks = ((map['reachableLinks'] as List?) ?? const [])
          .whereType<String>()
          .toList();
      final unreachableLinks = ((map['unreachableLinks'] as List?) ?? const [])
          .whereType<String>()
          .toList();
      final isPrivateLan = map['isPrivateLanHost'] as bool? ?? false;

      if (!validSyntax) {
        setState(() {
          _exitStatus = _ExitServerStatus.invalid;
          _verifiedRttMs = 0;
          _reachableLinks = const [];
          _unreachableLinks = const [];
          _isPrivateLanHost = false;
          _statusDetail = _reasonMessage('invalid_format', host);
        });
        if (persistIfReachable) {
          ref.read(toastProvider.notifier).show('Invalid server IP or URL');
        }
        return;
      }

      if (!reachable) {
        setState(() {
          _exitStatus = _ExitServerStatus.unreachable;
          _verifiedRttMs = 0;
          _reachableLinks = const [];
          _unreachableLinks = unreachableLinks;
          _isPrivateLanHost = isPrivateLan;
          _statusDetail = _reasonMessage(reasonCode, host);
        });
        if (persistIfReachable) {
          ref.read(toastProvider.notifier).show('Server unreachable — not saved');
        }
        return;
      }

      setState(() {
        if (persistIfReachable) {
          _customEndpoint = val;
        }
        _exitStatus = _ExitServerStatus.verified;
        _verifiedRttMs = rttMs;
        _reachableLinks = reachableLinks;
        _unreachableLinks = unreachableLinks;
        _isPrivateLanHost = isPrivateLan;
        _statusDetail = _verifiedLinksDetail(
          reachableLinks,
          unreachableLinks,
          rttMs,
          isPrivateLan,
        );
      });
      if (persistIfReachable) {
        await ref
            .read(appSettingsProvider.notifier)
            .update((s) => s.copyWith(customBondServer: val));
        if (!mounted) return;
        ref.read(toastProvider.notifier).show(
              rttMs > 0
                  ? 'Exit server verified ($rttMs ms): $val'
                  : 'Exit server verified: $val',
            );
      }
    } on Object {
      if (!mounted) return;
      setState(() {
        _exitStatus = _ExitServerStatus.unreachable;
        _statusDetail = 'Unable to probe server right now. Check your network and try again.';
      });
      if (persistIfReachable) {
        ref.read(toastProvider.notifier).show('Unable to verify exit server');
      }
    }
  }

  Future<void> _saveCustomEndpoint([String? overrideValue]) async {
    final val = (overrideValue ?? _endpointCtrl.text).trim();
    _endpointFocus.unfocus();
    if (val.isEmpty) {
      try {
        await _diagChannel.invokeMethod<dynamic>(
          'setCustomBondServer',
          {'endpoint': ''},
        );
        if (mounted) {
          setState(() {
            _customEndpoint = '';
            _endpointCtrl.clear();
            _hasInputText = false;
            _exitStatus = _ExitServerStatus.local;
            _verifiedRttMs = 0;
            _reachableLinks = const [];
            _unreachableLinks = const [];
            _statusDetail = null;
          });
          await ref
              .read(appSettingsProvider.notifier)
              .update((s) => s.copyWith(customBondServer: ''));
          if (mounted) {
            ref.read(toastProvider.notifier).show('Cleared exit server (local multi-link mode)');
          }
        }
      } on Object {
        if (mounted) {
          ref.read(toastProvider.notifier).show('Unable to clear exit server');
        }
      }
      return;
    }

    setState(() {
      _exitStatus = _ExitServerStatus.checking;
      _statusDetail = 'Testing live API (/healthz) and tunnel port on $val…';
    });
    await _verifyEndpoint(val, persistIfReachable: true);
  }

  Future<void> _load() async {
    if (mounted) setState(() => _refreshing = true);
    final repo = ref.read(serverRepositoryProvider);
    try {
      final list = await repo.fetchServers(forceRefresh: true);
      if (mounted) {
        setState(() {
          _servers = list;
          _failed = false;
          _refreshing = false;
        });
      }
    } on Object {
      if (mounted) {
        setState(() {
          _failed = true;
          _refreshing = false;
          _servers = repo.cachedServers();
        });
      }
    }
  }

  Future<void> _select(ServerRegion region) async {
    final currentPhase = ref.read(tunnelControllerProvider).snapshot.phase;
    final connected = currentPhase == TunnelPhase.bonded ||
        currentPhase == TunnelPhase.degraded ||
        currentPhase == TunnelPhase.singlePath;

    if (connected) {
      final ok = await NfDialog.show(
        context,
        title: 'Switch to ${region.name}?',
        message: 'Switching region will reconnect you briefly.',
        confirmLabel: 'Switch',
      );
      if (ok != true) return;
    }

    await ref
        .read(appSettingsProvider.notifier)
        .update((s) => s.copyWith(selectedServerId: region.id));
    await ref.read(bondHostPortProvider).switchServerRegion(region.id);
    if (mounted) {
      ref.read(toastProvider.notifier).show('Region set to ${region.name}');
    }
  }

  @override
  Widget build(BuildContext context) {
    final nf = context.nf;
    final selectedId = ref.watch(appSettingsProvider).selectedServerId;

    return _SubScreenScaffold(
      title: 'Server region',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (_failed) ...[
            NfBanner(
              severity: _servers.isEmpty
                  ? NfBannerSeverity.actionable
                  : NfBannerSeverity.warning,
              title: _servers.isEmpty ? 'Servers unreachable' : 'Using cached server list',
              message: _servers.isEmpty
                  ? 'Could not measure server latency. Check your connection and try again.'
                  : 'Could not refresh regions right now.',
              actionLabel: 'Retry',
              onAction: () => unawaited(_load()),
            ),
            const SizedBox(height: NfSpace.md),
          ],
          Container(
            padding: const EdgeInsets.all(NfSpace.lg),
            decoration: BoxDecoration(
              color: nf.surface1,
              borderRadius: NfRadius.brLg,
              border: Border.all(
                color: switch (_exitStatus) {
                  _ExitServerStatus.verified => nf.mint,
                  _ExitServerStatus.invalid || _ExitServerStatus.unreachable => nf.coralStroke,
                  _ExitServerStatus.checking => nf.borderHighlight,
                  _ExitServerStatus.local => nf.borderDefault,
                },
              ),
              boxShadow: nf.cardShadows,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Container(
                      width: NfSpace.s40,
                      height: NfSpace.s40,
                      decoration: BoxDecoration(
                        color: switch (_exitStatus) {
                          _ExitServerStatus.invalid ||
                          _ExitServerStatus.unreachable =>
                            nf.coral.withValues(alpha: 0.14),
                          _ExitServerStatus.verified =>
                            nf.mint.withValues(alpha: 0.14),
                          _ => nf.primaryContainer,
                        },
                        borderRadius: NfRadius.brMd,
                      ),
                      child: Center(
                        child: NfIcon(
                          NfIconData.server,
                          size: NfSpace.xl,
                          color: switch (_exitStatus) {
                            _ExitServerStatus.invalid ||
                            _ExitServerStatus.unreachable =>
                              nf.coral,
                            _ExitServerStatus.verified => nf.mint,
                            _ => nf.primary,
                          },
                        ),
                      ),
                    ),
                    const SizedBox(width: NfSpace.md),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Bonding exit server',
                            style: NfType.titleM(nf.textPrimary),
                          ),
                          Text(
                            switch (_exitStatus) {
                              _ExitServerStatus.checking => 'Probing server…',
                              _ExitServerStatus.verified =>
                                _verifiedRttMs > 0
                                    ? 'Verified · $_customEndpoint ($_verifiedRttMs ms)'
                                    : 'Verified · $_customEndpoint',
                              _ExitServerStatus.invalid => 'Invalid IP or URL',
                              _ExitServerStatus.unreachable =>
                                'Server unreachable',
                              _ExitServerStatus.local =>
                                'Docker or VPS endpoint',
                            },
                            style: NfType.bodyS(
                              switch (_exitStatus) {
                                _ExitServerStatus.verified => nf.mint,
                                _ExitServerStatus.invalid ||
                                _ExitServerStatus.unreachable =>
                                  nf.coral,
                                _ExitServerStatus.checking => nf.primary,
                                _ExitServerStatus.local => nf.textSecondary,
                              },
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: NfSpace.sm),
                    NfPill(
                      label: switch (_exitStatus) {
                        _ExitServerStatus.local => 'LOCAL',
                        _ExitServerStatus.checking => 'CHECKING',
                        _ExitServerStatus.verified => 'VERIFIED',
                        _ExitServerStatus.invalid => 'INVALID',
                        _ExitServerStatus.unreachable => 'OFFLINE',
                      },
                      tone: switch (_exitStatus) {
                        _ExitServerStatus.local => NfPillTone.neutral,
                        _ExitServerStatus.checking => NfPillTone.connecting,
                        _ExitServerStatus.verified => NfPillTone.bonded,
                        _ExitServerStatus.invalid ||
                        _ExitServerStatus.unreachable =>
                          NfPillTone.failed,
                      },
                    ),
                  ],
                ),
                const SizedBox(height: NfSpace.md),
                Text(
                  _statusDetail ??
                      'Enter your Docker host LAN IP (e.g. 192.168.31.101) or VPS address. NetFuse probes /healthz and tunnel port 8443 before marking it verified.',
                  style: NfType.bodyS(
                    switch (_exitStatus) {
                      _ExitServerStatus.invalid ||
                      _ExitServerStatus.unreachable =>
                        nf.coral,
                      _ExitServerStatus.verified =>
                        _unreachableLinks.isNotEmpty && _isPrivateLanHost
                            ? nf.amber
                            : nf.textSecondary,
                      _ => nf.textSecondary,
                    },
                  ),
                ),
                if (_exitStatus == _ExitServerStatus.verified &&
                    _reachableLinks.isNotEmpty) ...[
                  const SizedBox(height: NfSpace.sm),
                  Wrap(
                    spacing: NfSpace.xs,
                    runSpacing: NfSpace.xs,
                    children: [
                      for (final linkName in _reachableLinks)
                        NfPill(
                          label: '$linkName OK',
                          tone: NfPillTone.bonded,
                        ),
                      for (final linkName in _unreachableLinks)
                        NfPill(
                          label: '$linkName NO ROUTE',
                          tone: NfPillTone.degraded,
                        ),
                    ],
                  ),
                ],
                const SizedBox(height: NfSpace.md),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: NfSpace.md,
                    vertical: NfSpace.xs,
                  ),
                  decoration: BoxDecoration(
                    color: nf.surface2,
                    borderRadius: NfRadius.brMd,
                    border: Border.all(
                      color: _endpointFocused
                          ? nf.primary
                          : (_exitStatus == _ExitServerStatus.invalid ||
                                  _exitStatus == _ExitServerStatus.unreachable)
                              ? nf.coralStroke
                              : nf.borderDefault,
                    ),
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: _endpointCtrl,
                          focusNode: _endpointFocus,
                          keyboardType: TextInputType.url,
                          textInputAction: TextInputAction.done,
                          onSubmitted: (_) => unawaited(_saveCustomEndpoint()),
                          style: NfType.labelMono(nf.textPrimary),
                          decoration: InputDecoration(
                            isDense: true,
                            contentPadding: const EdgeInsets.symmetric(vertical: NfSpace.sm),
                            border: InputBorder.none,
                            hintText: '192.168.31.101 or https://vpn.example.com',
                            hintStyle: NfType.labelMono(nf.textTertiary),
                          ),
                        ),
                      ),
                      if (_hasInputText)
                        GestureDetector(
                          onTap: () {
                            _endpointCtrl.clear();
                            setState(() {
                              _hasInputText = false;
                              if (_customEndpoint.isEmpty) {
                                _exitStatus = _ExitServerStatus.local;
                                _statusDetail = null;
                              }
                            });
                          },
                          behavior: HitTestBehavior.opaque,
                          child: Padding(
                            padding: const EdgeInsets.all(NfSpace.xs),
                            child: NfIcon(
                              NfIconData.close,
                              size: NfSpace.lg,
                              color: nf.textTertiary,
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
                const SizedBox(height: NfSpace.md),
                Row(
                  children: [
                    if (_customEndpoint.isNotEmpty) ...[
                      NfButton(
                        label: 'Clear',
                        variant: NfButtonVariant.tonal,
                        onPressed: _exitStatus == _ExitServerStatus.checking
                            ? null
                            : () => unawaited(_saveCustomEndpoint('')),
                      ),
                      const SizedBox(width: NfSpace.sm),
                    ],
                    Expanded(
                      child: NfButton(
                        label: _exitStatus == _ExitServerStatus.checking
                            ? 'Verifying…'
                            : 'Verify & save',
                        variant: NfButtonVariant.primary,
                        loading: _exitStatus == _ExitServerStatus.checking,
                        expand: true,
                        onPressed: _exitStatus == _ExitServerStatus.checking
                            ? null
                            : () => unawaited(_saveCustomEndpoint()),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: NfSpace.xl),
          Row(
            children: [
              Expanded(
                child: Text(
                  'REGIONAL PROBES · LIVE RTT',
                  style: NfType.labelMono(nf.textSecondary),
                ),
              ),
              NfButton(
                label: _refreshing ? 'Measuring…' : 'Refresh',
                variant: NfButtonVariant.ghost,
                size: NfButtonSize.small,
                leadingIcon: NfIconData.refresh,
                onPressed: _refreshing ? null : () => unawaited(_load()),
              ),
            ],
          ),
          const SizedBox(height: NfSpace.sm),
          for (final s in _servers) ...[
            NfRadioCard(
              title: s.name,
              subtitle: s.country,
              trailingMono: s.rttMs > 0 ? '${s.rttMs} ms' : 'Offline',
              loadFraction: s.loadPercent / 100.0,
              selected: selectedId == s.id,
              onTap: () => unawaited(_select(s)),
            ),
            const SizedBox(height: NfSpace.sm),
          ],
          if (_servers.isEmpty && !_failed) const NfSkeleton(height: 220),
          const SizedBox(height: NfSpace.sm),
          Text(
            'RTT is measured directly from your phone to each region’s probe endpoint.',
            style: NfType.bodyS(nf.textSecondary),
          ),
        ],
      ),
    );
  }
}

/// S-52 · Failure mode (Keep me online vs Strict privacy).
class FailureModeScreen extends ConsumerWidget {
  const FailureModeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final strict = ref.watch(appSettingsProvider).strictFailMode;
    return _SubScreenScaffold(
      title: 'Failure mode',
      child: Column(
        children: [
          NfRadioCard(
            title: 'Keep me online (recommended)',
            subtitle:
                'If all servers are unreachable, NetFuse drops to your direct connection with a clear banner.',
            selected: !strict,
            onTap: () async {
              await ref
                  .read(appSettingsProvider.notifier)
                  .update((s) => s.copyWith(strictFailMode: false));
              await ref.read(bondHostPortProvider).setFailMode(false);
            },
          ),
          const SizedBox(height: NfSpace.md),
          NfRadioCard(
            title: 'Strict privacy',
            subtitle:
                'Block all internet traffic until NetFuse reconnects. Apps will stay offline during server outages.',
            selected: strict,
            onTap: () async {
              await ref
                  .read(appSettingsProvider.notifier)
                  .update((s) => s.copyWith(strictFailMode: true));
              await ref.read(bondHostPortProvider).setFailMode(true);
            },
          ),
        ],
      ),
    );
  }
}

/// S-53 · Keep NetFuse running (reuses shared OemGuideRepository from OB-06).
class KeepRunningScreen extends ConsumerStatefulWidget {
  const KeepRunningScreen({super.key});

  @override
  ConsumerState<KeepRunningScreen> createState() => _KeepRunningScreenState();
}

class _KeepRunningScreenState extends ConsumerState<KeepRunningScreen> {
  String? _selectedBrand;

  @override
  Widget build(BuildContext context) {
    final boot = ref.watch(bootStateProvider);
    final repo = ref.read(oemGuideRepositoryProvider);
    final current = _selectedBrand == null
        ? repo.forBrand(boot.deviceBrand)
        : OemGuideRepository.guides.firstWhere(
            (g) => g.brandId == _selectedBrand,
            orElse: () => OemGuideRepository.guides.last,
          );

    return _SubScreenScaffold(
      title: 'Keep NetFuse running',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Wrap(
            spacing: NfSpace.xs,
            runSpacing: NfSpace.xs,
            children: [
              for (final g in OemGuideRepository.guides)
                NfPill(
                  label: g.displayName,
                  tone: g.brandId == current.brandId
                      ? NfPillTone.info
                      : NfPillTone.neutral,
                  showDot: false,
                  onTap: () => setState(() => _selectedBrand = g.brandId),
                ),
            ],
          ),
          const SizedBox(height: NfSpace.lg),
          for (var i = 0; i < current.steps.length; i++)
            NfChecklistItem(
              title: 'Step ${i + 1}',
              subtitle: current.steps[i],
              status: boot.batteryOptimizationExempt
                  ? NfCheckStatus.done
                  : NfCheckStatus.attention,
            ),
          const SizedBox(height: NfSpace.xl),
          NfButton(
            label: 'Open battery settings',
            size: NfButtonSize.large,
            expand: true,
            onPressed: () async {
              await ref.read(bondHostPortProvider).openBatterySettings();
              await ref.read(bootStateProvider.notifier).refreshNativeFlags();
              if (context.mounted) {
                ref.read(toastProvider.notifier).show('Background access settings opened');
              }
            },
          ),
        ],
      ),
    );
  }
}

/// S-54 · Appearance & Language (Obsidian / Frost / System + EN / HI / TE).
class AppearanceScreen extends ConsumerWidget {
  const AppearanceScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final nf = context.nf;
    final settings = ref.watch(appSettingsProvider);
    return _SubScreenScaffold(
      title: 'Appearance and language',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Theme', style: NfType.titleM(nf.textPrimary)),
          const SizedBox(height: NfSpace.md),
          NfRadioCard(
            title: 'Obsidian (Dark)',
            subtitle: 'Default OLED-friendly calm instrument look.',
            selected: settings.themeMode == ThemeMode.dark,
            onTap: () => unawaited(
              ref
                  .read(appSettingsProvider.notifier)
                  .update((s) => s.copyWith(themeMode: ThemeMode.dark)),
            ),
          ),
          const SizedBox(height: NfSpace.sm),
          NfRadioCard(
            title: 'Frost (Light)',
            subtitle: 'Daylight lavender-to-white dashboard with soft state washes.',
            selected: settings.themeMode == ThemeMode.light,
            onTap: () => unawaited(
              ref
                  .read(appSettingsProvider.notifier)
                  .update((s) => s.copyWith(themeMode: ThemeMode.light)),
            ),
          ),
          const SizedBox(height: NfSpace.sm),
          NfRadioCard(
            title: 'Follow system',
            subtitle: 'Matches your Android display settings automatically.',
            selected: settings.themeMode == ThemeMode.system,
            onTap: () => unawaited(
              ref
                  .read(appSettingsProvider.notifier)
                  .update((s) => s.copyWith(themeMode: ThemeMode.system)),
            ),
          ),
          const SizedBox(height: NfSpace.xl),
          Text('Language', style: NfType.titleM(nf.textPrimary)),
          const SizedBox(height: NfSpace.md),
          for (final (code, label, note) in const [
            ('en', 'English', 'Complete'),
            ('hi', 'हिन्दी (Hindi)', 'Preview keys reserved'),
            ('te', 'తెలుగు (Telugu)', 'Preview keys reserved'),
          ]) ...[
            NfRadioCard(
              title: label,
              subtitle: note,
              selected: settings.localeCode == code,
              onTap: () => unawaited(
                ref
                    .read(appSettingsProvider.notifier)
                    .update((s) => s.copyWith(localeCode: code)),
              ),
            ),
            const SizedBox(height: NfSpace.sm),
          ],
        ],
      ),
    );
  }
}

/// S-55 · Privacy & Telemetry.
class PrivacyScreen extends ConsumerWidget {
  const PrivacyScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final nf = context.nf;
    final settings = ref.watch(appSettingsProvider);
    final syncState = ref.watch(diagnosticsSyncProvider);
    return _SubScreenScaffold(
      title: 'Privacy and telemetry',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'NetFuse sends your traffic, encrypted, to a NetFuse server, which passes it to the internet. We don’t keep logs of what you browse. We keep only usage totals for your data allowance.',
            style: NfType.bodyM(nf.textSecondary),
          ),
          const SizedBox(height: NfSpace.lg),
          NfSwitch(
            value: settings.telemetryOptIn,
            label: 'Share anonymous diagnostics',
            supportingText: settings.telemetryOptIn
                ? syncState.statusMessage
                : 'Off by default. Shares app errors, device name/IP, and service logs to localhost when enabled.',
            onChanged: (v) async {
              await ref
                  .read(appSettingsProvider.notifier)
                  .update((s) => s.copyWith(telemetryOptIn: v));
              await ref.read(diagnosticsSyncProvider.notifier).setEnabled(v);
              if (context.mounted && v) {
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
          if (settings.telemetryOptIn) ...[
            const SizedBox(height: NfSpace.md),
            NfButton(
              label: 'Sync diagnostics now',
              variant: NfButtonVariant.primary,
              onPressed: () async {
                final ok = await ref
                    .read(diagnosticsSyncProvider.notifier)
                    .syncNow(eventType: 'manual_sync');
                if (context.mounted) {
                  ref.read(toastProvider.notifier).show(
                        ok
                            ? 'Diagnostics bundle sent to localhost'
                            : 'Receiver not reachable at localhost:8787',
                      );
                }
              },
            ),
          ],
          const SizedBox(height: NfSpace.md),
          NfButton(
            label: 'What is shared?',
            variant: NfButtonVariant.tonal,
            onPressed: () => unawaited(
              NfBottomSheet.show<void>(
                context,
                child: const NfBottomSheet(
                  title: 'What diagnostics include',
                  message:
                      'App errors, native VPN service logs, device name, active interface IPs, and connection timing sent to your local diagnostics host when enabled. Never browsing contents.',
                  primaryLabel: 'Got it',
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// S-56 · Device & Account (Remove this device resets cleanly to /onboarding/welcome per ADR-0001).
class DeviceAccountScreen extends ConsumerWidget {
  const DeviceAccountScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final boot = ref.watch(bootStateProvider);
    ref.watch(tunnelControllerProvider);
    final devAsync = ref.watch(deviceRegistrationProvider);

    return _SubScreenScaffold(
      title: 'Device and account',
      child: devAsync.when(
        loading: () => const NfSkeleton(height: 140),
        error: (_, _) => const NfSkeleton(height: 140),
        data: (d) => Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            NfKeyValueList(
              entries: [
                ('Device', boot.deviceBrand.isNotEmpty ? boot.deviceBrand : d.deviceName),
                ('Device ID', d.deviceId),
                (
                  'Allowance',
                  '${d.planUsedGb < 0.1 ? '${(d.planUsedGb * 1024).round()} MB' : '${d.planUsedGb.toStringAsFixed(2)} GB'} of ${d.planAllowanceGb.toStringAsFixed(0)} GB',
                ),
                ('Resets', d.resetDateLabel),
              ],
            ),
            const SizedBox(height: NfSpace.xxl),
            NfButton(
              label: 'Remove this device',
              variant: NfButtonVariant.destructive,
              size: NfButtonSize.large,
              expand: true,
              onPressed: () async {
                final ok = await NfDialog.show(
                  context,
                  title: 'Remove this device?',
                  message:
                      'NetFuse will disconnect, clear stored device keys, and return to the Welcome screen.',
                  confirmLabel: 'Remove device',
                  destructive: true,
                );
                if (ok != true) return;
                await ref.read(bondHostPortProvider).clearDeviceCredentials();
                await ref.read(deviceRepositoryProvider).removeThisDevice();
                await ref.read(bootStateProvider.notifier).resetForDeviceRemoval();
                if (context.mounted) {
                  ref.read(toastProvider.notifier).show('Device removed');
                  context.go('/onboarding/welcome');
                }
              },
            ),
          ],
        ),
      ),
    );
  }
}

/// S-57 · About screen (5 taps on version opens debug-only Gallery / P6).
class AboutScreen extends ConsumerStatefulWidget {
  const AboutScreen({super.key});

  @override
  ConsumerState<AboutScreen> createState() => _AboutScreenState();
}

class _AboutScreenState extends ConsumerState<AboutScreen> {
  int _versionTaps = 0;

  @override
  Widget build(BuildContext context) {
    final nf = context.nf;
    return _SubScreenScaffold(
      title: 'About NetFuse',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Center(child: NfLogoMark(size: 64, withBadge: true)),
          const SizedBox(height: NfSpace.md),
          Center(child: Text('NetFuse', style: NfType.titleL(nf.textPrimary))),
          Center(
            child: GestureDetector(
              onTap: () {
                if (!kDebugMode) return;
                _versionTaps++;
                if (_versionTaps >= 5) {
                  _versionTaps = 0;
                  context.push('/gallery');
                }
              },
              child: Padding(
                padding: const EdgeInsets.all(NfSpace.sm),
                child: Text(
                  'Version 0.1.0-beta (Build 1)',
                  style: NfType.labelMono(nf.textSecondary),
                ),
              ),
            ),
          ),
          const SizedBox(height: NfSpace.lg),
          const NfKeyValueList(
            entries: [
              ('Transport', 'NetFuse UDP v1 (ChaCha20-Poly1305)'),
              ('Key agreement', 'Ephemeral X25519 + HKDF-SHA256'),
              ('Fonts', 'Geist, Geist Mono, Doto (SIL OFL)'),
            ],
          ),
          const SizedBox(height: NfSpace.lg),
          NfButton(
            label: 'Open-source licences',
            variant: NfButtonVariant.tonal,
            expand: true,
            onPressed: () => showLicensePage(
              context: context,
              applicationName: 'NetFuse',
              applicationVersion: '0.1.0-beta',
            ),
          ),
        ],
      ),
    );
  }
}

class _SubScreenScaffold extends StatelessWidget {
  const _SubScreenScaffold({required this.title, required this.child});

  final String title;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final nf = context.nf;
    return DecoratedBox(
      decoration: nf.canvasDecoration,
      child: Scaffold(
        backgroundColor: NfColors.transparent,
        body: SafeArea(
          child: Column(
            children: [
              NfAppBar.title(
                title: title,
                onBack: () => context.pop(),
              ),
              Expanded(
                child: SingleChildScrollView(
                  keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
                  padding: const EdgeInsets.fromLTRB(
                    NfSpace.lg,
                    NfSpace.lg,
                    NfSpace.lg,
                    NfSpace.scrollBottomClearance + NfSpace.s32,
                  ),
                  child: child,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
