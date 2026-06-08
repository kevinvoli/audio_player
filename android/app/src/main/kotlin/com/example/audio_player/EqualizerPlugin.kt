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

    override fun onAttachedToEngine(binding: FlutterPlugin.FlutterPluginBinding) {
        channel = MethodChannel(binding.binaryMessenger, "com.example.audio_player/equalizer")
        channel.setMethodCallHandler(this)
    }

    override fun onDetachedFromEngine(binding: FlutterPlugin.FlutterPluginBinding) {
        channel.setMethodCallHandler(null)
        equalizer?.release()
        equalizer = null
    }

    override fun onMethodCall(call: MethodCall, result: Result) {
        when (call.method) {
            "init" -> {
                val sessionId = call.argument<Int>("sessionId") ?: 0
                try {
                    equalizer?.release()
                    equalizer = Equalizer(0, sessionId)
                    equalizer!!.enabled = true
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
                result.success(null)
            }
            else -> result.notImplemented()
        }
    }
}
