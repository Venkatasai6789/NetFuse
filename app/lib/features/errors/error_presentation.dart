import 'package:flutter/foundation.dart';

import '../../core/error/app_failure.dart';
import '../../core/l10n/app_localizations.dart';
import '../../core/theme/glow.dart';
import '../../core/widgets/nf_illustrations.dart';

enum ErrorSurface { chip, banner, sheet, fullScreen, securityScreen, toast }

enum ErrorAction {
  openNetworkSettings,
  runDiagnostics,
  showHowToAddLink,
  openCaptivePortal,
  requestVpnPermission,
  reconnect,
  retry,
  changeRegion,
  signInAgain,
  managePlan,
  disconnect,
  contactSupport,
  reportSecurity,
  openBatterySettings,
  sendDiagnostics,
  whySmartMode,
  forceBonding,
  showSupportedAdapters,
  openBluetoothSettings,
  dismiss,
}

@immutable
class ErrorPresentation {
  const ErrorPresentation({
    required this.surface,
    required this.glow,
    required this.title,
    required this.message,
    required this.supportCode,
    this.primaryLabel,
    this.primaryAction,
    this.secondaryLabel,
    this.secondaryAction,
    this.illustration,
    this.autoRetryAllowed = true,
    this.isWarningBanner = false,
  });

  final ErrorSurface surface;
  final GlowKind glow;
  final String title;
  final String message;
  final String supportCode;
  final String? primaryLabel;
  final ErrorAction? primaryAction;
  final String? secondaryLabel;
  final ErrorAction? secondaryAction;
  final NfIllustrationKind? illustration;
  final bool autoRetryAllowed;
  final bool isWarningBanner;
}

/// Exhaustive presentation mapper covering all 16 codes from FLOW §6.2.
/// Compiler-checked via sealed [AppFailure].
ErrorPresentation presentFailure(AppFailure failure, AppLocalizations l10n) =>
    switch (failure) {
      NoUsableLinks() => ErrorPresentation(
          surface: ErrorSurface.fullScreen,
          glow: GlowKind.failed,
          title: l10n.errNet001Title,
          message: l10n.errNet001Body,
          primaryLabel: l10n.actionOpenNetworkSettings,
          primaryAction: ErrorAction.openNetworkSettings,
          secondaryLabel: l10n.actionRunDiagnostics,
          secondaryAction: ErrorAction.runDiagnostics,
          illustration: NfIllustrationKind.offline,
          supportCode: failure.code,
        ),
      OnlyOneLink() => ErrorPresentation(
          surface: ErrorSurface.banner,
          glow: GlowKind.singlePath,
          title: l10n.errNet002Title,
          message: l10n.errNet002Body,
          primaryLabel: l10n.actionShowMeHow,
          primaryAction: ErrorAction.showHowToAddLink,
          secondaryLabel: l10n.actionDismiss,
          secondaryAction: ErrorAction.dismiss,
          supportCode: failure.code,
        ),
      LinkNoInternet() => ErrorPresentation(
          surface: ErrorSurface.chip,
          glow: GlowKind.degraded,
          title: l10n.errNet003Title,
          message: l10n.errNet003Body,
          primaryLabel: l10n.actionSignInWifi,
          primaryAction: ErrorAction.openCaptivePortal,
          secondaryLabel: l10n.actionIgnoreLink,
          secondaryAction: ErrorAction.dismiss,
          supportCode: failure.code,
        ),
      VpnPermissionDenied() => ErrorPresentation(
          surface: ErrorSurface.sheet,
          glow: GlowKind.connecting,
          title: l10n.errVpn001Title,
          message: l10n.errVpn001Body,
          primaryLabel: l10n.actionGrantPermission,
          primaryAction: ErrorAction.requestVpnPermission,
          secondaryLabel: l10n.actionNotNow,
          secondaryAction: ErrorAction.dismiss,
          illustration: NfIllustrationKind.key,
          supportCode: failure.code,
        ),
      VpnRevoked() => ErrorPresentation(
          surface: ErrorSurface.banner,
          glow: GlowKind.degraded,
          title: l10n.errVpn002Title,
          message: l10n.errVpn002Body,
          primaryLabel: l10n.actionReconnect,
          primaryAction: ErrorAction.reconnect,
          secondaryLabel: l10n.actionDismiss,
          secondaryAction: ErrorAction.dismiss,
          supportCode: failure.code,
          isWarningBanner: true,
        ),
      ServerUnreachable(:final exhausted) => ErrorPresentation(
          surface: exhausted ? ErrorSurface.fullScreen : ErrorSurface.banner,
          glow: exhausted ? GlowKind.failed : GlowKind.reconnecting,
          title: l10n.errSrv001Title,
          message: l10n.errSrv001Body,
          primaryLabel: l10n.actionRetryNow,
          primaryAction: ErrorAction.retry,
          secondaryLabel: l10n.actionChangeRegion,
          secondaryAction: ErrorAction.changeRegion,
          illustration: NfIllustrationKind.cloudOff,
          supportCode: failure.code,
          isWarningBanner: !exhausted,
        ),
      AuthExpired() => ErrorPresentation(
          surface: ErrorSurface.sheet,
          glow: GlowKind.connecting,
          title: l10n.errSrv002Title,
          message: l10n.errSrv002Body,
          primaryLabel: l10n.actionSignInAgain,
          primaryAction: ErrorAction.signInAgain,
          secondaryLabel: l10n.actionLater,
          secondaryAction: ErrorAction.dismiss,
          illustration: NfIllustrationKind.key,
          supportCode: failure.code,
        ),
      ServerBusy() => ErrorPresentation(
          surface: ErrorSurface.toast,
          glow: GlowKind.degraded,
          title: l10n.errSrv003Title,
          message: l10n.errSrv003Body,
          supportCode: failure.code,
        ),
      QuotaExceeded(:final resetAt) => ErrorPresentation(
          surface: ErrorSurface.fullScreen,
          glow: GlowKind.failed,
          title: l10n.errSrv004Title,
          message: l10n.errSrv004Body(resetAt ?? '1 Dec 2026'),
          primaryLabel: l10n.actionManagePlan,
          primaryAction: ErrorAction.managePlan,
          secondaryLabel: l10n.actionDisconnect,
          secondaryAction: ErrorAction.disconnect,
          illustration: NfIllustrationKind.gaugeEmpty,
          supportCode: failure.code,
        ),
      HandshakeRejected() => ErrorPresentation(
          surface: ErrorSurface.securityScreen,
          glow: GlowKind.security,
          title: l10n.errSec001Title,
          message: l10n.errSec001Body,
          primaryLabel: l10n.actionContactSupport,
          primaryAction: ErrorAction.contactSupport,
          secondaryLabel: l10n.actionReportThis,
          secondaryAction: ErrorAction.reportSecurity,
          illustration: NfIllustrationKind.shieldAlert,
          supportCode: failure.code,
          autoRetryAllowed: false, // SEC-001 NEVER auto-retries!
        ),
      ServiceKilled() => ErrorPresentation(
          surface: ErrorSurface.fullScreen,
          glow: GlowKind.degraded,
          title: l10n.errSys001Title,
          message: l10n.errSys001Body,
          primaryLabel: l10n.actionOpenBatterySettings,
          primaryAction: ErrorAction.openBatterySettings,
          secondaryLabel: l10n.actionReconnect,
          secondaryAction: ErrorAction.reconnect,
          illustration: NfIllustrationKind.battery,
          supportCode: failure.code,
        ),
      CrashRecovered() => ErrorPresentation(
          surface: ErrorSurface.fullScreen,
          glow: GlowKind.idle,
          title: l10n.errSys002Title,
          message: l10n.errSys002Body,
          primaryLabel: l10n.actionSendDiagnostics,
          primaryAction: ErrorAction.sendDiagnostics,
          secondaryLabel: l10n.actionContinue,
          secondaryAction: ErrorAction.dismiss,
          illustration: NfIllustrationKind.shieldAlert,
          supportCode: failure.code,
        ),
      BondingSlowerThanSingle() => ErrorPresentation(
          surface: ErrorSurface.banner,
          glow: GlowKind.singlePath,
          title: l10n.errPerf001Title,
          message: l10n.errPerf001Body,
          primaryLabel: l10n.actionWhy,
          primaryAction: ErrorAction.whySmartMode,
          secondaryLabel: l10n.actionForceBonding,
          secondaryAction: ErrorAction.forceBonding,
          supportCode: failure.code,
        ),
      UsbAdapterNotRecognised() => ErrorPresentation(
          surface: ErrorSurface.toast,
          glow: GlowKind.singlePath,
          title: l10n.errUsb001Title,
          message: l10n.errUsb001Body,
          primaryLabel: l10n.actionShowSupportedAdapters,
          primaryAction: ErrorAction.showSupportedAdapters,
          supportCode: failure.code,
        ),
      BluetoothPanFailed() => ErrorPresentation(
          surface: ErrorSurface.chip,
          glow: GlowKind.idle,
          title: l10n.errBt001Title,
          message: l10n.errBt001Body,
          primaryLabel: l10n.actionOpenBluetoothSettings,
          primaryAction: ErrorAction.openBluetoothSettings,
          secondaryLabel: l10n.actionDismiss,
          secondaryAction: ErrorAction.dismiss,
          supportCode: failure.code,
        ),
      UnknownFailure() => ErrorPresentation(
          surface: ErrorSurface.fullScreen,
          glow: GlowKind.idle,
          title: l10n.errGen000Title,
          message: l10n.errGen000Body,
          primaryLabel: l10n.actionRetry,
          primaryAction: ErrorAction.retry,
          secondaryLabel: l10n.actionSendDiagnostics,
          secondaryAction: ErrorAction.sendDiagnostics,
          illustration: NfIllustrationKind.cloudOff,
          supportCode: failure.code,
        ),
    };
