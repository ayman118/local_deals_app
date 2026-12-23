package com.example.local_deals_app

import android.Manifest
import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.Intent
import android.content.pm.PackageManager
import android.os.Build
import android.provider.Settings
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    private val channelId = "deals"

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        val manager = requireNotNull(getSystemService(NotificationManager::class.java))
        if (Build.VERSION.SDK_INT >= 26) {
            manager.createNotificationChannel(NotificationChannel(
                channelId, "Nouvelles offres", NotificationManager.IMPORTANCE_DEFAULT
            ))
        }
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "dealdrop/alerts")
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "settings" -> {
                        if (Build.VERSION.SDK_INT >= 33 &&
                            checkSelfPermission(Manifest.permission.POST_NOTIFICATIONS) != PackageManager.PERMISSION_GRANTED &&
                            !getPreferences(MODE_PRIVATE).getBoolean("asked", false)) {
                            getPreferences(MODE_PRIVATE).edit().putBoolean("asked", true).apply()
                            requestPermissions(arrayOf(Manifest.permission.POST_NOTIFICATIONS), 32)
                        } else if (Build.VERSION.SDK_INT >= 26) {
                            startActivity(Intent(Settings.ACTION_APP_NOTIFICATION_SETTINGS)
                                .putExtra(Settings.EXTRA_APP_PACKAGE, packageName))
                        } else {
                            startActivity(Intent(Settings.ACTION_APPLICATION_DETAILS_SETTINGS,
                                android.net.Uri.parse("package:" + packageName)))
                        }
                    }
                    "notify" -> {
                        if (Build.VERSION.SDK_INT < 33 ||
                            checkSelfPermission(Manifest.permission.POST_NOTIFICATIONS) == PackageManager.PERMISSION_GRANTED) {
                            val builder = if (Build.VERSION.SDK_INT >= 26)
                                Notification.Builder(this, channelId) else Notification.Builder(this)
                            val open = PendingIntent.getActivity(this, 0,
                                Intent(this, MainActivity::class.java), PendingIntent.FLAG_IMMUTABLE)
                            manager.notify(1, builder.setSmallIcon(android.R.drawable.ic_dialog_info)
                                .setContentTitle("DealDrop • Nouvelles offres")
                                .setContentText(call.arguments as String)
                                .setAutoCancel(true).setContentIntent(open).build())
                        }
                    }
                    "clear" -> manager.cancel(1)
                    else -> return@setMethodCallHandler result.notImplemented()
                }
                result.success(null)
            }
    }
}
