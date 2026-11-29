package com.makchagak.app

import android.Manifest
import android.app.AlarmManager
import android.content.ActivityNotFoundException
import android.content.Intent
import android.content.pm.PackageManager
import android.os.Build
import android.os.Bundle
import android.net.Uri
import android.provider.Settings
import androidx.core.app.ActivityCompat
import androidx.core.app.NotificationManagerCompat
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
    private var returningFromAlarmSettings = false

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
                    "openExactAlarmSettings" -> result.success(openExactAlarmSettings())
                    "canScheduleExactAlarms" -> result.success(canScheduleExactAlarms())
                    "areNotificationsEnabled" -> result.success(
                        NotificationManagerCompat.from(this).areNotificationsEnabled(),
                    )
                    "openNotificationSettings" -> result.success(openNotificationSettings())
                    "takeLaunchAction" -> {
                        result.success(pendingAction)
                        pendingAction = null
                    }
                    else -> result.notImplemented()
                }
            }
        }
    }

    override fun onResume() {
        super.onResume()
        if (returningFromAlarmSettings) {
            returningFromAlarmSettings = false
            NightAlarmScheduler.rescheduleFromStorage(applicationContext)
        }
    }

    private fun openNotificationSettings(): Boolean = try {
        // 앱 알림 설정 화면은 Android 8부터 있다. 그 전에는 앱 정보 화면을 연다.
        val settings = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            Intent(Settings.ACTION_APP_NOTIFICATION_SETTINGS)
                .putExtra(Settings.EXTRA_APP_PACKAGE, packageName)
        } else {
            Intent(
                Settings.ACTION_APPLICATION_DETAILS_SETTINGS,
                Uri.fromParts("package", packageName, null),
            )
        }
        startActivity(settings)
        true
    } catch (_: ActivityNotFoundException) {
        false
    }

    /** Android 12 미만은 권한 없이도 정확한 알람을 걸 수 있다. */
    private fun canScheduleExactAlarms(): Boolean =
        Build.VERSION.SDK_INT < Build.VERSION_CODES.S ||
            getSystemService(AlarmManager::class.java)?.canScheduleExactAlarms() != false

    private fun openExactAlarmSettings(): Boolean {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.S) return false
        val alarms = getSystemService(AlarmManager::class.java) ?: return false
        if (alarms.canScheduleExactAlarms()) return false
        return try {
            val settings = Intent(
                Settings.ACTION_REQUEST_SCHEDULE_EXACT_ALARM,
                Uri.fromParts("package", packageName, null),
            )
            startActivity(settings)
            returningFromAlarmSettings = true
            true
        } catch (_: ActivityNotFoundException) {
            false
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
