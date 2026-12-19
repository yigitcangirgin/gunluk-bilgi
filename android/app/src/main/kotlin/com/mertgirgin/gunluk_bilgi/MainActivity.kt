package com.mertgirgin.gunluk_bilgi

import android.content.Context
import android.media.AudioManager
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        // Oyun sesleri medya kanalından çalar ve zil sessizdeyken de duyulur;
        // uygulama zil modunu sorup sessiz/titreşimde ses çalmaz.
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "gunluk_bilgi/ses")
            .setMethodCallHandler { call, result ->
                if (call.method == "sessizMi") {
                    val ses = getSystemService(Context.AUDIO_SERVICE) as AudioManager
                    result.success(ses.ringerMode != AudioManager.RINGER_MODE_NORMAL)
                } else {
                    result.notImplemented()
                }
            }
    }
}
