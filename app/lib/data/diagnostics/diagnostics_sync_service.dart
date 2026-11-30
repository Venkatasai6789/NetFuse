import 'dart:async';
import 'dart:io';

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/router/boot_state.dart';
import '../../features/dashboard/tunnel_controller.dart';
import '../../features/diagnostics/diagnostics_screen.dart';
import '../../features/errors/error_presenter_host.dart';
import '../bridge/bond_api.g.dart';
import '../bridge/bridge_providers.dart';

@immutable
class AppErrorRecord {
  const AppErrorRecord({
    required this.timestamp,
    required this.code,
    required this.message,
  });

  final String timestamp;
  final String code;
  final String message;

  Map<String, dynamic> toJson() => {
        'timestamp': timestamp,
        'code': code,
        'message': message,
      };
}

enum DiagnosticsSyncPhase { off, syncing, shared, queued }

@immutable
class DiagnosticsSyncState {
  const DiagnosticsSyncState({
    this.enabled = false,
    this.phase = DiagnosticsSyncPhase.off,
    this.lastSyncedAt,
    this.lastEndpoint,
    this.deviceName,
    this.ipAddresses = const [],
    this.recordedErrors = 0,
    this.statusMessage = 'Off by default. Aggregate health metrics only.',
  });

  final bool enabled;
  final DiagnosticsSyncPhase phase;
  final DateTime? lastSyncedAt;
  final String? lastEndpoint;
  final String? deviceName;
  final List<String> ipAddresses;
  final int recordedErrors;
  final String statusMessage;

  DiagnosticsSyncState copyWith({
    bool? enabled,
    DiagnosticsSyncPhase? phase,
    DateTime? lastSyncedAt,
    String? lastEndpoint,
    String? deviceName,
    List<String>? ipAddresses,
    int? recordedErrors,
    String? statusMessage,
  }) =>
      DiagnosticsSyncState(
        enabled: enabled ?? this.enabled,
        phase: phase ?? this.phase,
        lastSyncedAt: lastSyncedAt ?? this.lastSyncedAt,
        lastEndpoint: lastEndpoint ?? this.lastEndpoint,
        deviceName: deviceName ?? this.deviceName,
        ipAddresses: ipAddresses ?? this.ipAddresses,
        recordedErrors: recordedErrors ?? this.recordedErrors,
        statusMessage: statusMessage ?? this.statusMessage,
      );
}

/// Global in-memory ring buffer capturing Flutter framework errors, uncaught async
/// exceptions, and bridge error codes so localhost diagnostics always includes them.
class AppDiagnosticsBuffer {
  AppDiagnosticsBuffer._();

  static const int _maxEntries = 100;
  static final List<AppErrorRecord> _errors = [];
  static void Function()? onNewError;

  static List<AppErrorRecord> get errors => List.unmodifiable(_errors);

  static void recordError(String code, String message) {
    final rec = AppErrorRecord(
      timestamp: DateTime.now().toIso8601String(),
      code: code,
      message: message,
    );
    _errors.add(rec);
    if (_errors.length > _maxEntries) {
      _errors.removeAt(0);
    }
    onNewError?.call();
  }

  static void clear() => _errors.clear();
}

const MethodChannel _platformDiagChannel =
    MethodChannel('com.netfuse.netfuse/platform_diagnostics');

class DiagnosticsSyncNotifier extends StateNotifier<DiagnosticsSyncState> {
  DiagnosticsSyncNotifier(this._ref, {Dio? dio})
      : _dio = dio ??
            Dio(
              BaseOptions(
                connectTimeout: const Duration(seconds: 2),
                sendTimeout: const Duration(seconds: 3),
                receiveTimeout: const Duration(seconds: 3),
                headers: {'Content-Type': 'application/json'},
              ),
            ),
        super(const DiagnosticsSyncState()) {
    AppDiagnosticsBuffer.onNewError = _handleBufferEvent;
  }

  final Ref _ref;
  final Dio _dio;
  final String _supportCode = generateSupportCode();
  Timer? _periodicTimer;
  bool _syncInFlight = false;

  static const String configuredEndpoint = String.fromEnvironment(
    'NF_DIAGNOSTICS_URL',
    defaultValue: 'http://127.0.0.1:8787/v1/diagnostics',
  );

  List<String> _candidateEndpoints() {
    final endpoints = <String>[configuredEndpoint];
    if (configuredEndpoint.contains('127.0.0.1')) {
      endpoints.add(configuredEndpoint.replaceAll('127.0.0.1', '10.0.2.2'));
      // Also try the configured LAN exit server host on :8787 so diagnostics
      // continue reaching diag_receiver.py over Wi-Fi if adb reverse drops.
      if (!Platform.environment.containsKey('FLUTTER_TEST')) {
        final customRaw = _ref.read(appSettingsProvider).customBondServer.trim();
        if (customRaw.isNotEmpty) {
          final withoutScheme = customRaw
              .replaceFirst(RegExp(r'^https?://'), '')
              .split('/')
              .first
              .split(':')
              .first
              .trim();
          if (withoutScheme.isNotEmpty &&
              withoutScheme != '127.0.0.1' &&
              withoutScheme != '10.0.2.2') {
            endpoints.add('http://$withoutScheme:8787/v1/diagnostics');
          }
        }
      }
    }
    return endpoints;
  }

  void _handleBufferEvent() {
    if (!mounted) return;
    if (state.enabled) {
      unawaited(syncNow(eventType: 'app_error'));
    } else {
      state = state.copyWith(recordedErrors: AppDiagnosticsBuffer.errors.length);
    }
  }

  Future<void> setEnabled(bool enabled) async {
    if (!enabled) {
      _periodicTimer?.cancel();
      _periodicTimer = null;
      state = DiagnosticsSyncState(
        enabled: false,
        phase: DiagnosticsSyncPhase.off,
        recordedErrors: AppDiagnosticsBuffer.errors.length,
        statusMessage: 'Off by default. Aggregate health metrics only.',
      );
      return;
    }

    state = state.copyWith(
      enabled: true,
      phase: DiagnosticsSyncPhase.syncing,
      recordedErrors: AppDiagnosticsBuffer.errors.length,
      statusMessage: 'Collecting device info, IPs & app logs…',
    );

    _periodicTimer?.cancel();
    if (!Platform.environment.containsKey('FLUTTER_TEST')) {
      _periodicTimer = Timer.periodic(
        const Duration(seconds: 15),
        (_) {
          if (state.enabled && mounted) {
            unawaited(syncNow(eventType: 'periodic_sync'));
          }
        },
      );
    }

    await syncNow(eventType: 'opt_in_enabled');
  }

  Future<bool> syncNow({
    String eventType = 'manual_sync',
    String? overrideSupportCode,
  }) async {
    if (_syncInFlight) return false;
    _syncInFlight = true;
    try {
      final boot = _ref.read(bootStateProvider);
      final flavor = _ref.read(appFlavorProvider);
      final errorHistory = _ref.read(errorLogProvider);
      final port = _ref.read(bondHostPortProvider);
      TunnelSnapshot snap;
      try {
        snap = await port.currentSnapshot();
      } on Object {
        snap = _ref.read(tunnelControllerProvider).snapshot;
      }

      Map<String, dynamic> nativeDiag = const {};
      if (!kIsWeb && defaultTargetPlatform == TargetPlatform.android) {
        try {
          final raw = await _platformDiagChannel.invokeMethod<dynamic>('collectDeviceDiagnostics');
          if (raw is Map) {
            nativeDiag = Map<String, dynamic>.from(raw);
          }
        } on Object {
          // Safe fallback when running in widget tests or prototype without plugin channel.
        }
      }

      String nativeRing = '';
      try {
        nativeRing = await port.getRedactedDiagnosticsLog();
      } on Object {
        nativeRing = '';
      }

      final deviceName = (nativeDiag['deviceName'] as String?) ??
          (boot.deviceBrand.isNotEmpty ? boot.deviceBrand : 'Android Device');
      final ipAddresses = ((nativeDiag['ipAddresses'] as List?) ?? const [])
          .whereType<Object>()
          .map((e) => e.toString())
          .toList();
      final nativeLogs = <String>[
        ...((nativeDiag['nativeLogs'] as List?) ?? const [])
            .whereType<Object>()
            .map((e) => e.toString()),
        if (nativeRing.trim().isNotEmpty) ...nativeRing.trim().split('\n'),
      ];
      final logcatLines = ((nativeDiag['logcatLines'] as List?) ?? const [])
          .whereType<Object>()
          .map((e) => e.toString())
          .toList();

      final combinedErrors = <Map<String, dynamic>>[
        for (final e in AppDiagnosticsBuffer.errors) e.toJson(),
        for (final h in errorHistory)
          {
            'timestamp': h.timestamp.toIso8601String(),
            'code': h.failure.code,
            'message': h.failure.context.toString(),
          },
      ];

      final payload = <String, dynamic>{
        'supportCode': overrideSupportCode ?? _supportCode,
        'eventType': eventType,
        'timestamp': DateTime.now().toIso8601String(),
        'device': {
          'deviceName': deviceName,
          'brand': nativeDiag['brand'] ?? boot.deviceBrand,
          'model': nativeDiag['model'] ?? boot.deviceBrand,
          'androidSdk': nativeDiag['androidSdk'] ?? boot.androidSdkInt,
          'flavor': flavor,
          'batteryExempt': nativeDiag['batteryExempt'] ?? boot.batteryOptimizationExempt,
          'vpnGranted': boot.vpnPermissionGranted,
          'ipAddresses': ipAddresses,
          'interfaces': nativeDiag['interfaces'] ?? const <dynamic>[],
        },
        'tunnel': {
          'phase': snap.phase.name,
          'strategy': snap.strategy,
          'activeServerId': snap.activeServerId,
          'activeServerName': snap.activeServerName,
          'activeServerRttMs': snap.activeServerRttMs,
          'bondedDownMbps': snap.bondedDownMbps,
          'bondedUpMbps': snap.bondedUpMbps,
          'bondedRttMs': snap.bondedRttMs,
          'bondedLossPercent': snap.bondedLossPercent,
          'links': [
            for (final l in snap.links.whereType<LinkSnapshot>())
              {
                'id': l.id,
                'transport': l.transport.name,
                'name': l.displayName,
                'role': l.role.name,
                'state': l.state,
                'downMbps': l.downMbps,
                'upMbps': l.upMbps,
                'rttMs': l.rttMs,
                'lossPercent': l.lossPercent,
              },
          ],
        },
        'appErrors': combinedErrors,
        'nativeLogs': nativeLogs.take(150).toList(),
        'logcatLines': logcatLines,
      };

      String? deliveredTo;
      for (final endpoint in _candidateEndpoints()) {
        try {
          final res = await _dio.post<dynamic>(endpoint, data: payload);
          if ((res.statusCode ?? 500) < 300) {
            deliveredTo = endpoint;
            break;
          }
        } on Object {
          // Try next endpoint candidate.
        }
      }

      if (!mounted) return deliveredTo != null;
      final now = DateTime.now();
      final ipSummary = ipAddresses.isEmpty ? 'no external IP' : ipAddresses.join(', ');
      if (deliveredTo != null) {
        final hh = now.hour.toString().padLeft(2, '0');
        final mm = now.minute.toString().padLeft(2, '0');
        final ss = now.second.toString().padLeft(2, '0');
        state = state.copyWith(
          enabled: true,
          phase: DiagnosticsSyncPhase.shared,
          lastSyncedAt: now,
          lastEndpoint: deliveredTo,
          deviceName: deviceName,
          ipAddresses: ipAddresses,
          recordedErrors: combinedErrors.length,
          statusMessage: 'Shared $deviceName ($ipSummary) to localhost at $hh:$mm:$ss',
        );
        return true;
      } else {
        state = state.copyWith(
          enabled: true,
          phase: DiagnosticsSyncPhase.queued,
          deviceName: deviceName,
          ipAddresses: ipAddresses,
          recordedErrors: combinedErrors.length,
          statusMessage:
              'Enabled for $deviceName ($ipSummary). Waiting for localhost receiver on :8787.',
        );
        return false;
      }
    } finally {
      _syncInFlight = false;
    }
  }

  @override
  void dispose() {
    _periodicTimer?.cancel();
    if (AppDiagnosticsBuffer.onNewError == _handleBufferEvent) {
      AppDiagnosticsBuffer.onNewError = null;
    }
    super.dispose();
  }
}

final diagnosticsSyncProvider =
    StateNotifierProvider<DiagnosticsSyncNotifier, DiagnosticsSyncState>(
  (ref) => DiagnosticsSyncNotifier(ref),
);
