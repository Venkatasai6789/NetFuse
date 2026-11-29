import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:netfuse/core/error/app_failure.dart';
import 'package:netfuse/data/api/netfuse_api_client.dart';
import 'package:netfuse/data/bridge/fake_bond_host_api.dart';
import 'package:netfuse/data/db/netfuse_db.dart';

class _StubAdapter implements HttpClientAdapter {
  _StubAdapter(this._handler);

  final ResponseBody Function(RequestOptions options) _handler;
  int callCount = 0;

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    callCount++;
    return _handler(options);
  }

  @override
  void close({bool force = false}) {}
}

void main() {
  group('NetFuseDb (Drift SQLite, Prompt 12 & 13)', () {
    late NetFuseDb db;

    setUp(() {
      db = NetFuseDb(NativeDatabase.memory());
    });

    tearDown(() async {
      await db.close();
    });

    test('upsertUsageMax keeps maximum reported value and rolls over cleanly at local midnight', () async {
      final day1 = DateTime(2026, 11, 28, 10, 15);
      final day1Later = DateTime(2026, 11, 28, 22, 40);
      final day2 = DateTime(2026, 11, 29, 0, 5);

      await db.upsertUsageMax(linkId: 'wifi-1', at: day1, bytesDown: 500, bytesUp: 120);
      // Lower value reported after reconnect does NOT regress stored total
      await db.upsertUsageMax(linkId: 'wifi-1', at: day1Later, bytesDown: 300, bytesUp: 240);
      // Midnight rollover inserts a separate row
      await db.upsertUsageMax(linkId: 'wifi-1', at: day2, bytesDown: 100, bytesUp: 50);

      final rows = await db.queryRecentDays(7, now: day2);
      expect(rows.length, 2);
      expect(rows[0].bytesDown, 500);
      expect(rows[0].bytesUp, 240);
      expect(rows[1].bytesDown, 100);
      expect(rows[1].bytesUp, 50);
    });

    test('recordErrorRow enforces 50-row retention cap', () async {
      final base = DateTime(2026, 11, 1);
      for (var i = 0; i < 62; i++) {
        await db.recordErrorRow(
          code: 'SRV-001',
          severity: 'recoverable',
          contextJson: '{"seq":$i}',
          at: base.add(Duration(minutes: i)),
        );
      }
      final all = await db.select(db.errorLogTable).get();
      expect(all.length, 50);
      // Newest row (seq 61) must still be retained
      expect(all.any((r) => r.contextJson == '{"seq":61}'), isTrue);
      // Oldest row (seq 0) must have been evicted
      expect(all.any((r) => r.contextJson == '{"seq":0}'), isFalse);
    });
  });

  group('NetFuseApiClient & ApiErrorInterceptor (Prompt 17)', () {
    test('maps every X-NF-Force-Error / apiError JSON envelope to typed AppFailure', () async {
      final fakePort = FakeBondHostApi(enableLiveJitter: false);
      addTearDown(fakePort.dispose);

      const cases = <String, Type>{
        'SRV-001': ServerUnreachable,
        'SRV-002': AuthExpired,
        'SRV-003': ServerBusy,
        'SRV-004': QuotaExceeded,
        'SEC-001': HandshakeRejected,
        'GEN-000': UnknownFailure,
      };

      for (final entry in cases.entries) {
        final adapter = _StubAdapter((_) {
          return ResponseBody.fromString(
            jsonEncode({
              'error': {
                'code': entry.key,
                'retryable': entry.key == 'SRV-001' || entry.key == 'SRV-003',
                'context': entry.key == 'SRV-004'
                    ? {'quotaResetAt': '1 Dec'}
                    : <String, String>{},
              },
            }),
            entry.key == 'SRV-002' ? 401 : 503,
            headers: {
              Headers.contentTypeHeader: [Headers.jsonContentType],
            },
          );
        });
        final client = NetFuseApiClient(
          baseUrl: 'http://localhost:8080',
          port: fakePort,
          adapter: adapter,
        );
        try {
          await client.getServers();
          fail('Expected DioException for ${entry.key}');
        } on DioException catch (e) {
          expect(e.error.runtimeType, entry.value, reason: 'Code ${entry.key}');
          if (entry.key == 'SRV-004') {
            expect((e.error! as QuotaExceeded).resetAt, '1 Dec');
          }
        }
      }
    });

    test('AuthRefreshInterceptor retries once on 401 and resolves on fresh token', () async {
      final fakePort = FakeBondHostApi(enableLiveJitter: false);
      addTearDown(fakePort.dispose);

      var attempts = 0;
      final adapter = _StubAdapter((opts) {
        attempts++;
        if (attempts == 1) {
          return ResponseBody.fromString(
            jsonEncode({'error': {'code': 'SRV-002', 'retryable': false}}),
            401,
            headers: {Headers.contentTypeHeader: [Headers.jsonContentType]},
          );
        }
        return ResponseBody.fromString(
          jsonEncode({
            'servers': [
              {
                'id': 'in-maa-1',
                'name': 'Chennai',
                'region': 'India',
                'rttHintMs': 18,
                'loadPercent': 22,
                'status': 'healthy',
              },
            ],
          }),
          200,
          headers: {Headers.contentTypeHeader: [Headers.jsonContentType]},
        );
      });

      final client = NetFuseApiClient(
        baseUrl: 'http://localhost:8080',
        port: fakePort,
        adapter: adapter,
      );
      final servers = await client.getServers();
      expect(attempts, 2);
      expect(servers.length, 2); // Auto + Chennai
      expect(servers.first.isAuto, isTrue);
      expect(servers.last.id, 'in-maa-1');
    });
  });
}
