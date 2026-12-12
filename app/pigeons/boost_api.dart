import 'package:pigeon/pigeon.dart';

@ConfigurePigeon(
  PigeonOptions(
    dartOut: 'lib/data/bridge/boost_api.g.dart',
    dartOptions: DartOptions(),
    kotlinOut:
        'android/app/src/main/kotlin/com/netfuse/netfuse/bridge/boost/BoostApi.g.kt',
    kotlinOptions: KotlinOptions(package: 'com.netfuse.netfuse.bridge.boost'),
  ),
)
enum AppMode { onDeviceBoost, vpsVpn }

enum BoostJobKind { httpDownload, httpStream, torrentDownload, torrentStream }

enum BoostJobStatus {
  queued,
  resolvingMetadata,
  awaitingFileSelection,
  running,
  paused,
  completed,
  failed,
  cancelled,
}

class HttpDownloadRequest {
  HttpDownloadRequest({
    required this.url,
    this.fileName,
    required this.headers,
    required this.allowCellular,
    required this.streamMode,
  });

  final String url;
  final String? fileName;
  final Map<String?, String?> headers;
  final bool allowCellular;
  final bool streamMode;
}

class TorrentRequest {
  TorrentRequest({
    required this.magnetOrPath,
    this.torrentBytes,
    this.fileName,
    required this.allowCellular,
    required this.streamMode,
    required this.seedOnWifi,
    required this.keepOffline,
  });

  final String magnetOrPath;
  final Uint8List? torrentBytes;
  final String? fileName;
  final bool allowCellular;
  final bool streamMode;
  final bool seedOnWifi;
  final bool keepOffline;
}

class TorrentFileEntry {
  TorrentFileEntry({
    required this.index,
    required this.path,
    required this.sizeBytes,
    required this.selected,
    required this.isVideo,
  });

  final int index;
  final String path;
  final int sizeBytes;
  final bool selected;
  final bool isVideo;
}

class BoostJobSnapshot {
  BoostJobSnapshot({
    required this.id,
    required this.title,
    required this.kind,
    required this.status,
    required this.sourceUrl,
    this.localPath,
    this.publicUri,
    this.streamUrl,
    required this.totalBytes,
    required this.downloadedBytes,
    required this.downMbps,
    required this.upMbps,
    this.etaSeconds,
    required this.linkRatesMbps,
    required this.linkBytes,
    required this.allowCellular,
    required this.seedOnWifi,
    required this.keepOffline,
    this.errorCode,
    required this.files,
    required this.createdAtMs,
    required this.updatedAtMs,
  });

  final String id;
  final String title;
  final BoostJobKind kind;
  final BoostJobStatus status;
  final String sourceUrl;
  final String? localPath;
  final String? publicUri;
  final String? streamUrl;
  final int totalBytes;
  final int downloadedBytes;
  final double downMbps;
  final double upMbps;
  final int? etaSeconds;
  final Map<String?, double?> linkRatesMbps;
  final Map<String?, int?> linkBytes;
  final bool allowCellular;
  final bool seedOnWifi;
  final bool keepOffline;
  final String? errorCode;
  final List<TorrentFileEntry?> files;
  final int createdAtMs;
  final int updatedAtMs;
}

class BoostPlayerState {
  BoostPlayerState({
    this.jobId,
    this.url,
    required this.title,
    required this.playing,
    required this.buffering,
    required this.positionMs,
    required this.durationMs,
    required this.bufferedMs,
    required this.width,
    required this.height,
    required this.inPip,
    required this.audioTracks,
    required this.selectedAudioTrack,
    required this.qualityTracks,
    required this.selectedQualityTrack,
    required this.activeLinksLabel,
    this.errorCode,
  });

  final String? jobId;
  final String? url;
  final String title;
  final bool playing;
  final bool buffering;
  final int positionMs;
  final int durationMs;
  final int bufferedMs;
  final int width;
  final int height;
  final bool inPip;
  final List<String?> audioTracks;
  final int selectedAudioTrack;
  final List<String?> qualityTracks;
  final int selectedQualityTrack;
  final String activeLinksLabel;
  final String? errorCode;
}

@HostApi()
abstract class BoostHostApi {
  AppMode getAppMode();

  @async
  AppMode setAppMode(AppMode mode);

  @async
  List<BoostJobSnapshot> listJobs();

  @async
  BoostJobSnapshot enqueueHttp(HttpDownloadRequest request);

  @async
  BoostJobSnapshot enqueueTorrent(TorrentRequest request);

  @async
  void pauseJob(String jobId);

  @async
  void resumeJob(String jobId);

  @async
  void cancelJob(String jobId, bool deleteFiles);

  @async
  void selectTorrentFiles(String jobId, List<int> fileIndices, bool startStream);

  @async
  void setJobAllowCellular(String jobId, bool allow);

  @async
  void setSeedOnWifi(String jobId, bool enabled);

  @async
  void setKeepOffline(String jobId, bool enabled);
}

@HostApi()
abstract class BoostPlayerHostApi {
  @async
  void play(
    String sourceUrl,
    String title,
    Map<String?, String?> headers,
    bool allowCellular,
    String? jobId,
  );

  void pause();

  void resume();

  void seekTo(int positionMs);

  void setQualityTrack(int index);

  void setAudioTrack(int index);

  void enterPip();

  void stop();

  BoostPlayerState currentPlayerState();
}

@FlutterApi()
abstract class BoostFlutterApi {
  void onJobUpdated(BoostJobSnapshot job);

  void onModeChanged(AppMode mode);

  void onPlayerStateChanged(BoostPlayerState state);

  void onShareIntentReceived(
    String uriOrText,
    Uint8List? torrentBytes,
    String? fileName,
  );
}
