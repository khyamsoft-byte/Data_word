package ir.datadate.word_voice

import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.File
import java.io.FileOutputStream
import kotlin.concurrent.thread

class MainActivity : FlutterActivity() {
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        // Copies the bundled TinyASR model assets (gzip content stored with a
        // ".modelgz" extension so aapt does not decompress/strip them) to a
        // file path chosen by Dart, where it is hash-checked and gunzipped.
        MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            "ir.datadate.word_voice/bundled_model",
        ).setMethodCallHandler { call, result ->
            if (call.method != "copyAsset") {
                result.notImplemented()
                return@setMethodCallHandler
            }
            val assetPath = call.argument<String>("assetPath")
            val destPath = call.argument<String>("destPath")
            if (assetPath.isNullOrEmpty() || destPath.isNullOrEmpty() ||
                !assetPath.startsWith("models/")
            ) {
                result.error("bad_args", "assetPath/destPath missing or invalid", null)
                return@setMethodCallHandler
            }
            // ~36MB copy: keep it off the platform thread, answer on it.
            thread(name = "bundled-model-copy") {
                try {
                    val dest = File(destPath)
                    dest.parentFile?.mkdirs()
                    assets.open(assetPath).use { input ->
                        FileOutputStream(dest).use { output ->
                            input.copyTo(output, bufferSize = 256 * 1024)
                        }
                    }
                    runOnUiThread { result.success(true) }
                } catch (e: Exception) {
                    runOnUiThread {
                        result.error("copy_failed", e.message, null)
                    }
                }
            }
        }
    }
}
