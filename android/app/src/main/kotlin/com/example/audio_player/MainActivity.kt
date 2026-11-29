package com.example.audio_player

import com.ryanheise.audioservice.AudioServiceActivity
import io.flutter.embedding.engine.FlutterEngine

class MainActivity : AudioServiceActivity() {
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        // Le moteur est mis en cache par audio_service et survit à l'activité :
        // cette méthode est rappelée à chaque recréation de l'activité.
        if (!flutterEngine.plugins.has(EqualizerPlugin::class.java)) {
            flutterEngine.plugins.add(EqualizerPlugin())
        }
    }
}
