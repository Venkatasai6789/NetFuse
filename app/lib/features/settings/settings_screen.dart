import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/l10n/app_localizations.dart';
import '../../core/router/boot_state.dart';
import '../../core/theme/theme.dart';
import '../../core/widgets/widgets.dart';
import '../../data/bridge/bond_api.g.dart';
import '../../data/bridge/bridge_providers.dart';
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
                    onAction: () => unawaited(ref.read(bondHostPortProvider).requestVpnPermission()),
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

class _ServerRegionScreenState extends ConsumerState<ServerRegionScreen> {
  List<ServerRegion> _servers = const [];
  bool _failed = false;

  @override
  void initState() {
    super.initState();
    unawaited(_load());
  }

  Future<void> _load() async {
    final repo = ref.read(serverRepositoryProvider);
    try {
      final list = await repo.fetchServers(forceRefresh: true);
      if (mounted) setState(() => _servers = list);
    } on Object {
      if (mounted) {
        setState(() {
          _failed = true;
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
            const NfBanner(
              severity: NfBannerSeverity.warning,
              title: 'Using cached server list',
              message: 'Could not refresh regions right now.',
            ),
            const SizedBox(height: NfSpace.md),
          ],
          for (final s in _servers) ...[
            NfRadioCard(
              title: s.name,
              subtitle: s.country,
              trailingMono: '${s.rttMs} ms',
              loadFraction: s.loadPercent / 100.0,
              selected: selectedId == s.id,
              onTap: () => unawaited(_select(s)),
            ),
            const SizedBox(height: NfSpace.sm),
          ],
          if (_servers.isEmpty)
            const NfSkeleton(height: 220),
          const SizedBox(height: NfSpace.md),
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
            supportingText: 'Off by default. Sends aggregate health counters only.',
            onChanged: (v) => unawaited(
              ref
                  .read(appSettingsProvider.notifier)
                  .update((s) => s.copyWith(telemetryOptIn: v)),
            ),
          ),
          const SizedBox(height: NfSpace.md),
          NfButton(
            label: 'What is shared?',
            variant: NfButtonVariant.tonal,
            onPressed: () => unawaited(
              NfBottomSheet.show<void>(
                context,
                child: const NfBottomSheet(
                  title: 'What anonymous diagnostics include',
                  message:
                      'Aggregate connect timing, failover success rates, and error counts. Never IP addresses, browsing destinations, Wi-Fi names, or traffic contents.',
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
class DeviceAccountScreen extends ConsumerStatefulWidget {
  const DeviceAccountScreen({super.key});

  @override
  ConsumerState<DeviceAccountScreen> createState() => _DeviceAccountScreenState();
}

class _DeviceAccountScreenState extends ConsumerState<DeviceAccountScreen> {
  DeviceRegistration? _device;

  @override
  void initState() {
    super.initState();
    unawaited(_load());
  }

  Future<void> _load() async {
    final d = await ref.read(deviceRepositoryProvider).ensureRegistered();
    if (mounted) setState(() => _device = d);
  }

  @override
  Widget build(BuildContext context) {
    final d = _device;
    return _SubScreenScaffold(
      title: 'Device and account',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (d == null)
            const NfSkeleton(height: 140)
          else
            NfKeyValueList(
              entries: [
                ('Device', d.deviceName),
                ('Device ID', d.deviceId),
                ('Allowance', '${d.planUsedGb.toStringAsFixed(1)} of ${d.planAllowanceGb.toStringAsFixed(0)} GB'),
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
                  padding: const EdgeInsets.all(NfSpace.lg),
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
