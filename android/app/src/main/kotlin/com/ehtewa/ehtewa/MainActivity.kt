package com.ehtewa.ehtewa

import android.app.NotificationChannel
import android.app.NotificationManager
import android.os.Build
import android.os.Bundle
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            val channel = NotificationChannel(
                "ehtewa_content",
                "محتوى جديد",
                NotificationManager.IMPORTANCE_HIGH
            )
            channel.description = "إشعار لما ينزل فيديو جديد"
            val chatChannel = NotificationChannel(
                "ehtewa_chat",
                "رسائل الشات",
                NotificationManager.IMPORTANCE_HIGH
            )
            chatChannel.description = "إشعار لما توصلك رسالة"
            val manager = getSystemService(NotificationManager::class.java)
            manager.createNotificationChannel(channel)
            manager.createNotificationChannel(chatChannel)
        }
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, MediaPlugin.CHANNEL)
            .setMethodCallHandler(MediaPlugin(applicationContext))
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, InstallerPlugin.CHANNEL)
            .setMethodCallHandler(InstallerPlugin(this))
    }
}
