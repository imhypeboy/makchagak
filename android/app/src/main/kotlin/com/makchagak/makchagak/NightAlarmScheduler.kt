package com.makchagak.makchagak

import android.app.AlarmManager
import android.app.PendingIntent
import android.content.Context
import android.content.Intent
import android.os.Build
import org.json.JSONArray
import org.json.JSONObject

/** Flutter가 계산해 넘긴 하룻밤 계획. 네이티브는 이 값만으로 알림을 그린다. */
data class Night(
    val id: Int,
    val triggerAt: Long,
    val imminentAt: Long,
    val wakeAt: Long,
    val lastTrainAt: Long,
    val vibrateAt: Long,
    val originName: String,
    val destinationName: String,
    val wakeLabel: String,
    val lastTrainLabel: String,
    val exitLabel: String,
    val savingsLabel: String,
    val taxiFareLabel: String,
    val shareText: String,
) {
    /** 막차 종료 알림은 60분 동안만 유지한다. */
    val endAt: Long get() = lastTrainAt + 60 * 60 * 1000L

    /** 해당 시각의 상태(1~4). 알림 구간 밖이면 null. */
    fun stateAt(now: Long): Int? = when {
        now < triggerAt -> null
        now < imminentAt -> STATE_RELAXED
        now < wakeAt -> STATE_IMMINENT
        now < lastTrainAt -> STATE_GOLDEN
        now < endAt -> STATE_MISSED
        else -> null
    }

    /** (알람 코드, 울릴 시각) 목록. */
    fun alarms(): List<Pair<Int, Long>> = buildList {
        add(STATE_RELAXED to triggerAt)
        add(STATE_IMMINENT to imminentAt)
        add(STATE_GOLDEN to wakeAt)
        add(STATE_MISSED to lastTrainAt)
        add(CODE_END to endAt)
        if (vibrateAt > 0) add(CODE_VIBRATE to vibrateAt)
    }

    companion object {
        const val STATE_RELAXED = 1
        const val STATE_IMMINENT = 2
        const val STATE_GOLDEN = 3
        const val STATE_MISSED = 4
        const val CODE_END = 5
        const val CODE_VIBRATE = 6
        val ALL_CODES = listOf(
            STATE_RELAXED, STATE_IMMINENT, STATE_GOLDEN, STATE_MISSED, CODE_END, CODE_VIBRATE,
        )

        fun fromJson(json: JSONObject) = Night(
            id = json.getInt("id"),
            triggerAt = json.getLong("triggerAt"),
            imminentAt = json.getLong("imminentAt"),
            wakeAt = json.getLong("wakeAt"),
            lastTrainAt = json.getLong("lastTrainAt"),
            vibrateAt = json.optLong("vibrateAt", 0),
            originName = json.getString("originName"),
            destinationName = json.getString("destinationName"),
            wakeLabel = json.getString("wakeLabel"),
            lastTrainLabel = json.getString("lastTrainLabel"),
            exitLabel = json.getString("exitLabel"),
            savingsLabel = json.getString("savingsLabel"),
            taxiFareLabel = json.getString("taxiFareLabel"),
            shareText = json.getString("shareText"),
        )
    }
}

/**
 * 주간 정각 스케줄러.
 *
 * 밤마다 상태가 바뀌는 시각(22:30, 마지노선 30분 전, 마지노선, 막차 출발, 종료)에
 * `AlarmManager` 알람을 걸어 [NightAlarmReceiver]를 깨운다.
 */
object NightAlarmScheduler {
    private const val PREFS = "makchagak_native"
    private const val KEY_NIGHTS = "nights"
    private const val KEY_DISMISSED = "dismissed_night"

    const val ACTION_STATE = "com.makchagak.makchagak.action.STATE"
    const val ACTION_DISMISS_TONIGHT = "com.makchagak.makchagak.action.DISMISS_TONIGHT"
    const val ACTION_CLOSE = "com.makchagak.makchagak.action.CLOSE"
    const val EXTRA_NIGHT_ID = "night_id"
    const val EXTRA_CODE = "code"

    private fun prefs(context: Context) =
        context.getSharedPreferences(PREFS, Context.MODE_PRIVATE)

    /** 기존 알람을 지우고 새 계획으로 다시 건다. 빈 목록이면 전부 해제된다. */
    fun sync(context: Context, nights: List<Map<String, Any?>>) {
        cancelAlarms(context, loadNights(context))
        val array = JSONArray()
        nights.forEach { array.put(JSONObject(it)) }
        prefs(context).edit().putString(KEY_NIGHTS, array.toString()).apply()
        rescheduleFromStorage(context)
    }

    /** 재부팅·시각 변경 뒤에 저장된 계획으로 알람을 복구한다. */
    fun rescheduleFromStorage(context: Context) {
        val nights = loadNights(context)
        val now = System.currentTimeMillis()
        for (night in nights) {
            if (isDismissed(context, night.id)) continue
            for ((code, at) in night.alarms()) {
                if (at > now) setAlarm(context, night.id, code, at)
            }
        }
        // 이미 오늘 밤 구간 안이면 지금 상태를 바로 띄운다.
        val active = nights.firstOrNull {
            !isDismissed(context, it.id) && it.stateAt(now) != null
        }
        if (active != null) {
            NightNotifier.showState(context, active, active.stateAt(now)!!)
        } else {
            NightNotifier.cancel(context)
        }
    }

    fun loadNights(context: Context): List<Night> {
        val raw = prefs(context).getString(KEY_NIGHTS, null) ?: return emptyList()
        return try {
            val array = JSONArray(raw)
            (0 until array.length()).map { Night.fromJson(array.getJSONObject(it)) }
        } catch (e: Exception) {
            emptyList()
        }
    }

    fun findNight(context: Context, id: Int): Night? =
        loadNights(context).firstOrNull { it.id == id }

    fun isDismissed(context: Context, nightId: Int): Boolean =
        prefs(context).getInt(KEY_DISMISSED, -1) == nightId

    /** [오늘 끄기]: 해당 밤의 알람과 알림을 모두 끈다. */
    fun dismissNight(context: Context, nightId: Int) {
        prefs(context).edit().putInt(KEY_DISMISSED, nightId).apply()
        findNight(context, nightId)?.let { cancelAlarms(context, listOf(it)) }
        NightNotifier.cancel(context)
    }

    private fun cancelAlarms(context: Context, nights: List<Night>) {
        val alarmManager = context.getSystemService(AlarmManager::class.java) ?: return
        for (night in nights) {
            for (code in Night.ALL_CODES) {
                alarmManager.cancel(alarmIntent(context, night.id, code))
            }
        }
    }

    private fun alarmIntent(context: Context, nightId: Int, code: Int): PendingIntent {
        val intent = Intent(context, NightAlarmReceiver::class.java)
            .setAction(ACTION_STATE)
            .putExtra(EXTRA_NIGHT_ID, nightId)
            .putExtra(EXTRA_CODE, code)
        return PendingIntent.getBroadcast(
            context,
            nightId % 100_000_000 * 10 + code,
            intent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
        )
    }

    private fun setAlarm(context: Context, nightId: Int, code: Int, at: Long) {
        val alarmManager = context.getSystemService(AlarmManager::class.java) ?: return
        val pending = alarmIntent(context, nightId, code)
        val exactAllowed =
            Build.VERSION.SDK_INT < Build.VERSION_CODES.S || alarmManager.canScheduleExactAlarms()
        try {
            if (exactAllowed) {
                alarmManager.setExactAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, at, pending)
            } else {
                // 정확한 알람 권한이 없으면 몇 분 오차가 날 수 있는 일반 알람으로 대체한다.
                alarmManager.setAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, at, pending)
            }
        } catch (e: SecurityException) {
            alarmManager.setAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, at, pending)
        }
    }
}
