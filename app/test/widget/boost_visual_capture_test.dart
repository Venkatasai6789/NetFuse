import 'dart:io';
import 'dart:ui' as ui;

import 'package:drift/native.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:netfuse/core/theme/theme.dart';
import 'package:netfuse/data/bridge/boost_api.g.dart';
import 'package:netfuse/data/bridge/bridge_providers.dart';
import 'package:netfuse/data/bridge/fake_bond_host_api.dart';
import 'package:netfuse/data/bridge/fake_boost_host_api.dart';
import 'package:netfuse/data/db/netfuse_db.dart';
import 'package:netfuse/data/repositories/repositories.dart';
import 'package:netfuse/features/boost/boost_controller.dart';
import 'package:netfuse/features/boost/boost_player_screen.dart';
import 'package:netfuse/features/boost/boost_screen.dart';
import 'package:netfuse/main.dart';

Future<void> _savePng(WidgetTester tester, String name) async {
  await tester.runAsync(() async {
    final boundary = tester.renderObject(
      find.byType(RepaintBoundary).first,
    ) as RenderRepaintBoundary;
    final img = await boundary.toImage(pixelRatio: 2.0);
    final bytes = await img.toByteData(format: ui.ImageByteFormat.png);
    if (bytes == null) return;
    final dir = Directory('../docs/evidence/on-device-boost');
    if (!dir.existsSync()) dir.createSync(recursive: true);
    File('${dir.path}/$name').writeAsBytesSync(bytes.buffer.asUint8List());
  });
}

void main() {
  testWidgets(
    'Capture On-Device Boost visual evidence (Dark & Light, 393x852 & 360x640)',
    (tester) async {
      for (final cfg in [
        (size: const Size(393, 852), mode: ThemeMode.dark, tag: 'dark_393'),
        (size: const Size(360, 640), mode: ThemeMode.light, tag: 'light_360'),
      ]) {
        tester.view.physicalSize = cfg.size;
        tester.view.devicePixelRatio = 1.0;

        final fakeBond = FakeBondHostApi(enableLiveJitter: false);
        final fakeBoost = FakeBoostHostApi(initialMode: AppMode.onDeviceBoost);
        final db = NetFuseDb(NativeDatabase.memory());

        await fakeBoost.enqueueHttp(
          HttpDownloadRequest(
            url: 'https://cdn.example.com/ubuntu-24.04.1-desktop-amd64.iso',
            fileName: 'ubuntu-24.04.1-desktop-amd64.iso',
            headers: const {},
            allowCellular: true,
            streamMode: false,
          ),
        );

        await tester.pumpWidget(
          RepaintBoundary(
            key: UniqueKey(),
            child: ProviderScope(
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
                      themeMode: cfg.mode,
                    ),
                  ),
                ),
              ],
              child: const NetFuseApp(),
            ),
          ),
        );
        await tester.pump(const Duration(milliseconds: 250));
        await tester.pump(const Duration(milliseconds: 900));
        await tester.pump(const Duration(milliseconds: 250));
        await _savePng(tester, 'home_on_device_${cfg.tag}.png');

        await tester.pumpWidget(
          RepaintBoundary(
            key: UniqueKey(),
            child: ProviderScope(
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
                      themeMode: cfg.mode,
                    ),
                  ),
                ),
              ],
              child: MaterialApp(
                debugShowCheckedModeBanner: false,
                theme: cfg.mode == ThemeMode.dark
                    ? NfTheme.obsidian()
                    : NfTheme.frost(),
                home: const BoostScreen(),
              ),
            ),
          ),
        );
        await tester.pump(const Duration(milliseconds: 300));
        await _savePng(tester, 'boost_screen_${cfg.tag}.png');

        fakeBond.dispose();
        fakeBoost.dispose();
        await db.close();
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      }

      // Capture BoostPlayerScreen in its default Landscape-first mode (852x393)
      // and verify zero DEBUG banner & zero overflow.
      for (final pCfg in [
        (size: const Size(852, 393), file: 'boost_player_landscape_852.png'),
        (size: const Size(393, 852), file: 'boost_player_dark_393.png'),
      ]) {
        tester.view.physicalSize = pCfg.size;
        tester.view.devicePixelRatio = 1.0;
        final fakeBoost = FakeBoostHostApi(initialMode: AppMode.onDeviceBoost);
        final db = NetFuseDb(NativeDatabase.memory());
        await fakeBoost.play(
          'https://example.com/movie.m3u8',
          'Big Buck Bunny 4K',
          allowCellular: true,
        );
        await tester.pumpWidget(
          RepaintBoundary(
            key: UniqueKey(),
            child: ProviderScope(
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
          ),
        );
        await tester.pump(const Duration(milliseconds: 300));
        expect(tester.takeException(), isNull);
        await _savePng(tester, pCfg.file);
        fakeBoost.dispose();
        await db.close();
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      }
    },
  );
}
