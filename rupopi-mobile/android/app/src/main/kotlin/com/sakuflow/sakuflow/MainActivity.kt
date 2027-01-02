package com.sakuflow.sakuflow

import android.content.ClipData
import android.content.Intent
import android.content.pm.PackageManager
import android.net.Uri
import android.os.Build
import androidx.core.content.FileProvider
import io.flutter.embedding.android.FlutterFragmentActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.File

// FlutterFragmentActivity dibutuhkan local_auth untuk menampilkan dialog sidik jari.
class MainActivity : FlutterFragmentActivity() {
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "rupopi/privacy")
            .setMethodCallHandler { call, result ->
                if (call.method != "hideInRecents") {
                    result.notImplemented()
                } else if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
                    // Saldo tidak ikut terlihat di layar aplikasi terbaru.
                    setRecentsScreenshotEnabled(call.arguments != true)
                    result.success(true)
                } else {
                    result.success(false)
                }
            }

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "rupopi/social_share")
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "canShareToInstagramStory" -> {
                        val probe = Intent("com.instagram.share.ADD_TO_STORY").apply {
                            setPackage("com.instagram.android")
                            type = "image/png"
                        }
                        result.success(canResolve(probe))
                    }
                    "shareToInstagramStory" -> {
                        val stickerPath = call.argument<String>("stickerPath")
                        val backgroundPath = call.argument<String>("backgroundPath")
                        val topColor = call.argument<String>("topColor")
                        val bottomColor = call.argument<String>("bottomColor")
                        result.success(
                            launchInstagramStory(
                                stickerPath = stickerPath,
                                backgroundPath = backgroundPath,
                                topColor = topColor,
                                bottomColor = bottomColor,
                            ),
                        )
                    }
                    "shareToWhatsApp" -> {
                        val imagePath = call.argument<String>("imagePath")
                        val caption = call.argument<String>("caption")
                        result.success(launchWhatsApp(imagePath = imagePath, caption = caption))
                    }
                    else -> result.notImplemented()
                }
            }

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "rupopi/notification_capture")
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "getStatus" -> {
                        result.success(
                            mapOf(
                                "permissionGranted" to RupopiNotificationCaptureService.isPermissionGranted(this),
                                "enabled" to RupopiNotificationCaptureService.isEnabled(this),
                                "allowlist" to RupopiNotificationCaptureService.getAllowlist(this),
                                "queueJson" to RupopiNotificationCaptureService.readQueueJson(this),
                            ),
                        )
                    }
                    "openAccessSettings" -> {
                        result.success(RupopiNotificationCaptureService.openAccessSettings(this))
                    }
                    "setEnabled" -> {
                        val enabled = call.argument<Boolean>("enabled") ?: false
                        RupopiNotificationCaptureService.setEnabled(this, enabled)
                        result.success(true)
                    }
                    "setAllowlist" -> {
                        val packages = call.argument<List<String>>("packages") ?: emptyList()
                        RupopiNotificationCaptureService.setAllowlist(this, packages)
                        result.success(true)
                    }
                    "removeQueueItem" -> {
                        val id = call.argument<String>("id").orEmpty()
                        if (id.isNotEmpty()) {
                            RupopiNotificationCaptureService.removeQueueItem(this, id)
                        }
                        result.success(true)
                    }
                    "clearQueue" -> {
                        RupopiNotificationCaptureService.clearQueue(this)
                        result.success(true)
                    }
                    else -> result.notImplemented()
                }
            }
    }

    private fun contentUriFor(path: String): Uri? {
        val file = File(path)
        if (!file.exists()) return null
        return FileProvider.getUriForFile(this, "$packageName.rupopi.shareprovider", file)
    }

    private fun canResolve(intent: Intent): Boolean {
        val pm = packageManager
        val resolved = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
            pm.resolveActivity(intent, PackageManager.ResolveInfoFlags.of(0))
        } else {
            @Suppress("DEPRECATION")
            pm.resolveActivity(intent, 0)
        }
        return resolved != null
    }

    /**
     * Mengirim kartu progres langsung ke Instagram Stories sebagai stiker
     * interaktif (bebas sudut hitam, bisa dicubit/geser/putar seperti Spotify)
     * di atas latar penuh 9:16 atau gradien dua warna.
     */
    private fun launchInstagramStory(
        stickerPath: String?,
        backgroundPath: String?,
        topColor: String?,
        bottomColor: String?,
    ): Boolean {
        val stickerUri = stickerPath?.let { contentUriFor(it) }
        val backgroundUri = backgroundPath?.let { contentUriFor(it) }
        if (stickerUri == null && backgroundUri == null) return false

        val intent = Intent("com.instagram.share.ADD_TO_STORY").apply {
            setPackage("com.instagram.android")
            putExtra("source_application", packageName)
            addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)

            when {
                backgroundUri != null && stickerUri != null -> {
                    setDataAndType(backgroundUri, "image/png")
                    putExtra("interactive_asset_uri", stickerUri)
                    clipData = ClipData.newRawUri("rupopi_story", stickerUri)
                }
                stickerUri != null -> {
                    type = "image/png"
                    putExtra("interactive_asset_uri", stickerUri)
                    if (!topColor.isNullOrBlank()) putExtra("top_background_color", topColor)
                    if (!bottomColor.isNullOrBlank()) putExtra("bottom_background_color", bottomColor)
                    clipData = ClipData.newRawUri("rupopi_story", stickerUri)
                }
                backgroundUri != null -> {
                    setDataAndType(backgroundUri, "image/png")
                    clipData = ClipData.newRawUri("rupopi_story", backgroundUri)
                }
            }
        }

        if (!canResolve(intent)) return false

        if (backgroundUri != null) {
            grantUriPermission(
                "com.instagram.android",
                backgroundUri,
                Intent.FLAG_GRANT_READ_URI_PERMISSION,
            )
        }
        if (stickerUri != null) {
            grantUriPermission(
                "com.instagram.android",
                stickerUri,
                Intent.FLAG_GRANT_READ_URI_PERMISSION,
            )
        }

        return try {
            startActivity(intent)
            true
        } catch (_: Exception) {
            false
        }
    }

    private fun launchWhatsApp(imagePath: String?, caption: String?): Boolean {
        val uri = imagePath?.let { contentUriFor(it) } ?: return false
        for (pkg in listOf("com.whatsapp", "com.whatsapp.w4b")) {
            val intent = Intent(Intent.ACTION_SEND).apply {
                type = "image/png"
                setPackage(pkg)
                putExtra(Intent.EXTRA_STREAM, uri)
                if (!caption.isNullOrBlank()) putExtra(Intent.EXTRA_TEXT, caption)
                addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
                clipData = ClipData.newRawUri("rupopi_share", uri)
            }
            if (!canResolve(intent)) continue
            grantUriPermission(pkg, uri, Intent.FLAG_GRANT_READ_URI_PERMISSION)
            return try {
                startActivity(intent)
                true
            } catch (_: Exception) {
                false
            }
        }
        return false
    }
}
