package dev.playground.true_size_print

import android.Manifest
import android.app.NotificationManager
import android.content.Intent
import android.content.pm.PackageManager
import android.net.Uri
import android.os.Build
import android.os.Bundle
import android.os.Handler
import android.os.Looper
import android.provider.OpenableColumns
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.File
import kotlin.concurrent.thread

/**
 * Receives files from other apps and hands them to Dart over
 * [CHANNEL] (see lib/src/incoming_files.dart):
 *
 *  - ACTION_SEND: "Share" an image or PDF to True Size Print.
 *  - ACTION_VIEW: "Open with" True Size Print.
 *  - [ACTION_OPEN_PRINTED]: a document printed to the True Size Print
 *    virtual printer ([TrueSizePrintService]).
 */
class MainActivity : FlutterActivity() {
    companion object {
        const val CHANNEL = "true_size_print/incoming"
        const val ACTION_OPEN_PRINTED = "dev.playground.true_size_print.OPEN_PRINTED"
        const val EXTRA_PATH = "path"
        const val EXTRA_NAME = "name"
        private const val PREFS = "true_size_print_native"
        private const val KEY_ASKED_NOTIFICATIONS = "askedNotifications"
    }

    private var channel: MethodChannel? = null
    private var dartReady = false
    private val pending = mutableListOf<Pair<String, Map<String, String>>>()
    private val main = Handler(Looper.getMainLooper())

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        channel = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, CHANNEL).apply {
            setMethodCallHandler { call, result ->
                when (call.method) {
                    "ready" -> {
                        dartReady = true
                        pending.forEach { (method, args) -> invokeMethod(method, args) }
                        pending.clear()
                        result.success(null)
                    }
                    else -> result.notImplemented()
                }
            }
        }
    }

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        // A recreated activity (e.g. after rotation) already handled its intent,
        // and so did one reopened from Recents.
        val fromRecents = intent.flags and Intent.FLAG_ACTIVITY_LAUNCHED_FROM_HISTORY != 0
        if (savedInstanceState == null && !fromRecents) handleIntent(intent)
        askForNotificationsOnce()
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        setIntent(intent)
        handleIntent(intent)
    }

    private fun handleIntent(intent: Intent?) {
        intent ?: return
        when (intent.action) {
            ACTION_OPEN_PRINTED -> {
                getSystemService(NotificationManager::class.java)
                    ?.cancel(TrueSizePrintService.NOTIFICATION_ID)
                val path = intent.getStringExtra(EXTRA_PATH) ?: return
                deliver(intent.getStringExtra(EXTRA_NAME) ?: File(path).name, path)
            }
            Intent.ACTION_SEND -> {
                val uri = intent.streamExtra() ?: return
                importUri(uri, intent.type)
            }
            Intent.ACTION_VIEW -> {
                val uri = intent.data ?: return
                importUri(uri, intent.type)
            }
        }
    }

    @Suppress("DEPRECATION")
    private fun Intent.streamExtra(): Uri? =
        if (Build.VERSION.SDK_INT >= 33) {
            getParcelableExtra(Intent.EXTRA_STREAM, Uri::class.java)
        } else {
            getParcelableExtra(Intent.EXTRA_STREAM) as? Uri
        }

    /** Copies a content:// or file:// URI into the cache, then delivers it. */
    private fun importUri(uri: Uri, mimeType: String?) {
        val name = displayName(uri, mimeType)
        thread(name = "import-shared-file") {
            try {
                val dir = File(cacheDir, "incoming").apply { mkdirs() }
                val target = File.createTempFile("shared", "-" + safeFileName(name), dir)
                contentResolver.openInputStream(uri).use { input ->
                    requireNotNull(input) { "no data" }
                    target.outputStream().use { input.copyTo(it) }
                }
                main.post { deliver(name, target.path) }
            } catch (e: Exception) {
                main.post { deliverError("Could not open \"$name\": ${e.message}") }
            }
        }
    }

    private fun displayName(uri: Uri, mimeType: String?): String {
        var name: String? = null
        try {
            contentResolver.query(uri, arrayOf(OpenableColumns.DISPLAY_NAME), null, null, null)
                ?.use { c -> if (c.moveToFirst()) name = c.getString(0) }
        } catch (_: Exception) {
            // Some providers don't support queries; fall back below.
        }
        name = name ?: uri.lastPathSegment?.substringAfterLast('/')
        if (name.isNullOrBlank()) {
            name = if (mimeType == "application/pdf") "Shared document.pdf" else "Shared image"
        }
        return name!!
    }

    private fun safeFileName(name: String) = name.replace(Regex("[^A-Za-z0-9._-]"), "_").takeLast(64)

    private fun deliver(name: String, path: String) =
        send("open", mapOf("name" to name, "path" to path))

    private fun deliverError(message: String) = send("error", mapOf("message" to message))

    private fun send(method: String, args: Map<String, String>) {
        if (dartReady) channel?.invokeMethod(method, args) else pending.add(method to args)
    }

    /**
     * The virtual printer opens the app through a notification when Android
     * won't let it start the app directly, and from Android 13 notifications
     * need permission. Ask once, the first time the app runs.
     */
    private fun askForNotificationsOnce() {
        if (Build.VERSION.SDK_INT < 33) return
        val prefs = getSharedPreferences(PREFS, MODE_PRIVATE)
        if (prefs.getBoolean(KEY_ASKED_NOTIFICATIONS, false)) return
        prefs.edit().putBoolean(KEY_ASKED_NOTIFICATIONS, true).apply()
        if (checkSelfPermission(Manifest.permission.POST_NOTIFICATIONS) != PackageManager.PERMISSION_GRANTED) {
            requestPermissions(arrayOf(Manifest.permission.POST_NOTIFICATIONS), 1)
        }
    }
}
