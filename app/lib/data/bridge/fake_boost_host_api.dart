import 'dart:async';

import 'boost_api.g.dart';
import 'boost_host_port.dart';

/// Deterministic in-memory Boost bridge for `prototype` flavor & widget/unit tests.
class FakeBoostHostApi implements BoostHostPort {
  FakeBoostHostApi({AppMode initialMode = AppMode.vpsVpn})
    : _mode = initialMode;

  final _jobsCtrl = StreamController<BoostJobSnapshot>.broadcast();
  final _modeCtrl = StreamController<AppMode>.broadcast();
  final _playerCtrl = StreamController<BoostPlayerState>.broadcast();
  final _shareCtrl = StreamController<BoostShareIntent>.broadcast();

  AppMode _mode;
  final Map<String, BoostJobSnapshot> _jobs = {};
  int _seq = 0;

  BoostPlayerState _playerState = BoostPlayerState(
    title: '',
    playing: false,
    buffering: false,
    positionMs: 0,
    durationMs: 0,
    bufferedMs: 0,
    width: 0,
    height: 0,
    inPip: false,
    audioTracks: const [],
    selectedAudioTrack: 0,
    qualityTracks: const [],
    selectedQualityTrack: 0,
    activeLinksLabel: 'Wi-Fi',
  );

  @override
  Stream<BoostJobSnapshot> get jobUpdates => _jobsCtrl.stream;

  @override
  Stream<AppMode> get modeChanges => _modeCtrl.stream;

  @override
  Stream<BoostPlayerState> get playerStates => _playerCtrl.stream;

  @override
  Stream<BoostShareIntent> get shareIntents => _shareCtrl.stream;

  void seedJobForTest(BoostJobSnapshot job) {
    _jobs[job.id] = job;
    _jobsCtrl.add(job);
  }

  void emitShareIntentForTest(BoostShareIntent intent) {
    _shareCtrl.add(intent);
  }

  @override
  Future<AppMode> getAppMode() async => _mode;

  @override
  Future<AppMode> setAppMode(AppMode mode) async {
    _mode = mode;
    if (mode == AppMode.vpsVpn) {
      final now = DateTime.now().millisecondsSinceEpoch;
      for (final entry in _jobs.entries.toList()) {
        final j = entry.value;
        if (j.status == BoostJobStatus.running ||
            j.status == BoostJobStatus.queued) {
          final paused = _copyJob(
            j,
            status: BoostJobStatus.paused,
            downMbps: 0,
            updatedAtMs: now,
          );
          _jobs[entry.key] = paused;
          _jobsCtrl.add(paused);
        }
      }
    }
    _modeCtrl.add(_mode);
    return _mode;
  }

  @override
  Future<List<BoostJobSnapshot>> listJobs() async =>
      _jobs.values.toList()
        ..sort((a, b) => b.createdAtMs.compareTo(a.createdAtMs));

  @override
  Future<BoostJobSnapshot> enqueueHttp(HttpDownloadRequest request) async {
    await setAppMode(AppMode.onDeviceBoost);
    final now = DateTime.now().millisecondsSinceEpoch;
    final id = 'fake-http-${++_seq}';
    final title = (request.fileName?.trim().isNotEmpty ?? false)
        ? request.fileName!.trim()
        : Uri.tryParse(request.url)?.pathSegments.lastOrNull ??
              'Download $_seq';
    final job = BoostJobSnapshot(
      id: id,
      title: title.isEmpty ? 'Download $_seq' : title,
      kind: request.streamMode
          ? BoostJobKind.httpStream
          : BoostJobKind.httpDownload,
      status: BoostJobStatus.running,
      sourceUrl: request.url,
      streamUrl: request.streamMode ? request.url : null,
      totalBytes: 256 * 1024 * 1024,
      downloadedBytes: 32 * 1024 * 1024,
      downMbps: request.allowCellular ? 184.6 : 46.2,
      upMbps: 0.4,
      etaSeconds: 12,
      linkRatesMbps: request.allowCellular
          ? {'wifi': 46.2, 'cellular': 138.4}
          : {'wifi': 46.2},
      linkBytes: request.allowCellular
          ? {'wifi': 8 * 1024 * 1024, 'cellular': 24 * 1024 * 1024}
          : {'wifi': 32 * 1024 * 1024},
      allowCellular: request.allowCellular,
      seedOnWifi: false,
      keepOffline: !request.streamMode,
      files: const [],
      createdAtMs: now,
      updatedAtMs: now,
    );
    _jobs[id] = job;
    _jobsCtrl.add(job);
    return job;
  }

  @override
  Future<BoostJobSnapshot> enqueueTorrent(TorrentRequest request) async {
    await setAppMode(AppMode.onDeviceBoost);
    final now = DateTime.now().millisecondsSinceEpoch;
    final id = 'fake-tor-${++_seq}';
    final job = BoostJobSnapshot(
      id: id,
      title: request.fileName ?? 'Ubuntu 24.04 LTS.iso',
      kind: request.streamMode
          ? BoostJobKind.torrentStream
          : BoostJobKind.torrentDownload,
      status: BoostJobStatus.awaitingFileSelection,
      sourceUrl: request.magnetOrPath,
      totalBytes: 1200 * 1024 * 1024,
      downloadedBytes: 0,
      downMbps: 0,
      upMbps: 0,
      linkRatesMbps: const {},
      linkBytes: const {},
      allowCellular: request.allowCellular,
      seedOnWifi: request.seedOnWifi,
      keepOffline: request.keepOffline,
      files: [
        TorrentFileEntry(
          index: 0,
          path: 'Sample.Movie.1080p.mkv',
          sizeBytes: 1100 * 1024 * 1024,
          selected: true,
          isVideo: true,
        ),
        TorrentFileEntry(
          index: 1,
          path: 'README.txt',
          sizeBytes: 4096,
          selected: false,
          isVideo: false,
        ),
      ],
      createdAtMs: now,
      updatedAtMs: now,
    );
    _jobs[id] = job;
    _jobsCtrl.add(job);
    return job;
  }

  @override
  Future<void> pauseJob(String jobId) async {
    final j = _jobs[jobId];
    if (j == null) return;
    final updated = _copyJob(
      j,
      status: BoostJobStatus.paused,
      downMbps: 0,
      updatedAtMs: DateTime.now().millisecondsSinceEpoch,
    );
    _jobs[jobId] = updated;
    _jobsCtrl.add(updated);
  }

  @override
  Future<void> resumeJob(String jobId) async {
    final j = _jobs[jobId];
    if (j == null) return;
    await setAppMode(AppMode.onDeviceBoost);
    final updated = _copyJob(
      j,
      status: BoostJobStatus.running,
      downMbps: j.allowCellular ? 160.0 : 42.0,
      updatedAtMs: DateTime.now().millisecondsSinceEpoch,
    );
    _jobs[jobId] = updated;
    _jobsCtrl.add(updated);
  }

  @override
  Future<void> cancelJob(String jobId, {bool deleteFiles = false}) async {
    final j = _jobs[jobId];
    if (j == null) return;
    final updated = _copyJob(
      j,
      status: BoostJobStatus.cancelled,
      downMbps: 0,
      updatedAtMs: DateTime.now().millisecondsSinceEpoch,
    );
    _jobs[jobId] = updated;
    _jobsCtrl.add(updated);
  }

  @override
  Future<void> selectTorrentFiles(
    String jobId,
    List<int> fileIndices, {
    bool startStream = false,
  }) async {
    final j = _jobs[jobId];
    if (j == null) return;
    final updated = _copyJob(
      j,
      status: BoostJobStatus.running,
      streamUrl: startStream
          ? 'http://127.0.0.1:49152/stream/$jobId/0'
          : j.streamUrl,
      downMbps: j.allowCellular ? 175.0 : 44.0,
      updatedAtMs: DateTime.now().millisecondsSinceEpoch,
    );
    _jobs[jobId] = updated;
    _jobsCtrl.add(updated);
  }

  @override
  Future<void> setJobAllowCellular(String jobId, bool allow) async {
    final j = _jobs[jobId];
    if (j == null) return;
    final updated = _copyJob(
      j,
      allowCellular: allow,
      updatedAtMs: DateTime.now().millisecondsSinceEpoch,
    );
    _jobs[jobId] = updated;
    _jobsCtrl.add(updated);
  }

  @override
  Future<void> setSeedOnWifi(String jobId, bool enabled) async {
    final j = _jobs[jobId];
    if (j == null) return;
    final updated = _copyJob(
      j,
      seedOnWifi: enabled,
      updatedAtMs: DateTime.now().millisecondsSinceEpoch,
    );
    _jobs[jobId] = updated;
    _jobsCtrl.add(updated);
  }

  @override
  Future<void> setKeepOffline(String jobId, bool enabled) async {
    final j = _jobs[jobId];
    if (j == null) return;
    final updated = _copyJob(
      j,
      keepOffline: enabled,
      updatedAtMs: DateTime.now().millisecondsSinceEpoch,
    );
    _jobs[jobId] = updated;
    _jobsCtrl.add(updated);
  }

  @override
  Future<void> play(
    String sourceUrl,
    String title, {
    Map<String?, String?> headers = const {},
    bool allowCellular = false,
    String? jobId,
  }) async {
    await setAppMode(AppMode.onDeviceBoost);
    _playerState = BoostPlayerState(
      jobId: jobId,
      url: sourceUrl,
      title: title,
      playing: true,
      buffering: false,
      positionMs: 12000,
      durationMs: 3600000,
      bufferedMs: 52000,
      width: 1920,
      height: 1080,
      inPip: false,
      audioTracks: const ['English (AAC)', 'Original (AC-3)'],
      selectedAudioTrack: 0,
      qualityTracks: const ['Auto', '1080p', '720p', '480p'],
      selectedQualityTrack: 0,
      activeLinksLabel: allowCellular ? 'Wi-Fi + 5G' : 'Wi-Fi',
    );
    _playerCtrl.add(_playerState);
  }

  @override
  Future<void> pausePlayer() async {
    _playerState = _copyPlayer(_playerState, playing: false);
    _playerCtrl.add(_playerState);
  }

  @override
  Future<void> resumePlayer() async {
    _playerState = _copyPlayer(_playerState, playing: true);
    _playerCtrl.add(_playerState);
  }

  @override
  Future<void> seekPlayerTo(int positionMs) async {
    _playerState = _copyPlayer(_playerState, positionMs: positionMs);
    _playerCtrl.add(_playerState);
  }

  @override
  Future<void> setQualityTrack(int index) async {
    _playerState = _copyPlayer(_playerState, selectedQualityTrack: index);
    _playerCtrl.add(_playerState);
  }

  @override
  Future<void> setAudioTrack(int index) async {
    _playerState = _copyPlayer(_playerState, selectedAudioTrack: index);
    _playerCtrl.add(_playerState);
  }

  @override
  Future<void> enterPip() async {
    _playerState = _copyPlayer(_playerState, inPip: true);
    _playerCtrl.add(_playerState);
  }

  @override
  Future<void> stopPlayer() async {
    _playerState = _copyPlayer(_playerState, playing: false, positionMs: 0);
    _playerCtrl.add(_playerState);
  }

  @override
  Future<BoostPlayerState> currentPlayerState() async => _playerState;

  @override
  void dispose() {
    _jobsCtrl.close();
    _modeCtrl.close();
    _playerCtrl.close();
    _shareCtrl.close();
  }

  BoostJobSnapshot _copyJob(
    BoostJobSnapshot j, {
    BoostJobStatus? status,
    String? streamUrl,
    double? downMbps,
    bool? allowCellular,
    bool? seedOnWifi,
    bool? keepOffline,
    int? updatedAtMs,
  }) => BoostJobSnapshot(
    id: j.id,
    title: j.title,
    kind: j.kind,
    status: status ?? j.status,
    sourceUrl: j.sourceUrl,
    localPath: j.localPath,
    publicUri: j.publicUri,
    streamUrl: streamUrl ?? j.streamUrl,
    totalBytes: j.totalBytes,
    downloadedBytes: j.downloadedBytes,
    downMbps: downMbps ?? j.downMbps,
    upMbps: j.upMbps,
    etaSeconds: j.etaSeconds,
    linkRatesMbps: j.linkRatesMbps,
    linkBytes: j.linkBytes,
    allowCellular: allowCellular ?? j.allowCellular,
    seedOnWifi: seedOnWifi ?? j.seedOnWifi,
    keepOffline: keepOffline ?? j.keepOffline,
    errorCode: j.errorCode,
    files: j.files,
    createdAtMs: j.createdAtMs,
    updatedAtMs: updatedAtMs ?? j.updatedAtMs,
  );

  BoostPlayerState _copyPlayer(
    BoostPlayerState s, {
    bool? playing,
    int? positionMs,
    bool? inPip,
    int? selectedAudioTrack,
    int? selectedQualityTrack,
  }) => BoostPlayerState(
    jobId: s.jobId,
    url: s.url,
    title: s.title,
    playing: playing ?? s.playing,
    buffering: s.buffering,
    positionMs: positionMs ?? s.positionMs,
    durationMs: s.durationMs,
    bufferedMs: s.bufferedMs,
    width: s.width,
    height: s.height,
    inPip: inPip ?? s.inPip,
    audioTracks: s.audioTracks,
    selectedAudioTrack: selectedAudioTrack ?? s.selectedAudioTrack,
    qualityTracks: s.qualityTracks,
    selectedQualityTrack: selectedQualityTrack ?? s.selectedQualityTrack,
    activeLinksLabel: s.activeLinksLabel,
    errorCode: s.errorCode,
  );
}
