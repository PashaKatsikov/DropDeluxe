package com.dropdelux.dropdeluxgame

import android.app.Activity
import android.content.Intent
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

// ─────────────────────────────────────────────────────────────
//  MainActivity — WebView file-upload bridge for Drop Deluxe
// ─────────────────────────────────────────────────────────────
// The partner site's <input type="file"> hops through this
// channel and receives back a list of content:// URIs. No
// file_picker plugin (its 10.x line is Kotlin-only and clashes
// with Flutter's built-in KGP).
//
// The channel name here MUST match `_uploadBridge` in
// lib/panel/canvas_page.dart.

class MainActivity : FlutterActivity() {
    private val bridgeChannel = "dd_canvas/file_pick"
    private val chooserRequestCode = 0x4D01
    private var pendingCallback: MethodChannel.Result? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, bridgeChannel)
            .setMethodCallHandler { call, result ->
                if (call.method == "pick") {
                    val multiple = call.argument<Boolean>("multiple") ?: false
                    val mimes = call.argument<List<String>>("mimeTypes") ?: emptyList()
                    launchPicker(multiple, mimes, result)
                } else {
                    result.notImplemented()
                }
            }
    }

    private fun launchPicker(
        multiple: Boolean,
        mimes: List<String>,
        result: MethodChannel.Result,
    ) {
        // Resolve any abandoned request before starting a new one so
        // a stale callback never leaks into the WebView.
        pendingCallback?.success(emptyList<String>())
        pendingCallback = result

        val valid = mimes.filter { it.contains("/") }
        val intent = Intent(Intent.ACTION_GET_CONTENT).apply {
            addCategory(Intent.CATEGORY_OPENABLE)
            putExtra(Intent.EXTRA_ALLOW_MULTIPLE, multiple)
            when {
                valid.isEmpty() -> type = "*/*"
                valid.size == 1 -> type = valid[0]
                else -> {
                    type = "*/*"
                    putExtra(Intent.EXTRA_MIME_TYPES, valid.toTypedArray())
                }
            }
        }

        try {
            startActivityForResult(Intent.createChooser(intent, null), chooserRequestCode)
        } catch (e: Exception) {
            pendingCallback = null
            result.success(emptyList<String>())
        }
    }

    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        super.onActivityResult(requestCode, resultCode, data)
        if (requestCode != chooserRequestCode) return

        val callback = pendingCallback
        pendingCallback = null
        if (callback == null) return

        if (resultCode != Activity.RESULT_OK || data == null) {
            callback.success(emptyList<String>())
            return
        }

        val uris = ArrayList<String>()
        val clip = data.clipData
        if (clip != null) {
            for (i in 0 until clip.itemCount) {
                uris.add(clip.getItemAt(i).uri.toString())
            }
        } else {
            data.data?.let { uris.add(it.toString()) }
        }
        callback.success(uris)
    }
}
