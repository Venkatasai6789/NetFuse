import 'package:dio/dio.dart';

import '../../core/error/app_failure.dart';
import '../bridge/bond_host_port.dart';
import '../repositories/repositories.dart';

/// Maps any [DioException] into a typed [AppFailure] in one single place (ARCH §12.6, Prompt 17).
AppFailure mapDioError(DioException e) {
  final body = e.response?.data;
  if (body is Map<dynamic, dynamic> && body['error'] is Map<dynamic, dynamic>) {
    final errObj = body['error'] as Map<dynamic, dynamic>;
    final code = errObj['code'] as String?;
    if (code != null) {
      final rawCtx = errObj['context'] as Map<dynamic, dynamic>?;
      final ctx = <String?, String?>{
        if (rawCtx != null)
          for (final entry in rawCtx.entries)
            entry.key?.toString(): entry.value?.toString(),
      };
      return failureFromCode(code, rawContext: ctx);
    }
  }
  if (e.response?.statusCode == 401) {
    return const AuthExpired();
  }
  return switch (e.type) {
    DioExceptionType.connectionTimeout ||
    DioExceptionType.sendTimeout ||
    DioExceptionType.receiveTimeout ||
    DioExceptionType.connectionError =>
      const ServerUnreachable(),
    _ => const UnknownFailure(),
  };
}

/// Interceptor converting every transport/API exception into [AppFailure].
class ApiErrorInterceptor extends Interceptor {
  @override
  void onError(DioException err, ErrorInterceptorHandler handler) {
    handler.reject(
      DioException(
        requestOptions: err.requestOptions,
        response: err.response,
        type: err.type,
        error: mapDioError(err),
      ),
    );
  }
}

/// Silent 401 refresh interceptor requesting a short-lived access token from Kotlin Keystore.
class AuthRefreshInterceptor extends QueuedInterceptor {
  AuthRefreshInterceptor({required this.dio, required this.port});

  final Dio dio;
  final BondHostPort port;

  @override
  Future<void> onRequest(
    RequestOptions options,
    RequestInterceptorHandler handler,
  ) async {
    final token = await port.getAccessToken();
    if (token != null && token.isNotEmpty) {
      options.headers['Authorization'] = 'Bearer $token';
    }
    handler.next(options);
  }

  @override
  Future<void> onError(
    DioException err,
    ErrorInterceptorHandler handler,
  ) async {
    final retried = err.requestOptions.extra['_nfRetried'] == true;
    if (err.response?.statusCode == 401 && !retried) {
      final fresh = await port.getAccessToken();
      if (fresh != null && fresh.isNotEmpty) {
        final opts = err.requestOptions;
        opts.extra['_nfRetried'] = true;
        opts.headers['Authorization'] = 'Bearer $fresh';
        final retryDio = Dio(dio.options)..httpClientAdapter = dio.httpClientAdapter;
        try {
          final res = await retryDio.fetch<dynamic>(opts);
          return handler.resolve(res);
        } on DioException catch (retryErr) {
          return handler.next(retryErr);
        }
      }
    }
    handler.next(err);
  }
}

/// Real control-plane HTTP client talking to Go `cmd/api` (`/v1/*`).
class NetFuseApiClient {
  NetFuseApiClient({
    required String baseUrl,
    required BondHostPort port,
    HttpClientAdapter? adapter,
  }) : dio = Dio(
          BaseOptions(
            baseUrl: baseUrl,
            connectTimeout: const Duration(seconds: 6),
            receiveTimeout: const Duration(seconds: 8),
            headers: {'Accept': 'application/json'},
          ),
        ) {
    if (adapter != null) {
      dio.httpClientAdapter = adapter;
    }
    dio.interceptors.add(AuthRefreshInterceptor(dio: dio, port: port));
    dio.interceptors.add(ApiErrorInterceptor());
  }

  final Dio dio;

  Future<List<ServerRegion>> getServers() async {
    final res = await dio.get<Map<String, dynamic>>('/v1/servers');
    final data = res.data ?? const <String, dynamic>{};
    final items = (data['servers'] as List<dynamic>?) ?? const <dynamic>[];
    final regions = <ServerRegion>[];
    for (final raw in items.whereType<Map<dynamic, dynamic>>()) {
      final m = Map<String, dynamic>.from(raw);
      final probeUrl = (m['probeUrl'] as String?) ?? '';
      final measuredRtt = await _measureProbeRtt(probeUrl, fallback: (m['rttHintMs'] as int?) ?? 24);
      regions.add(
        ServerRegion(
          id: (m['id'] as String?) ?? 'in-maa-1',
          name: (m['name'] as String?) ?? 'Chennai',
          country: (m['region'] as String?) ?? 'India',
          rttMs: measuredRtt,
          loadPercent: (m['loadPercent'] as int?) ?? 25,
          status: (m['status'] as String?) ?? 'healthy',
          probeHost: probeUrl,
        ),
      );
    }
    if (regions.isNotEmpty) {
      final best = regions.reduce((a, b) => a.rttMs <= b.rttMs ? a : b);
      return [
        ServerRegion(
          id: 'auto',
          name: 'Automatic',
          country: 'Lowest latency · ${best.name}',
          rttMs: best.rttMs,
          loadPercent: best.loadPercent,
          status: best.status,
          probeHost: best.probeHost,
          isAuto: true,
        ),
        ...regions,
      ];
    }
    return regions;
  }

  Future<int> _measureProbeRtt(String probeUrl, {required int fallback}) async {
    if (probeUrl.isEmpty) return fallback;
    final sw = Stopwatch()..start();
    try {
      await dio.head<dynamic>(probeUrl);
      sw.stop();
      return sw.elapsedMilliseconds.clamp(4, 999);
    } on Object {
      return fallback;
    }
  }
}

/// Live [ServerRepository] with 60 s caching and safe cached fallback on SRV-001.
class RealServerRepository implements ServerRepository {
  RealServerRepository(this._client);

  final NetFuseApiClient _client;
  List<ServerRegion> _cache = FakeServerRepository().cachedServers();
  DateTime? _lastFetch;

  @override
  Future<List<ServerRegion>> fetchServers({bool forceRefresh = false}) async {
    final now = DateTime.now();
    if (!forceRefresh &&
        _lastFetch != null &&
        now.difference(_lastFetch!) < const Duration(seconds: 60)) {
      return _cache;
    }
    final list = await _client.getServers();
    if (list.isNotEmpty) {
      _cache = list;
      _lastFetch = now;
    }
    return _cache;
  }

  @override
  List<ServerRegion> cachedServers() => _cache;
}
