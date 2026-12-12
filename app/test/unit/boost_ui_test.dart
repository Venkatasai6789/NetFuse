import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:netfuse/core/error/app_failure.dart';
import 'package:netfuse/core/l10n/app_localizations_en.dart';
import 'package:netfuse/core/router/boot_state.dart';
import 'package:netfuse/core/theme/theme.dart';
import 'package:netfuse/core/widgets/widgets.dart';
import 'package:netfuse/data/bridge/bond_api.g.dart';
import 'package:netfuse/data/bridge/boost_api.g.dart';
import 'package:netfuse/data/bridge/bridge_providers.dart';
import 'package:netfuse/data/bridge/fake_bond_host_api.dart';
import 'package:netfuse/data/bridge/fake_boost_host_api.dart';
import 'package:netfuse/data/db/netfuse_db.dart';
import 'package:netfuse/data/repositories/repositories.dart';
import 'package:netfuse/features/boost/boost_controller.dart';
import 'package:netfuse/features/boost/boost_player_screen.dart';
import 'package:netfuse/features/boost/boost_screen.dart';
import 'package:netfuse/features/boost/widgets/boost_transfer_card.dart';
import 'package:netfuse/features/errors/error_presentation.dart';
import 'package:netfuse/main.dart';

void main() {
  group('Boost error mapping & Drift v2 persistence', () {
    test(
      'all 6 Boost error codes map to typed failures and ErrorPresentation',
      () {
        final l10n = AppLocalizationsEn();
        for (final code in allBoostErrorCodes) {
          final f = failureFromCode(code);
          expect(f.code, code);
          expect(f, isNot(isA<UnknownFailure>()));
          final pres = presentFailure(f, l10n);
          expect(pres.supportCode, code);
          expect(pres.title, isNotEmpty);
          expect(pres.message, isNotEmpty);
        }
        expect(allCataloguedErrorCodes.length, 16);
      },
    );

    test('NetFuseDb schema v2 persists and queries BoostJobs', () async {
      final db = NetFuseDb(NativeDatabase.memory());
      addTearDown(db.close);
      expect(db.schemaVersion, 2);

      await db.upsertBoostJob(
        const BoostJobsCompanion(
          id: Value('b1'),
          title: Value('Ubuntu.iso'),
          kind: Value('httpDownload'),
          status: Value('completed'),
          sourceUrl: Value('https://example.com/ubuntu.iso'),
          totalBytes: Value(1024),
          downloadedBytes: Value(1024),
          allowCellular: Value(true),
          seedOnWifi: Value(false),
          keepOffline: Value(true),
          createdAtMs: Value(100),
          updatedAtMs: Value(200),
        ),
      );
      final rows = await db.queryBoostJobs();
      expect(rows.length, 1);
      expect(rows.first.title, 'Ubuntu.iso');
      expect(rows.first.allowCellular, isTrue);

      await db.deleteBoostJob('b1');
      expect(await db.queryBoostJobs(), isEmpty);
    });

    test('normalizeDeepLink preserves /boost routes', () {
      expect(normalizeDeepLink(Uri.parse('netfuse://boost')), '/boost');
      expect(
        normalizeDeepLink(Uri.parse('netfuse://boost/player')),
        '/boost/player',
      );
    });
  });

  group('5-tab NfTabBar & HomeScreen Mode Switcher (360x640, 1.0x & 2.0x textScale)', () {
    for (final scale in [1.0, 2.0]) {
      for (final themeMode in [ThemeMode.dark, ThemeMode.light]) {
        testWidgets(
          '5-tab AppShell & Home mode switcher render with zero overflow (scale=$scale, theme=$themeMode)',
          (tester) async {
            tester.view.physicalSize = const Size(360, 640);
            tester.view.devicePixelRatio = 1.0;
            addTearDown(tester.view.resetPhysicalSize);
            addTearDown(tester.view.resetDevicePixelRatio);

            final fakeBond = FakeBondHostApi(enableLiveJitter: false);
            final fakeBoost = FakeBoostHostApi(initialMode: AppMode.vpsVpn);
            final db = NetFuseDb(NativeDatabase.memory());
            addTearDown(fakeBond.dispose);
            addTearDown(fakeBoost.dispose);
            addTearDown(db.close);

            await tester.pumpWidget(
              ProviderScope(
                overrides: [
                  bondHostPortProvider.overrideWithValue(fakeBond),
                  fakeBondHostApiProvider.overrideWithValue(fakeBond),
                  boostHostPortProvider.overrideWithValue(fakeBoost),
                  fakeBoostHostApiProvider.overrideWithValue(fakeBoost),
                  netFuseDbProvider.overrideWithValue(db),
                  settingsRepositoryProvider.overrideWithValue(
                    InMemorySettingsRepository(
                      AppSettings(
                        onboardingDone: true,
                        coachMarksDone: true,
                        themeMode: themeMode,
                      ),
                    ),
                  ),
                ],
                child: MediaQuery(
                  data: MediaQueryData(
                    size: const Size(360, 640),
                    textScaler: TextScaler.linear(scale),
                  ),
                  child: const NetFuseApp(),
                ),
              ),
            );
            await tester.pump(const Duration(milliseconds: 250));
            await tester.pump(const Duration(milliseconds: 900));
            await tester.pump(const Duration(milliseconds: 250));

            expect(tester.takeException(), isNull);
            expect(find.byType(NfTabBar), findsOneWidget);
            expect(find.text('Home'), findsOneWidget);
            if (scale < 1.8) {
              expect(find.text('Boost'), findsOneWidget);
            } else {
              expect(find.bySemanticsLabel('Boost'), findsOneWidget);
            }
            expect(find.text('On-Device'), findsOneWidget);
            expect(find.text('VPS / VPN'), findsOneWidget);

            // Switch to On-Device mode directly via pill on Home
            await tester.ensureVisible(find.text('On-Device'));
            await tester.tap(find.text('On-Device'));
            await tester.pump(const Duration(milliseconds: 300));
            await tester.pump(const Duration(milliseconds: 300));

            expect(tester.takeException(), isNull);
            expect(find.text('Open Downloader & Streamer'), findsOneWidget);
          },
        );
      }
    }
  });

  group('BoostScreen, Torrent Picker, Cellular Prompt & Player', () {
    testWidgets(
      'Backup-only Cellular prompts 1-tap opt-in & enqueues HTTP job',
      (tester) async {
        tester.view.physicalSize = const Size(393, 852);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final fakeBond = FakeBondHostApi(
          enableLiveJitter: false,
          initialSnapshot: TunnelSnapshot(
            phase: TunnelPhase.idle,
            links: [
              FakeBondHostApi.defaultWifi(role: LinkRole.aggregate),
              FakeBondHostApi.defaultCellular(role: LinkRole.backupOnly),
            ],
            bondedDownMbps: 0,
            bondedUpMbps: 0,
            strategy: 'direct',
            bondedRttMs: 0,
            bondedLossPercent: 0,
            peakDownMbps: 100,
            compatibilityMode: false,
          ),
        );
        final fakeBoost = FakeBoostHostApi(initialMode: AppMode.onDeviceBoost);
        final db = NetFuseDb(NativeDatabase.memory());
        addTearDown(fakeBond.dispose);
        addTearDown(fakeBoost.dispose);
        addTearDown(db.close);

        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              bondHostPortProvider.overrideWithValue(fakeBond),
              fakeBondHostApiProvider.overrideWithValue(fakeBond),
              boostHostPortProvider.overrideWithValue(fakeBoost),
              fakeBoostHostApiProvider.overrideWithValue(fakeBoost),
              netFuseDbProvider.overrideWithValue(db),
              settingsRepositoryProvider.overrideWithValue(
                InMemorySettingsRepository(
                  const AppSettings(onboardingDone: true, coachMarksDone: true),
                ),
              ),
            ],
            child: MaterialApp(
              debugShowCheckedModeBanner: false,
              theme: NfTheme.obsidian(),
              home: const BoostScreen(),
            ),
          ),
        );
        await tester.pumpAndSettle();

        await tester.enterText(
          find.byType(EditableText).first,
          'https://example.com/archive.zip',
        );
        await tester.tap(find.text('Headers'));
        await tester.pumpAndSettle();
        expect(find.text('Referer (optional)'), findsOneWidget);

        await tester.ensureVisible(find.text('Download'));
        await tester.tap(find.text('Download'));
        await tester.pumpAndSettle();

        // Cellular Backup-only 1-tap prompt appears
        expect(find.text('Use mobile data for this transfer?'), findsOneWidget);
        await tester.tap(find.text('Use Wi-Fi + Mobile'));
        await tester.pumpAndSettle();

        expect(find.text('archive.zip'), findsOneWidget);
        expect(find.textContaining('Mobile: 138.4 Mbps'), findsOneWidget);
      },
    );

    testWidgets(
      'Multi-file torrent opens picker sheet & BoostTransferCard toggles work',
      (tester) async {
        tester.view.physicalSize = const Size(393, 852);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final fakeBond = FakeBondHostApi(
          enableLiveJitter: false,
          initialSnapshot: TunnelSnapshot(
            phase: TunnelPhase.idle,
            links: [FakeBondHostApi.defaultWifi(role: LinkRole.aggregate)],
            bondedDownMbps: 0,
            bondedUpMbps: 0,
            strategy: 'direct',
            bondedRttMs: 0,
            bondedLossPercent: 0,
            peakDownMbps: 100,
            compatibilityMode: false,
          ),
        );
        final fakeBoost = FakeBoostHostApi(initialMode: AppMode.onDeviceBoost);
        final db = NetFuseDb(NativeDatabase.memory());
        addTearDown(fakeBond.dispose);
        addTearDown(fakeBoost.dispose);
        addTearDown(db.close);

        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              bondHostPortProvider.overrideWithValue(fakeBond),
              fakeBondHostApiProvider.overrideWithValue(fakeBond),
              boostHostPortProvider.overrideWithValue(fakeBoost),
              fakeBoostHostApiProvider.overrideWithValue(fakeBoost),
              netFuseDbProvider.overrideWithValue(db),
              settingsRepositoryProvider.overrideWithValue(
                InMemorySettingsRepository(
                  const AppSettings(onboardingDone: true, coachMarksDone: true),
                ),
              ),
            ],
            child: MaterialApp(
              debugShowCheckedModeBanner: false,
              theme: NfTheme.obsidian(),
              home: const BoostScreen(),
            ),
          ),
        );
        await tester.pumpAndSettle();

        await tester.enterText(
          find.byType(EditableText).first,
          'magnet:?xt=urn:btih:0123456789abcdef0123456789abcdef01234567',
        );
        await tester.tap(find.text('Download'));
        await tester.pumpAndSettle();

        expect(find.text('Select torrent files'), findsOneWidget);
        expect(find.text('Sample.Movie.1080p.mkv'), findsOneWidget);
        await tester.tap(find.text('Download selected'));
        await tester.pumpAndSettle();

        expect(find.byType(BoostTransferCard), findsOneWidget);
        await tester.tap(find.bySemanticsLabel('Torrent options'));
        await tester.pumpAndSettle();
        expect(find.text('Seed on Wi-Fi'), findsOneWidget);
        expect(find.text('Keep offline'), findsOneWidget);
      },
    );

    testWidgets(
      'BoostPlayerScreen renders buffer pill & track sheets without error',
      (tester) async {
        final fakeBoost = FakeBoostHostApi(initialMode: AppMode.onDeviceBoost);
        final db = NetFuseDb(NativeDatabase.memory());
        addTearDown(fakeBoost.dispose);
        addTearDown(db.close);

        await fakeBoost.play(
          'https://example.com/stream.m3u8',
          'Demo Stream',
          allowCellular: true,
        );

        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              boostHostPortProvider.overrideWithValue(fakeBoost),
              fakeBoostHostApiProvider.overrideWithValue(fakeBoost),
              netFuseDbProvider.overrideWithValue(db),
            ],
            child: MaterialApp(
              debugShowCheckedModeBanner: false,
              theme: NfTheme.obsidian(),
              home: const BoostPlayerScreen(),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.textContaining('WI-FI + 5G'), findsOneWidget);
        await tester.tap(find.text('Audio'));
        await tester.pumpAndSettle();
        expect(find.text('Audio track'), findsOneWidget);
        expect(find.textContaining('AC-3'), findsOneWidget);
      },
    );

    testWidgets(
      'BoostPlayerScreen enforces landscape on open, restores orientations on close, and handles lock/skip without overflow',
      (tester) async {
        final platformCalls = <MethodCall>[];
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .setMockMethodCallHandler(SystemChannels.platform, (call) async {
              platformCalls.add(call);
              return null;
            });
        addTearDown(
          () => TestDefaultBinaryMessengerBinding
              .instance
              .defaultBinaryMessenger
              .setMockMethodCallHandler(SystemChannels.platform, null),
        );

        for (final cfg in [
          (size: const Size(852, 393), scale: 1.0, mode: ThemeMode.dark),
          (size: const Size(640, 360), scale: 2.0, mode: ThemeMode.light),
          (size: const Size(360, 640), scale: 2.0, mode: ThemeMode.dark),
        ]) {
          platformCalls.clear();
          tester.view.physicalSize = cfg.size;
          tester.view.devicePixelRatio = 1.0;

          final fakeBoost = FakeBoostHostApi(
            initialMode: AppMode.onDeviceBoost,
          );
          final db = NetFuseDb(NativeDatabase.memory());
          await fakeBoost.play(
            'https://example.com/movie.m3u8',
            'Big Buck Bunny 4K',
            allowCellular: true,
          );

          await tester.pumpWidget(
            ProviderScope(
              overrides: [
                boostHostPortProvider.overrideWithValue(fakeBoost),
                fakeBoostHostApiProvider.overrideWithValue(fakeBoost),
                netFuseDbProvider.overrideWithValue(db),
              ],
              child: MediaQuery(
                data: MediaQueryData(
                  size: cfg.size,
                  textScaler: TextScaler.linear(cfg.scale),
                ),
                child: MaterialApp(
                  debugShowCheckedModeBanner: false,
                  theme: cfg.mode == ThemeMode.dark
                      ? NfTheme.obsidian()
                      : NfTheme.frost(),
                  home: const BoostPlayerScreen(),
                ),
              ),
            ),
          );
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);

          final orientCalls = platformCalls
              .where((c) => c.method == 'SystemChrome.setPreferredOrientations')
              .toList();
          expect(orientCalls, isNotEmpty);
          expect(
            orientCalls.first.arguments,
            containsAll([
              'DeviceOrientation.landscapeLeft',
              'DeviceOrientation.landscapeRight',
            ]),
          );

          // Skip forward 10s
          await tester.tap(find.bySemanticsLabel('Forward 10 seconds'));
          await tester.pump();
          expect(find.text('+10s'), findsOneWidget);

          // Lock & unlock controls
          await tester.tap(find.bySemanticsLabel('Lock controls'));
          await tester.pumpAndSettle();
          expect(find.text('Controls locked · Tap to unlock'), findsOneWidget);
          expect(find.text('Audio'), findsNothing);

          await tester.tap(find.text('Controls locked · Tap to unlock'));
          await tester.pumpAndSettle();
          expect(find.text('Audio'), findsOneWidget);

          // Unmount and ensure orientation & edgeToEdge are restored
          await tester.pumpWidget(const SizedBox.shrink());
          await tester.pumpAndSettle();
          final restoreOrient = platformCalls
              .where((c) => c.method == 'SystemChrome.setPreferredOrientations')
              .last;
          expect(
            restoreOrient.arguments,
            contains('DeviceOrientation.portraitUp'),
          );

          fakeBoost.dispose();
          await db.close();
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        }
      },
    );
  });
}
