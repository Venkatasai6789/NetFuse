import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../data/bridge/bond_api.g.dart';
import '../../data/bridge/bridge_providers.dart';
import '../../features/boost/boost_controller.dart';
import '../../features/boost/boost_player_screen.dart';
import '../../features/boost/boost_screen.dart';
import '../../features/dashboard/home_screen.dart';
import '../../features/dashboard/tunnel_controller.dart';
import '../../features/diagnostics/diagnostics_screen.dart';
import '../../features/errors/error_center_screen.dart';
import '../../features/errors/error_presentation.dart';
import '../../features/errors/error_presenter_host.dart';
import '../../features/gallery/gallery_screen.dart';
import '../../features/links/links_screen.dart';
import '../../features/onboarding/onboarding_screen.dart';
import '../../features/settings/settings_screen.dart';
import '../../features/usage/usage_screen.dart';
import '../error/app_failure.dart';
import '../l10n/app_localizations.dart';
import '../theme/theme.dart';
import '../widgets/widgets.dart';
import 'boot_state.dart';

/// Complete go_router configuration implementing every route & guard in NAV §§2.2–2.5.
final appRouterProvider = Provider<GoRouter>((ref) {
  final rootNavigatorKey = GlobalKey<NavigatorState>();
  final refreshNotifier = ValueNotifier<int>(0);
  ref.listen<AppBootState>(bootStateProvider, (_, _) {
    refreshNotifier.value++;
  });
  ref.onDispose(refreshNotifier.dispose);

  final homeScroll = ScrollController();
  final boostScroll = ScrollController();
  final linksScroll = ScrollController();
  final usageScroll = ScrollController();
  final settingsScroll = ScrollController();
  ref.onDispose(() {
    homeScroll.dispose();
    boostScroll.dispose();
    linksScroll.dispose();
    usageScroll.dispose();
    settingsScroll.dispose();
  });

  return GoRouter(
    navigatorKey: rootNavigatorKey,
    initialLocation: '/splash',
    debugLogDiagnostics: kDebugMode,
    refreshListenable: refreshNotifier,
    redirect: (context, state) {
      final boot = ref.read(bootStateProvider);
      if (state.uri.scheme == 'netfuse') {
        final normalized = normalizeDeepLink(state.uri);
        return resolveAppRedirect(boot, normalized) ?? normalized;
      }
      final loc = state.matchedLocation.isNotEmpty
          ? state.matchedLocation
          : state.uri.path;
      final redirect = resolveAppRedirect(boot, loc);
      if (redirect != null) return redirect;
      if (state.error != null) {
        return boot.onboardingDone
            ? '/home'
            : '/onboarding/${normalizeOnboardingStep(boot.onboardingStep)}';
      }
      return null;
    },
    errorBuilder: (context, state) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (context.mounted) {
          GoRouter.of(context).go('/home');
        }
      });
      return DecoratedBox(
        decoration: context.nf.canvasDecoration,
        child: const Scaffold(
          backgroundColor: NfColors.transparent,
          body: Center(child: NfSkeleton(height: 120)),
        ),
      );
    },
    routes: [
      GoRoute(
        path: '/',
        redirect: (_, _) => '/splash',
      ),
      GoRoute(
        path: '/splash',
        builder: (_, _) => const SplashScreen(),
      ),
      GoRoute(
        path: '/onboarding/:step',
        builder: (_, s) => OnboardingScreen(
          step: normalizeOnboardingStep(s.pathParameters['step']),
        ),
      ),
      GoRoute(
        path: '/recovery/:kind',
        builder: (_, s) => RecoveryScreen(
          kind: s.pathParameters['kind'] ?? 'killed',
        ),
      ),
      if (kDebugMode)
        GoRoute(
          path: '/gallery',
          builder: (context, _) => GalleryScreen(
            onToggleTheme: () => unawaited(
              ref.read(appSettingsProvider.notifier).update(
                    (s) => s.copyWith(
                      themeMode: s.themeMode == ThemeMode.dark
                          ? ThemeMode.light
                          : ThemeMode.dark,
                    ),
                  ),
            ),
          ),
        ),
      StatefulShellRoute.indexedStack(
        builder: (context, state, shell) => AppShell(
          navigationShell: shell,
          tabScrollControllers: [
            homeScroll,
            boostScroll,
            linksScroll,
            usageScroll,
            settingsScroll,
          ],
        ),
        branches: [
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/home',
                builder: (_, _) => HomeScreen(scrollController: homeScroll),
                routes: [
                  GoRoute(
                    path: 'summary',
                    builder: (_, _) => const SessionSummaryScreen(),
                  ),
                  GoRoute(
                    path: 'diagnostics',
                    builder: (_, _) => const DiagnosticsScreen(),
                    routes: [
                      GoRoute(
                        path: 'send',
                        builder: (_, _) => const SendDiagnosticsScreen(),
                      ),
                    ],
                  ),
                  GoRoute(
                    path: 'errors',
                    builder: (_, _) => const ErrorCenterScreen(),
                    routes: [
                      GoRoute(
                        path: ':id',
                        builder: (_, s) => ErrorDetailScreen(
                          errorId: s.pathParameters['id'] ?? '',
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/boost',
                builder: (_, _) => BoostScreen(scrollController: boostScroll),
                routes: [
                  GoRoute(
                    path: 'player',
                    parentNavigatorKey: rootNavigatorKey,
                    builder: (_, _) => const BoostPlayerScreen(),
                  ),
                ],
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/links',
                builder: (_, _) => LinksScreen(scrollController: linksScroll),
                routes: [
                  GoRoute(
                    path: ':id',
                    builder: (_, s) => LinkDetailScreen(
                      linkId: s.pathParameters['id'] ?? '',
                    ),
                    routes: [
                      GoRoute(
                        path: 'history',
                        builder: (_, s) => LinkDetailScreen(
                          linkId: s.pathParameters['id'] ?? '',
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/usage',
                builder: (_, _) => UsageScreen(scrollController: usageScroll),
                routes: [
                  GoRoute(
                    path: ':day',
                    builder: (_, s) => DayDetailScreen(
                      isoDay: s.pathParameters['day'] ?? '',
                    ),
                  ),
                ],
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/settings',
                builder: (_, _) => SettingsScreen(scrollController: settingsScroll),
                routes: [
                  GoRoute(
                    path: 'region',
                    builder: (_, _) => const ServerRegionScreen(),
                  ),
                  GoRoute(
                    path: 'failure-mode',
                    builder: (_, _) => const FailureModeScreen(),
                  ),
                  GoRoute(
                    path: 'keep-running',
                    builder: (_, _) => const KeepRunningScreen(),
                  ),
                  GoRoute(
                    path: 'appearance',
                    builder: (_, _) => const AppearanceScreen(),
                  ),
                  GoRoute(
                    path: 'privacy',
                    builder: (_, _) => const PrivacyScreen(),
                  ),
                  GoRoute(
                    path: 'device',
                    builder: (_, _) => const DeviceAccountScreen(),
                  ),
                  GoRoute(
                    path: 'about',
                    builder: (_, _) => const AboutScreen(),
                  ),
                ],
              ),
            ],
          ),
        ],
      ),
    ],
  );
});

/// Persistent 4-tab AppShell hosting adaptive navigation (Floating NfTabBar / NfNavRail / Two-Pane)
/// plus the state-driven [ErrorPresenterHost] overlay layer (NAV §2.4 & §8).
class AppShell extends ConsumerWidget {
  const AppShell({
    super.key,
    required this.navigationShell,
    required this.tabScrollControllers,
  });

  final StatefulNavigationShell navigationShell;
  final List<ScrollController> tabScrollControllers;

  void _handleOverlayAction(
    BuildContext context,
    WidgetRef ref,
    ErrorAction action,
    AppFailure failure,
  ) {
    final port = ref.read(bondHostPortProvider);
    switch (action) {
      case ErrorAction.openNetworkSettings:
      case ErrorAction.openBluetoothSettings:
        unawaited(port.openNetworkSettings());
      case ErrorAction.openBatterySettings:
        unawaited(port.openBatterySettings());
      case ErrorAction.runDiagnostics:
        ref.read(activeFailureProvider.notifier).state = null;
        context.push('/home/diagnostics');
      case ErrorAction.sendDiagnostics:
        ref.read(activeFailureProvider.notifier).state = null;
        context.push('/home/diagnostics/send');
      case ErrorAction.changeRegion:
        ref.read(activeFailureProvider.notifier).state = null;
        context.push('/settings/region');
      case ErrorAction.retry:
      case ErrorAction.reconnect:
        ref.read(activeFailureProvider.notifier).state = null;
        unawaited(
          ref
              .read(tunnelControllerProvider.notifier)
              .connect(ref.read(appSettingsProvider).selectedServerId),
        );
      case ErrorAction.disconnect:
      case ErrorAction.dismiss:
        ref.read(activeFailureProvider.notifier).state = null;
        unawaited(ref.read(tunnelControllerProvider.notifier).disconnect());
      case ErrorAction.requestVpnPermission:
        unawaited(port.requestVpnPermission());
      default:
        ref.read(activeFailureProvider.notifier).state = null;
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final nf = context.nf;
    final l10n = AppLocalizations.of(context);
    final snap = ref.watch(tunnelControllerProvider).snapshot;
    final boot = ref.watch(bootStateProvider);
    final linksAttention = snap.links
        .whereType<LinkSnapshot>()
        .any((l) => l.state == 'blocked' || l.state == 'budgetReached');
    final boostActive = ref.watch(boostControllerProvider).activeCount > 0;
    final settingsAttention = !boot.vpnPermissionGranted;

    final tabItems = [
      NfTabItem(
        label: l10n.tabHome,
        icon: NfIconData.home,
        activeIcon: NfIconData.homeFilled,
      ),
      NfTabItem(
        label: l10n.tabBoost,
        icon: NfIconData.boost,
        activeIcon: NfIconData.boostFilled,
        showBadge: boostActive,
      ),
      NfTabItem(
        label: l10n.tabLinks,
        icon: NfIconData.links,
        activeIcon: NfIconData.linksFilled,
        showBadge: linksAttention,
      ),
      NfTabItem(
        label: l10n.tabUsage,
        icon: NfIconData.usage,
        activeIcon: NfIconData.usageFilled,
      ),
      NfTabItem(
        label: l10n.tabSettings,
        icon: NfIconData.settings,
        activeIcon: NfIconData.settingsFilled,
        showBadge: settingsAttention,
      ),
    ];

    void onTabSelected(int index) {
      navigationShell.goBranch(
        index,
        initialLocation: index == navigationShell.currentIndex,
      );
    }

    void onRetapActive(int index) {
      final ctrl = tabScrollControllers[index];
      if (ctrl.hasClients && ctrl.offset > 0) {
        unawaited(
          ctrl.animateTo(
            0,
            duration: NfMotion.effective(context, NfMotion.base),
            curve: NfMotion.standard,
          ),
        );
      } else {
        navigationShell.goBranch(index, initialLocation: true);
      }
    }

    return ErrorPresenterHost(
      onAction: (action, failure) => _handleOverlayAction(context, ref, action, failure),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final useRail = constraints.maxWidth >= NfSpace.railBreakpoint;
          final twoPane = constraints.maxWidth >= NfSpace.twoPaneBreakpoint;

          if (useRail) {
            return DecoratedBox(
              decoration: nf.canvasDecoration,
              child: Scaffold(
                backgroundColor: NfColors.transparent,
                body: Row(
                  children: [
                    NfNavRail(
                      items: tabItems,
                      currentIndex: navigationShell.currentIndex,
                      onSelect: onTabSelected,
                    ),
                    Expanded(
                      child: twoPane && navigationShell.currentIndex == 0
                          ? Row(
                              children: [
                                SizedBox(width: 380, child: navigationShell),
                                Container(width: 1, color: nf.borderSubtle),
                                const Expanded(child: LinksScreen()),
                              ],
                            )
                          : Center(
                              child: ConstrainedBox(
                                constraints: const BoxConstraints(
                                  maxWidth: NfSpace.maxContentWidth,
                                ),
                                child: navigationShell,
                              ),
                            ),
                    ),
                  ],
                ),
              ),
            );
          }

          return DecoratedBox(
            decoration: nf.canvasDecoration,
            child: Scaffold(
              backgroundColor: NfColors.transparent,
              body: Stack(
                children: [
                  Positioned.fill(child: navigationShell),
                  // Bottom smooth fade under floating tab bar (DS NF-05)
                  Positioned(
                    left: 0,
                    right: 0,
                    bottom: 0,
                    height: 116,
                    child: IgnorePointer(
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            begin: Alignment.topCenter,
                            end: Alignment.bottomCenter,
                            colors: [
                              NfColors.transparent,
                              nf.canvas.withValues(alpha: 0.72),
                              nf.canvas.withValues(alpha: 0.96),
                              nf.canvas,
                            ],
                            stops: const [0.0, 0.38, 0.72, 1.0],
                          ),
                        ),
                      ),
                    ),
                  ),
                  Positioned(
                    left: 0,
                    right: 0,
                    bottom: 0,
                    child: NfTabBar(
                      items: tabItems,
                      currentIndex: navigationShell.currentIndex,
                      onSelect: onTabSelected,
                      onRetapActive: onRetapActive,
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}
