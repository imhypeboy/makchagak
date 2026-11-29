package com.makchagak.app

import android.app.AlarmManager
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent

/** 알람·알림 버튼·재부팅 브로드캐스트를 받아 잠금화면 알림 상태를 바꾼다. */
class NightAlarmReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        when (intent.action) {
            NightAlarmScheduler.ACTION_STATE -> onStateAlarm(context, intent)
            NightAlarmScheduler.ACTION_DISMISS_TONIGHT ->
                NightAlarmScheduler.dismissNight(
                    context,
                    intent.getIntExtra(NightAlarmScheduler.EXTRA_NIGHT_ID, -1),
                )
            NightAlarmScheduler.ACTION_CLOSE -> NightNotifier.cancel(context)
            Intent.ACTION_BOOT_COMPLETED,
            Intent.ACTION_MY_PACKAGE_REPLACED,
            Intent.ACTION_TIME_CHANGED,
            Intent.ACTION_TIMEZONE_CHANGED,
            // 설정에서 정확한 알람을 켜면 일반 알람으로 걸어 둔 것을 다시 건다.
            AlarmManager.ACTION_SCHEDULE_EXACT_ALARM_PERMISSION_STATE_CHANGED,
            -> NightAlarmScheduler.rescheduleFromStorage(context)
        }
    }

    private fun onStateAlarm(context: Context, intent: Intent) {
        val nightId = intent.getIntExtra(NightAlarmScheduler.EXTRA_NIGHT_ID, -1)
        val night = NightAlarmScheduler.findNight(context, nightId) ?: return
        if (NightAlarmScheduler.isDismissed(context, nightId)) return
        when (val code = intent.getIntExtra(NightAlarmScheduler.EXTRA_CODE, 0)) {
            Night.CODE_END -> NightNotifier.cancel(context)
            Night.CODE_VIBRATE -> NightNotifier.showVibrateAlert(context, night)
            else -> NightNotifier.showState(context, night, code)
        }
    }
}
