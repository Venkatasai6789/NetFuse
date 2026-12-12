package com.netfuse.netfuse.boost

import android.app.Activity
import android.app.PictureInPictureParams
import android.content.Context
import android.content.Intent
import android.os.Build
import android.os.Handler
import android.os.Looper
import android.util.Rational
import android.view.View
import androidx.annotation.OptIn
import androidx.core.content.ContextCompat
import androidx.media3.common.C
import androidx.media3.common.MediaItem
import androidx.media3.common.PlaybackException
import androidx.media3.common.Player
import androidx.media3.common.TrackSelectionOverride
import androidx.media3.common.Tracks
import androidx.media3.common.util.UnstableApi
import androidx.media3.exoplayer.DefaultLoadControl
import androidx.media3.exoplayer.DefaultRenderersFactory
import androidx.media3.exoplayer.ExoPlayer
import androidx.media3.exoplayer.source.DefaultMediaSourceFactory
import androidx.media3.extractor.DefaultExtractorsFactory
import androidx.media3.ui.PlayerView
import com.netfuse.netfuse.bridge.LinkRole
import com.netfuse.netfuse.bridge.LinkTransport
import com.netfuse.netfuse.bridge.boost.BoostPlayerHostApi
import com.netfuse.netfuse.bridge.boost.BoostPlayerState
import com.netfuse.netfuse.net.SharedNetworkRuntime
import io.flutter.plugin.common.StandardMessageCodec
import io.flutter.plugin.platform.PlatformView
import io.flutter.plugin.platform.PlatformViewFactory
import java.util.concurrent.CopyOnWriteArrayList

/**
 * Owns Jetpack Media3 [ExoPlayer], [DefaultLoadControl] tuning, FFmpeg audio extension preference,
 * [MultiLinkMediaDataSource] integration, PiP mode, and [BoostPlayerHostApi].
 */
@OptIn(UnstableApi::class)
class BoostPlayerController(
    private val context: Context,
    private val activityProvider: () -> Activity?,
    private val httpPool: NetworkHttpPool = NetworkHttpPool(),
) : BoostPlayerHostApi {

    private val mainHandler = Handler(Looper.getMainLooper())
    val stateListeners = CopyOnWriteArrayList<(BoostPlayerState) -> Unit>()

    @Volatile
    private var currentHeaders: Map<String, String> = emptyMap()

    @Volatile
    private var currentAllowCellular: Boolean = false

    @Volatile
    private var currentJobId: String? = null

    @Volatile
    private var currentUrl: String? = null

    @Volatile
    private var currentTitle: String = ""

    @Volatile
    private var inPipMode: Boolean = false

    @Volatile
    private var lastErrorCode: String? = null

    @Volatile
    private var player: ExoPlayer? = null

    @Volatile
    private var boundView: PlayerView? = null

    private var tickerRunnable: Runnable? = null

    private val audioGroupOverrides = mutableListOf<Pair<Tracks.Group, Int>>()
    private val videoTrackOverrides = mutableListOf<Pair<Tracks.Group, Int>>()

    fun createPlatformViewFactory(): PlatformViewFactory =
        object : PlatformViewFactory(StandardMessageCodec.INSTANCE) {
            override fun create(context: Context, viewId: Int, args: Any?): PlatformView {
                val pv = PlayerView(context).apply {
                    useController = false
                    keepScreenOn = true
                    player = this@BoostPlayerController.player
                }
                boundView = pv
                return object : PlatformView {
                    override fun getView(): View = pv
                    override fun dispose() {
                        if (boundView === pv) {
                            pv.player = null
                            boundView = null
                        }
                    }
                }
            }
        }

    fun onPictureInPictureChanged(isInPip: Boolean) {
        inPipMode = isInPip
        publishState()
    }

    override suspend fun play(
        sourceUrl: String,
        title: String,
        headers: Map<String?, String?>,
        allowCellular: Boolean,
        jobId: String?,
    ) {
        SharedModeCoordinator.get(context).switchMode(BoostAppMode.ON_DEVICE_BOOST)
        currentUrl = sourceUrl
        currentTitle = title
        currentAllowCellular = allowCellular
        currentJobId = jobId
        lastErrorCode = null
        currentHeaders = headers.entries
            .mapNotNull { (k, v) -> if (!k.isNullOrBlank() && v != null) k to v else null }
            .toMap()

        mainHandler.post {
            val exo = ensurePlayer()
            boundView?.player = exo
            BoostMediaSessionService.sharedPlayer = exo
            exo.setMediaItem(MediaItem.fromUri(sourceUrl))
            exo.prepare()
            exo.playWhenReady = true
            startSessionService()
            startTicker()
            publishState()
        }
    }

    override fun pause() {
        mainHandler.post {
            player?.playWhenReady = false
            publishState()
        }
    }

    override fun resume() {
        mainHandler.post {
            player?.playWhenReady = true
            publishState()
        }
    }

    override fun seekTo(positionMs: Long) {
        mainHandler.post {
            player?.seekTo(positionMs.coerceAtLeast(0L))
            publishState()
        }
    }

    override fun setQualityTrack(index: Long) {
        mainHandler.post {
            val exo = player ?: return@post
            val idx = index.toInt()
            if (idx <= 0 || idx > videoTrackOverrides.size) {
                exo.trackSelectionParameters = exo.trackSelectionParameters
                    .buildUpon()
                    .clearOverridesOfType(C.TRACK_TYPE_VIDEO)
                    .build()
            } else {
                val (grp, trackIdx) = videoTrackOverrides[idx - 1]
                exo.trackSelectionParameters = exo.trackSelectionParameters
                    .buildUpon()
                    .setOverrideForType(TrackSelectionOverride(grp.mediaTrackGroup, trackIdx))
                    .build()
            }
            publishState()
        }
    }

    override fun setAudioTrack(index: Long) {
        mainHandler.post {
            val exo = player ?: return@post
            val idx = index.toInt()
            if (idx in audioGroupOverrides.indices) {
                val (grp, trackIdx) = audioGroupOverrides[idx]
                exo.trackSelectionParameters = exo.trackSelectionParameters
                    .buildUpon()
                    .setOverrideForType(TrackSelectionOverride(grp.mediaTrackGroup, trackIdx))
                    .build()
            }
            publishState()
        }
    }

    override fun enterPip() {
        mainHandler.post {
            val act = activityProvider() ?: return@post
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                val fmt = player?.videoSize
                val w = (fmt?.width ?: 16).coerceAtLeast(1)
                val h = (fmt?.height ?: 9).coerceAtLeast(1)
                val params = PictureInPictureParams.Builder()
                    .setAspectRatio(Rational(w, h))
                    .build()
                runCatching { act.enterPictureInPictureMode(params) }
            }
        }
    }

    override fun stop() {
        mainHandler.post {
            stopTicker()
            player?.stop()
            player?.release()
            player = null
            BoostMediaSessionService.sharedPlayer = null
            boundView?.player = null
            publishState()
        }
    }

    override fun currentPlayerState(): BoostPlayerState = buildState()

    private fun ensurePlayer(): ExoPlayer {
        player?.let { return it }
        val renderersFactory = DefaultRenderersFactory(context)
            .setExtensionRendererMode(DefaultRenderersFactory.EXTENSION_RENDERER_MODE_PREFER)

        val loadControl = DefaultLoadControl.Builder()
            .setBufferDurationsMs(50_000, 50_000, 1_000, 3_000)
            .setPrioritizeTimeOverSizeThresholds(true)
            .setBackBuffer(15_000, true)
            .build()

        val dsFactory = MultiLinkMediaDataSource.Factory(
            httpPool = httpPool,
            headersProvider = { currentHeaders },
            allowCellularProvider = { currentAllowCellular },
            bufferedMsProvider = {
                val p = player ?: return@Factory 0L
                (p.bufferedPosition - p.currentPosition).coerceAtLeast(0L)
            },
        )

        val extractorsFactory = DefaultExtractorsFactory()
            .setConstantBitrateSeekingEnabled(true)

        val mediaSourceFactory = DefaultMediaSourceFactory(context, extractorsFactory)
            .setDataSourceFactory(dsFactory)

        val exo = ExoPlayer.Builder(context, renderersFactory)
            .setLoadControl(loadControl)
            .setMediaSourceFactory(mediaSourceFactory)
            .build()

        exo.addListener(
            object : Player.Listener {
                override fun onIsPlayingChanged(isPlaying: Boolean) {
                    publishState()
                }

                override fun onPlaybackStateChanged(playbackState: Int) {
                    publishState()
                }

                override fun onTracksChanged(tracks: Tracks) {
                    refreshTracks(tracks)
                    publishState()
                }

                override fun onPlayerError(error: PlaybackException) {
                    lastErrorCode = "BST-005"
                    publishState()
                }
            },
        )
        player = exo
        return exo
    }

    private fun refreshTracks(tracks: Tracks) {
        audioGroupOverrides.clear()
        videoTrackOverrides.clear()
        for (g in tracks.groups) {
            if (g.type == C.TRACK_TYPE_AUDIO) {
                for (i in 0 until g.length) {
                    if (g.isTrackSupported(i)) {
                        audioGroupOverrides += g to i
                    }
                }
            } else if (g.type == C.TRACK_TYPE_VIDEO) {
                for (i in 0 until g.length) {
                    if (g.isTrackSupported(i)) {
                        videoTrackOverrides += g to i
                    }
                }
            }
        }
    }

    private fun buildState(): BoostPlayerState {
        val exo = player
        val audioLabels = audioGroupOverrides.mapIndexed { idx, (g, i) ->
            val f = g.getTrackFormat(i)
            val langName = f.language?.takeIf { it.isNotBlank() && it != "und" }?.let { code ->
                val lower = code.lowercase()
                val mapped = when (lower) {
                    "tel", "te" -> "Telugu"
                    "tam", "ta" -> "Tamil"
                    "hin", "hi" -> "Hindi"
                    "mal", "ml" -> "Malayalam"
                    "kan", "kn" -> "Kannada"
                    "eng", "en" -> "English"
                    else -> runCatching { java.util.Locale.forLanguageTag(code).displayLanguage }
                        .getOrNull()
                        ?.takeIf { it.isNotBlank() && it != code }
                        ?: code.uppercase()
                }
                mapped
            }
            val labelPart = f.label?.takeIf { it.isNotBlank() }
            val titlePart = when {
                langName != null && labelPart != null && !labelPart.contains(langName, ignoreCase = true) ->
                    langName
                langName != null -> langName
                labelPart != null -> labelPart
                else -> "Audio ${idx + 1}"
            }
            val rawCodec = (f.codecs ?: f.sampleMimeType?.substringAfter('/') ?: "").lowercase()
            val codec = when {
                rawCodec.contains("eac3") || rawCodec.contains("ec-3") -> "EAC3"
                rawCodec.contains("ac3") -> "AC3"
                rawCodec.contains("mp4a") || rawCodec.contains("aac") -> "AAC"
                rawCodec.contains("opus") -> "Opus"
                rawCodec.isNotEmpty() -> rawCodec.uppercase()
                else -> ""
            }
            val ch = when {
                f.channelCount == 6 -> "5.1"
                f.channelCount == 2 -> "2.0"
                f.channelCount > 0 -> "${f.channelCount}ch"
                else -> ""
            }
            listOf(titlePart, codec, ch).filter { it.isNotEmpty() }.joinToString(" · ")
        }
        val selectedAudio = audioGroupOverrides.indexOfFirst { (g, i) -> g.isTrackSelected(i) }
            .coerceAtLeast(0)

        val qualityLabels = buildList {
            add("Auto")
            for ((g, i) in videoTrackOverrides) {
                val f = g.getTrackFormat(i)
                val h = f.height
                val codec = f.sampleMimeType?.substringAfter('/')?.uppercase() ?: ""
                val res = if (h > 0) "${h}p" else "Video"
                add(if (codec.isNotEmpty()) "$res · $codec" else res)
            }
        }
        val selectedQuality = videoTrackOverrides.indexOfFirst { (g, i) -> g.isTrackSelected(i) }
            .let { if (it >= 0) it + 1 else 0 }

        val activeLinks = SharedNetworkRuntime.registry.all()
            .filter {
                it.state == "ready" &&
                    it.role != LinkRole.DISABLED &&
                    it.isBudgetOk() &&
                    (it.transport != LinkTransport.CELLULAR || currentAllowCellular)
            }
        val linksLabel = if (activeLinks.isEmpty()) {
            "Offline"
        } else {
            activeLinks.joinToString(" + ") {
                when (it.transport) {
                    LinkTransport.CELLULAR -> if (activeLinks.size >= 2) "5G/4G" else "Mobile"
                    LinkTransport.ETHERNET -> "USB/Eth"
                    LinkTransport.BLUETOOTH -> "BT"
                    else -> "Wi-Fi"
                }
            }
        }

        return BoostPlayerState(
            jobId = currentJobId,
            url = currentUrl,
            title = currentTitle,
            playing = exo?.playWhenReady == true && exo.playbackState != Player.STATE_ENDED,
            buffering = exo?.playbackState == Player.STATE_BUFFERING,
            positionMs = exo?.currentPosition?.coerceAtLeast(0L) ?: 0L,
            durationMs = exo?.duration?.takeIf { it != C.TIME_UNSET } ?: 0L,
            bufferedMs = exo?.let { (it.bufferedPosition - it.currentPosition).coerceAtLeast(0L) } ?: 0L,
            width = exo?.videoSize?.width?.toLong() ?: 0L,
            height = exo?.videoSize?.height?.toLong() ?: 0L,
            inPip = inPipMode,
            audioTracks = audioLabels,
            selectedAudioTrack = selectedAudio.toLong(),
            qualityTracks = qualityLabels,
            selectedQualityTrack = selectedQuality.toLong(),
            activeLinksLabel = linksLabel,
            errorCode = lastErrorCode,
        )
    }

    private fun publishState() {
        val state = buildState()
        stateListeners.forEach { it(state) }
    }

    private fun startTicker() {
        stopTicker()
        val r = object : Runnable {
            override fun run() {
                if (player != null) {
                    publishState()
                    mainHandler.postDelayed(this, 500L)
                }
            }
        }
        tickerRunnable = r
        mainHandler.postDelayed(r, 500L)
    }

    private fun stopTicker() {
        tickerRunnable?.let { mainHandler.removeCallbacks(it) }
        tickerRunnable = null
    }

    private fun startSessionService() {
        runCatching {
            ContextCompat.startForegroundService(
                context,
                Intent(context, BoostMediaSessionService::class.java),
            )
        }
    }
}
