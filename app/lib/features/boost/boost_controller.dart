import 'dart:async';

import 'package:drift/drift.dart' show Value, driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/bridge/bond_api.g.dart';
import '../../data/bridge/boost_api.g.dart';
import '../../data/bridge/boost_host_port.dart';
import '../../data/bridge/bridge_providers.dart';
import '../../data/db/netfuse_db.dart';

final netFuseDbProvider = Provider<NetFuseDb>((ref) {
  final flavor = ref.watch(appFlavorProvider);
  if (flavor != 'device') {
    driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
  }
  final db = flavor == 'device'
      ? NetFuseDb()
      : NetFuseDb(NativeDatabase.memory());
  ref.onDispose(db.close);
  return db;
});

enum BoostFilter { all, active, videos, files }

@immutable
class BoostUiState {
  const BoostUiState({
    this.mode = AppMode.vpsVpn,
    this.jobs = const [],
    this.playerState,
    this.filter = BoostFilter.all,
    this.pendingShare,
    this.loading = true,
  });

  final AppMode mode;
  final List<BoostJobSnapshot> jobs;
  final BoostPlayerState? playerState;
  final BoostFilter filter;
  final BoostShareIntent? pendingShare;
  final bool loading;

  double get totalDownMbps => jobs
      .where((j) => j.status == BoostJobStatus.running)
      .fold<double>(0.0, (sum, j) => sum + j.downMbps);

  int get activeCount => jobs
      .where(
        (j) =>
            j.status == BoostJobStatus.running ||
            j.status == BoostJobStatus.queued ||
            j.status == BoostJobStatus.resolvingMetadata,
      )
      .length;

  List<BoostJobSnapshot> get filteredJobs => switch (filter) {
    BoostFilter.all => jobs,
    BoostFilter.active =>
      jobs
          .where(
            (j) =>
                j.status == BoostJobStatus.running ||
                j.status == BoostJobStatus.queued ||
                j.status == BoostJobStatus.resolvingMetadata ||
                j.status == BoostJobStatus.awaitingFileSelection ||
                j.status == BoostJobStatus.paused,
          )
          .toList(),
    BoostFilter.videos =>
      jobs
          .where(
            (j) =>
                j.kind == BoostJobKind.httpStream ||
                j.kind == BoostJobKind.torrentStream ||
                _looksLikeVideo(j.title),
          )
          .toList(),
    BoostFilter.files =>
      jobs
          .where(
            (j) =>
                j.kind == BoostJobKind.httpDownload ||
                j.kind == BoostJobKind.torrentDownload,
          )
          .toList(),
  };

  static bool _looksLikeVideo(String name) {
    final l = name.toLowerCase();
    return l.endsWith('.mp4') ||
        l.endsWith('.mkv') ||
        l.endsWith('.webm') ||
        l.endsWith('.m3u8') ||
        l.endsWith('.mpd') ||
        l.endsWith('.mov');
  }

  BoostUiState copyWith({
    AppMode? mode,
    List<BoostJobSnapshot>? jobs,
    BoostPlayerState? playerState,
    BoostFilter? filter,
    BoostShareIntent? pendingShare,
    bool clearPendingShare = false,
    bool? loading,
  }) => BoostUiState(
    mode: mode ?? this.mode,
    jobs: jobs ?? this.jobs,
    playerState: playerState ?? this.playerState,
    filter: filter ?? this.filter,
    pendingShare: clearPendingShare
        ? null
        : (pendingShare ?? this.pendingShare),
    loading: loading ?? this.loading,
  );
}

class BoostController extends StateNotifier<BoostUiState> {
  BoostController(this._ref) : super(const BoostUiState()) {
    _init();
  }

  final Ref _ref;
  StreamSubscription<BoostJobSnapshot>? _jobSub;
  StreamSubscription<AppMode>? _modeSub;
  StreamSubscription<BoostPlayerState>? _playerSub;
  StreamSubscription<BoostShareIntent>? _shareSub;

  BoostHostPort get _port => _ref.read(boostHostPortProvider);
  NetFuseDb get _db => _ref.read(netFuseDbProvider);

  Future<void> _init() async {
    _jobSub = _port.jobUpdates.listen(_upsertJob);
    _modeSub = _port.modeChanges.listen((m) {
      if (mounted) state = state.copyWith(mode: m);
    });
    _playerSub = _port.playerStates.listen((p) {
      if (mounted) state = state.copyWith(playerState: p);
    });
    _shareSub = _port.shareIntents.listen((s) {
      if (mounted) state = state.copyWith(pendingShare: s);
    });

    try {
      final mode = await _port.getAppMode();
      final liveJobs = await _port.listJobs();
      final dbRows = await _db.queryBoostJobs();
      final merged = <String, BoostJobSnapshot>{};
      for (final row in dbRows) {
        merged[row.id] = _fromDbRow(row);
      }
      for (final live in liveJobs) {
        merged[live.id] = live;
      }
      final list = merged.values.toList()
        ..sort((a, b) => b.createdAtMs.compareTo(a.createdAtMs));
      final playerState = await _port.currentPlayerState();
      if (mounted) {
        state = state.copyWith(
          mode: mode,
          jobs: list,
          playerState: playerState,
          loading: false,
        );
      }
    } catch (_) {
      if (mounted) state = state.copyWith(loading: false);
    }
  }

  void setFilter(BoostFilter filter) {
    state = state.copyWith(filter: filter);
  }

  void clearPendingShare() {
    state = state.copyWith(clearPendingShare: true);
  }

  Future<AppMode> setAppMode(AppMode mode) async {
    final next = await _port.setAppMode(mode);
    if (mounted) state = state.copyWith(mode: next);
    return next;
  }

  Future<BoostJobSnapshot> startHttp({
    required String url,
    String? fileName,
    Map<String?, String?> headers = const {},
    required bool allowCellular,
    required bool streamMode,
  }) async {
    final job = await _port.enqueueHttp(
      HttpDownloadRequest(
        url: url.trim(),
        fileName: fileName,
        headers: headers,
        allowCellular: allowCellular,
        streamMode: streamMode,
      ),
    );
    _upsertJob(job);
    if (streamMode) {
      await playSource(
        sourceUrl: job.streamUrl ?? url.trim(),
        title: job.title,
        headers: headers,
        allowCellular: allowCellular,
        jobId: job.id,
      );
    }
    return job;
  }

  Future<BoostJobSnapshot> startTorrent({
    required String magnetOrPath,
    Uint8List? torrentBytes,
    String? fileName,
    required bool allowCellular,
    required bool streamMode,
    bool seedOnWifi = false,
    bool keepOffline = true,
  }) async {
    final job = await _port.enqueueTorrent(
      TorrentRequest(
        magnetOrPath: magnetOrPath.trim(),
        torrentBytes: torrentBytes,
        fileName: fileName,
        allowCellular: allowCellular,
        streamMode: streamMode,
        seedOnWifi: seedOnWifi,
        keepOffline: keepOffline,
      ),
    );
    _upsertJob(job);
    return job;
  }

  Future<void> selectTorrentFiles(
    String jobId,
    List<int> fileIndices, {
    required bool startStream,
  }) async {
    await _port.selectTorrentFiles(
      jobId,
      fileIndices,
      startStream: startStream,
    );
  }

  Future<void> pauseJob(String jobId) => _port.pauseJob(jobId);

  Future<void> resumeJob(String jobId) async {
    final liveJobs = await _port.listJobs();
    if (liveJobs.any((j) => j.id == jobId)) {
      await _port.resumeJob(jobId);
      return;
    }
    final idx = state.jobs.indexWhere((j) => j.id == jobId);
    if (idx < 0) {
      await _port.resumeJob(jobId);
      return;
    }
    final stored = state.jobs[idx];
    if (stored.sourceUrl.isEmpty) {
      await _port.resumeJob(jobId);
      return;
    }
    await _db.deleteBoostJob(jobId);
    if (mounted) {
      state = state.copyWith(
        jobs: state.jobs.where((j) => j.id != jobId).toList(),
      );
    }
    if (stored.kind == BoostJobKind.httpDownload ||
        stored.kind == BoostJobKind.httpStream) {
      await startHttp(
        url: stored.sourceUrl,
        fileName: stored.title,
        allowCellular: stored.allowCellular,
        streamMode: stored.kind == BoostJobKind.httpStream,
      );
    } else {
      await startTorrent(
        magnetOrPath: stored.sourceUrl,
        fileName: stored.title,
        allowCellular: stored.allowCellular,
        streamMode: stored.kind == BoostJobKind.torrentStream,
        seedOnWifi: stored.seedOnWifi,
        keepOffline: stored.keepOffline,
      );
    }
  }

  Future<void> cancelJob(String jobId, {bool deleteFiles = false}) async {
    await _port.cancelJob(jobId, deleteFiles: deleteFiles);
    if (deleteFiles) {
      await _db.deleteBoostJob(jobId);
      if (mounted) {
        state = state.copyWith(
          jobs: state.jobs.where((j) => j.id != jobId).toList(),
        );
      }
    }
  }

  Future<void> setJobAllowCellular(String jobId, bool allow) =>
      _port.setJobAllowCellular(jobId, allow);

  Future<void> setSeedOnWifi(String jobId, bool enabled) =>
      _port.setSeedOnWifi(jobId, enabled);

  Future<void> setKeepOffline(String jobId, bool enabled) =>
      _port.setKeepOffline(jobId, enabled);

  Future<void> playSource({
    required String sourceUrl,
    required String title,
    Map<String?, String?> headers = const {},
    bool allowCellular = false,
    String? jobId,
  }) => _port.play(
    sourceUrl,
    title,
    headers: headers,
    allowCellular: allowCellular,
    jobId: jobId,
  );

  Future<void> pausePlayer() => _port.pausePlayer();
  Future<void> resumePlayer() => _port.resumePlayer();
  Future<void> seekPlayerTo(int positionMs) => _port.seekPlayerTo(positionMs);
  Future<void> setQualityTrack(int index) => _port.setQualityTrack(index);
  Future<void> setAudioTrack(int index) => _port.setAudioTrack(index);
  Future<void> enterPip() => _port.enterPip();
  Future<void> stopPlayer() => _port.stopPlayer();

  void _upsertJob(BoostJobSnapshot job) {
    if (!mounted) return;
    final list = [...state.jobs];
    final idx = list.indexWhere((j) => j.id == job.id);
    if (idx >= 0) {
      list[idx] = job;
    } else {
      list.insert(0, job);
    }
    state = state.copyWith(jobs: list);
    unawaited(_persistJob(job));
  }

  Future<void> _persistJob(BoostJobSnapshot j) async {
    try {
      await _db.upsertBoostJob(
        BoostJobsCompanion(
          id: Value(j.id),
          title: Value(j.title),
          kind: Value(j.kind.name),
          status: Value(j.status.name),
          sourceUrl: Value(j.sourceUrl),
          localPath: Value(j.localPath),
          publicUri: Value(j.publicUri),
          streamUrl: Value(j.streamUrl),
          totalBytes: Value(j.totalBytes),
          downloadedBytes: Value(j.downloadedBytes),
          allowCellular: Value(j.allowCellular),
          seedOnWifi: Value(j.seedOnWifi),
          keepOffline: Value(j.keepOffline),
          errorCode: Value(j.errorCode),
          createdAtMs: Value(j.createdAtMs),
          updatedAtMs: Value(j.updatedAtMs),
        ),
      );
    } catch (_) {}
  }

  BoostJobSnapshot _fromDbRow(BoostJob r) {
    final kind = BoostJobKind.values.firstWhere(
      (k) => k.name == r.kind,
      orElse: () => BoostJobKind.httpDownload,
    );
    var status = BoostJobStatus.values.firstWhere(
      (s) => s.name == r.status,
      orElse: () => BoostJobStatus.paused,
    );
    // Cold-started jobs that were running before app kill surface cleanly as paused
    if (status == BoostJobStatus.running ||
        status == BoostJobStatus.queued ||
        status == BoostJobStatus.resolvingMetadata) {
      status = BoostJobStatus.paused;
    }
    return BoostJobSnapshot(
      id: r.id,
      title: r.title,
      kind: kind,
      status: status,
      sourceUrl: r.sourceUrl,
      localPath: r.localPath,
      publicUri: r.publicUri,
      streamUrl: r.streamUrl,
      totalBytes: r.totalBytes,
      downloadedBytes: r.downloadedBytes,
      downMbps: 0,
      upMbps: 0,
      linkRatesMbps: const {},
      linkBytes: const {},
      allowCellular: r.allowCellular,
      seedOnWifi: r.seedOnWifi,
      keepOffline: r.keepOffline,
      errorCode: r.errorCode,
      files: const [],
      createdAtMs: r.createdAtMs,
      updatedAtMs: r.updatedAtMs,
    );
  }

  @override
  void dispose() {
    _jobSub?.cancel();
    _modeSub?.cancel();
    _playerSub?.cancel();
    _shareSub?.cancel();
    super.dispose();
  }
}

final boostControllerProvider =
    StateNotifierProvider<BoostController, BoostUiState>(
      (ref) => BoostController(ref),
    );

/// Helper checking whether a cellular link is currently in Backup-only mode and ready.
bool hasBackupOnlyCellular(TunnelSnapshot snap) =>
    snap.links.whereType<LinkSnapshot>().any(
      (l) =>
          l.transport == LinkTransport.cellular &&
          l.role == LinkRole.backupOnly &&
          l.state == 'ready',
    );

bool hasAggregateCellular(TunnelSnapshot snap) =>
    snap.links.whereType<LinkSnapshot>().any(
      (l) =>
          l.transport == LinkTransport.cellular &&
          l.role == LinkRole.aggregate &&
          l.state == 'ready',
    );
