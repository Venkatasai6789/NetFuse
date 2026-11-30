import 'dart:async';
import 'dart:ui';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'core/error/app_failure.dart';
import 'core/l10n/app_localizations.dart';
import 'core/router/app_router.dart';
import 'core/router/boot_state.dart';
import 'core/theme/theme.dart';
import 'data/diagnostics/diagnostics_sync_service.dart';
import 'features/errors/error_presenter_host.dart';

void main() {
  runNetFuseApp();
}

/// Shared entrypoint allowing prototype and device flavours to inject
/// [overrides] cleanly while keeping identical global safety nets (ARCH §12.6).
void runNetFuseApp({List<Override> overrides = const []}) {
  runZonedGuarded(
    () {
      WidgetsFlutterBinding.ensureInitialized();
      final container = ProviderContainer(overrides: overrides);

      FlutterError.onError = (FlutterErrorDetails details) {
        FlutterError.presentError(details);
        final summary =
            '${details.exceptionAsString()} (${details.context ?? 'framework'})';
        final isLayoutOverflow =
            summary.contains('A RenderFlex overflowed') ||
                details.library == 'rendering library';
        AppDiagnosticsBuffer.recordError(
          isLayoutOverflow ? 'LAYOUT_OVERFLOW' : 'FLUTTER_ERROR',
          summary,
        );
        // Never hijack the entire app with a blocking GEN-000 overlay for
        // non-fatal layout overflow notices; schedule real crashes post-frame
        // so Riverpod is never mutated synchronously during build/layout.
        if (!isLayoutOverflow) {
          WidgetsBinding.instance.addPostFrameCallback((_) {
            container.read(activeFailureProvider.notifier).state =
                UnknownFailure(context: {'cause': details.exception.runtimeType.toString()});
          });
        }
      };

      PlatformDispatcher.instance.onError = (Object error, StackTrace stack) {
        AppDiagnosticsBuffer.recordError(
          'PLATFORM_ERROR',
          '${error.runtimeType}: $error',
        );
        WidgetsBinding.instance.addPostFrameCallback((_) {
          container.read(activeFailureProvider.notifier).state =
              UnknownFailure(context: {'cause': error.runtimeType.toString()});
        });
        return true;
      };

      runApp(
        UncontrolledProviderScope(
          container: container,
          child: const NetFuseApp(),
        ),
      );
    },
    (Object error, StackTrace stack) {
      AppDiagnosticsBuffer.recordError('ZONE_ERROR', '${error.runtimeType}: $error');
    },
  );
}

class NetFuseApp extends ConsumerStatefulWidget {
  const NetFuseApp({super.key});

  @override
  ConsumerState<NetFuseApp> createState() => _NetFuseAppState();
}

class _NetFuseAppState extends ConsumerState<NetFuseApp> {
  bool _syncedInitialOptIn = false;

  @override
  Widget build(BuildContext context) {
    final router = ref.watch(appRouterProvider);
    final settings = ref.watch(appSettingsProvider);
    if (settings.telemetryOptIn && !_syncedInitialOptIn) {
      _syncedInitialOptIn = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          unawaited(ref.read(diagnosticsSyncProvider.notifier).setEnabled(true));
        }
      });
    }

    return MaterialApp.router(
      title: 'NetFuse',
      debugShowCheckedModeBanner: false,
      theme: NfTheme.frost(),
      darkTheme: NfTheme.obsidian(),
      themeMode: settings.themeMode,
      themeAnimationDuration: NfMotion.themeSwitch,
      locale: Locale(settings.localeCode),
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      routerConfig: router,
    );
  }
}
