import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// Gate A Mechanical "Not Generated" Purge List & Copy Audit (Prompt 14 Tasks 4 & 5).
void main() {
  test('Purge list: zero stock Material UI controls in features/ and core/widgets/', () {
    final bannedWidgets = RegExp(
      r'\b(ElevatedButton|TextButton|OutlinedButton|Card|ListTile|AppBar|NavigationBar|Switch|Slider|TabBar|Chip)\s*\(',
    );
    final violations = <String>[];

    for (final dirPath in ['lib/features', 'lib/core/widgets']) {
      final dir = Directory(dirPath);
      if (!dir.existsSync()) continue;
      for (final entity in dir.listSync(recursive: true)) {
        if (entity is! File || !entity.path.endsWith('.dart')) continue;
        final lines = entity.readAsLinesSync();
        for (var i = 0; i < lines.length; i++) {
          final line = lines[i].trim();
          if (line.startsWith('//') || line.startsWith('///')) continue;
          if (bannedWidgets.hasMatch(line)) {
            violations.add('${entity.path}:${i + 1} -> $line');
          }
        }
      }
    }

    expect(
      violations,
      isEmpty,
      reason: 'Stock Material widgets detected in NetFuse UI:\n${violations.join('\n')}',
    );
  });

  test('Copy audit: ARB file enforces FLOW §6.2 vocabulary and zero reference typos', () {
    final arbFile = File('lib/core/l10n/app_en.arb');
    expect(arbFile.existsSync(), isTrue);
    final map = jsonDecode(arbFile.readAsStringSync()) as Map<String, dynamic>;
    final bannedWords = RegExp(
      r'\b(Exception|Stack|null|multipath|Raspiratory|Welcome to)\b',
      caseSensitive: false,
    );

    final issues = <String>[];
    for (final entry in map.entries) {
      if (entry.key.startsWith('@')) continue;
      final value = entry.value.toString();
      if (bannedWords.hasMatch(value)) {
        issues.add('${entry.key}: "$value" contains banned term');
      }
      if (entry.key != 'errSrv004Body' &&
          RegExp(r'\bquota\b', caseSensitive: false).hasMatch(value)) {
        issues.add('${entry.key}: "quota" is reserved solely for SRV-004');
      }
      if (entry.key.startsWith('err') && entry.key.endsWith('Title')) {
        final words = value.trim().split(RegExp(r'\s+')).length;
        if (words < 2 || words > 6) {
          issues.add('${entry.key}: "$value" has $words words (expected 2–6)');
        }
      }
    }

    expect(issues, isEmpty, reason: 'ARB copy audit failed:\n${issues.join('\n')}');
  });
}
