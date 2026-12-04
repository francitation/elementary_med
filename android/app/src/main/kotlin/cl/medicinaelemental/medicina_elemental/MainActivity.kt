package cl.medicinaelemental.medicina_elemental

import android.app.Activity
import android.Manifest
import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.app.AlarmManager
import android.content.Intent
import android.content.ClipData
import android.content.pm.PackageManager
import android.net.Uri
import android.media.AudioAttributes
import android.media.AudioManager
import android.media.MediaPlayer
import android.media.SoundPool
import android.os.Build
import android.provider.Settings
import androidx.core.content.FileProvider
import java.io.File
import java.io.OutputStreamWriter
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    private var practiceCheer: MediaPlayer? = null
    private var masteryChime: MediaPlayer? = null

    private fun stopPracticeAudio() {
        practiceCheer?.release()
        practiceCheer = null
        masteryChime?.release()
        masteryChime = null
    }

    override fun onPause() {
        stopPracticeAudio()
        super.onPause()
    }

    // Short interface sounds: SoundPool keeps them decoded so a tap plays without latency.
    private val uiSounds by lazy {
        SoundPool.Builder().setMaxStreams(3).setAudioAttributes(
            AudioAttributes.Builder()
                .setUsage(AudioAttributes.USAGE_ASSISTANCE_SONIFICATION)
                .setContentType(AudioAttributes.CONTENT_TYPE_SONIFICATION)
                .build()
        ).build()
    }
    private val uiSoundIds = mutableMapOf<String, Int>()

    override fun onDestroy() {
        if (uiSoundIds.isNotEmpty()) uiSounds.release()
        super.onDestroy()
    }

    private val channelName = "elementary/learning_reports"
    private val createDocumentRequest = 7124
    private var pendingContent: String? = null
    private var pendingResult: MethodChannel.Result? = null
    private val reportAlerts = "clinical_learning_reports"
    private val alertPermission = 7125
    private val pomodoroPermission = 7126
    private val pomodoroAlarmRequest = 7127
    private val pomodoroChannel = "elementary/pomodoro"
    private val reportIntent = "open_learning_reports"
    private var alertChannel: MethodChannel? = null
    private var pendingPermission: MethodChannel.Result? = null
    private var pendingPomodoroPermission: MethodChannel.Result? = null
    private val alertPreference by lazy { getSharedPreferences("learning_alerts", MODE_PRIVATE) }

    private fun reportAlertsEnabled(): Boolean {
        val manager = getSystemService(NotificationManager::class.java)
        return alertPreference.getBoolean("enabled", false) &&
            manager.areNotificationsEnabled() &&
            (Build.VERSION.SDK_INT < 26 ||
                manager.getNotificationChannel(reportAlerts)?.importance != NotificationManager.IMPORTANCE_NONE)
    }

    private fun showReportAlert(id: String) {
        if (!reportAlertsEnabled()) return
        val manager = getSystemService(NotificationManager::class.java)
        if (Build.VERSION.SDK_INT >= 26) {
            manager.createNotificationChannel(
                NotificationChannel(reportAlerts, "Informes de aprendizaje", NotificationManager.IMPORTANCE_DEFAULT)
            )
        }
        val open = Intent(this, MainActivity::class.java)
            .addFlags(Intent.FLAG_ACTIVITY_SINGLE_TOP)
            .putExtra(reportIntent, true)
        val pending = PendingIntent.getActivity(
            this, 0, open, PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT
        )
        @Suppress("DEPRECATION")
        val builder = if (Build.VERSION.SDK_INT >= 26) Notification.Builder(this, reportAlerts)
            else Notification.Builder(this)
        manager.notify(id, 1, builder
            .setSmallIcon(R.drawable.ic_notification_elementary)
            .setContentTitle("Tu informe de Clínica está listo")
            .setContentText("Completaste 10 sesiones. Toca para ver tu informe.")
            .setContentIntent(pending)
            .setAutoCancel(true)
            .build())
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, pomodoroChannel)
            .setMethodCallHandler { call, result ->
                try {
                    when (call.method) {
                        "requestNotifications" -> {
                            val manager = getSystemService(NotificationManager::class.java)
                            if (Build.VERSION.SDK_INT >= 33 &&
                                checkSelfPermission(Manifest.permission.POST_NOTIFICATIONS) != PackageManager.PERMISSION_GRANTED
                            ) {
                                if (pendingPomodoroPermission != null) {
                                    result.success(false)
                                } else {
                                    pendingPomodoroPermission = result
                                    requestPermissions(arrayOf(Manifest.permission.POST_NOTIFICATIONS), pomodoroPermission)
                                }
                            } else {
                                result.success(manager.areNotificationsEnabled())
                            }
                        }
                        "ensureExactAlarmAccess" -> {
                            if (Build.VERSION.SDK_INT < 31) {
                                result.success(true)
                            } else {
                                val alarmManager = getSystemService(AlarmManager::class.java)
                                if (alarmManager.canScheduleExactAlarms()) {
                                    result.success(true)
                                } else {
                                    try {
                                        startActivity(
                                            Intent(Settings.ACTION_REQUEST_SCHEDULE_EXACT_ALARM)
                                                .setData(Uri.parse("package:$packageName")),
                                        )
                                    } catch (_: Exception) {
                                        // El temporizador seguirá con una alarma flexible.
                                    }
                                    result.success(false)
                                }
                            }
                        }
                        "schedule" -> {
                            val endAt = requireNotNull(call.argument<Long>("endAt"))
                            val isBreak = call.argument<Boolean>("isBreak") ?: false
                            val prefs = getSharedPreferences("pomodoro_timer_native", MODE_PRIVATE)
                            prefs.edit().putLong("end_at", endAt).putBoolean("is_break", isBreak).apply()
                            val alarm = Intent(this, PomodoroAlarmReceiver::class.java)
                                .putExtra("end_at", endAt)
                            val pending = PendingIntent.getBroadcast(
                                this,
                                pomodoroAlarmRequest,
                                alarm,
                                PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT,
                            )
                            val alarmManager = getSystemService(AlarmManager::class.java)
                            val exactAllowed = Build.VERSION.SDK_INT < 31 || alarmManager.canScheduleExactAlarms()
                            if (exactAllowed) {
                                try {
                                    if (Build.VERSION.SDK_INT >= 23) {
                                        alarmManager.setExactAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, endAt, pending)
                                    } else {
                                        alarmManager.setExact(AlarmManager.RTC_WAKEUP, endAt, pending)
                                    }
                                } catch (_: SecurityException) {
                                    alarmManager.setAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, endAt, pending)
                                }
                            } else {
                                alarmManager.setAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, endAt, pending)
                            }
                            result.success(null)
                        }
                        "cancel" -> {
                            val intent = Intent(this, PomodoroAlarmReceiver::class.java)
                            val pending = PendingIntent.getBroadcast(
                                this,
                                pomodoroAlarmRequest,
                                intent,
                                PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_NO_CREATE,
                            )
                            if (pending != null) {
                                getSystemService(AlarmManager::class.java).cancel(pending)
                                pending.cancel()
                            }
                            getSharedPreferences("pomodoro_timer_native", MODE_PRIVATE)
                                .edit().remove("end_at").apply()
                            result.success(null)
                        }
                        "showNow" -> {
                            PomodoroNotifications.show(this, call.argument<Boolean>("isBreak") ?: false)
                            result.success(null)
                        }
                        else -> result.notImplemented()
                    }
                } catch (error: Exception) {
                    result.error("pomodoro_error", error.message, null)
                }
            }
        if (uiSoundIds.isEmpty()) {
            mapOf(
                "tap" to R.raw.ui_tap, "select" to R.raw.ui_select, "correct" to R.raw.ui_correct,
                "wrong" to R.raw.ui_wrong, "shimmer" to R.raw.ui_shimmer,
            ).forEach { (name, id) -> uiSoundIds[name] = uiSounds.load(this, id, 1) }
        }
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "elementary/ui_sound")
            .setMethodCallHandler { call, result ->
                // Silent and vibrate mode mean no interface sounds; haptics still play.
                val audio = getSystemService(AudioManager::class.java)
                val id = uiSoundIds[call.argument<String>("name")]
                if (call.method == "play" && id != null && audio.ringerMode == AudioManager.RINGER_MODE_NORMAL) {
                    uiSounds.play(id, 1f, 1f, 1, 0, 1f)
                }
                result.success(null)
            }
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "elementary/practice_audio")
            .setMethodCallHandler { call, result ->
                try {
                    when (call.method) {
                        "mastery" -> {
                            masteryChime?.release()
                            masteryChime = MediaPlayer.create(this, R.raw.practice_mastery)?.apply {
                                setVolume(0.35f, 0.35f)
                                setOnCompletionListener { player ->
                                    if (masteryChime === player) masteryChime = null
                                    player.release()
                                }
                                start()
                            }
                        }
                        "fanfare_f", "fanfare_g", "fanfare_a", "session_complete" -> {
                            practiceCheer?.release()
                            val sound = when (call.method) {
                                "fanfare_f" -> R.raw.fanfare_f
                                "fanfare_g" -> R.raw.fanfare_g
                                "fanfare_a" -> R.raw.fanfare_a
                                else -> R.raw.practice_complete
                            }
                            val volume = 0.25f
                            practiceCheer = MediaPlayer.create(this, sound)?.apply {
                                setVolume(volume, volume)
                                setOnCompletionListener { player ->
                                    if (practiceCheer === player) practiceCheer = null
                                    player.release()
                                }
                                start()
                            }
                        }
                        "stop" -> stopPracticeAudio()
                        else -> {
                            result.notImplemented()
                            return@setMethodCallHandler
                        }
                    }
                    result.success(null)
                } catch (error: RuntimeException) {
                    stopPracticeAudio()
                    result.error("practice_audio", error.message, null)
                }
            }
        alertChannel = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "elementary/report_alerts")
        alertChannel?.setMethodCallHandler { call, result ->
            when (call.method) {
                "enabled" -> result.success(reportAlertsEnabled())
                "setEnabled" -> {
                    val enabled = call.arguments == true
                    if (enabled && Build.VERSION.SDK_INT >= 33 &&
                        checkSelfPermission(Manifest.permission.POST_NOTIFICATIONS) != PackageManager.PERMISSION_GRANTED
                    ) {
                        if (pendingPermission != null) {
                            result.success(false)
                        } else {
                            pendingPermission = result
                            requestPermissions(arrayOf(Manifest.permission.POST_NOTIFICATIONS), alertPermission)
                        }
                    } else {
                        alertPreference.edit().putBoolean("enabled", enabled).apply()
                        result.success(reportAlertsEnabled())
                    }
                }
                "show" -> {
                    try {
                        showReportAlert(call.arguments as String)
                        result.success(null)
                    } catch (error: SecurityException) {
                        result.success(null)
                    }
                }
                "consumeOpen" -> result.success(intent?.getBooleanExtra(reportIntent, false) == true).also {
                    intent?.removeExtra(reportIntent)
                }
                else -> result.notImplemented()
            }
        }
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, channelName)
            .setMethodCallHandler { call, result ->
                if (call.method == "openLearningAnalysis") {
                    try {
                        startActivity(Intent(Intent.ACTION_VIEW, Uri.parse("https://chatgpt.com/g/g-p-79ffede4784481918897f320c62d5fb8-app-medicine/c/6b035205-9580-83e8-a935-605850b5cb52")))
                        result.success(null)
                    } catch (error: Exception) {
                        result.error("open_failed", error.message, null)
                    }
                    return@setMethodCallHandler
                }
                if (call.method == "shareLearningReport") {
                    try {
                        val folder = File(cacheDir, "learning_reports").apply { mkdirs() }
                        val markdown = requireNotNull(call.argument<String>("markdown"))
                        val json = requireNotNull(call.argument<String>("json"))
                        val markdownFile = File.createTempFile("informe_clinica_", ".md", folder)
                        val jsonFile = File.createTempFile("informe_clinica_", ".json", folder)
                        markdownFile.writeText(markdown, Charsets.UTF_8)
                        jsonFile.writeText(json, Charsets.UTF_8)
                        val uris = arrayListOf(markdownFile, jsonFile).mapTo(ArrayList()) {
                            FileProvider.getUriForFile(this, "$packageName.learningreports", it)
                        }
                        val send = Intent(Intent.ACTION_SEND_MULTIPLE).apply {
                            type = "*/*"
                            putParcelableArrayListExtra(Intent.EXTRA_STREAM, uris)
                            clipData = ClipData.newRawUri("Informe de aprendizaje", uris[0]).apply {
                                addItem(ClipData.Item(uris[1]))
                            }
                            addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
                        }
                        startActivity(Intent.createChooser(send, "Compartir informe"))
                        result.success(null)
                    } catch (error: Exception) {
                        result.error("share_failed", error.message, null)
                    }
                    return@setMethodCallHandler
                }
                if (call.method != "saveTextDocument") {
                    result.notImplemented()
                    return@setMethodCallHandler
                }
                if (pendingResult != null) {
                    result.error("export_in_progress", "Ya hay una exportación abierta.", null)
                    return@setMethodCallHandler
                }
                val filename = call.argument<String>("filename") ?: "informe"
                val mimeType = call.argument<String>("mimeType") ?: "text/plain"
                pendingContent = call.argument<String>("content") ?: ""
                pendingResult = result
                val intent = Intent(Intent.ACTION_CREATE_DOCUMENT).apply {
                    addCategory(Intent.CATEGORY_OPENABLE)
                    type = mimeType
                    putExtra(Intent.EXTRA_TITLE, filename)
                }
                try {
                    startActivityForResult(intent, createDocumentRequest)
                } catch (error: Exception) {
                    pendingContent = null
                    pendingResult = null
                    result.error("document_picker_failed", error.message, null)
                }
            }
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        setIntent(intent)
        if (intent.getBooleanExtra(reportIntent, false)) {
            alertChannel?.invokeMethod("open", null)
        }
    }

    override fun onRequestPermissionsResult(requestCode: Int, permissions: Array<String>, grantResults: IntArray) {
        super.onRequestPermissionsResult(requestCode, permissions, grantResults)
        if (requestCode == alertPermission) {
            val granted = grantResults.firstOrNull() == PackageManager.PERMISSION_GRANTED
            alertPreference.edit().putBoolean("enabled", granted).apply()
            pendingPermission?.success(reportAlertsEnabled())
            pendingPermission = null
        } else if (requestCode == pomodoroPermission) {
            val granted = grantResults.firstOrNull() == PackageManager.PERMISSION_GRANTED
            pendingPomodoroPermission?.success(granted)
            pendingPomodoroPermission = null
        }
    }

    @Deprecated("Deprecated in Android, retained for the Flutter document picker result")
    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        super.onActivityResult(requestCode, resultCode, data)
        if (requestCode != createDocumentRequest) return
        val result = pendingResult
        val content = pendingContent
        pendingResult = null
        pendingContent = null
        if (result == null) return
        if (resultCode != Activity.RESULT_OK || data?.data == null) {
            result.success(null)
            return
        }
        try {
            val uri: Uri = data.data!!
            contentResolver.openOutputStream(uri, "wt")!!.use { stream ->
                OutputStreamWriter(stream, Charsets.UTF_8).use { writer -> writer.write(content ?: "") }
            }
            result.success(uri.toString())
        } catch (error: Exception) {
            result.error("document_write_failed", error.message, null)
        }
    }
}
