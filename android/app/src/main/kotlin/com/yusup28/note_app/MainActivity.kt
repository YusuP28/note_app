package com.yusup28.note_app

import android.app.AlarmManager
import android.content.Context
import android.content.Intent
import android.net.Uri
import android.os.Build
import android.provider.Settings
import io.flutter.embedding.android.FlutterFragmentActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterFragmentActivity() {

    private val CHANNEL = "note_app/alarm"
    private val GOOGLE_SIGN_IN_CHANNEL = "com.yusup28.note_app/google_sign_in"
    // ===FITUR 2: Home screen widget (pinned notes) START===
    private val WIDGET_CHANNEL = "com.yusup28.note_app/widget"
    // ===FITUR 2: Home screen widget (pinned notes) END===
    // ===FITUR 4: Export PDF catatan START===
    private val EXPORT_CHANNEL = "com.yusup28.note_app/export"
    // ===FITUR 4: Export PDF catatan END===

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, CHANNEL)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "schedule" -> {
                        val noteId = call.argument<String>("noteId") ?: ""
                        val title = call.argument<String>("title") ?: ""
                        val body = call.argument<String>("body") ?: ""
                        val whenMs = call.argument<Long>("whenMs") ?: 0L
                        if (noteId.isEmpty() || whenMs <= 0L) {
                            result.error("ARG", "Missing args", null)
                            return@setMethodCallHandler
                        }
                        AlarmScheduler.schedule(this, noteId, title, body, whenMs)
                        result.success(true)
                    }
                    "cancel" -> {
                        val noteId = call.argument<String>("noteId") ?: ""
                        AlarmScheduler.cancel(this, noteId)
                        result.success(true)
                    }
                    "canScheduleExact" -> {
                        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.S) {
                            result.success(true)
                        } else {
                            val am = getSystemService(Context.ALARM_SERVICE) as AlarmManager
                            result.success(am.canScheduleExactAlarms())
                        }
                    }
                    "requestExactPermission" -> {
                        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
                            try {
                                val intent = Intent(Settings.ACTION_REQUEST_SCHEDULE_EXACT_ALARM).apply {
                                    data = Uri.parse("package:$packageName")
                                    flags = Intent.FLAG_ACTIVITY_NEW_TASK
                                }
                                startActivity(intent)
                                result.success(true)
                            } catch (e: Exception) {
                                result.error("ERR", e.message, null)
                            }
                        } else {
                            result.success(true)
                        }
                    }
                    "openChannelSettings" -> {
                        try {
                            val intent = Intent(Settings.ACTION_CHANNEL_NOTIFICATION_SETTINGS).apply {
                                putExtra(Settings.EXTRA_APP_PACKAGE, packageName)
                                putExtra(Settings.EXTRA_CHANNEL_ID,
                                    call.argument<String>("channelId") ?: "note_app_alarm_v3_sound1")
                                flags = Intent.FLAG_ACTIVITY_NEW_TASK
                            }
                            startActivity(intent)
                            result.success(true)
                        } catch (e: Exception) {
                            result.error("ERR", e.message, null)
                        }
                    }
                    "testNow" -> {
                        val noteId = call.argument<String>("noteId") ?: "test"
                        val title = call.argument<String>("title") ?: "Test Notifikasi"
                        val body = call.argument<String>("body") ?: "Kalau ini muncul, notif berfungsi!"
                        val intent = Intent(this, AlarmReceiver::class.java).apply {
                            putExtra("noteId", noteId)
                            putExtra("title", title)
                            putExtra("body", body)
                        }
                        sendBroadcast(intent)
                        result.success(true)
                    }
                    else -> result.notImplemented()
                }
            }

        // Channel untuk Google Sign-In serverClientId
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, GOOGLE_SIGN_IN_CHANNEL)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "getServerClientId" -> {
                        // Ambil dari BuildConfig (diisi via build.gradle dari google-services.json/env)
                        val clientId = BuildConfig.GOOGLE_SERVER_CLIENT_ID
                        result.success(clientId)
                    }
                    else -> result.notImplemented()
                }
            }

        // ===FITUR 2: Home screen widget (pinned notes) START===
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, WIDGET_CHANNEL)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "updateNotes" -> {
                        val notesJson = call.argument<String>("notesJson") ?: "[]"
                        val prefs =
                            getSharedPreferences("notes_widget", Context.MODE_PRIVATE)
                        prefs.edit().putString("notes_json", notesJson).apply()
                        result.success(true)
                    }
                    "requestUpdate" -> {
                        val intent = Intent(NotesWidgetProvider.ACTION_DATA_CHANGED)
                        intent.setPackage(packageName)
                        sendBroadcast(intent)
                        result.success(true)
                    }
                    else -> result.notImplemented()
                }
            }
        // ===FITUR 2: Home screen widget (pinned notes) END===

        // ===FITUR 4: Export PDF catatan START===
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, EXPORT_CHANNEL)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "writePdf" -> {
                        val title = call.argument<String>("title") ?: ""
                        val body = call.argument<String>("body") ?: ""
                        val path = call.argument<String>("path") ?: ""
                        if (path.isEmpty()) {
                            result.error("ARG", "Missing path", null)
                            return@setMethodCallHandler
                        }
                        try {
                            writeNotePdf(title, body, path)
                            result.success(path)
                        } catch (e: Exception) {
                            result.error("PDF", e.message, null)
                        }
                    }
                    else -> result.notImplemented()
                }
            }
        // ===FITUR 4: Export PDF catatan END===
    }

    // ===FITUR 4: Export PDF catatan START===
    /// Tulis judul dan isi catatan ke berkas PDF A4 dengan pemisah halaman otomatis.
    private fun writeNotePdf(title: String, body: String, path: String) {
        val pageWidth = 595
        val pageHeight = 842
        val margin = 48
        val contentWidth = pageWidth - margin * 2

        val titlePaint = android.text.TextPaint(android.text.TextPaint.ANTI_ALIAS_FLAG).apply {
            textSize = 20f
            isFakeBoldText = true
            color = android.graphics.Color.BLACK
        }
        val bodyPaint = android.text.TextPaint(android.text.TextPaint.ANTI_ALIAS_FLAG).apply {
            textSize = 12f
            color = android.graphics.Color.DKGRAY
        }
        val titleText = if (title.isEmpty()) "Tanpa Judul" else title
        val titleLayout = android.text.StaticLayout(
            titleText, titlePaint, contentWidth,
            android.text.Layout.Alignment.ALIGN_NORMAL, 1f, 0f, false
        )
        val bodyLayout = android.text.StaticLayout(
            body, bodyPaint, contentWidth,
            android.text.Layout.Alignment.ALIGN_NORMAL, 1.2f, 0f, false
        )

        val doc = android.graphics.pdf.PdfDocument()
        try {
            var top = 0f // posisi awal isi badan (koordinat layout)
            var pageNo = 1
            var first = true
            do {
                val pageInfo = android.graphics.pdf.PdfDocument.PageInfo
                    .Builder(pageWidth, pageHeight, pageNo).create()
                val page = doc.startPage(pageInfo)
                val canvas = page.canvas
                var yStart = margin.toFloat()
                if (first) {
                    canvas.save()
                    canvas.translate(margin.toFloat(), yStart)
                    titleLayout.draw(canvas)
                    canvas.restore()
                    yStart += titleLayout.height + 24f
                }
                val bottom = (pageHeight - margin).toFloat()
                val avail = bottom - yStart
                canvas.save()
                canvas.clipRect(margin.toFloat(), yStart, (pageWidth - margin).toFloat(), bottom)
                canvas.translate(margin.toFloat(), yStart - top)
                bodyLayout.draw(canvas)
                canvas.restore()
                top += avail
                doc.finishPage(page)
                pageNo++
                first = false
            } while (top < bodyLayout.height)

            java.io.FileOutputStream(path).use { doc.writeTo(it) }
        } finally {
            doc.close()
        }
    }
    // ===FITUR 4: Export PDF catatan END===
}
