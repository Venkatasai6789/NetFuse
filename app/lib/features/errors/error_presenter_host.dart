import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/error/app_failure.dart';
import '../../core/l10n/app_localizations.dart';
import '../../core/theme/theme.dart';
import '../../core/widgets/nf_feedback.dart';
import '../../core/widgets/nf_illustrations.dart';
import 'error_presentation.dart';

/// Rate-limits warning banner reappearances to at most once per 10 minutes (FLOW §6.2).
class BannerCooldownTracker {
  BannerCooldownTracker({DateTime Function()? clock}) : _clock = clock ?? DateTime.now;

  final DateTime Function() _clock;
  final Map<String, DateTime> _dismissedAt = {};

  bool canShow(String code) {
    final last = _dismissedAt[code];
    if (last == null) return true;
    return _clock().difference(last) >= NfTiming.bannerCooldown;
  }

  void recordDismiss(String code) {
    _dismissedAt[code] = _clock();
  }
}

@immutable
class ToastMessage {
  const ToastMessage({
    required this.id,
    required this.text,
    this.undoLabel,
    this.onUndo,
  });

  final int id;
  final String text;
  final String? undoLabel;
  final VoidCallback? onUndo;
}

class ToastNotifier extends StateNotifier<ToastMessage?> {
  ToastNotifier() : super(null);
  Timer? _timer;
  int _seq = 0;

  void show(
    String text, {
    String? undoLabel,
    VoidCallback? onUndo,
    Duration? ttl,
  }) {
    _timer?.cancel();
    final nextId = ++_seq;
    state = ToastMessage(
      id: nextId,
      text: text,
      undoLabel: undoLabel,
      onUndo: onUndo,
    );
    _timer = Timer(
      ttl ?? (onUndo != null ? NfTiming.toastUndo : NfTiming.toastShort),
      () {
        if (state?.id == nextId) state = null;
      },
    );
  }

  void dismiss() {
    _timer?.cancel();
    state = null;
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }
}

final toastProvider = StateNotifierProvider<ToastNotifier, ToastMessage?>(
  (ref) => ToastNotifier(),
);

@immutable
class ErrorHistoryEntry {
  const ErrorHistoryEntry({
    required this.id,
    required this.failure,
    required this.timestamp,
    this.read = false,
  });

  final String id;
  final AppFailure failure;
  final DateTime timestamp;
  final bool read;

  ErrorHistoryEntry copyWith({bool? read}) => ErrorHistoryEntry(
        id: id,
        failure: failure,
        timestamp: timestamp,
        read: read ?? this.read,
      );
}

/// Retains at most 50 recent error entries (Prompt 13 acceptance criterion).
class ErrorLogNotifier extends StateNotifier<List<ErrorHistoryEntry>> {
  ErrorLogNotifier() : super(const []);

  static const int maxEntries = 50;
  int _counter = 0;

  void record(AppFailure failure, {DateTime? at}) {
    final entry = ErrorHistoryEntry(
      id: 'err-${++_counter}',
      failure: failure,
      timestamp: at ?? DateTime.now(),
    );
    final next = [entry, ...state];
    state = next.length > maxEntries ? next.sublist(0, maxEntries) : next;
  }

  void markAllRead() {
    state = [for (final e in state) e.copyWith(read: true)];
  }

  void clear() => state = const [];
}

final errorLogProvider =
    StateNotifierProvider<ErrorLogNotifier, List<ErrorHistoryEntry>>(
  (ref) => ErrorLogNotifier(),
);

final unreadErrorCountProvider = Provider<int>((ref) {
  return ref.watch(errorLogProvider).where((e) => !e.read).length;
});

final activeFailureProvider = StateProvider<AppFailure?>((ref) => null);

final bannerCooldownProvider = Provider<BannerCooldownTracker>(
  (ref) => BannerCooldownTracker(),
);

/// State-driven overlay host layered above the AppShell tabs (NAV §2.4).
/// Blocking & Security surfaces disable system Back via PopScope(canPop: false).
class ErrorPresenterHost extends ConsumerWidget {
  const ErrorPresenterHost({
    super.key,
    required this.child,
    required this.onAction,
  });

  final Widget child;
  final void Function(ErrorAction action, AppFailure failure) onAction;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final active = ref.watch(activeFailureProvider);
    final toast = ref.watch(toastProvider);
    final l10n = AppLocalizations.of(context);
    final presentation = active != null ? presentFailure(active, l10n) : null;

    final isBlockingOverlay = presentation != null &&
        (presentation.surface == ErrorSurface.fullScreen ||
            presentation.surface == ErrorSurface.securityScreen);

    return Stack(
      children: [
        child,
        if (toast != null)
          Positioned(
            left: 0,
            right: 0,
            bottom: NfSpace.tabBarHeight + NfSpace.s32,
            child: SafeArea(
              top: false,
              child: NfToastBar(
                message: toast.text,
                undoLabel: toast.undoLabel,
                onUndo: toast.onUndo == null
                    ? null
                    : () {
                        toast.onUndo!();
                        ref.read(toastProvider.notifier).dismiss();
                      },
                onDismiss: () => ref.read(toastProvider.notifier).dismiss(),
              ),
            ),
          ),
        if (isBlockingOverlay && active != null)
          Positioned.fill(
            child: PopScope(
              canPop: false,
              child: NfFullScreenError(
                title: presentation.title,
                message: presentation.message,
                illustration:
                    presentation.illustration ?? NfIllustrationKind.cloudOff,
                supportCode: presentation.supportCode,
                glowKind: presentation.glow,
                isSecurity: presentation.surface == ErrorSurface.securityScreen,
                primaryLabel: presentation.primaryLabel,
                onPrimary: presentation.primaryAction == null
                    ? null
                    : () => onAction(presentation.primaryAction!, active),
                secondaryLabel: presentation.secondaryLabel,
                onSecondary: presentation.secondaryAction == null
                    ? null
                    : () => onAction(presentation.secondaryAction!, active),
                exitLabel: l10n.actionDisconnect,
                onExit: () {
                  onAction(ErrorAction.disconnect, active);
                  ref.read(activeFailureProvider.notifier).state = null;
                },
              ),
            ),
          ),
      ],
    );
  }
}
