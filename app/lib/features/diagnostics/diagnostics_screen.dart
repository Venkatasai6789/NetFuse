import 'dart:async';
import 'dart:io';
import 'dart:math';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:share_plus/share_plus.dart';

import '../../core/l10n/app_localizations.dart';
import '../../core/theme/theme.dart';
import '../../core/widgets/widgets.dart';
import '../../data/bridge/bond_api.g.dart';
import '../../data/bridge/bridge_providers.dart';
import '../../data/diagnostics/diagnostics_sync_service.dart';
import '../errors/error_presenter_host.dart';

final RegExp _ipv4Re = RegExp(r'\b(?:\d{1,3}\.){3}\d{1,3}\b');
final RegExp _ipv6Re = RegExp(
  r'\b(?:[A-Fa-f0-9]{1,4}:){2,7}[A-Fa-f0-9]{0,4}\b|(?:[A-Fa-f0-9]{1,4}::[A-Fa-f0-9:]{1,35})\b',
);
final RegExp _macRe = RegExp(r'\b(?:[0-9A-Fa-f]{2}[:-]){5}[0-9A-Fa-f]{2}\b');

/// Strips IPv4, IPv6, MAC addresses, and known Wi-Fi SSIDs from diagnostic logs (Prompt 12, ARCH §13).
String redactDiagnostics(String input, {required Iterable<String> ssids}) {
  var out = input
      .replaceAll(_ipv4Re, '[ip]')
      .replaceAll(_macRe, '[mac]')
      .replaceAll(_ipv6Re, '[ip]');
  for (final ssid in ssids) {
    if (ssid.isNotEmpty) {
      out = out.replaceAll(ssid, '[wifi]');
    }
  }
  return out;
}

/// Generates a random non-identifying support correlation code (`NF-XXXXXX`).
String generateSupportCode([Random? rng]) {
  final r = rng ?? Random.secure();
  const chars = 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789';
  final code = List.generate(6, (_) => chars[r.nextInt(chars.length)]).join();
  return 'NF-$code';
}

/// S-40 · Diagnostics screen: 5-step self-test with tick ring progress (NF-11) & Send diagnostics.
class DiagnosticsScreen extends ConsumerStatefulWidget {
  const DiagnosticsScreen({super.key});

  @override
  ConsumerState<DiagnosticsScreen> createState() => _DiagnosticsScreenState();
}

class _DiagnosticsScreenState extends ConsumerState<DiagnosticsScreen> {
  final Map<String, SelfTestStepEvent> _steps = {};
  StreamSubscription<SelfTestStepEvent>? _sub;
  bool _running = false;

  static const _stepDefs = [
    ('links', 'Each connection reaches the internet'),
    ('server', 'Bonding server reachable'),
    ('handshake', 'Encrypted handshake verified'),
    ('dns_ipv6', 'DNS and IPv6 leak protection'),
    ('mtu', 'Optimal tunnel packet size (MTU)'),
  ];

  void _runTest() {
    setState(() {
      _running = true;
      _steps.clear();
    });
    final port = ref.read(bondHostPortProvider);
    _sub?.cancel();
    _sub = port.selfTestSteps.listen((evt) {
      if (!mounted) return;
      setState(() {
        _steps[evt.stepId] = evt;
        if (_steps.length >= _stepDefs.length) {
          _running = false;
        }
      });
    });
    unawaited(port.startSelfTest());
  }

  @override
  void dispose() {
    unawaited(_sub?.cancel());
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final nf = context.nf;
    final l10n = AppLocalizations.of(context);
    final completed = _steps.length;
    final hasFail = _steps.values.any((e) => e.status == 'fail');
    final hasPartial = _steps.values.any((e) => e.status == 'partial');
    final allDone = completed >= _stepDefs.length;

    final GlowKind heroGlow = hasFail
        ? GlowKind.failed
        : (hasPartial
            ? GlowKind.degraded
            : (allDone ? GlowKind.bonded : (_running ? GlowKind.connecting : GlowKind.idle)));

    return DecoratedBox(
      decoration: nf.canvasDecoration,
      child: Scaffold(
        backgroundColor: NfColors.transparent,
        body: RefreshIndicator(
          color: nf.primary,
          backgroundColor: nf.surface3,
          onRefresh: () async => _runTest(),
          child: SingleChildScrollView(
            physics: const AlwaysScrollableScrollPhysics(),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                NfGlowCard(
                  kind: heroGlow,
                  minHeight: 248,
                  bottomPadding: NfSpace.xl,
                  topAppBar: NfAppBar.title(
                    title: 'Diagnostics',
                    onBack: () => context.pop(),
                  ),
                  child: Column(
                    children: [
                      const SizedBox(height: NfSpace.xs),
                      NfTickRing(
                        diameter: 152,
                        value: completed.toDouble(),
                        peak: 5,
                        variant: NfTickRingVariant.arc,
                        activeColor: hasFail
                            ? nf.coral
                            : (hasPartial ? nf.amber : nf.mint),
                        center: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            NfDotNumeral(
                              value: '$completed',
                              hero: false,
                              fontSize: 42,
                              semanticLabel: '$completed of 5 checks complete',
                            ),
                            Text('of 5', style: NfType.labelMono(nf.textSecondary)),
                          ],
                        ),
                      ),
                      const SizedBox(height: NfSpace.sm),
                      NfPill(
                        label: hasFail
                            ? 'ISSUE FOUND'
                            : (hasPartial
                                ? 'COMPATIBILITY MODE'
                                : (allDone
                                    ? 'ALL GOOD'
                                    : (_running ? 'RUNNING' : 'READY'))),
                        tone: hasFail
                            ? NfPillTone.failed
                            : (hasPartial
                                ? NfPillTone.degraded
                                : (allDone ? NfPillTone.bonded : NfPillTone.neutral)),
                      ),
                    ],
                  ),
                ),
                NfStackedSheet(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Container(
                        padding: const EdgeInsets.all(NfSpace.lg),
                        decoration: BoxDecoration(
                          color: nf.surface1,
                          borderRadius: NfRadius.brLg,
                          border: Border.all(color: nf.borderDefault),
                          boxShadow: nf.cardShadows,
                        ),
                        child: Column(
                          children: [
                            for (final (id, title) in _stepDefs)
                              NfChecklistItem(
                                title: title,
                                subtitle: _steps[id]?.valueText ??
                                    (_running ? 'Checking…' : 'Not run yet'),
                                status: switch (_steps[id]?.status) {
                                  'pass' => NfCheckStatus.done,
                                  'partial' => NfCheckStatus.attention,
                                  'fail' => NfCheckStatus.failed,
                                  _ => _running
                                      ? NfCheckStatus.inProgress
                                      : NfCheckStatus.pending,
                                },
                              ),
                          ],
                        ),
                      ),
                      const SizedBox(height: NfSpace.lg),
                      NfButton(
                        label: allDone ? l10n.actionRetry : l10n.actionRunSelfTest,
                        size: NfButtonSize.large,
                        loading: _running,
                        expand: true,
                        onPressed: _runTest,
                      ),
                      const SizedBox(height: NfSpace.sm),
                      NfButton(
                        label: l10n.actionSendDiagnostics,
                        variant: NfButtonVariant.tonal,
                        expand: true,
                        onPressed: () => context.push('/home/diagnostics/send'),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// S-41 · Send Diagnostics Preview: displays exact byte-for-byte redacted report before sharing.
class SendDiagnosticsScreen extends ConsumerStatefulWidget {
  const SendDiagnosticsScreen({super.key, this.onShareOverride});

  final Future<void> Function(String text)? onShareOverride;

  @override
  ConsumerState<SendDiagnosticsScreen> createState() => _SendDiagnosticsScreenState();
}

class _SendDiagnosticsScreenState extends ConsumerState<SendDiagnosticsScreen> {
  late final String _supportCode = generateSupportCode();
  String? _redactedPreview;

  @override
  void initState() {
    super.initState();
    unawaited(_prepare());
  }

  Future<void> _prepare() async {
    final port = ref.read(bondHostPortProvider);
    final raw = await port.getRedactedDiagnosticsLog();
    final snap = await port.currentSnapshot();
    final ssids = snap.links
        .whereType<LinkSnapshot>()
        .where((l) => l.transport == LinkTransport.wifi)
        .map((l) => l.displayName);
    final appErrors = AppDiagnosticsBuffer.errors
        .map((e) => '[${e.timestamp}] ${e.code}: ${e.message}')
        .join('\n');
    final errorSection = appErrors.isEmpty
        ? ''
        : 'App errors:\n${redactDiagnostics(appErrors, ssids: ssids)}\n---\n';
    final clean = 'Support code: $_supportCode\n'
        'App: NetFuse 0.1.0\n'
        'Phase: ${snap.phase.name}\n'
        '---\n'
        '$errorSection'
        '${redactDiagnostics(raw, ssids: ssids)}';
    if (mounted) {
      setState(() => _redactedPreview = clean);
    }
    // Also mirror the exact support code and captured app errors to localhost/LAN receiver if reachable.
    if (!Platform.environment.containsKey('FLUTTER_TEST')) {
      unawaited(
        ref.read(diagnosticsSyncProvider.notifier).syncNow(
              eventType: 'send_diagnostics_preview',
              overrideSupportCode: _supportCode,
            ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final nf = context.nf;
    final l10n = AppLocalizations.of(context);
    final text = _redactedPreview;

    return DecoratedBox(
      decoration: nf.canvasDecoration,
      child: Scaffold(
        backgroundColor: NfColors.transparent,
        body: SafeArea(
          child: Column(
            children: [
              NfAppBar.title(
                title: 'Send diagnostics',
                onBack: () => context.pop(),
              ),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.all(NfSpace.lg),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const NfBanner(
                        severity: NfBannerSeverity.info,
                        title: 'Privacy preview',
                        message:
                            'IP addresses, MAC addresses, and Wi-Fi names are stripped automatically. This is the exact text that will be shared.',
                      ),
                      const SizedBox(height: NfSpace.md),
                      Row(
                        children: [
                          Text('Support code: ', style: NfType.bodyS(nf.textSecondary)),
                          NfSupportCodeChip(
                            code: _supportCode,
                            onCopied: () => ref
                                .read(toastProvider.notifier)
                                .show(l10n.toastCopied),
                          ),
                        ],
                      ),
                      const SizedBox(height: NfSpace.md),
                      Expanded(
                        child: Container(
                          padding: const EdgeInsets.all(NfSpace.md),
                          decoration: BoxDecoration(
                            color: nf.surface1,
                            borderRadius: NfRadius.brMd,
                            border: Border.all(color: nf.borderDefault),
                          ),
                          child: text == null
                              ? const NfSkeleton(height: 160)
                              : SingleChildScrollView(
                                  child: SelectableText(
                                    text,
                                    key: const ValueKey<String>('redacted-preview'),
                                    style: NfType.labelMono(nf.textPrimary),
                                  ),
                                ),
                        ),
                      ),
                      const SizedBox(height: NfSpace.lg),
                      NfButton(
                        label: 'Share redacted report',
                        size: NfButtonSize.large,
                        expand: true,
                        onPressed: text == null
                            ? null
                            : () async {
                                if (widget.onShareOverride != null) {
                                  await widget.onShareOverride!(text);
                                } else {
                                  await Share.share(text, subject: 'NetFuse Diagnostics $_supportCode');
                                }
                              },
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
