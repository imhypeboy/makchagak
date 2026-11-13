package com.makchagak.makchagak

import android.Manifest
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.net.Uri
import android.os.Build
import androidx.core.app.NotificationCompat
import androidx.core.app.NotificationManagerCompat
import androidx.core.content.ContextCompat

/**
 * 잠금화면 실시간 알림(F-06 상태 머신).
 *
 * 초 단위 카운트다운은 `setUsesChronometer` + `setChronometerCountDown`으로
 * OS가 직접 그리므로 Flutter 엔진을 깨우지 않는다.
 */
object NightNotifier {
    private const val CHANNEL_COUNTDOWN = "makcha_countdown"
    private const val CHANNEL_URGENT = "makcha_urgent"
    private const val NOTIFICATION_ID = 2230
    private const val VIBRATE_NOTIFICATION_ID = 2231
    private const val CORAL = 0xFFFF6B4A.toInt()
    private val VIBRATION = longArrayOf(0, 600, 200, 600, 200, 900)

    fun cancel(context: Context) {
        NotificationManagerCompat.from(context).cancel(NOTIFICATION_ID)
    }

    fun showState(context: Context, night: Night, state: Int) {
        if (!canNotify(context)) return
        ensureChannels(context)
        val urgent = state != Night.STATE_RELAXED
        val builder = NotificationCompat.Builder(
            context,
            if (urgent) CHANNEL_URGENT else CHANNEL_COUNTDOWN,
        )
            .setSmallIcon(R.drawable.ic_stat_makcha)
            .setColor(CORAL)
            .setCategory(NotificationCompat.CATEGORY_ALARM)
            .setVisibility(NotificationCompat.VISIBILITY_PUBLIC)
            .setPriority(
                if (urgent) NotificationCompat.PRIORITY_HIGH else NotificationCompat.PRIORITY_LOW,
            )
            .setContentIntent(openApp(context, null))

        when (state) {
            Night.STATE_RELAXED -> builder
                .setContentTitle(
                    "[${night.originName}→${night.destinationName}] " +
                        "기상 마지노선 ${night.wakeLabel} (막차 ${night.lastTrainLabel})",
                )
                .setContentText("일어날 시각까지 남은 시간")
                .countdownTo(night.wakeAt)
                .setOngoing(true)
                .addAction(
                    0,
                    "📍 현위치로 갱신",
                    openApp(context, MainActivity.ACTION_REFRESH_LOCATION),
                )
                .addAction(
                    0,
                    "오늘 끄기",
                    broadcast(context, NightAlarmScheduler.ACTION_DISMISS_TONIGHT, night.id),
                )

            Night.STATE_IMMINENT -> builder
                .setContentTitle("🚨 지금 자리에서 일어나세요! ${night.wakeLabel}까지")
                .setContentText("막차 ${night.lastTrainLabel} · 절약 ${night.savingsLabel}")
                .countdownTo(night.wakeAt)
                .setOngoing(true)
                .addAction(0, "카톡으로 먼저 간다고 알리기", shareChooser(context, night))
                .addAction(0, "출구 확인", openApp(context, MainActivity.ACTION_SHOW_EXIT))

            Night.STATE_GOLDEN -> builder
                .setContentTitle("🏃 ${night.exitLabel}로 빠르게 이동하세요!")
                .setContentText("열차 출발 ${night.lastTrainLabel}")
                .countdownTo(night.lastTrainAt)
                .setOngoing(true)
                .addAction(0, "출구 방향 보기", exitDirections(context, night))

            Night.STATE_MISSED -> builder
                .setContentTitle("막차 운행 종료 · 지금 택시비 ${night.taxiFareLabel}")
                .setContentText("심야버스 환승 대안 보기")
                .setContentIntent(openApp(context, MainActivity.ACTION_PLAN_B))
                .setAutoCancel(true)
                .setTimeoutAfter((night.endAt - System.currentTimeMillis()).coerceAtLeast(1000L))
                .addAction(
                    0,
                    "심야 귀가 플랜 B 열기",
                    openApp(context, MainActivity.ACTION_PLAN_B),
                )
                .addAction(
                    0,
                    "알림 닫기",
                    broadcast(context, NightAlarmScheduler.ACTION_CLOSE, night.id),
                )

            else -> return
        }
        NotificationManagerCompat.from(context).notify(NOTIFICATION_ID, builder.build())
    }

    /** 일어날 시각 10분 전 진동 알림. */
    fun showVibrateAlert(context: Context, night: Night) {
        if (!canNotify(context)) return
        ensureChannels(context)
        val notification = NotificationCompat.Builder(context, CHANNEL_URGENT)
            .setSmallIcon(R.drawable.ic_stat_makcha)
            .setColor(CORAL)
            .setContentTitle("⏰ 10분 뒤 자리에서 일어나야 해요")
            .setContentText(
                "${night.wakeLabel}까지 일어나면 ${night.lastTrainLabel} 막차를 탈 수 있어요",
            )
            .setCategory(NotificationCompat.CATEGORY_ALARM)
            .setVisibility(NotificationCompat.VISIBILITY_PUBLIC)
            .setPriority(NotificationCompat.PRIORITY_HIGH)
            .setVibrate(VIBRATION)
            .setAutoCancel(true)
            .setTimeoutAfter(10 * 60 * 1000L)
            .setContentIntent(openApp(context, null))
            .build()
        NotificationManagerCompat.from(context).notify(VIBRATE_NOTIFICATION_ID, notification)
    }

    private fun NotificationCompat.Builder.countdownTo(target: Long) = this
        .setWhen(target)
        .setShowWhen(true)
        .setUsesChronometer(true)
        .setChronometerCountDown(true)

    private fun canNotify(context: Context): Boolean {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU &&
            ContextCompat.checkSelfPermission(
                context,
                Manifest.permission.POST_NOTIFICATIONS,
            ) != PackageManager.PERMISSION_GRANTED
        ) {
            return false
        }
        return NotificationManagerCompat.from(context).areNotificationsEnabled()
    }

    private fun ensureChannels(context: Context) {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.O) return
        val manager = context.getSystemService(NotificationManager::class.java) ?: return
        manager.createNotificationChannel(
            NotificationChannel(
                CHANNEL_COUNTDOWN,
                "막차 카운트다운",
                NotificationManager.IMPORTANCE_LOW,
            ).apply {
                description = "22:30부터 잠금화면에 일어날 시각까지 남은 시간을 보여줍니다"
                lockscreenVisibility = NotificationCompat.VISIBILITY_PUBLIC
            },
        )
        manager.createNotificationChannel(
            NotificationChannel(
                CHANNEL_URGENT,
                "기상 임박 알림",
                NotificationManager.IMPORTANCE_HIGH,
            ).apply {
                description = "일어날 시각이 가까워지면 진동과 함께 알립니다"
                lockscreenVisibility = NotificationCompat.VISIBILITY_PUBLIC
                enableVibration(true)
                vibrationPattern = VIBRATION
            },
        )
    }

    private fun openApp(context: Context, action: String?): PendingIntent {
        val intent = Intent(context, MainActivity::class.java)
            .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_SINGLE_TOP)
        if (action != null) intent.putExtra(MainActivity.EXTRA_ACTION, action)
        return PendingIntent.getActivity(
            context,
            action?.hashCode() ?: 0,
            intent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
        )
    }

    private fun broadcast(context: Context, action: String, nightId: Int): PendingIntent {
        val intent = Intent(context, NightAlarmReceiver::class.java)
            .setAction(action)
            .putExtra(NightAlarmScheduler.EXTRA_NIGHT_ID, nightId)
        return PendingIntent.getBroadcast(
            context,
            action.hashCode(),
            intent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
        )
    }

    /** 기본 공유 시트로 귀가 선언 메시지를 바로 보낸다. */
    private fun shareChooser(context: Context, night: Night): PendingIntent {
        val send = Intent(Intent.ACTION_SEND)
            .setType("text/plain")
            .putExtra(Intent.EXTRA_TEXT, night.shareText)
        val chooser = Intent.createChooser(send, null).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
        return PendingIntent.getActivity(
            context,
            night.id,
            chooser,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
        )
    }

    /** 지도 앱이 있으면 출구를 바로 검색하고, 없으면 앱을 연다. */
    private fun exitDirections(context: Context, night: Night): PendingIntent {
        val map = Intent(
            Intent.ACTION_VIEW,
            Uri.parse("geo:0,0?q=" + Uri.encode(night.exitLabel)),
        ).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
        if (map.resolveActivity(context.packageManager) == null) {
            return openApp(context, MainActivity.ACTION_SHOW_EXIT)
        }
        return PendingIntent.getActivity(
            context,
            night.id + 1,
            map,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
        )
    }
}
