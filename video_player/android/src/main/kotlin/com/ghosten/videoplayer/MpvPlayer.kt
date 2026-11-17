package com.ghosten.videoplayer

import android.content.Context
import android.graphics.Matrix
import android.view.View
import androidx.media3.common.Player
import io.flutter.plugin.common.MethodChannel


class MpvPlayer(
    context: Context,
    configuration: HashMap<String, Any?>,
    preferredSubtitleLanguage: String?,
    preferredAudioLanguage: String?,
    backgroundColor: Int?,
    subtitleStyle: List<Int>?,
) : GhostenPlayer {
    private val mConfiguration: MpvConfiguration = configuration.toConfiguration()
    override val player: Player
        field: MpvBasePlayer = MpvBasePlayer(
            context,
            mConfiguration.version,
            mConfiguration.hwdec,
            preferredSubtitleLanguage,
            preferredAudioLanguage,
            backgroundColor
        )
    override val playlist: Array<Video>
        get() = arrayOf()
    override val playerView: View
        get() = player.surfaceView

    override val networkSpeed: Long
        get() = player.mNetworkSpeed

    override fun updateSource(video: Video) {
        player.setMediaItem(video.toMediaItem(), video.startPosition)
    }

    override fun setSource(video: Video?) {
        if (video != null) {
            player.setMediaItem(video.toMediaItem(), video.startPosition)
        } else {
            player.clearMediaItems()
        }
    }

    override fun setTransform(matrix: ArrayList<Double>) {
        player.surfaceView.animationMatrix = Matrix().apply {
            setValues(matrix.map { it.toFloat() }.toFloatArray())
        }
    }

    override fun setAspectRatio(aspectRatio: Float?) {
        MPVLib.setPropertyString("video-aspect-override", aspectRatio?.toString() ?: "-1")
    }

    override fun setResizeMode(mode: Int) {
    }

    override fun setTrack(trackType: String?, trackId: String?) {
        val property = when (trackType) {
            "video" -> "vid"
            "audio" -> "aid"
            "sub" -> "sid"
            else -> return
        }
        if (trackId == null) {
            MPVLib.setPropertyString(property, "no")
        } else {
            MPVLib.setPropertyString(property, trackId)
        }
    }

    override fun getVideoThumbnail(result: MethodChannel.Result, timeMs: Long) {
    }

    override fun setPlayerConfiguration(value: HashMap<String, Any?>) {
    }

    override fun setSubtitleStyle(style: List<Int>) {
    }

    private data class MpvConfiguration(
        val version: String,
        val hwdec: Boolean,
    )

    private fun Map<String, Any?>.toConfiguration(): MpvConfiguration =
        MpvConfiguration(
            this["version"] as String? ?: "",
            this["hwdec"] as Boolean? ?: true,
        )
}
