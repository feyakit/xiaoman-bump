package com.xiaomanbump.xiaoman_bump

import android.content.Intent
import android.net.Uri
import android.os.Build
import android.provider.Settings
import androidx.core.content.FileProvider
import io.flutter.embedding.android.FlutterFragmentActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.File

class MainActivity : FlutterFragmentActivity() {
    private val updaterChannel = "com.xiaomanbump.xiaoman_bump/updater"

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, updaterChannel)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "soundSettings" -> {
                        try {
                            val intent = if(Build.VERSION.SDK_INT >= 26) {
                                Intent(Settings.ACTION_CHANNEL_NOTIFICATION_SETTINGS)
                                    .putExtra(Settings.EXTRA_APP_PACKAGE,packageName)
                                    .putExtra(Settings.EXTRA_CHANNEL_ID,"dose_v1")
                            } else Intent(Settings.ACTION_APPLICATION_DETAILS_SETTINGS,Uri.parse("package:$packageName"))
                            startActivity(intent)
                            result.success(true)
                        } catch (_: Exception) { result.success(false) }
                    }
                    "pdfPage" -> {
                        val path = call.argument<String>("path") ?: ""
                        val index = call.argument<Int>("index") ?: -1
                        Thread {
                            try {
                                val handle = android.os.ParcelFileDescriptor.open(File(path), android.os.ParcelFileDescriptor.MODE_READ_ONLY)
                                val value: Any = handle.use {
                                    android.graphics.pdf.PdfRenderer(it).use { renderer ->
                                        if(index < 0) renderer.pageCount else renderer.openPage(index).use { page ->
                                            val ratio = 2000.0 / maxOf(page.width,page.height)
                                            val image = android.graphics.Bitmap.createBitmap((page.width*ratio).toInt(),(page.height*ratio).toInt(),android.graphics.Bitmap.Config.ARGB_8888)
                                            try {
                                                image.eraseColor(android.graphics.Color.WHITE)
                                                page.render(image,null,null,android.graphics.pdf.PdfRenderer.Page.RENDER_MODE_FOR_DISPLAY)
                                                java.io.ByteArrayOutputStream().use { out ->
                                                    image.compress(android.graphics.Bitmap.CompressFormat.JPEG,94,out)
                                                    out.toByteArray()
                                                }
                                            } finally { image.recycle() }
                                        }
                                    }
                                }
                                runOnUiThread { result.success(value) }
                            } catch (_: Exception) {runOnUiThread {result.error("PDF","无法读取页面",null)}}
                        }.start()
                    }
                    "getAppVersion" -> {
                        try {
                            val pInfo = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
                                packageManager.getPackageInfo(
                                    packageName,
                                    android.content.pm.PackageManager.PackageInfoFlags.of(0)
                                )
                            } else {
                                @Suppress("DEPRECATION")
                                packageManager.getPackageInfo(packageName, 0)
                            }
                            val versionCode = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.P) {
                                pInfo.longVersionCode
                            } else {
                                @Suppress("DEPRECATION")
                                pInfo.versionCode.toLong()
                            }
                            result.success(
                                mapOf(
                                    "versionName" to (pInfo.versionName ?: "1.0.0"),
                                    "versionCode" to versionCode
                                )
                            )
                        } catch (e: Exception) {
                            result.error("VERSION_ERROR", e.message, null)
                        }
                    }

                    "canInstallApk" -> {
                        val canInstall = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                            packageManager.canRequestPackageInstalls()
                        } else {
                            true
                        }
                        result.success(canInstall)
                    }

                    "openInstallPermissionSettings" -> {
                        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                            val intent = Intent(
                                Settings.ACTION_MANAGE_UNKNOWN_APP_SOURCES,
                                Uri.parse("package:$packageName")
                            ).apply {
                                addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                            }
                            startActivity(intent)
                        }
                        result.success(true)
                    }

                    "installApk" -> {
                        val path = call.argument<String>("path")
                        if (path.isNullOrBlank()) {
                            result.error("INVALID_PATH", "APK path is empty", null)
                            return@setMethodCallHandler
                        }
                        val file = File(path)
                        if (!file.exists()) {
                            result.error("NOT_FOUND", "APK file not found: $path", null)
                            return@setMethodCallHandler
                        }

                        @Suppress("DEPRECATION")
                        val trusted = runCatching {
                            val flag = android.content.pm.PackageManager.GET_SIGNATURES
                            val candidate = packageManager.getPackageArchiveInfo(file.path, flag)
                            val installed = packageManager.getPackageInfo(packageName, flag)
                            candidate != null && candidate.packageName == packageName &&
                                candidate.versionCode > installed.versionCode &&
                                !installed.signatures.isNullOrEmpty() &&
                                candidate.signatures?.toSet() == installed.signatures?.toSet()
                        }.getOrDefault(false)
                        if (!trusted) {
                            result.error("UNTRUSTED_UPDATE", "安装包签名、版本或应用标识不匹配", null)
                            return@setMethodCallHandler
                        }
                        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O &&
                            !packageManager.canRequestPackageInstalls()
                        ) {
                            val permIntent = Intent(
                                Settings.ACTION_MANAGE_UNKNOWN_APP_SOURCES,
                                Uri.parse("package:$packageName")
                            ).apply {
                                addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                            }
                            startActivity(permIntent)
                            result.success("need_permission")
                            return@setMethodCallHandler
                        }

                        try {
                            val uri = FileProvider.getUriForFile(
                                this,
                                "$packageName.fileprovider",
                                file
                            )
                            val intent = Intent(Intent.ACTION_VIEW).apply {
                                setDataAndType(uri, "application/vnd.android.package-archive")
                                addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                                addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
                            }
                            startActivity(intent)
                            result.success("ok")
                        } catch (e: Exception) {
                            result.error("INSTALL_ERROR", e.message, null)
                        }
                    }

                    "dialPhone" -> {
                        val phone = call.argument<String>("phone")?.trim() ?: ""
                        if (phone.isEmpty()) {
                            result.error("INVALID_PHONE", "Phone number is empty", null)
                            return@setMethodCallHandler
                        }
                        try {
                            val intent = Intent(
                                Intent.ACTION_DIAL,
                                Uri.parse("tel:${Uri.encode(phone)}")
                            ).apply {
                                addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                            }
                            startActivity(intent)
                            result.success(true)
                        } catch (e: Exception) {
                            result.error("DIAL_ERROR", e.message, null)
                        }
                    }

                    else -> result.notImplemented()
                }
            }
    }
}
