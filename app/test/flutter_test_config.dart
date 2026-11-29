import 'dart:async';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

/// Loads the real bundled OFL fonts (Geist, GeistMono, Doto) into the Flutter
/// test engine so golden tests render authentic dot-matrix and grotesque type.
Future<void> testExecutable(FutureOr<void> Function() testMain) async {
  TestWidgetsFlutterBinding.ensureInitialized();
  await _loadFont('Geist', 'assets/fonts/Geist-Variable.ttf');
  await _loadFont('GeistMono', 'assets/fonts/GeistMono-Variable.ttf');
  await _loadFont('Doto', 'assets/fonts/Doto-Variable.ttf');
  await testMain();
}

Future<void> _loadFont(String family, String assetPath) async {
  final file = File(assetPath);
  if (!file.existsSync()) return;
  final bytes = await file.readAsBytes();
  final loader = FontLoader(family)
    ..addFont(Future<ByteData>.value(ByteData.sublistView(bytes)));
  await loader.load();
}
