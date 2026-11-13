package com.makchagak.makchagak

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
