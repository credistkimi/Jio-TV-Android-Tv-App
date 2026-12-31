package com.jio.tvplus.jio_tv_plus_flutter

import android.content.Context
import androidx.media3.common.*
import androidx.media3.common.text.CueGroup
import androidx.media3.datasource.DefaultHttpDataSource
import androidx.media3.exoplayer.ExoPlayer
import androidx.media3.exoplayer.source.DefaultMediaSourceFactory
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import io.flutter.view.TextureRegistry.SurfaceProducer
import java.util.Locale

@androidx.annotation.OptIn(androidx.media3.common.util.UnstableApi::class)
class TvPlayback(private val context: Context, private val engine: FlutterEngine) {
    private val bridge = MethodChannel(engine.dartExecutor.binaryMessenger, "tv/media")
    private val sessions = mutableMapOf<Long, Session>()

    init {
        bridge.setMethodCallHandler { call, result ->
            try {
                val id = call.argument<Number>("id")?.toLong()
                val session = sessions[id]
                if (call.method == "create") {
                    val http = DefaultHttpDataSource.Factory()
                        .setDefaultRequestProperties(call.argument<Map<String,String>>("headers") ?: emptyMap())
                    val player = ExoPlayer.Builder(context)
                        .setMediaSourceFactory(DefaultMediaSourceFactory(http)).build()
                    val item = Session(player, engine.renderer.createSurfaceProducer())
                    sessions[item.surface.id()] = item
                    player.setMediaItem(MediaItem.fromUri(call.argument<String>("url")!!))
                    result.success(item.surface.id())
                } else if (call.method == "reset") {
                    release()
                    result.success(null)
                } else if (session == null) {
                    result.success(null)
                } else {
                    val player = session.player
                    val value = call.argument<Number>("value")
                    val output: Any? = when (call.method) {
                        "position" -> player.currentPosition
                        "tracks" -> session.tracks(call.argument<String>("kind")!!)
                        else -> {
                            when (call.method) {
                                "prepare" -> player.prepare()
                                "play" -> player.play()
                                "pause" -> player.pause()
                                "volume" -> player.volume = value!!.toFloat()
                                "speed" -> player.setPlaybackSpeed(value!!.toFloat())
                                "seek" -> player.seekTo(value!!.toLong())
                                "repeat" -> player.repeatMode = if (value!!.toInt() == 1) Player.REPEAT_MODE_ONE else Player.REPEAT_MODE_OFF
                                "select" -> session.select(call.argument<String>("kind")!!,call.argument<String>("track")!!)
                                "dispose" -> sessions.remove(id)?.close()
                            }
                            null
                        }
                    }
                    result.success(output)
                }
            } catch (e: Exception) {
                result.error("media", e.javaClass.simpleName, null)
            }
        }
    }

    fun release() {
        sessions.values.forEach { it.close() }
        sessions.clear()
    }

    private inner class Session(val player: ExoPlayer, val surface: SurfaceProducer) : Player.Listener, SurfaceProducer.Callback {
        private var ready = false
        private var lastRecovery = -60000L

        init {
            surface.setSize(1280,720)
            surface.setCallback(this)
            player.setVideoSurface(surface.surface)
            player.addListener(this)
            select("Subtitles", "off")
        }
        override fun onSurfaceCleanup() = player.clearVideoSurface()
        override fun onSurfaceAvailable() = player.setVideoSurface(surface.surface)
        fun close() {
            player.removeListener(this)
            surface.setCallback(null)
            player.release()
            surface.release()
        }
        private fun emit(event:String, value:Any? = null) {
            bridge.invokeMethod(event, mapOf("id" to surface.id(), "value" to value))
        }
        override fun onVideoSizeChanged(videoSize:VideoSize) {
            if (videoSize.width > 0 && videoSize.height > 0) surface.setSize(videoSize.width,videoSize.height)
        }
        override fun onCues(cueGroup:CueGroup) {
            emit("caption",cueGroup.cues.mapNotNull { it.text }.joinToString("\n"))
        }
        override fun onPlaybackStateChanged(state:Int) {
            when (state) {
                Player.STATE_BUFFERING -> emit("buffering")
                Player.STATE_READY -> {
                    if (!ready) {
                        ready = true
                        val size = player.videoSize
                        emit("ready",listOf(if (player.duration > 0) player.duration else 86400000L,
                            size.width.takeIf { it > 0 } ?: 1280, size.height.takeIf { it > 0 } ?: 720))
                    }
                    emit("buffered")
                }
                Player.STATE_ENDED -> emit("ended")
            }
        }
        override fun onPlayerError(error:PlaybackException) {
            val now = android.os.SystemClock.elapsedRealtime()
            if (error.errorCode == PlaybackException.ERROR_CODE_BEHIND_LIVE_WINDOW && now-lastRecovery > 30000) {
                lastRecovery = now
                player.seekToDefaultPosition()
                player.prepare()
            } else emit("error",error.errorCodeName)
        }

        private fun type(kind:String) = when(kind) {
            "Quality" -> C.TRACK_TYPE_VIDEO
            "Audio" -> C.TRACK_TYPE_AUDIO
            else -> C.TRACK_TYPE_TEXT
        }

        fun tracks(kind:String):List<Map<String,Any>> {
            val items = mutableListOf<Map<String,Any>>()
            val params = player.trackSelectionParameters
            val type = type(kind)
            val disabled = params.disabledTrackTypes.contains(type)
            if (type == C.TRACK_TYPE_VIDEO) items.add(mapOf("id" to "auto","label" to "Auto", "selected" to (params.maxVideoHeight == Int.MAX_VALUE)))
            if (type == C.TRACK_TYPE_TEXT) items.add(mapOf("id" to "off","label" to "Off","selected" to disabled))
            player.currentTracks.groups.forEachIndexed { g, group ->
                if (group.type == type) for (i in 0 until group.length) {
                    if (!group.isTrackSupported(i)) continue
                    val fmt = group.getTrackFormat(i)
                    if (type == C.TRACK_TYPE_VIDEO) {
                        if (fmt.height > 0) items.add(mapOf("id" to fmt.height.toString(),"label" to "${fmt.height}p","selected" to (params.maxVideoHeight == fmt.height)))
                    } else {
                        val name = fmt.label ?: fmt.language?.let { Locale.forLanguageTag(it).getDisplayLanguage(Locale.ENGLISH) } ?: "$kind ${items.size+1}"
                        items.add(mapOf("id" to "$g:$i","label" to name,"selected" to (!disabled && group.isTrackSelected(i))))
                    }
                }
            }
            return items.distinctBy { it["id"] }
        }

        fun select(kind:String,track:String) {
            val type = type(kind)
            val b = player.trackSelectionParameters.buildUpon().clearOverridesOfType(type)
                .setTrackTypeDisabled(type, track == "off")
            if (type == C.TRACK_TYPE_VIDEO) b.setMaxVideoSize(Int.MAX_VALUE, track.toIntOrNull() ?: Int.MAX_VALUE)
            else if (track != "off") {
                val (g,i) = track.split(":").map { it.toInt() }
                val group = player.currentTracks.groups[g]
                require(group.type == type && group.isTrackSupported(i))
                b.setOverrideForType(TrackSelectionOverride(group.mediaTrackGroup,i))
            }
            player.trackSelectionParameters = b.build()
        }
    }
}
