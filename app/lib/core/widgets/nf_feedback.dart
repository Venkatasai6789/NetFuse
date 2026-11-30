import 'dart:async';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../theme/theme.dart';
import 'nf_hero.dart';
import 'nf_icons.dart';
import 'nf_illustrations.dart';
import 'nf_primitives.dart';

/// NF-50 · Inline banner (Info, Warning, Actionable).
enum NfBannerSeverity { info, warning, actionable }

class NfBanner extends StatelessWidget {
  const NfBanner({
    super.key,
    required this.severity,
    required this.title,
    required this.message,
    this.actionLabel,
    this.onAction,
    this.secondaryLabel,
    this.onSecondary,
    this.onDismiss,
  });

  final NfBannerSeverity severity;
  final String title;
  final String message;
  final String? actionLabel;
  final VoidCallback? onAction;
  final String? secondaryLabel;
  final VoidCallback? onSecondary;
  final VoidCallback? onDismiss;

  @override
  Widget build(BuildContext context) {
    final nf = context.nf;
    final (Color accent, NfIconData icon) = switch (severity) {
      NfBannerSeverity.info => (nf.sky, NfIconData.info),
      NfBannerSeverity.warning => (nf.amber, NfIconData.warning),
      NfBannerSeverity.actionable => (nf.primary, NfIconData.shield),
    };

    return Semantics(
      liveRegion: true,
      label: '$title. $message',
      child: Container(
        padding: const EdgeInsets.all(NfSpace.md),
        decoration: BoxDecoration(
          color: accent.withValues(alpha: nf.isDark ? 0.14 : 0.10),
          borderRadius: NfRadius.brSm,
          border: Border.all(color: accent.withValues(alpha: 0.45)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Padding(
                  padding: const EdgeInsets.only(top: 2),
                  child: NfIcon(icon, size: 18, color: accent),
                ),
                const SizedBox(width: NfSpace.md),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        style: NfType.bodyM(nf.textPrimary, weight: FontWeight.w500),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        message,
                        maxLines: 3,
                        overflow: TextOverflow.ellipsis,
                        style: NfType.bodyS(nf.textSecondary),
                      ),
                    ],
                  ),
                ),
                if (onDismiss != null)
                  GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: onDismiss,
                    child: Semantics(
                      button: true,
                      label: 'Dismiss notice',
                      child: SizedBox(
                        width: 36,
                        height: 36,
                        child: Center(
                          child: NfIcon(NfIconData.close, size: 16, color: nf.textSecondary),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
            if (actionLabel != null || secondaryLabel != null) ...[
              const SizedBox(height: NfSpace.sm),
              Wrap(
                spacing: NfSpace.sm,
                children: [
                  if (actionLabel != null && onAction != null)
                    NfButton(
                      label: actionLabel!,
                      size: NfButtonSize.small,
                      variant: NfButtonVariant.tonal,
                      onPressed: onAction,
                    ),
                  if (secondaryLabel != null && onSecondary != null)
                    NfButton(
                      label: secondaryLabel!,
                      size: NfButtonSize.small,
                      variant: NfButtonVariant.ghost,
                      onPressed: onSecondary,
                    ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// NF-51 · Modal bottom sheet container (r.xxl top radius, grabber, illustration, actions).
class NfBottomSheet extends StatelessWidget {
  const NfBottomSheet({
    super.key,
    required this.title,
    this.message,
    this.illustration,
    this.body,
    this.primaryLabel,
    this.onPrimary,
    this.secondaryLabel,
    this.onSecondary,
    this.supportCode,
  });

  final String title;
  final String? message;
  final NfIllustrationKind? illustration;
  final Widget? body;
  final String? primaryLabel;
  final VoidCallback? onPrimary;
  final String? secondaryLabel;
  final VoidCallback? onSecondary;
  final String? supportCode;

  static Future<T?> show<T>(
    BuildContext context, {
    required Widget child,
    bool isDismissible = true,
  }) {
    final nf = context.nf;
    return showModalBottomSheet<T>(
      context: context,
      useRootNavigator: true,
      isScrollControlled: true,
      isDismissible: isDismissible,
      enableDrag: isDismissible,
      barrierColor: nf.scrim,
      backgroundColor: NfColors.transparent,
      builder: (_) => child,
    );
  }

  @override
  Widget build(BuildContext context) {
    final nf = context.nf;
    return Container(
      decoration: BoxDecoration(
        color: nf.surface4,
        borderRadius: NfRadius.brSheetTop,
        border: Border(top: BorderSide(color: nf.borderHighlight)),
      ),
      padding: EdgeInsets.fromLTRB(
        NfSpace.xl,
        NfSpace.md,
        NfSpace.xl,
        MediaQuery.viewInsetsOf(context).bottom + NfSpace.xxl,
      ),
      child: SafeArea(
        top: false,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Center(
                child: Container(
                  width: 36,
                  height: 4,
                  decoration: BoxDecoration(
                    color: nf.borderStrong,
                    borderRadius: NfRadius.brPill,
                  ),
                ),
              ),
              const SizedBox(height: NfSpace.xl),
              if (illustration != null) ...[
                Center(child: NfIllustration(kind: illustration!, size: 96)),
                const SizedBox(height: NfSpace.lg),
              ],
              Text(title, style: NfType.titleL(nf.textPrimary)),
              if (message != null) ...[
                const SizedBox(height: NfSpace.sm),
                Text(message!, style: NfType.bodyM(nf.textSecondary)),
              ],
              if (body != null) ...[
                const SizedBox(height: NfSpace.lg),
                body!,
              ],
              if (supportCode != null) ...[
                const SizedBox(height: NfSpace.md),
                Align(
                  alignment: Alignment.centerLeft,
                  child: NfSupportCodeChip(code: supportCode!),
                ),
              ],
              if (primaryLabel != null) ...[
                const SizedBox(height: NfSpace.xl),
                NfButton(
                  label: primaryLabel!,
                  size: NfButtonSize.large,
                  expand: true,
                  onPressed: onPrimary ?? () => Navigator.of(context, rootNavigator: true).maybePop(),
                ),
              ],
              if (secondaryLabel != null) ...[
                const SizedBox(height: NfSpace.sm),
                NfButton(
                  label: secondaryLabel!,
                  variant: NfButtonVariant.ghost,
                  expand: true,
                  onPressed: onSecondary,
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// NF-52 · Full-screen Blocking / Security / Recovery error screen (DS NF-52).
/// Security variant uses static intensified coral glow and never auto-retries.
class NfFullScreenError extends StatefulWidget {
  const NfFullScreenError({
    super.key,
    required this.title,
    required this.message,
    required this.illustration,
    required this.supportCode,
    this.glowKind = GlowKind.failed,
    this.isSecurity = false,
    this.steps = const [],
    this.primaryLabel,
    this.onPrimary,
    this.secondaryLabel,
    this.onSecondary,
    required this.exitLabel,
    required this.onExit,
  });

  final String title;
  final String message;
  final NfIllustrationKind illustration;
  final String supportCode;
  final GlowKind glowKind;
  final bool isSecurity;
  final List<String> steps;
  final String? primaryLabel;
  final VoidCallback? onPrimary;
  final String? secondaryLabel;
  final VoidCallback? onSecondary;
  final String exitLabel;
  final VoidCallback onExit;

  @override
  State<NfFullScreenError> createState() => _NfFullScreenErrorState();
}

class _NfFullScreenErrorState extends State<NfFullScreenError> {
  bool _showDetails = false;

  @override
  Widget build(BuildContext context) {
    final nf = context.nf;
    final effectiveGlow = widget.isSecurity ? GlowKind.security : widget.glowKind;

    return Semantics(
      liveRegion: true,
      label: '${widget.title}. ${widget.message}',
      child: DecoratedBox(
        decoration: nf.canvasDecoration,
        child: Scaffold(
          backgroundColor: NfColors.transparent,
          body: SafeArea(
            child: SingleChildScrollView(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  NfGlowCard(
                    kind: effectiveGlow,
                    minHeight: 270,
                    child: Column(
                      children: [
                        const SizedBox(height: NfSpace.xl),
                        NfIllustration(
                          kind: widget.illustration,
                          size: 148,
                          accentColor: widget.isSecurity ? nf.coral : null,
                        ),
                        const SizedBox(height: NfSpace.md),
                        NfPill(
                          label: widget.isSecurity ? 'SECURITY STOP' : 'ACTION NEEDED',
                          tone: widget.isSecurity || effectiveGlow == GlowKind.failed
                              ? NfPillTone.failed
                              : NfPillTone.degraded,
                        ),
                      ],
                    ),
                  ),
                  NfStackedSheet(
                    padding: const EdgeInsets.all(NfSpace.xl),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Text(widget.title, style: NfType.titleL(nf.textPrimary)),
                        const SizedBox(height: NfSpace.sm),
                        Text(widget.message, style: NfType.bodyM(nf.textSecondary)),
                        if (widget.steps.isNotEmpty) ...[
                          const SizedBox(height: NfSpace.xl),
                          for (var i = 0; i < widget.steps.length; i++)
                            Padding(
                              padding: const EdgeInsets.only(bottom: NfSpace.md),
                              child: Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Container(
                                    width: 24,
                                    height: 24,
                                    decoration: BoxDecoration(
                                      shape: BoxShape.circle,
                                      color: nf.surface3,
                                    ),
                                    child: Center(
                                      child: Text(
                                        '${i + 1}',
                                        style: NfType.labelMono(nf.textPrimary),
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: NfSpace.md),
                                  Expanded(
                                    child: Text(
                                      widget.steps[i],
                                      style: NfType.bodyM(nf.textPrimary),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                        ],
                        const SizedBox(height: NfSpace.xl),
                        if (widget.primaryLabel != null && widget.onPrimary != null)
                          NfButton(
                            label: widget.primaryLabel!,
                            size: NfButtonSize.large,
                            variant: widget.isSecurity
                                ? NfButtonVariant.destructive
                                : NfButtonVariant.primary,
                            expand: true,
                            onPressed: widget.onPrimary,
                          ),
                        if (widget.secondaryLabel != null && widget.onSecondary != null) ...[
                          const SizedBox(height: NfSpace.sm),
                          NfButton(
                            label: widget.secondaryLabel!,
                            variant: NfButtonVariant.tonal,
                            expand: true,
                            onPressed: widget.onSecondary,
                          ),
                        ],
                        const SizedBox(height: NfSpace.sm),
                        NfButton(
                          label: widget.exitLabel,
                          variant: NfButtonVariant.ghost,
                          expand: true,
                          onPressed: widget.onExit,
                        ),
                        const SizedBox(height: NfSpace.lg),
                        // Collapsible Details row — support codes NEVER appear as primary copy (ARCH §12.1)
                        GestureDetector(
                          behavior: HitTestBehavior.opaque,
                          onTap: () => setState(() => _showDetails = !_showDetails),
                          child: Padding(
                            padding: const EdgeInsets.symmetric(vertical: NfSpace.sm),
                            child: Row(
                              children: [
                                Text('Details', style: NfType.bodyS(nf.textSecondary, weight: FontWeight.w500)),
                                const SizedBox(width: 4),
                                NfIcon(
                                  _showDetails ? NfIconData.chevronDown : NfIconData.chevronRight,
                                  size: 14,
                                  color: nf.textSecondary,
                                ),
                              ],
                            ),
                          ),
                        ),
                        if (_showDetails)
                          Padding(
                            padding: const EdgeInsets.only(top: NfSpace.xs),
                            child: Row(
                              children: [
                                Text('Support code: ', style: NfType.bodyS(nf.textSecondary)),
                                NfSupportCodeChip(code: widget.supportCode),
                              ],
                            ),
                          ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// NF-53 · Floating Toast bar above floating tab bar with optional Undo action.
class NfToastBar extends StatelessWidget {
  const NfToastBar({
    super.key,
    required this.message,
    this.undoLabel,
    this.onUndo,
    this.onDismiss,
  });

  final String message;
  final String? undoLabel;
  final VoidCallback? onUndo;
  final VoidCallback? onDismiss;

  @override
  Widget build(BuildContext context) {
    final nf = context.nf;
    return Semantics(
      liveRegion: true,
      label: message,
      child: Container(
        margin: const EdgeInsets.symmetric(horizontal: NfSpace.lg),
        padding: const EdgeInsets.symmetric(
          horizontal: NfSpace.lg,
          vertical: NfSpace.md,
        ),
        decoration: BoxDecoration(
          color: nf.surface4,
          borderRadius: NfRadius.brMd,
          border: Border.all(color: nf.borderDefault),
          boxShadow: nf.cardShadows,
        ),
        child: Row(
          children: [
            Expanded(
              child: Text(
                message,
                style: NfType.bodyM(nf.textPrimary).copyWith(
                  decoration: TextDecoration.none,
                ),
              ),
            ),
            if (undoLabel != null && onUndo != null) ...[
              const SizedBox(width: NfSpace.sm),
              NfButton(
                label: undoLabel!,
                size: NfButtonSize.small,
                variant: NfButtonVariant.ghost,
                onPressed: onUndo,
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// NF-54 · Confirmation dialog (radius r.xl, max 2 actions).
class NfDialog extends StatelessWidget {
  const NfDialog({
    super.key,
    required this.title,
    required this.message,
    required this.confirmLabel,
    required this.cancelLabel,
    required this.onConfirm,
    this.destructive = false,
  });

  final String title;
  final String message;
  final String confirmLabel;
  final String cancelLabel;
  final VoidCallback onConfirm;
  final bool destructive;

  static Future<bool?> show(
    BuildContext context, {
    required String title,
    required String message,
    required String confirmLabel,
    String cancelLabel = 'Cancel',
    bool destructive = false,
  }) {
    final nf = context.nf;
    return showDialog<bool>(
      context: context,
      useRootNavigator: true,
      barrierColor: nf.scrim,
      builder: (ctx) => NfDialog(
        title: title,
        message: message,
        confirmLabel: confirmLabel,
        cancelLabel: cancelLabel,
        destructive: destructive,
        onConfirm: () => Navigator.of(ctx).pop(true),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final nf = context.nf;
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(NfSpace.xxl),
        child: Material(
          color: nf.surface4,
          borderRadius: NfRadius.brXl,
          child: Container(
            padding: const EdgeInsets.all(NfSpace.xl),
            decoration: BoxDecoration(
              borderRadius: NfRadius.brXl,
              border: Border.all(color: nf.borderDefault),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(title, style: NfType.titleL(nf.textPrimary)),
                const SizedBox(height: NfSpace.sm),
                Text(message, style: NfType.bodyM(nf.textSecondary)),
                const SizedBox(height: NfSpace.xl),
                Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    NfButton(
                      label: cancelLabel,
                      variant: NfButtonVariant.ghost,
                      onPressed: () => Navigator.of(context).pop(false),
                    ),
                    const SizedBox(width: NfSpace.sm),
                    NfButton(
                      label: confirmLabel,
                      variant: destructive
                          ? NfButtonVariant.destructive
                          : NfButtonVariant.primary,
                      onPressed: onConfirm,
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// NF-55 · Violet-tinted shimmer skeleton (respects reduce motion).
class NfSkeleton extends StatefulWidget {
  const NfSkeleton({
    super.key,
    this.width = double.infinity,
    required this.height,
    this.radius = NfRadius.lg,
  });

  final double width;
  final double height;
  final double radius;

  @override
  State<NfSkeleton> createState() => _NfSkeletonState();
}

class _NfSkeletonState extends State<NfSkeleton>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl;

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(vsync: this, duration: NfMotion.shimmer);
    unawaited(_ctrl.repeat());
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final nf = context.nf;
    final reduce = MediaQuery.disableAnimationsOf(context);
    if (reduce) {
      return Container(
        width: widget.width,
        height: widget.height,
        decoration: BoxDecoration(
          color: nf.surface2,
          borderRadius: BorderRadius.circular(widget.radius),
        ),
      );
    }

    return AnimatedBuilder(
      animation: _ctrl,
      builder: (context, _) {
        final offset = -1.0 + _ctrl.value * 3.0;
        return Container(
          width: widget.width,
          height: widget.height,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(widget.radius),
            gradient: LinearGradient(
              begin: Alignment(offset - 0.6, 0),
              end: Alignment(offset + 0.6, 0),
              colors: [
                nf.surface2,
                nf.violet.withValues(alpha: nf.isDark ? 0.16 : 0.12),
                nf.surface2,
              ],
            ),
          ),
        );
      },
    );
  }
}

/// NF-56 · Empty state (120 dp illustration, 1-line title, 1 primary action).
class NfEmptyState extends StatelessWidget {
  const NfEmptyState({
    super.key,
    required this.illustration,
    required this.title,
    this.subtitle,
    this.actionLabel,
    this.onAction,
  });

  final NfIllustrationKind illustration;
  final String title;
  final String? subtitle;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    final nf = context.nf;
    return Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: NfSpace.xl,
        vertical: NfSpace.s32,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          NfIllustration(kind: illustration, size: 120, accentColor: nf.primary),
          const SizedBox(height: NfSpace.lg),
          Text(title, textAlign: TextAlign.center, style: NfType.titleM(nf.textPrimary)),
          if (subtitle != null) ...[
            const SizedBox(height: NfSpace.xs),
            Text(subtitle!, textAlign: TextAlign.center, style: NfType.bodyS(nf.textSecondary)),
          ],
          if (actionLabel != null && onAction != null) ...[
            const SizedBox(height: NfSpace.xl),
            NfButton(label: actionLabel!, onPressed: onAction),
          ],
        ],
      ),
    );
  }
}

/// NF-57 · Copyable monospace support code chip.
class NfSupportCodeChip extends StatefulWidget {
  const NfSupportCodeChip({
    super.key,
    required this.code,
    this.onCopied,
  });

  final String code;
  final VoidCallback? onCopied;

  @override
  State<NfSupportCodeChip> createState() => _NfSupportCodeChipState();
}

class _NfSupportCodeChipState extends State<NfSupportCodeChip> {
  bool _copied = false;

  @override
  Widget build(BuildContext context) {
    final nf = context.nf;
    return Semantics(
      button: true,
      label: 'Copy support code ${widget.code}',
      child: GestureDetector(
        onTap: () {
          unawaited(Clipboard.setData(ClipboardData(text: widget.code)));
          unawaited(NfHaptics.detent());
          setState(() => _copied = true);
          widget.onCopied?.call();
        },
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
          decoration: BoxDecoration(
            color: nf.surface3,
            borderRadius: NfRadius.brXs,
            border: Border.all(color: nf.borderDefault),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(widget.code, style: NfType.chipMono(nf.textPrimary)),
              const SizedBox(width: 6),
              NfIcon(
                _copied ? NfIconData.check : NfIconData.copy,
                size: 13,
                color: _copied ? nf.mint : nf.textSecondary,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// NF-58 · Notification content model mirroring FLOW F11 and Kotlin NotificationBuilder.
enum NfNotificationKind {
  foreground,
  linkLost,
  anotherVpn,
  budgetReached,
  serviceKilled,
}

@immutable
class NfNotificationContent {
  const NfNotificationContent({
    required this.kind,
    required this.title,
    required this.body,
    required this.actionLabel,
    required this.deepLinkRoute,
  });

  final NfNotificationKind kind;
  final String title;
  final String body;
  final String actionLabel;
  final String deepLinkRoute;

  static NfNotificationContent foregroundBonded({
    required String summaryLinks,
    required double downMbps,
  }) =>
      NfNotificationContent(
        kind: NfNotificationKind.foreground,
        title: 'NetFuse · Bonded',
        body: '$summaryLinks · ${downMbps.round()} Mbps',
        actionLabel: 'Disconnect',
        deepLinkRoute: '/home',
      );

  static const NfNotificationContent linkLost = NfNotificationContent(
    kind: NfNotificationKind.linkLost,
    title: 'Mobile data lost, still online on Wi-Fi',
    body: 'NetFuse kept your connection active on Wi-Fi.',
    actionLabel: 'Open',
    deepLinkRoute: '/links',
  );

  static const NfNotificationContent anotherVpn = NfNotificationContent(
    kind: NfNotificationKind.anotherVpn,
    title: 'Tunnel stopped. Another VPN took over.',
    body: 'Only one VPN can run at a time on Android.',
    actionLabel: 'Reconnect',
    deepLinkRoute: '/home?banner=VPN-002',
  );

  static NfNotificationContent budgetReached(String linkId) =>
      NfNotificationContent(
        kind: NfNotificationKind.budgetReached,
        title: 'Daily data budget reached',
        body: 'Mobile data was paused to protect your daily limit.',
        actionLabel: 'Raise budget',
        deepLinkRoute: '/links/$linkId',
      );

  static const NfNotificationContent serviceKilled = NfNotificationContent(
    kind: NfNotificationKind.serviceKilled,
    title: 'NetFuse was stopped by your phone',
    body: 'Allow NetFuse to run in the background to prevent drops.',
    actionLabel: 'Open battery settings',
    deepLinkRoute: '/recovery/killed',
  );
}
