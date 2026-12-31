package com.jio.tvplus.jio_tv_plus_flutter

import android.app.Activity
import android.content.Intent
import android.content.pm.PackageManager
import android.net.Uri
import android.os.Build
import android.provider.Settings
import androidx.core.content.FileProvider
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.File
import java.net.URL
import java.security.MessageDigest
import javax.net.ssl.HttpsURLConnection
import kotlin.concurrent.thread

@Suppress("DEPRECATION")
class TvUpdates(private val activity: Activity, engine: FlutterEngine) {
    private val pm = activity.packageManager
    private val app = activity.packageName
    private val current = pm.getPackageInfo(app, PackageManager.GET_SIGNATURES)
    private val apk = File(activity.cacheDir, "updates/app-release.apk")
    private var busy = false

    init {
        MethodChannel(engine.dartExecutor.binaryMessenger, "tv/updates").setMethodCallHandler { call, result ->
            when (call.method) {
                "version" -> result.success(current.versionName)
                "download" -> {
                    val tag = call.argument<String>("tag").orEmpty()
                    val digest = call.argument<String>("digest").orEmpty()
                    if (busy || !Regex("""v?\d+\.\d+\.\d+""").matches(tag)) {
                        result.error("invalid", "Invalid or busy update", null)
                    } else {
                        busy = true
                        thread {
                            val failure = runCatching { download(tag, digest) }.exceptionOrNull()
                            activity.runOnUiThread {
                                busy = false
                                if (failure == null) result.success(null)
                                else result.error("download", "Update download or verification failed", null)
                            }
                        }
                    }
                }
                "install" -> try {
                    if (Build.VERSION.SDK_INT >= 26 && !pm.canRequestPackageInstalls()) {
                        activity.startActivity(Intent(Settings.ACTION_MANAGE_UNKNOWN_APP_SOURCES, Uri.parse("package:$app")))
                        result.success(false)
                    } else {
                        check(apk.exists() && !busy)
                        val uri = FileProvider.getUriForFile(activity, "$app.updates", apk)
                        activity.startActivity(Intent(Intent.ACTION_VIEW)
                            .setDataAndType(uri, "application/vnd.android.package-archive")
                            .addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION))
                        result.success(true)
                    }
                } catch (e: Exception) {
                    result.error("installer", "Installer unavailable. Check device settings.", null)
                }
                else -> result.notImplemented()
            }
        }
    }

    private fun download(tag: String, digest: String) {
        val url = URL("https://github.com/credistkimi/Jio-TV-Android-Tv-App/releases/download/$tag/app-release.apk")
        val connection = url.openConnection() as HttpsURLConnection
        connection.connectTimeout = 12000
        connection.readTimeout = 30000
        val temp = File(apk.parentFile, "pending.apk")
        temp.parentFile?.mkdirs()
        try {
            check(connection.responseCode == 200)
            val hash = MessageDigest.getInstance("SHA-256")
            connection.inputStream.use { input ->
                temp.outputStream().use { output ->
                    val buffer = ByteArray(65536)
                    var size = 0L
                    while (true) {
                        val n = input.read(buffer)
                        if (n < 0) break
                        size += n
                        check(size <= 200L * 1024 * 1024)
                        hash.update(buffer, 0, n)
                        output.write(buffer, 0, n)
                    }
                }
            }
            val actual = hash.digest().joinToString("") { "%02x".format(it) }
            check(digest.isEmpty() || digest == "sha256:$actual")
            val info = checkNotNull(pm.getPackageArchiveInfo(temp.path, PackageManager.GET_SIGNATURES))
            check(info.packageName == app && info.versionCode > current.versionCode)
            check(info.versionName == tag.removePrefix("v"))
            val signatures = checkNotNull(current.signatures)
            check(signatures.isNotEmpty() && signatures.contentEquals(info.signatures))
            check(temp.renameTo(apk))
        } finally {
            connection.disconnect()
            temp.delete()
        }
    }
}
