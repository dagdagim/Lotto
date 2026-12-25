package com.natilotto.nati_lotto

import android.content.ActivityNotFoundException
import android.content.Intent
import android.net.Uri
import android.os.Build
import android.provider.Settings
import androidx.core.content.FileProvider
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.File

class MainActivity : FlutterActivity() {
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, UPDATER_CHANNEL)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    // Where the app keeps a downloaded update (cleared with the cache).
                    "updateDir" -> {
                        val dir = File(cacheDir, UPDATE_DIR).apply { mkdirs() }
                        result.success(dir.absolutePath)
                    }
                    // Android 8+ asks once per app before it may install APKs.
                    "canInstall" -> result.success(
                        Build.VERSION.SDK_INT < Build.VERSION_CODES.O ||
                            packageManager.canRequestPackageInstalls(),
                    )
                    "openInstallSettings" -> {
                        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                            startSafely(
                                Intent(
                                    Settings.ACTION_MANAGE_UNKNOWN_APP_SOURCES,
                                    Uri.parse("package:$packageName"),
                                ),
                            )
                        }
                        result.success(null)
                    }
                    // Hands the downloaded APK to Android's package installer.
                    "install" -> {
                        val path = call.argument<String>("path")
                        val file = path?.let(::File)
                        val updateDir = File(cacheDir, UPDATE_DIR).canonicalFile
                        if (file == null || !file.isFile || file.canonicalFile.parentFile != updateDir) {
                            result.error("NO_FILE", "The update file is missing.", null)
                            return@setMethodCallHandler
                        }
                        val uri = FileProvider.getUriForFile(this, "$packageName.updates", file)
                        val intent = Intent(Intent.ACTION_VIEW)
                            .setDataAndType(uri, APK_MIME)
                            .addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
                            .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                        result.success(startSafely(intent))
                    }
                    else -> result.notImplemented()
                }
            }
    }

    private fun startSafely(intent: Intent): Boolean = try {
        startActivity(intent)
        true
    } catch (_: ActivityNotFoundException) {
        false
    }

    private companion object {
        const val UPDATER_CHANNEL = "geezbid/updater"
        const val UPDATE_DIR = "updates"
        const val APK_MIME = "application/vnd.android.package-archive"
    }
}

/** Shares only the downloaded update with the system installer. */
class UpdateFileProvider : FileProvider()
