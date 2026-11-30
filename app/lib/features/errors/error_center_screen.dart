import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/error/app_failure.dart';
import '../../core/l10n/app_localizations.dart';
import '../../core/router/boot_state.dart';
import '../../core/theme/theme.dart';
import '../../core/widgets/widgets.dart';
import '../../data/bridge/bridge_providers.dart';
import 'error_presentation.dart';
import 'error_presenter_host.dart';

/// S-60 · Error center history screen (`/home/errors`).
class ErrorCenterScreen extends ConsumerStatefulWidget {
  const ErrorCenterScreen({super.key});

  @override
  ConsumerState<ErrorCenterScreen> createState() => _ErrorCenterScreenState();
}

class _ErrorCenterScreenState extends ConsumerState<ErrorCenterScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) ref.read(errorLogProvider.notifier).markAllRead();
    });
  }

  @override
  Widget build(BuildContext context) {
    final nf = context.nf;
    final l10n = AppLocalizations.of(context);
    final entries = ref.watch(errorLogProvider);

    return DecoratedBox(
      decoration: nf.canvasDecoration,
      child: Scaffold(
        backgroundColor: NfColors.transparent,
        body: SafeArea(
          child: Column(
            children: [
              NfAppBar.title(
                title: 'Error center',
                onBack: () => context.pop(),
              ),
              Expanded(
                child: entries.isEmpty
                    ? NfEmptyState(
                        illustration: NfIllustrationKind.shieldAlert,
                        title: 'No problems',
                        subtitle:
                            'When NetFuse notices a drop or server issue, a plain-language explanation appears here.',
                        actionLabel: l10n.actionRunDiagnostics,
                        onAction: () => context.push('/home/diagnostics'),
                      )
                    : ListView.separated(
                        padding: const EdgeInsets.all(NfSpace.lg),
                        itemCount: entries.length,
                        separatorBuilder: (_, _) => const SizedBox(height: NfSpace.sm),
                        itemBuilder: (_, i) {
                          final e = entries[i];
                          final p = presentFailure(e.failure, l10n);
                          final tone = switch (p.surface) {
                            ErrorSurface.securityScreen || ErrorSurface.fullScreen =>
                              NfRowStatusTone.critical,
                            ErrorSurface.banner || ErrorSurface.sheet =>
                              NfRowStatusTone.degraded,
                            _ => NfRowStatusTone.info,
                          };
                          return Container(
                            decoration: BoxDecoration(
                              color: nf.surface1,
                              borderRadius: NfRadius.brLg,
                              border: Border.all(color: nf.borderDefault),
                            ),
                            child: NfListRow(
                              title: p.title,
                              subtitle: p.message,
                              statusLabel: p.surface.name,
                              statusTone: tone,
                              showChevron: true,
                              onTap: () => context.push('/home/errors/${e.id}'),
                            ),
                          );
                        },
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// S-61 · Error detail screen (`/home/errors/:id`).
class ErrorDetailScreen extends ConsumerWidget {
  const ErrorDetailScreen({super.key, required this.errorId});

  final String errorId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final nf = context.nf;
    final l10n = AppLocalizations.of(context);
    final entry = ref
        .watch(errorLogProvider)
        .where((e) => e.id == errorId)
        .firstOrNull;
    final failure = entry?.failure ?? const UnknownFailure();
    final p = presentFailure(failure, l10n);

    return DecoratedBox(
      decoration: nf.canvasDecoration,
      child: Scaffold(
        backgroundColor: NfColors.transparent,
        body: SafeArea(
          child: Column(
            children: [
              NfAppBar.title(
                title: 'Problem details',
                onBack: () => context.pop(),
              ),
              Expanded(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.all(NfSpace.lg),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(p.title, style: NfType.titleL(nf.textPrimary)),
                      const SizedBox(height: NfSpace.sm),
                      Text(p.message, style: NfType.bodyM(nf.textSecondary)),
                      const SizedBox(height: NfSpace.lg),
                      Row(
                        children: [
                          Text('Support code: ', style: NfType.bodyS(nf.textSecondary)),
                          NfSupportCodeChip(
                            code: p.supportCode,
                            onCopied: () => ref
                                .read(toastProvider.notifier)
                                .show(l10n.toastCopied),
                          ),
                        ],
                      ),
                      const SizedBox(height: NfSpace.xl),
                      if (p.primaryLabel != null)
                        NfButton(
                          label: p.primaryLabel!,
                          size: NfButtonSize.large,
                          expand: true,
                          onPressed: () {
                            if (p.primaryAction == ErrorAction.runDiagnostics ||
                                p.primaryAction == ErrorAction.sendDiagnostics) {
                              context.push('/home/diagnostics');
                            } else {
                              context.go('/home');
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

/// S-72 · Recovery Screen (`/recovery/killed` -> SYS-001, `/recovery/crash` -> SYS-002).
class RecoveryScreen extends ConsumerWidget {
  const RecoveryScreen({super.key, required this.kind});

  final String kind;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final boot = ref.watch(bootStateProvider);
    final isCrash = kind == 'crash';
    final guide = ref.read(oemGuideRepositoryProvider).forBrand(boot.deviceBrand);

    return NfFullScreenError(
      title: isCrash ? l10n.errSys002Title : l10n.errSys001Title,
      message: isCrash ? l10n.errSys002Body : l10n.errSys001Body,
      illustration: isCrash
          ? NfIllustrationKind.shieldAlert
          : NfIllustrationKind.battery,
      supportCode: isCrash ? 'SYS-002' : 'SYS-001',
      glowKind: isCrash ? GlowKind.idle : GlowKind.degraded,
      steps: isCrash ? const [] : guide.steps,
      primaryLabel: isCrash
          ? l10n.actionSendDiagnostics
          : l10n.actionOpenBatterySettings,
      onPrimary: () async {
        if (isCrash) {
          await ref.read(bootStateProvider.notifier).clearCrash();
          ref.read(bootStateProvider.notifier).dismissKilledRecovery();
          if (context.mounted) context.go('/home/diagnostics/send');
        } else {
          await ref.read(bondHostPortProvider).openBatterySettings();
          ref.read(bootStateProvider.notifier).dismissKilledRecovery();
          if (context.mounted) context.go('/home');
        }
      },
      secondaryLabel: isCrash ? l10n.actionContinue : l10n.actionReconnect,
      onSecondary: () async {
        if (isCrash) {
          await ref.read(bootStateProvider.notifier).clearCrash();
          ref.read(bootStateProvider.notifier).dismissKilledRecovery();
        } else {
          ref.read(bootStateProvider.notifier).dismissKilledRecovery();
          await ref
              .read(bondHostPortProvider)
              .connect(ref.read(appSettingsProvider).selectedServerId);
        }
        if (context.mounted) context.go('/home');
      },
      exitLabel: l10n.actionClose,
      onExit: () async {
        if (isCrash) {
          await ref.read(bootStateProvider.notifier).clearCrash();
          ref.read(bootStateProvider.notifier).dismissKilledRecovery();
        } else {
          ref.read(bootStateProvider.notifier).dismissKilledRecovery();
        }
        if (context.mounted) context.go('/home');
      },
    );
  }
}
