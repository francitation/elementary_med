package cl.medicinaelemental.medicina_elemental

import android.app.AlarmManager
import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.os.Build

internal object PomodoroNotifications {
    private const val channelId = "study_pomodoro"
    private const val notificationId = 7127

    fun show(context: Context, isBreak: Boolean) {
        val manager = context.getSystemService(NotificationManager::class.java)
        if (Build.VERSION.SDK_INT >= 26) {
            manager.createNotificationChannel(
                NotificationChannel(
                    channelId,
                    "Temporizador Pomodoro",
                    NotificationManager.IMPORTANCE_HIGH,
                ).apply {
                    description = "Avisos al completar bloques de estudio y descanso"
                    setShowBadge(false)
                },
            )
        }
        val intent = Intent(context, MainActivity::class.java).apply {
            addFlags(Intent.FLAG_ACTIVITY_SINGLE_TOP or Intent.FLAG_ACTIVITY_CLEAR_TOP)
            putExtra("open_pomodoro", true)
        }
        val pending = PendingIntent.getActivity(
            context,
            notificationId,
            intent,
            PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT,
        )
        @Suppress("DEPRECATION")
        val builder = if (Build.VERSION.SDK_INT >= 26) Notification.Builder(context, channelId)
            else Notification.Builder(context)
        builder
            .setSmallIcon(R.drawable.ic_notification_elementary)
            .setContentTitle(if (isBreak) "Descanso terminado" else "25 minutos completados")
            .setContentText(
                if (isBreak) "Cuando quieras, puedes iniciar otro bloque de estudio."
                else "Tu bloque de estudio terminó. Tómate un descanso de 5 o 10 minutos.",
            )
            .setContentIntent(pending)
            .setAutoCancel(true)
            .setCategory(Notification.CATEGORY_REMINDER)
            .setPriority(Notification.PRIORITY_HIGH)
        try {
            manager.notify(notificationId, builder.build())
        } catch (_: SecurityException) {
            // La app puede seguir mostrando el aviso cuando vuelva al primer plano.
        }
    }
}

class PomodoroAlarmReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        val prefs = context.getSharedPreferences("pomodoro_timer_native", Context.MODE_PRIVATE)
        val scheduledAt = prefs.getLong("end_at", 0L)
        val incomingAt = intent.getLongExtra("end_at", 0L)
        if (scheduledAt == 0L || scheduledAt != incomingAt) return
        val isBreak = prefs.getBoolean("is_break", false)
        prefs.edit().remove("end_at").apply()
        PomodoroNotifications.show(context, isBreak)
    }
}
