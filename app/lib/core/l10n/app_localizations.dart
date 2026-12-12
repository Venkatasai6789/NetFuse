import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:intl/intl.dart' as intl;

import 'app_localizations_en.dart';
import 'app_localizations_hi.dart';
import 'app_localizations_te.dart';

// ignore_for_file: type=lint

/// Callers can lookup localized strings with an instance of AppLocalizations
/// returned by `AppLocalizations.of(context)`.
///
/// Applications need to include `AppLocalizations.delegate()` in their app's
/// `localizationDelegates` list, and the locales they support in the app's
/// `supportedLocales` list. For example:
///
/// ```dart
/// import 'l10n/app_localizations.dart';
///
/// return MaterialApp(
///   localizationsDelegates: AppLocalizations.localizationsDelegates,
///   supportedLocales: AppLocalizations.supportedLocales,
///   home: MyApplicationHome(),
/// );
/// ```
///
/// ## Update pubspec.yaml
///
/// Please make sure to update your pubspec.yaml to include the following
/// packages:
///
/// ```yaml
/// dependencies:
///   # Internationalization support.
///   flutter_localizations:
///     sdk: flutter
///   intl: any # Use the pinned version from flutter_localizations
///
///   # Rest of dependencies
/// ```
///
/// ## iOS Applications
///
/// iOS applications define key application metadata, including supported
/// locales, in an Info.plist file that is built into the application bundle.
/// To configure the locales supported by your app, you’ll need to edit this
/// file.
///
/// First, open your project’s ios/Runner.xcworkspace Xcode workspace file.
/// Then, in the Project Navigator, open the Info.plist file under the Runner
/// project’s Runner folder.
///
/// Next, select the Information Property List item, select Add Item from the
/// Editor menu, then select Localizations from the pop-up menu.
///
/// Select and expand the newly-created Localizations item then, for each
/// locale your application supports, add a new item and select the locale
/// you wish to add from the pop-up menu in the Value field. This list should
/// be consistent with the languages listed in the AppLocalizations.supportedLocales
/// property.
abstract class AppLocalizations {
  AppLocalizations(String locale)
    : localeName = intl.Intl.canonicalizedLocale(locale.toString());

  final String localeName;

  static AppLocalizations of(BuildContext context) {
    return Localizations.of<AppLocalizations>(context, AppLocalizations)!;
  }

  static const LocalizationsDelegate<AppLocalizations> delegate =
      _AppLocalizationsDelegate();

  /// A list of this localizations delegate along with the default localizations
  /// delegates.
  ///
  /// Returns a list of localizations delegates containing this delegate along with
  /// GlobalMaterialLocalizations.delegate, GlobalCupertinoLocalizations.delegate,
  /// and GlobalWidgetsLocalizations.delegate.
  ///
  /// Additional delegates can be added by appending to this list in
  /// MaterialApp. This list does not have to be used at all if a custom list
  /// of delegates is preferred or required.
  static const List<LocalizationsDelegate<dynamic>> localizationsDelegates =
      <LocalizationsDelegate<dynamic>>[
        delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
      ];

  /// A list of this localizations delegate's supported locales.
  static const List<Locale> supportedLocales = <Locale>[
    Locale('en'),
    Locale('hi'),
    Locale('te'),
  ];

  /// No description provided for @appName.
  ///
  /// In en, this message translates to:
  /// **'NetFuse'**
  String get appName;

  /// No description provided for @tabHome.
  ///
  /// In en, this message translates to:
  /// **'Home'**
  String get tabHome;

  /// No description provided for @tabBoost.
  ///
  /// In en, this message translates to:
  /// **'Boost'**
  String get tabBoost;

  /// No description provided for @tabLinks.
  ///
  /// In en, this message translates to:
  /// **'Links'**
  String get tabLinks;

  /// No description provided for @tabUsage.
  ///
  /// In en, this message translates to:
  /// **'Usage'**
  String get tabUsage;

  /// No description provided for @tabSettings.
  ///
  /// In en, this message translates to:
  /// **'Settings'**
  String get tabSettings;

  /// No description provided for @pillOffline.
  ///
  /// In en, this message translates to:
  /// **'OFFLINE'**
  String get pillOffline;

  /// No description provided for @pillConnecting.
  ///
  /// In en, this message translates to:
  /// **'CONNECTING'**
  String get pillConnecting;

  /// No description provided for @pillFindingLinks.
  ///
  /// In en, this message translates to:
  /// **'FINDING LINKS'**
  String get pillFindingLinks;

  /// No description provided for @pillSecuring.
  ///
  /// In en, this message translates to:
  /// **'SECURING'**
  String get pillSecuring;

  /// No description provided for @pillBonded.
  ///
  /// In en, this message translates to:
  /// **'BONDED · {count} LINKS'**
  String pillBonded(int count);

  /// No description provided for @pillDegraded.
  ///
  /// In en, this message translates to:
  /// **'DEGRADED · {active} OF {total}'**
  String pillDegraded(int active, int total);

  /// No description provided for @pillOneLink.
  ///
  /// In en, this message translates to:
  /// **'ONE LINK'**
  String get pillOneLink;

  /// No description provided for @pillBestLinkOnly.
  ///
  /// In en, this message translates to:
  /// **'BEST LINK ONLY'**
  String get pillBestLinkOnly;

  /// No description provided for @pillReconnecting.
  ///
  /// In en, this message translates to:
  /// **'RECONNECTING'**
  String get pillReconnecting;

  /// No description provided for @pillFailed.
  ///
  /// In en, this message translates to:
  /// **'FAILED'**
  String get pillFailed;

  /// No description provided for @pillDisconnecting.
  ///
  /// In en, this message translates to:
  /// **'DISCONNECTING'**
  String get pillDisconnecting;

  /// No description provided for @pillSampleData.
  ///
  /// In en, this message translates to:
  /// **'SAMPLE DATA'**
  String get pillSampleData;

  /// No description provided for @actionConnect.
  ///
  /// In en, this message translates to:
  /// **'Connect'**
  String get actionConnect;

  /// No description provided for @actionDisconnect.
  ///
  /// In en, this message translates to:
  /// **'Disconnect'**
  String get actionDisconnect;

  /// No description provided for @actionCancel.
  ///
  /// In en, this message translates to:
  /// **'Cancel'**
  String get actionCancel;

  /// No description provided for @actionRetry.
  ///
  /// In en, this message translates to:
  /// **'Retry'**
  String get actionRetry;

  /// No description provided for @actionRetryNow.
  ///
  /// In en, this message translates to:
  /// **'Retry now'**
  String get actionRetryNow;

  /// No description provided for @actionContinue.
  ///
  /// In en, this message translates to:
  /// **'Continue'**
  String get actionContinue;

  /// No description provided for @actionGetStarted.
  ///
  /// In en, this message translates to:
  /// **'Get started'**
  String get actionGetStarted;

  /// No description provided for @actionNext.
  ///
  /// In en, this message translates to:
  /// **'Next'**
  String get actionNext;

  /// No description provided for @actionSkip.
  ///
  /// In en, this message translates to:
  /// **'Skip'**
  String get actionSkip;

  /// No description provided for @actionSkipIntro.
  ///
  /// In en, this message translates to:
  /// **'Skip intro'**
  String get actionSkipIntro;

  /// No description provided for @actionSkipForNow.
  ///
  /// In en, this message translates to:
  /// **'Skip for now'**
  String get actionSkipForNow;

  /// No description provided for @actionSkipTest.
  ///
  /// In en, this message translates to:
  /// **'Skip test'**
  String get actionSkipTest;

  /// No description provided for @actionDismiss.
  ///
  /// In en, this message translates to:
  /// **'Dismiss'**
  String get actionDismiss;

  /// No description provided for @actionClose.
  ///
  /// In en, this message translates to:
  /// **'Close'**
  String get actionClose;

  /// No description provided for @actionDone.
  ///
  /// In en, this message translates to:
  /// **'Done'**
  String get actionDone;

  /// No description provided for @actionUndo.
  ///
  /// In en, this message translates to:
  /// **'Undo'**
  String get actionUndo;

  /// No description provided for @actionViewAll.
  ///
  /// In en, this message translates to:
  /// **'View all'**
  String get actionViewAll;

  /// No description provided for @actionWhy.
  ///
  /// In en, this message translates to:
  /// **'Why?'**
  String get actionWhy;

  /// No description provided for @actionInspectHealth.
  ///
  /// In en, this message translates to:
  /// **'Inspect link health'**
  String get actionInspectHealth;

  /// No description provided for @actionSendDiagnostics.
  ///
  /// In en, this message translates to:
  /// **'Send diagnostics'**
  String get actionSendDiagnostics;

  /// No description provided for @actionRunDiagnostics.
  ///
  /// In en, this message translates to:
  /// **'Run diagnostics'**
  String get actionRunDiagnostics;

  /// No description provided for @actionOpenNetworkSettings.
  ///
  /// In en, this message translates to:
  /// **'Open network settings'**
  String get actionOpenNetworkSettings;

  /// No description provided for @actionOpenBatterySettings.
  ///
  /// In en, this message translates to:
  /// **'Open battery settings'**
  String get actionOpenBatterySettings;

  /// No description provided for @actionOpenBluetoothSettings.
  ///
  /// In en, this message translates to:
  /// **'Open Bluetooth settings'**
  String get actionOpenBluetoothSettings;

  /// No description provided for @actionShowMeHow.
  ///
  /// In en, this message translates to:
  /// **'Show me how'**
  String get actionShowMeHow;

  /// No description provided for @actionSignInWifi.
  ///
  /// In en, this message translates to:
  /// **'Sign in to Wi-Fi'**
  String get actionSignInWifi;

  /// No description provided for @actionIgnoreLink.
  ///
  /// In en, this message translates to:
  /// **'Ignore this connection'**
  String get actionIgnoreLink;

  /// No description provided for @actionGrantPermission.
  ///
  /// In en, this message translates to:
  /// **'Grant permission'**
  String get actionGrantPermission;

  /// No description provided for @actionNotNow.
  ///
  /// In en, this message translates to:
  /// **'Not now'**
  String get actionNotNow;

  /// No description provided for @actionReconnect.
  ///
  /// In en, this message translates to:
  /// **'Reconnect'**
  String get actionReconnect;

  /// No description provided for @actionChangeRegion.
  ///
  /// In en, this message translates to:
  /// **'Change region'**
  String get actionChangeRegion;

  /// No description provided for @actionSignInAgain.
  ///
  /// In en, this message translates to:
  /// **'Sign in again'**
  String get actionSignInAgain;

  /// No description provided for @actionLater.
  ///
  /// In en, this message translates to:
  /// **'Later'**
  String get actionLater;

  /// No description provided for @actionManagePlan.
  ///
  /// In en, this message translates to:
  /// **'Manage plan'**
  String get actionManagePlan;

  /// No description provided for @actionContactSupport.
  ///
  /// In en, this message translates to:
  /// **'Contact support'**
  String get actionContactSupport;

  /// No description provided for @actionReportThis.
  ///
  /// In en, this message translates to:
  /// **'Report this'**
  String get actionReportThis;

  /// No description provided for @actionForceBonding.
  ///
  /// In en, this message translates to:
  /// **'Force bonding'**
  String get actionForceBonding;

  /// No description provided for @actionShowSupportedAdapters.
  ///
  /// In en, this message translates to:
  /// **'Show supported adapters'**
  String get actionShowSupportedAdapters;

  /// No description provided for @actionSaveAndContinue.
  ///
  /// In en, this message translates to:
  /// **'Save and continue'**
  String get actionSaveAndContinue;

  /// No description provided for @actionUseRecommended.
  ///
  /// In en, this message translates to:
  /// **'Use recommended'**
  String get actionUseRecommended;

  /// No description provided for @actionConnectNow.
  ///
  /// In en, this message translates to:
  /// **'Connect now'**
  String get actionConnectNow;

  /// No description provided for @actionGoToHome.
  ///
  /// In en, this message translates to:
  /// **'Go to Home'**
  String get actionGoToHome;

  /// No description provided for @actionAllowNotifications.
  ///
  /// In en, this message translates to:
  /// **'Allow notifications'**
  String get actionAllowNotifications;

  /// No description provided for @actionIUnderstand.
  ///
  /// In en, this message translates to:
  /// **'I understand'**
  String get actionIUnderstand;

  /// No description provided for @actionTryAgain.
  ///
  /// In en, this message translates to:
  /// **'Try again'**
  String get actionTryAgain;

  /// No description provided for @actionExploreSampleData.
  ///
  /// In en, this message translates to:
  /// **'Explore with sample data'**
  String get actionExploreSampleData;

  /// No description provided for @actionRaiseBudget.
  ///
  /// In en, this message translates to:
  /// **'Raise budget'**
  String get actionRaiseBudget;

  /// No description provided for @actionKeepOffToday.
  ///
  /// In en, this message translates to:
  /// **'Keep off today'**
  String get actionKeepOffToday;

  /// No description provided for @actionAddConnection.
  ///
  /// In en, this message translates to:
  /// **'Add a connection'**
  String get actionAddConnection;

  /// No description provided for @actionTestConnection.
  ///
  /// In en, this message translates to:
  /// **'Test this connection'**
  String get actionTestConnection;

  /// No description provided for @actionRunSelfTest.
  ///
  /// In en, this message translates to:
  /// **'Run self-test'**
  String get actionRunSelfTest;

  /// No description provided for @obWelcomeTitle.
  ///
  /// In en, this message translates to:
  /// **'Two connections. One steadier internet.'**
  String get obWelcomeTitle;

  /// No description provided for @obWelcomeBody.
  ///
  /// In en, this message translates to:
  /// **'NetFuse combines your Wi-Fi and mobile data so a drop in one doesn’t drop your call.'**
  String get obWelcomeBody;

  /// No description provided for @obHowCard1Title.
  ///
  /// In en, this message translates to:
  /// **'Use every connection at once'**
  String get obHowCard1Title;

  /// No description provided for @obHowCard1Body.
  ///
  /// In en, this message translates to:
  /// **'Wi-Fi, mobile data, even a USB cable, working together.'**
  String get obHowCard1Body;

  /// No description provided for @obHowCard2Title.
  ///
  /// In en, this message translates to:
  /// **'Stay online when one drops'**
  String get obHowCard2Title;

  /// No description provided for @obHowCard2Body.
  ///
  /// In en, this message translates to:
  /// **'If one connection fails, the others carry on, usually in under two seconds.'**
  String get obHowCard2Body;

  /// No description provided for @obHowCard3Title.
  ///
  /// In en, this message translates to:
  /// **'Faster when it can be, never slower'**
  String get obHowCard3Title;

  /// No description provided for @obHowCard3Body.
  ///
  /// In en, this message translates to:
  /// **'Many downloads at once get the biggest boost. A single download may gain little. Smart mode picks the best way automatically and tells you why.'**
  String get obHowCard3Body;

  /// No description provided for @obPrivacyTitle.
  ///
  /// In en, this message translates to:
  /// **'How your data travels'**
  String get obPrivacyTitle;

  /// No description provided for @obPrivacyBody.
  ///
  /// In en, this message translates to:
  /// **'NetFuse sends your traffic, encrypted, to a NetFuse server, which passes it to the internet. That means the server can see which sites your phone connects to. We don’t keep logs of what you browse. We keep only usage totals for your data allowance.'**
  String get obPrivacyBody;

  /// No description provided for @obPrivacyTelemetryToggle.
  ///
  /// In en, this message translates to:
  /// **'Share anonymous diagnostics to improve NetFuse'**
  String get obPrivacyTelemetryToggle;

  /// No description provided for @obNotifTitle.
  ///
  /// In en, this message translates to:
  /// **'Know what’s happening'**
  String get obNotifTitle;

  /// No description provided for @obNotifBody.
  ///
  /// In en, this message translates to:
  /// **'NetFuse shows a small notification while it runs, so you can see the connection and disconnect with one tap.'**
  String get obNotifBody;

  /// No description provided for @obVpnTitle.
  ///
  /// In en, this message translates to:
  /// **'One permission needed'**
  String get obVpnTitle;

  /// No description provided for @obVpnBody.
  ///
  /// In en, this message translates to:
  /// **'Android asks for your OK before an app can route traffic through a tunnel. NetFuse uses it only to combine your connections.'**
  String get obVpnBody;

  /// No description provided for @obKeepRunningTitle.
  ///
  /// In en, this message translates to:
  /// **'Keep NetFuse running'**
  String get obKeepRunningTitle;

  /// No description provided for @obKeepRunningBody.
  ///
  /// In en, this message translates to:
  /// **'Some phones close background apps to save battery. Allowing NetFuse to run in the background keeps your connection steady.'**
  String get obKeepRunningBody;

  /// No description provided for @obFindLinksTitle.
  ///
  /// In en, this message translates to:
  /// **'Find your connections'**
  String get obFindLinksTitle;

  /// No description provided for @obFindLinksReadyMulti.
  ///
  /// In en, this message translates to:
  /// **'Great, you can combine {count} connections.'**
  String obFindLinksReadyMulti(int count);

  /// No description provided for @obProtectDataTitle.
  ///
  /// In en, this message translates to:
  /// **'You’re in control of mobile data'**
  String get obProtectDataTitle;

  /// No description provided for @obChooseServerTitle.
  ///
  /// In en, this message translates to:
  /// **'Choose a server'**
  String get obChooseServerTitle;

  /// No description provided for @obSelfTestTitle.
  ///
  /// In en, this message translates to:
  /// **'Quick self-test'**
  String get obSelfTestTitle;

  /// No description provided for @obFirstConnectTitle.
  ///
  /// In en, this message translates to:
  /// **'You’re bonded.'**
  String get obFirstConnectTitle;

  /// No description provided for @obFirstConnectBody.
  ///
  /// In en, this message translates to:
  /// **'Wi-Fi and mobile data are working together.'**
  String get obFirstConnectBody;

  /// No description provided for @obFirstConnectSingleBody.
  ///
  /// In en, this message translates to:
  /// **'Connected on one connection. Add another to start bonding.'**
  String get obFirstConnectSingleBody;

  /// No description provided for @errNet001Title.
  ///
  /// In en, this message translates to:
  /// **'You’re offline'**
  String get errNet001Title;

  /// No description provided for @errNet001Body.
  ///
  /// In en, this message translates to:
  /// **'Turn on Wi-Fi or mobile data and we’ll reconnect automatically.'**
  String get errNet001Body;

  /// No description provided for @errNet002Title.
  ///
  /// In en, this message translates to:
  /// **'Add another connection'**
  String get errNet002Title;

  /// No description provided for @errNet002Body.
  ///
  /// In en, this message translates to:
  /// **'NetFuse needs two connections to combine them. Turn on Wi-Fi or mobile data.'**
  String get errNet002Body;

  /// No description provided for @errNet003Title.
  ///
  /// In en, this message translates to:
  /// **'No internet on this link'**
  String get errNet003Title;

  /// No description provided for @errNet003Body.
  ///
  /// In en, this message translates to:
  /// **'This connection is up but isn’t reaching the internet. It may need you to sign in.'**
  String get errNet003Body;

  /// No description provided for @errVpn001Title.
  ///
  /// In en, this message translates to:
  /// **'One permission needed'**
  String get errVpn001Title;

  /// No description provided for @errVpn001Body.
  ///
  /// In en, this message translates to:
  /// **'Android needs your OK to route traffic through NetFuse. Without it, connections can’t be combined.'**
  String get errVpn001Body;

  /// No description provided for @errVpn002Title.
  ///
  /// In en, this message translates to:
  /// **'Another VPN took over'**
  String get errVpn002Title;

  /// No description provided for @errVpn002Body.
  ///
  /// In en, this message translates to:
  /// **'NetFuse stopped because another VPN started. Only one VPN can run at a time.'**
  String get errVpn002Body;

  /// No description provided for @errSrv001Title.
  ///
  /// In en, this message translates to:
  /// **'We can’t reach the server'**
  String get errSrv001Title;

  /// No description provided for @errSrv001Body.
  ///
  /// In en, this message translates to:
  /// **'We’re trying again and switching to another region if needed.'**
  String get errSrv001Body;

  /// No description provided for @errSrv002Title.
  ///
  /// In en, this message translates to:
  /// **'Please sign in again'**
  String get errSrv002Title;

  /// No description provided for @errSrv002Body.
  ///
  /// In en, this message translates to:
  /// **'Your session ended. Sign in to keep using NetFuse.'**
  String get errSrv002Body;

  /// No description provided for @errSrv003Title.
  ///
  /// In en, this message translates to:
  /// **'Switching to a faster server'**
  String get errSrv003Title;

  /// No description provided for @errSrv003Body.
  ///
  /// In en, this message translates to:
  /// **'The server you were on is busy.'**
  String get errSrv003Body;

  /// No description provided for @errSrv004Title.
  ///
  /// In en, this message translates to:
  /// **'You’ve used your allowance'**
  String get errSrv004Title;

  /// No description provided for @errSrv004Body.
  ///
  /// In en, this message translates to:
  /// **'Your plan’s data quota is used up until {resetDate}.'**
  String errSrv004Body(String resetDate);

  /// No description provided for @errSec001Title.
  ///
  /// In en, this message translates to:
  /// **'We couldn’t verify the server'**
  String get errSec001Title;

  /// No description provided for @errSec001Body.
  ///
  /// In en, this message translates to:
  /// **'For your safety, NetFuse stopped. Your connection may not be secure.'**
  String get errSec001Body;

  /// No description provided for @errSys001Title.
  ///
  /// In en, this message translates to:
  /// **'NetFuse was stopped by your phone'**
  String get errSys001Title;

  /// No description provided for @errSys001Body.
  ///
  /// In en, this message translates to:
  /// **'Your phone closed NetFuse to save battery. Allow it to keep running to avoid this.'**
  String get errSys001Body;

  /// No description provided for @errSys002Title.
  ///
  /// In en, this message translates to:
  /// **'NetFuse recovered from a problem'**
  String get errSys002Title;

  /// No description provided for @errSys002Body.
  ///
  /// In en, this message translates to:
  /// **'Everything is back to normal. Help us fix it by sending a report.'**
  String get errSys002Body;

  /// No description provided for @errPerf001Title.
  ///
  /// In en, this message translates to:
  /// **'Using your fastest link only'**
  String get errPerf001Title;

  /// No description provided for @errPerf001Body.
  ///
  /// In en, this message translates to:
  /// **'Combining was slower than your best connection right now, so we switched.'**
  String get errPerf001Body;

  /// No description provided for @errUsb001Title.
  ///
  /// In en, this message translates to:
  /// **'Adapter not recognised'**
  String get errUsb001Title;

  /// No description provided for @errUsb001Body.
  ///
  /// In en, this message translates to:
  /// **'Your phone didn’t detect this adapter.'**
  String get errUsb001Body;

  /// No description provided for @errBt001Title.
  ///
  /// In en, this message translates to:
  /// **'Bluetooth connection failed'**
  String get errBt001Title;

  /// No description provided for @errBt001Body.
  ///
  /// In en, this message translates to:
  /// **'Check that the other device is sharing its connection.'**
  String get errBt001Body;

  /// No description provided for @errBst001Title.
  ///
  /// In en, this message translates to:
  /// **'Unsupported download or stream link'**
  String get errBst001Title;

  /// No description provided for @errBst001Body.
  ///
  /// In en, this message translates to:
  /// **'Check that the link starts with http, https, or magnet.'**
  String get errBst001Body;

  /// No description provided for @errBst002Title.
  ///
  /// In en, this message translates to:
  /// **'Server rejected this download'**
  String get errBst002Title;

  /// No description provided for @errBst002Body.
  ///
  /// In en, this message translates to:
  /// **'The link may have expired or need custom request headers.'**
  String get errBst002Body;

  /// No description provided for @errBst003Title.
  ///
  /// In en, this message translates to:
  /// **'Couldn’t load torrent details'**
  String get errBst003Title;

  /// No description provided for @errBst003Body.
  ///
  /// In en, this message translates to:
  /// **'No peers or trackers responded yet. Check your connections and try again.'**
  String get errBst003Body;

  /// No description provided for @errBst004Title.
  ///
  /// In en, this message translates to:
  /// **'Couldn’t save file to storage'**
  String get errBst004Title;

  /// No description provided for @errBst004Body.
  ///
  /// In en, this message translates to:
  /// **'Check available storage space and try resuming.'**
  String get errBst004Body;

  /// No description provided for @errBst005Title.
  ///
  /// In en, this message translates to:
  /// **'Video playback interrupted'**
  String get errBst005Title;

  /// No description provided for @errBst005Body.
  ///
  /// In en, this message translates to:
  /// **'The stream couldn’t be decoded or lost its source.'**
  String get errBst005Body;

  /// No description provided for @errBst006Title.
  ///
  /// In en, this message translates to:
  /// **'Transfer paused by Android'**
  String get errBst006Title;

  /// No description provided for @errBst006Body.
  ///
  /// In en, this message translates to:
  /// **'Background sync hit Android’s time limit. Tap Resume to continue.'**
  String get errBst006Body;

  /// No description provided for @errGen000Title.
  ///
  /// In en, this message translates to:
  /// **'Something went wrong'**
  String get errGen000Title;

  /// No description provided for @errGen000Body.
  ///
  /// In en, this message translates to:
  /// **'We tried again but couldn’t fix it.'**
  String get errGen000Body;

  /// No description provided for @toastCopied.
  ///
  /// In en, this message translates to:
  /// **'Support code copied'**
  String get toastCopied;

  /// No description provided for @toastRoleChanged.
  ///
  /// In en, this message translates to:
  /// **'Connection role updated'**
  String get toastRoleChanged;

  /// No description provided for @toastRoleRejected.
  ///
  /// In en, this message translates to:
  /// **'Could not update role right now'**
  String get toastRoleRejected;

  /// No description provided for @toastBackToTwoLinks.
  ///
  /// In en, this message translates to:
  /// **'Back to 2 connections'**
  String get toastBackToTwoLinks;

  /// No description provided for @toastLinkMissing.
  ///
  /// In en, this message translates to:
  /// **'That connection is no longer available'**
  String get toastLinkMissing;

  /// No description provided for @bannerReconnectingService.
  ///
  /// In en, this message translates to:
  /// **'Reconnecting to NetFuse service…'**
  String get bannerReconnectingService;

  /// No description provided for @bannerLinkLostFailover.
  ///
  /// In en, this message translates to:
  /// **'Mobile data lost. You’re still online on Wi-Fi.'**
  String get bannerLinkLostFailover;

  /// No description provided for @bannerNotificationsOff.
  ///
  /// In en, this message translates to:
  /// **'Notifications are off. You won’t see alerts if the connection drops.'**
  String get bannerNotificationsOff;
}

class _AppLocalizationsDelegate
    extends LocalizationsDelegate<AppLocalizations> {
  const _AppLocalizationsDelegate();

  @override
  Future<AppLocalizations> load(Locale locale) {
    return SynchronousFuture<AppLocalizations>(lookupAppLocalizations(locale));
  }

  @override
  bool isSupported(Locale locale) =>
      <String>['en', 'hi', 'te'].contains(locale.languageCode);

  @override
  bool shouldReload(_AppLocalizationsDelegate old) => false;
}

AppLocalizations lookupAppLocalizations(Locale locale) {
  // Lookup logic when only language code is specified.
  switch (locale.languageCode) {
    case 'en':
      return AppLocalizationsEn();
    case 'hi':
      return AppLocalizationsHi();
    case 'te':
      return AppLocalizationsTe();
  }

  throw FlutterError(
    'AppLocalizations.delegate failed to load unsupported locale "$locale". This is likely '
    'an issue with the localizations generation tool. Please file an issue '
    'on GitHub with a reproducible sample app and the gen-l10n configuration '
    'that was used.',
  );
}
