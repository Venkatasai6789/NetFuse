import 'dart:async';
import 'dart:typed_data';

import 'boost_api.g.dart';
import 'boost_host_port.dart';

/// Real Android Pigeon implementation of [BoostHostPort].
class RealBoostHostApi implements BoostHostPort, BoostFlutterApi {
  RealBoostHostApi({BoostHostApi? hostApi, BoostPlayerHostApi? playerApi})
    : _hostApi = hostApi ?? BoostHostApi(),
      _playerApi = playerApi ?? BoostPlayerHostApi() {
    BoostFlutterApi.setUp(this);
  }

  final BoostHostApi _hostApi;
  final BoostPlayerHostApi _playerApi;

  final _jobsCtrl = StreamController<BoostJobSnapshot>.broadcast();
  final _modeCtrl = StreamController<AppMode>.broadcast();
  final _playerCtrl = StreamController<BoostPlayerState>.broadcast();
  final _shareCtrl = StreamController<BoostShareIntent>.broadcast();

  @override
  Stream<BoostJobSnapshot> get jobUpdates => _jobsCtrl.stream;

  @override
  Stream<AppMode> get modeChanges => _modeCtrl.stream;

  @override
  Stream<BoostPlayerState> get playerStates => _playerCtrl.stream;

  @override
  Stream<BoostShareIntent> get shareIntents => _shareCtrl.stream;

  @override
  void onJobUpdated(BoostJobSnapshot job) {
    if (!_jobsCtrl.isClosed) _jobsCtrl.add(job);
  }

  @override
  void onModeChanged(AppMode mode) {
    if (!_modeCtrl.isClosed) _modeCtrl.add(mode);
  }

  @override
  void onPlayerStateChanged(BoostPlayerState state) {
    if (!_playerCtrl.isClosed) _playerCtrl.add(state);
  }

  @override
  void onShareIntentReceived(
    String uriOrText,
    Uint8List? torrentBytes,
    String? fileName,
  ) {
    if (!_shareCtrl.isClosed) {
      _shareCtrl.add((
        uriOrText: uriOrText,
        torrentBytes: torrentBytes,
        fileName: fileName,
      ));
    }
  }

  @override
  Future<AppMode> getAppMode() => _hostApi.getAppMode();

  @override
  Future<AppMode> setAppMode(AppMode mode) => _hostApi.setAppMode(mode);

  @override
  Future<List<BoostJobSnapshot>> listJobs() => _hostApi.listJobs();

  @override
  Future<BoostJobSnapshot> enqueueHttp(HttpDownloadRequest request) =>
      _hostApi.enqueueHttp(request);

  @override
  Future<BoostJobSnapshot> enqueueTorrent(TorrentRequest request) =>
      _hostApi.enqueueTorrent(request);

  @override
  Future<void> pauseJob(String jobId) => _hostApi.pauseJob(jobId);

  @override
  Future<void> resumeJob(String jobId) => _hostApi.resumeJob(jobId);

  @override
  Future<void> cancelJob(String jobId, {bool deleteFiles = false}) =>
      _hostApi.cancelJob(jobId, deleteFiles);

  @override
  Future<void> selectTorrentFiles(
    String jobId,
    List<int> fileIndices, {
    bool startStream = false,
  }) => _hostApi.selectTorrentFiles(jobId, fileIndices, startStream);

  @override
  Future<void> setJobAllowCellular(String jobId, bool allow) =>
      _hostApi.setJobAllowCellular(jobId, allow);

  @override
  Future<void> setSeedOnWifi(String jobId, bool enabled) =>
      _hostApi.setSeedOnWifi(jobId, enabled);

  @override
  Future<void> setKeepOffline(String jobId, bool enabled) =>
      _hostApi.setKeepOffline(jobId, enabled);

  @override
  Future<void> play(
    String sourceUrl,
    String title, {
    Map<String?, String?> headers = const {},
    bool allowCellular = false,
    String? jobId,
  }) => _playerApi.play(sourceUrl, title, headers, allowCellular, jobId);

  @override
  Future<void> pausePlayer() => _playerApi.pause();

  @override
  Future<void> resumePlayer() => _playerApi.resume();

  @override
  Future<void> seekPlayerTo(int positionMs) => _playerApi.seekTo(positionMs);

  @override
  Future<void> setQualityTrack(int index) => _playerApi.setQualityTrack(index);

  @override
  Future<void> setAudioTrack(int index) => _playerApi.setAudioTrack(index);

  @override
  Future<void> enterPip() => _playerApi.enterPip();

  @override
  Future<void> stopPlayer() => _playerApi.stop();

  @override
  Future<BoostPlayerState> currentPlayerState() =>
      _playerApi.currentPlayerState();

  @override
  void dispose() {
    _jobsCtrl.close();
    _modeCtrl.close();
    _playerCtrl.close();
    _shareCtrl.close();
  }
}
