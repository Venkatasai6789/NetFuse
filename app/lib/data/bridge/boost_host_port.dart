import 'dart:typed_data';

import 'boost_api.g.dart';

typedef BoostShareIntent = ({
  String uriOrText,
  Uint8List? torrentBytes,
  String? fileName,
});

/// Platform-agnostic port between Flutter UI and the On-Device Boost engine & player.
/// Implemented by [FakeBoostHostApi] (prototype/test) and [RealBoostHostApi] (device).
abstract interface class BoostHostPort {
  Stream<BoostJobSnapshot> get jobUpdates;
  Stream<AppMode> get modeChanges;
  Stream<BoostPlayerState> get playerStates;
  Stream<BoostShareIntent> get shareIntents;

  Future<AppMode> getAppMode();
  Future<AppMode> setAppMode(AppMode mode);
  Future<List<BoostJobSnapshot>> listJobs();
  Future<BoostJobSnapshot> enqueueHttp(HttpDownloadRequest request);
  Future<BoostJobSnapshot> enqueueTorrent(TorrentRequest request);
  Future<void> pauseJob(String jobId);
  Future<void> resumeJob(String jobId);
  Future<void> cancelJob(String jobId, {bool deleteFiles = false});
  Future<void> selectTorrentFiles(
    String jobId,
    List<int> fileIndices, {
    bool startStream = false,
  });
  Future<void> setJobAllowCellular(String jobId, bool allow);
  Future<void> setSeedOnWifi(String jobId, bool enabled);
  Future<void> setKeepOffline(String jobId, bool enabled);

  Future<void> play(
    String sourceUrl,
    String title, {
    Map<String?, String?> headers = const {},
    bool allowCellular = false,
    String? jobId,
  });
  Future<void> pausePlayer();
  Future<void> resumePlayer();
  Future<void> seekPlayerTo(int positionMs);
  Future<void> setQualityTrack(int index);
  Future<void> setAudioTrack(int index);
  Future<void> enterPip();
  Future<void> stopPlayer();
  Future<BoostPlayerState> currentPlayerState();

  void dispose();
}
