package com.example.audio_player

import android.media.audiofx.Equalizer
import io.flutter.embedding.engine.plugins.FlutterPlugin
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import io.flutter.plugin.common.MethodChannel.MethodCallHandler
import io.flutter.plugin.common.MethodChannel.Result

class EqualizerPlugin : FlutterPlugin, MethodCallHandler {
    private lateinit var channel: MethodChannel
    private var equalizer: Equalizer? = null
    private var sessionId: Int = 0

    override fun onAttachedToEngine(binding: FlutterPlugin.FlutterPluginBinding) {
        channel = MethodChannel(binding.binaryMessenger, "com.example.audio_player/equalizer")
        channel.setMethodCallHandler(this)
    }

    override fun onDetachedFromEngine(binding: FlutterPlugin.FlutterPluginBinding) {
        channel.setMethodCallHandler(null)
        equalizer?.release()
        equalizer = null
        sessionId = 0
    }

    override fun onMethodCall(call: MethodCall, result: Result) {
        when (call.method) {
            "init" -> {
                val newSessionId = call.argument<Int>("sessionId") ?: 0
                if (equalizer != null && sessionId == newSessionId) {
                    result.success(null)
                    return
                }
                try {
                    equalizer?.release()
                    equalizer = null
                    sessionId = 0
                    equalizer = Equalizer(0, newSessionId)
                    sessionId = newSessionId
                    result.success(null)
                } catch (e: Exception) {
                    result.error("INIT_FAILED", e.message, null)
                }
            }
            "getBands" -> {
                val eq = equalizer
                if (eq == null) { result.error("NOT_INIT", "Not initialized", null); return }
                val numBands = eq.numberOfBands.toInt()
                val levelRange = eq.bandLevelRange
                val bands = (0 until numBands).map { i ->
                    mapOf(
                        "index"     to i,
                        "centerFreq" to eq.getCenterFreq(i.toShort()).toInt(),
                        "level"     to eq.getBandLevel(i.toShort()).toInt(),
                        "minLevel"  to levelRange[0].toInt(),
                        "maxLevel"  to levelRange[1].toInt()
                    )
                }
                result.success(bands)
            }
            "getEnabled" -> {
                val eq = equalizer
                if (eq == null) { result.error("NOT_INIT", "Not initialized", null); return }
                result.success(eq.enabled)
            }
            "getBandLevels" -> {
                val eq = equalizer
                if (eq == null) { result.error("NOT_INIT", "Not initialized", null); return }
                val levels = (0 until eq.numberOfBands.toInt()).map { i ->
                    eq.getBandLevel(i.toShort()).toInt()
                }
                result.success(levels)
            }
            "setBandLevel" -> {
                val eq = equalizer
                if (eq == null) { result.error("NOT_INIT", "Not initialized", null); return }
                val band  = (call.argument<Int>("band")  ?: 0).toShort()
                val level = (call.argument<Int>("level") ?: 0).toShort()
                eq.setBandLevel(band, level)
                result.success(null)
            }
            "setEnabled" -> {
                val enabled = call.argument<Boolean>("enabled") ?: true
                equalizer?.enabled = enabled
                result.success(null)
            }
            "getPresets" -> {
                val eq = equalizer
                if (eq == null) { result.error("NOT_INIT", "Not initialized", null); return }
                val presets = (0 until eq.numberOfPresets).map { i ->
                    mapOf("index" to i, "name" to eq.getPresetName(i.toShort()))
                }
                result.success(presets)
            }
            "usePreset" -> {
                val eq = equalizer
                if (eq == null) { result.error("NOT_INIT", "Not initialized", null); return }
                val preset = (call.argument<Int>("preset") ?: 0).toShort()
                eq.usePreset(preset)
                result.success(null)
            }
            "release" -> {
                equalizer?.release()
                equalizer = null
                sessionId = 0
                result.success(null)
            }
            else -> result.notImplemented()
        }
    }
}
