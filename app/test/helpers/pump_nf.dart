import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:netfuse/core/l10n/app_localizations.dart';
import 'package:netfuse/core/theme/theme.dart';

const Size nfFrame393 = Size(393, 852);
const Size nfFrame360 = Size(360, 640);

/// Pumps any NetFuse widget or screen inside [ProviderScope] + [MaterialApp]
/// configured at exact target dp frames (393x852 or 360x640), Obsidian or Frost,
/// text scale 1.0..2.0, and reduce-motion flag.
Future<void> pumpNf(
  WidgetTester tester,
  Widget child, {
  Size size = nfFrame393,
  bool dark = true,
  double textScale = 1.0,
  bool disableAnimations = false,
  List<Override> overrides = const [],
}) async {
  tester.view.devicePixelRatio = 1.0;
  tester.view.physicalSize = size;
  addTearDown(() {
    tester.view.resetPhysicalSize();
    tester.view.resetDevicePixelRatio();
  });

  await tester.pumpWidget(
    ProviderScope(
      key: ValueKey<String>('scope-$dark-$size-$textScale'),
      overrides: overrides,
      child: MaterialApp(
        key: ValueKey<bool>(dark),
        debugShowCheckedModeBanner: false,
        theme: NfTheme.frost(),
        darkTheme: NfTheme.obsidian(),
        themeMode: dark ? ThemeMode.dark : ThemeMode.light,
        themeAnimationDuration: Duration.zero,
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        builder: (context, appChild) {
          final mq = MediaQuery.of(context);
          return MediaQuery(
            data: mq.copyWith(
              textScaler: TextScaler.linear(textScale),
              disableAnimations: disableAnimations,
            ),
            child: appChild!,
          );
        },
        home: child,
      ),
    ),
  );
  await tester.pump();
}
