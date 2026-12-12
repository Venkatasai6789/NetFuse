// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Telugu (`te`).
class AppLocalizationsTe extends AppLocalizations {
  AppLocalizationsTe([String locale = 'te']) : super(locale);

  @override
  String get appName => 'NetFuse';

  @override
  String get tabHome => 'హోమ్';

  @override
  String get tabBoost => 'Boost';

  @override
  String get tabLinks => 'కనెక్షన్లు';

  @override
  String get tabUsage => 'వినియోగం';

  @override
  String get tabSettings => 'సెట్టింగ్లు';

  @override
  String get pillOffline => 'OFFLINE';

  @override
  String get pillConnecting => 'CONNECTING';

  @override
  String get pillFindingLinks => 'FINDING LINKS';

  @override
  String get pillSecuring => 'SECURING';

  @override
  String pillBonded(int count) {
    return 'BONDED · $count LINKS';
  }

  @override
  String pillDegraded(int active, int total) {
    return 'DEGRADED · $active OF $total';
  }

  @override
  String get pillOneLink => 'ONE LINK';

  @override
  String get pillBestLinkOnly => 'BEST LINK ONLY';

  @override
  String get pillReconnecting => 'RECONNECTING';

  @override
  String get pillFailed => 'FAILED';

  @override
  String get pillDisconnecting => 'DISCONNECTING';

  @override
  String get pillSampleData => 'SAMPLE DATA';

  @override
  String get actionConnect => 'Connect';

  @override
  String get actionDisconnect => 'Disconnect';

  @override
  String get actionCancel => 'Cancel';

  @override
  String get actionRetry => 'Retry';

  @override
  String get actionRetryNow => 'Retry now';

  @override
  String get actionContinue => 'Continue';

  @override
  String get actionGetStarted => 'Get started';

  @override
  String get actionNext => 'Next';

  @override
  String get actionSkip => 'Skip';

  @override
  String get actionSkipIntro => 'Skip intro';

  @override
  String get actionSkipForNow => 'Skip for now';

  @override
  String get actionSkipTest => 'Skip test';

  @override
  String get actionDismiss => 'Dismiss';

  @override
  String get actionClose => 'Close';

  @override
  String get actionDone => 'Done';

  @override
  String get actionUndo => 'Undo';

  @override
  String get actionViewAll => 'View all';

  @override
  String get actionWhy => 'Why?';

  @override
  String get actionInspectHealth => 'Inspect link health';

  @override
  String get actionSendDiagnostics => 'Send diagnostics';

  @override
  String get actionRunDiagnostics => 'Run diagnostics';

  @override
  String get actionOpenNetworkSettings => 'Open network settings';

  @override
  String get actionOpenBatterySettings => 'Open battery settings';

  @override
  String get actionOpenBluetoothSettings => 'Open Bluetooth settings';

  @override
  String get actionShowMeHow => 'Show me how';

  @override
  String get actionSignInWifi => 'Sign in to Wi-Fi';

  @override
  String get actionIgnoreLink => 'Ignore this connection';

  @override
  String get actionGrantPermission => 'Grant permission';

  @override
  String get actionNotNow => 'Not now';

  @override
  String get actionReconnect => 'Reconnect';

  @override
  String get actionChangeRegion => 'Change region';

  @override
  String get actionSignInAgain => 'Sign in again';

  @override
  String get actionLater => 'Later';

  @override
  String get actionManagePlan => 'Manage plan';

  @override
  String get actionContactSupport => 'Contact support';

  @override
  String get actionReportThis => 'Report this';

  @override
  String get actionForceBonding => 'Force bonding';

  @override
  String get actionShowSupportedAdapters => 'Show supported adapters';

  @override
  String get actionSaveAndContinue => 'Save and continue';

  @override
  String get actionUseRecommended => 'Use recommended';

  @override
  String get actionConnectNow => 'Connect now';

  @override
  String get actionGoToHome => 'Go to Home';

  @override
  String get actionAllowNotifications => 'Allow notifications';

  @override
  String get actionIUnderstand => 'I understand';

  @override
  String get actionTryAgain => 'Try again';

  @override
  String get actionExploreSampleData => 'Explore with sample data';

  @override
  String get actionRaiseBudget => 'Raise budget';

  @override
  String get actionKeepOffToday => 'Keep off today';

  @override
  String get actionAddConnection => 'Add a connection';

  @override
  String get actionTestConnection => 'Test this connection';

  @override
  String get actionRunSelfTest => 'Run self-test';

  @override
  String get obWelcomeTitle => 'Two connections. One steadier internet.';

  @override
  String get obWelcomeBody =>
      'NetFuse combines your Wi-Fi and mobile data so a drop in one doesn’t drop your call.';

  @override
  String get obHowCard1Title => 'Use every connection at once';

  @override
  String get obHowCard1Body =>
      'Wi-Fi, mobile data, even a USB cable, working together.';

  @override
  String get obHowCard2Title => 'Stay online when one drops';

  @override
  String get obHowCard2Body =>
      'If one connection fails, the others carry on, usually in under two seconds.';

  @override
  String get obHowCard3Title => 'Faster when it can be, never slower';

  @override
  String get obHowCard3Body =>
      'Many downloads at once get the biggest boost. A single download may gain little. Smart mode picks the best way automatically and tells you why.';

  @override
  String get obPrivacyTitle => 'How your data travels';

  @override
  String get obPrivacyBody =>
      'NetFuse sends your traffic, encrypted, to a NetFuse server, which passes it to the internet. That means the server can see which sites your phone connects to. We don’t keep logs of what you browse. We keep only usage totals for your data allowance.';

  @override
  String get obPrivacyTelemetryToggle =>
      'Share anonymous diagnostics to improve NetFuse';

  @override
  String get obNotifTitle => 'Know what’s happening';

  @override
  String get obNotifBody =>
      'NetFuse shows a small notification while it runs, so you can see the connection and disconnect with one tap.';

  @override
  String get obVpnTitle => 'One permission needed';

  @override
  String get obVpnBody =>
      'Android asks for your OK before an app can route traffic through a tunnel. NetFuse uses it only to combine your connections.';

  @override
  String get obKeepRunningTitle => 'Keep NetFuse running';

  @override
  String get obKeepRunningBody =>
      'Some phones close background apps to save battery. Allowing NetFuse to run in the background keeps your connection steady.';

  @override
  String get obFindLinksTitle => 'Find your connections';

  @override
  String obFindLinksReadyMulti(int count) {
    return 'Great, you can combine $count connections.';
  }

  @override
  String get obProtectDataTitle => 'You’re in control of mobile data';

  @override
  String get obChooseServerTitle => 'Choose a server';

  @override
  String get obSelfTestTitle => 'Quick self-test';

  @override
  String get obFirstConnectTitle => 'You’re bonded.';

  @override
  String get obFirstConnectBody =>
      'Wi-Fi and mobile data are working together.';

  @override
  String get obFirstConnectSingleBody =>
      'Connected on one connection. Add another to start bonding.';

  @override
  String get errNet001Title => 'మీరు ఆఫ్‌లైన్‌లో ఉన్నారు';

  @override
  String get errNet001Body =>
      'వై-ఫై లేదా మొబైల్ డేటా ఆన్ చేయండి, మేము మళ్లీ కనెక్ట్ అవుతాము.';

  @override
  String get errNet002Title => 'Add another connection';

  @override
  String get errNet002Body =>
      'NetFuse needs two connections to combine them. Turn on Wi-Fi or mobile data.';

  @override
  String get errNet003Title => 'No internet on this link';

  @override
  String get errNet003Body =>
      'This connection is up but isn’t reaching the internet. It may need you to sign in.';

  @override
  String get errVpn001Title => 'One permission needed';

  @override
  String get errVpn001Body =>
      'Android needs your OK to route traffic through NetFuse. Without it, connections can’t be combined.';

  @override
  String get errVpn002Title => 'Another VPN took over';

  @override
  String get errVpn002Body =>
      'NetFuse stopped because another VPN started. Only one VPN can run at a time.';

  @override
  String get errSrv001Title => 'We can’t reach the server';

  @override
  String get errSrv001Body =>
      'We’re trying again and switching to another region if needed.';

  @override
  String get errSrv002Title => 'Please sign in again';

  @override
  String get errSrv002Body =>
      'Your session ended. Sign in to keep using NetFuse.';

  @override
  String get errSrv003Title => 'Switching to a faster server';

  @override
  String get errSrv003Body => 'The server you were on is busy.';

  @override
  String get errSrv004Title => 'You’ve used your allowance';

  @override
  String errSrv004Body(String resetDate) {
    return 'Your plan’s data quota is used up until $resetDate.';
  }

  @override
  String get errSec001Title => 'We couldn’t verify the server';

  @override
  String get errSec001Body =>
      'For your safety, NetFuse stopped. Your connection may not be secure.';

  @override
  String get errSys001Title => 'NetFuse was stopped by your phone';

  @override
  String get errSys001Body =>
      'Your phone closed NetFuse to save battery. Allow it to keep running to avoid this.';

  @override
  String get errSys002Title => 'NetFuse recovered from a problem';

  @override
  String get errSys002Body =>
      'Everything is back to normal. Help us fix it by sending a report.';

  @override
  String get errPerf001Title => 'Using your fastest link only';

  @override
  String get errPerf001Body =>
      'Combining was slower than your best connection right now, so we switched.';

  @override
  String get errUsb001Title => 'Adapter not recognised';

  @override
  String get errUsb001Body => 'Your phone didn’t detect this adapter.';

  @override
  String get errBt001Title => 'Bluetooth connection failed';

  @override
  String get errBt001Body =>
      'Check that the other device is sharing its connection.';

  @override
  String get errBst001Title => 'Unsupported download or stream link';

  @override
  String get errBst001Body =>
      'Check that the link starts with http, https, or magnet.';

  @override
  String get errBst002Title => 'Server rejected this download';

  @override
  String get errBst002Body =>
      'The link may have expired or need custom request headers.';

  @override
  String get errBst003Title => 'Couldn’t load torrent details';

  @override
  String get errBst003Body =>
      'No peers or trackers responded yet. Check your connections and try again.';

  @override
  String get errBst004Title => 'Couldn’t save file to storage';

  @override
  String get errBst004Body => 'Check available storage space and try resuming.';

  @override
  String get errBst005Title => 'Video playback interrupted';

  @override
  String get errBst005Body =>
      'The stream couldn’t be decoded or lost its source.';

  @override
  String get errBst006Title => 'Transfer paused by Android';

  @override
  String get errBst006Body =>
      'Background sync hit Android’s time limit. Tap Resume to continue.';

  @override
  String get errGen000Title => 'Something went wrong';

  @override
  String get errGen000Body => 'We tried again but couldn’t fix it.';

  @override
  String get toastCopied => 'Support code copied';

  @override
  String get toastRoleChanged => 'Connection role updated';

  @override
  String get toastRoleRejected => 'Could not update role right now';

  @override
  String get toastBackToTwoLinks => 'Back to 2 connections';

  @override
  String get toastLinkMissing => 'That connection is no longer available';

  @override
  String get bannerReconnectingService => 'Reconnecting to NetFuse service…';

  @override
  String get bannerLinkLostFailover =>
      'Mobile data lost. You’re still online on Wi-Fi.';

  @override
  String get bannerNotificationsOff =>
      'Notifications are off. You won’t see alerts if the connection drops.';
}
