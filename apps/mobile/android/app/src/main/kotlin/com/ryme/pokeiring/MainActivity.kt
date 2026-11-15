package com.ryme.pokeiring

import android.Manifest
import android.app.AlarmManager
import android.app.PendingIntent
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.net.Uri
import android.os.Build
import android.provider.Settings
import androidx.core.content.FileProvider
import androidx.core.content.pm.PackageInfoCompat
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.File

class MainActivity : FlutterActivity() {
    private val deviceChannelName = "com.ryme.pokeiring/device"
    private val notificationPermissionRequestCode = 9001
    private var pendingNotificationPermissionResult: MethodChannel.Result? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, deviceChannelName)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "getAndroidSdkInt" -> {
                        result.success(Build.VERSION.SDK_INT)
                    }

                    "getSupportedAbis" -> {
                        result.success(Build.SUPPORTED_ABIS.toList())
                    }

                    "getDeviceInfo" -> {
                        val packageInfo = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
                            packageManager.getPackageInfo(
                                packageName,
                                PackageManager.PackageInfoFlags.of(0)
                            )
                        } else {
                            @Suppress("DEPRECATION")
                            packageManager.getPackageInfo(packageName, 0)
                        }
                        val canInstall = Build.VERSION.SDK_INT < Build.VERSION_CODES.O ||
                            packageManager.canRequestPackageInstalls()
                        result.success(
                            mapOf(
                                "sdkInt" to Build.VERSION.SDK_INT,
                                "release" to (Build.VERSION.RELEASE ?: ""),
                                "model" to (Build.MODEL ?: ""),
                                "manufacturer" to (Build.MANUFACTURER ?: ""),
                                "supportedAbis" to Build.SUPPORTED_ABIS.toList(),
                                "appVersionName" to (packageInfo.versionName ?: ""),
                                "appVersionCode" to PackageInfoCompat.getLongVersionCode(packageInfo),
                                "canInstallPackages" to canInstall
                            )
                        )
                    }

                    "canRequestPackageInstalls" -> {
                        val canInstall = Build.VERSION.SDK_INT < Build.VERSION_CODES.O ||
                            packageManager.canRequestPackageInstalls()
                        result.success(canInstall)
                    }

                    "getApkCacheDir" -> {
                        val dir = File(cacheDir, "apks")
                        if (!dir.exists()) {
                            dir.mkdirs()
                        }
                        result.success(dir.absolutePath)
                    }

                    "installApk" -> {
                        val filePath = call.argument<String>("filePath")
                        if (filePath.isNullOrBlank()) {
                            result.success("error")
                            return@setMethodCallHandler
                        }
                        val apkFile = File(filePath)
                        if (!apkFile.exists()) {
                            result.success("error")
                            return@setMethodCallHandler
                        }
                        try {
                            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O &&
                                !packageManager.canRequestPackageInstalls()
                            ) {
                                val settingsIntent = Intent(
                                    Settings.ACTION_MANAGE_UNKNOWN_APP_SOURCES,
                                    Uri.parse("package:$packageName")
                                ).apply {
                                    addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                                }
                                startActivity(settingsIntent)
                                result.success("permission_required")
                                return@setMethodCallHandler
                            }

                            val contentUri = FileProvider.getUriForFile(
                                this,
                                "$packageName.fileprovider",
                                apkFile
                            )
                            val installIntent = Intent(Intent.ACTION_VIEW).apply {
                                setDataAndType(
                                    contentUri,
                                    "application/vnd.android.package-archive"
                                )
                                addFlags(
                                    Intent.FLAG_GRANT_READ_URI_PERMISSION or
                                        Intent.FLAG_ACTIVITY_NEW_TASK
                                )
                            }
                            startActivity(installIntent)
                            result.success("launched")
                        } catch (_: Exception) {
                            result.success("error")
                        }
                    }

                    "openUrl" -> {
                        val url = call.argument<String>("url")
                        if (!url.isNullOrBlank()) {
                            try {
                                val intent = Intent(Intent.ACTION_VIEW, Uri.parse(url)).apply {
                                    addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                                }
                                startActivity(intent)
                                result.success(true)
                            } catch (_: Exception) {
                                result.success(false)
                            }
                        } else {
                            result.success(false)
                        }
                    }

                    "hasNotificationPermission" -> {
                        result.success(hasPostNotificationsPermission())
                    }

                    "requestNotificationPermission" -> {
                        if (hasPostNotificationsPermission()) {
                            result.success(true)
                            return@setMethodCallHandler
                        }
                        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
                            pendingNotificationPermissionResult?.success(false)
                            pendingNotificationPermissionResult = result
                            requestPermissions(
                                arrayOf(Manifest.permission.POST_NOTIFICATIONS),
                                notificationPermissionRequestCode
                            )
                        } else {
                            result.success(true)
                        }
                    }

                    "scheduleInactivityNotification" -> {
                        val delayMs = (call.argument<Number>("delayMs")?.toLong() ?: 120_000L)
                            .coerceAtLeast(1_000L)
                        val title = call.argument<String>("title")
                            ?.takeIf { it.isNotBlank() }
                            ?: InactivityNotificationReceiver.DEFAULT_TITLE
                        val body = call.argument<String>("body")
                            ?.takeIf { it.isNotBlank() }
                            ?: InactivityNotificationReceiver.DEFAULT_BODY

                        val alarmManager =
                            getSystemService(Context.ALARM_SERVICE) as? AlarmManager
                        if (alarmManager == null) {
                            result.success(false)
                            return@setMethodCallHandler
                        }

                        try {
                            val alarmIntent = Intent(
                                this,
                                InactivityNotificationReceiver::class.java
                            ).apply {
                                putExtra(InactivityNotificationReceiver.EXTRA_TITLE, title)
                                putExtra(InactivityNotificationReceiver.EXTRA_BODY, body)
                            }
                            val pendingIntent = PendingIntent.getBroadcast(
                                this,
                                InactivityNotificationReceiver.REQUEST_CODE,
                                alarmIntent,
                                PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
                            )
                            alarmManager.cancel(pendingIntent)

                            val triggerAtMillis = System.currentTimeMillis() + delayMs
                            val canScheduleExact =
                                Build.VERSION.SDK_INT < Build.VERSION_CODES.S ||
                                    alarmManager.canScheduleExactAlarms()
                            if (canScheduleExact) {
                                try {
                                    alarmManager.setExactAndAllowWhileIdle(
                                        AlarmManager.RTC_WAKEUP,
                                        triggerAtMillis,
                                        pendingIntent
                                    )
                                } catch (_: SecurityException) {
                                    alarmManager.setAndAllowWhileIdle(
                                        AlarmManager.RTC_WAKEUP,
                                        triggerAtMillis,
                                        pendingIntent
                                    )
                                }
                            } else {
                                alarmManager.setAndAllowWhileIdle(
                                    AlarmManager.RTC_WAKEUP,
                                    triggerAtMillis,
                                    pendingIntent
                                )
                            }
                            result.success(true)
                        } catch (_: Exception) {
                            result.success(false)
                        }
                    }

                    "cancelInactivityNotification" -> {
                        try {
                            val alarmManager =
                                getSystemService(Context.ALARM_SERVICE) as? AlarmManager
                            val alarmIntent = Intent(
                                this,
                                InactivityNotificationReceiver::class.java
                            )
                            val existingPendingIntent = PendingIntent.getBroadcast(
                                this,
                                InactivityNotificationReceiver.REQUEST_CODE,
                                alarmIntent,
                                PendingIntent.FLAG_NO_CREATE or PendingIntent.FLAG_IMMUTABLE
                            )
                            if (existingPendingIntent != null) {
                                alarmManager?.cancel(existingPendingIntent)
                                existingPendingIntent.cancel()
                            }
                            result.success(true)
                        } catch (_: Exception) {
                            result.success(false)
                        }
                    }

                    else -> result.notImplemented()
                }
            }
    }

    private fun hasPostNotificationsPermission(): Boolean {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.TIRAMISU) {
            return true
        }
        return checkSelfPermission(Manifest.permission.POST_NOTIFICATIONS) ==
            PackageManager.PERMISSION_GRANTED
    }

    override fun onRequestPermissionsResult(
        requestCode: Int,
        permissions: Array<out String>,
        grantResults: IntArray
    ) {
        super.onRequestPermissionsResult(requestCode, permissions, grantResults)
        if (requestCode == notificationPermissionRequestCode) {
            val granted = grantResults.isNotEmpty() &&
                grantResults[0] == PackageManager.PERMISSION_GRANTED
            pendingNotificationPermissionResult?.success(granted)
            pendingNotificationPermissionResult = null
        }
    }
}
