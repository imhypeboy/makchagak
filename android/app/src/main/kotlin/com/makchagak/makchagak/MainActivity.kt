package com.makchagak.makchagak

import android.Manifest
import android.content.Intent
import android.content.pm.PackageManager
import android.os.Build
import android.os.Bundle
import androidx.core.app.ActivityCompat
import androidx.core.content.ContextCompat
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

/**
 * Flutter ↔ Android 브릿지.
 *
 * Flutter는 계산한 밤 계획을 넘기기만 하고, 정각 알람과 잠금화면 카운트다운은
 * [NightAlarmScheduler]·[NightNotifier]가 Flutter 엔진 없이 처리한다.
 */
class MainActivity : FlutterActivity() {
    private var channel: MethodChannel? = null
    private var pendingAction: String? = null

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        pendingAction = intent?.getStringExtra(EXTRA_ACTION)
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        channel = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, CHANNEL).also {
            it.setMethodCallHandler { call, result ->
                when (call.method) {
                    "syncSchedule" -> {
                        val nights = call.argument<List<Map<String, Any?>>>("nights") ?: emptyList()
                        NightAlarmScheduler.sync(applicationContext, nights)
                        result.success(null)
                    }
                    "ensureNotificationPermission" -> result.success(ensureNotificationPermission())
                    "takeLaunchAction" -> {
                        result.success(pendingAction)
                        pendingAction = null
                    }
                    else -> result.notImplemented()
                }
            }
        }
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        setIntent(intent)
        intent.getStringExtra(EXTRA_ACTION)?.let { channel?.invokeMethod("onAction", it) }
    }

    /** Android 13+에서 알림 권한이 없으면 요청한다. 현재 허용 여부를 돌려준다. */
    private fun ensureNotificationPermission(): Boolean {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.TIRAMISU) return true
        val granted = ContextCompat.checkSelfPermission(
            this,
            Manifest.permission.POST_NOTIFICATIONS,
        ) == PackageManager.PERMISSION_GRANTED
        if (!granted) {
            ActivityCompat.requestPermissions(
                this,
                arrayOf(Manifest.permission.POST_NOTIFICATIONS),
                REQUEST_NOTIFICATIONS,
            )
        }
        return granted
    }

    companion object {
        const val CHANNEL = "com.makchagak/native"
        const val EXTRA_ACTION = "makchagak_action"
        const val ACTION_REFRESH_LOCATION = "refresh_location"
        const val ACTION_PLAN_B = "plan_b"
        const val ACTION_SHOW_EXIT = "show_exit"
        private const val REQUEST_NOTIFICATIONS = 1001
    }
}
