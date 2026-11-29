import 'dart:async';
import 'dart:ui';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'core/error/app_failure.dart';
import 'core/l10n/app_localizations.dart';
import 'core/router/app_router.dart';
import 'core/router/boot_state.dart';
import 'core/theme/theme.dart';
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
        container.read(activeFailureProvider.notifier).state =
            const UnknownFailure();
      };

      PlatformDispatcher.instance.onError = (Object error, StackTrace stack) {
        container.read(activeFailureProvider.notifier).state =
            const UnknownFailure();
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
      // Never leak raw exception text to screen.
    },
  );
}

class NetFuseApp extends ConsumerWidget {
  const NetFuseApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final router = ref.watch(appRouterProvider);
    final settings = ref.watch(appSettingsProvider);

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
