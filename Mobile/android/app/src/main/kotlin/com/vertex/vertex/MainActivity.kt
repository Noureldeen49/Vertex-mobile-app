package com.vertex.vertex

import android.app.Activity
import android.content.Intent
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.ByteArrayOutputStream
import java.io.IOException

class MainActivity : FlutterActivity() {
    private var pendingPhoto: MethodChannel.Result? = null
    private val photoRequest = 101
    private val maxPhotoBytes = 8 * 1024 * 1024

    override fun configureFlutterEngine(engine: FlutterEngine) {
        super.configureFlutterEngine(engine)
        val prefs = getSharedPreferences("vertex_prefs", MODE_PRIVATE)
        MethodChannel(engine.dartExecutor.binaryMessenger, "vertex/preferences").setMethodCallHandler { call, result ->
            when (call.method) {
                "getThemeMode" -> result.success(prefs.getString("theme_mode", null))
                "setThemeMode" -> {
                    val mode = call.argument<String>("mode")
                    if (mode == "dark" || mode == "light") {
                        prefs.edit().putString("theme_mode", mode).apply()
                        result.success(null)
                    } else {
                        result.error("invalid", "Unsupported theme mode.", null)
                    }
                }
                else -> result.notImplemented()
            }
        }
        MethodChannel(engine.dartExecutor.binaryMessenger, "vertex/photos").setMethodCallHandler { call, result ->
            when {
                call.method != "pickPhoto" -> result.notImplemented()
                pendingPhoto != null -> result.error("busy", "The photo chooser is already open.", null)
                else -> {
                    val intent = Intent(Intent.ACTION_OPEN_DOCUMENT).apply {
                        addCategory(Intent.CATEGORY_OPENABLE)
                        type = "image/*"
                        putExtra(Intent.EXTRA_MIME_TYPES, arrayOf("image/jpeg", "image/png", "image/webp"))
                    }
                    pendingPhoto = result
                    try {
                        startActivityForResult(intent, photoRequest)
                    } catch (error: android.content.ActivityNotFoundException) {
                        pendingPhoto = null
                        result.error("picker", "Could not open the photo chooser.", null)
                    }
                }
            }
        }
    }

    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        super.onActivityResult(requestCode, resultCode, data)
        if (requestCode != photoRequest) return
        val result = pendingPhoto ?: return
        val photo = data?.data
        if (resultCode != Activity.RESULT_OK || photo == null) {
            pendingPhoto = null
            result.success(null)
            return
        }
        Thread {
            try {
                val bytes = contentResolver.openInputStream(photo)?.use { stream ->
                    val output = ByteArrayOutputStream()
                    val buffer = ByteArray(8192)
                    var count = stream.read(buffer)
                    while (count > 0) {
                        if (output.size() + count > maxPhotoBytes) throw IOException("Choose a photo smaller than 8 MB.")
                        output.write(buffer, 0, count)
                        count = stream.read(buffer)
                    }
                    output.toByteArray()
                } ?: throw IOException("Could not read the selected photo.")
                runOnUiThread {
                    pendingPhoto = null
                    result.success(bytes)
                }
            } catch (error: Exception) {
                val detail = if (error is IOException) error.message else null
                runOnUiThread {
                    pendingPhoto = null
                    result.error("photo", detail ?: "Could not read the selected photo.", null)
                }
            }
        }.start()
    }
}
