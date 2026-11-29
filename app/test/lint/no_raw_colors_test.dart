import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  test('No raw Color(0x...), Colors.*, or raw Duration literals outside core/theme and data/', () {
    final libDir = Directory('lib');
    expect(libDir.existsSync(), isTrue);

    final rawColor = RegExp(r'\bColor\s*\(\s*0x');
    final materialColors = RegExp(r'\bColors\.[a-zA-Z]');
    final rawDuration = RegExp(r'\bDuration\s*\(');

    final violations = <String>[];

    for (final entity in libDir.listSync(recursive: true)) {
      if (entity is! File || !entity.path.endsWith('.dart')) continue;
      final normalized = entity.path.replaceAll('\\', '/');
      if (normalized.endsWith('.g.dart') || normalized.endsWith('.freezed.dart')) continue;
      if (normalized.contains('lib/core/theme/')) continue;
      if (normalized.contains('lib/core/l10n/')) continue;

      final lines = entity.readAsLinesSync();
      final isUiFile = normalized.contains('lib/features/') || normalized.contains('lib/core/widgets/');

      for (var i = 0; i < lines.length; i++) {
        final line = lines[i];
        final trimmed = line.trim();
        if (trimmed.startsWith('//') || trimmed.startsWith('///')) continue;

        if (rawColor.hasMatch(line)) {
          violations.add('$normalized:${i + 1} raw Color(0x...) -> $trimmed');
        }
        if (materialColors.hasMatch(line)) {
          // Allow Colors.transparent inside Material/InkWell suppression if needed, otherwise ban all
          if (!trimmed.contains('Colors.transparent')) {
            violations.add('$normalized:${i + 1} Material Colors.* -> $trimmed');
          }
        }
        if (isUiFile && rawDuration.hasMatch(line)) {
          violations.add('$normalized:${i + 1} raw Duration(...) -> $trimmed');
        }
      }
    }

    expect(
      violations,
      isEmpty,
      reason: 'Raw design tokens found outside core/theme:\n${violations.join('\n')}',
    );
  });
}
