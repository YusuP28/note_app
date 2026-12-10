package com.yusup28.note_app

// ===FITUR 2: Home screen widget (pinned notes) START===
import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.Context
import android.content.Intent
import android.net.Uri
import android.widget.RemoteViews
import org.json.JSONArray

/// AppWidget menampilkan daftar catatan terbaru.
/// Data (JSON array) ditulis dari sisi Flutter lewat MethodChannel ke
/// SharedPreferences file 'notes_widget', lalu widget merender RemoteViews.
class NotesWidgetProvider : AppWidgetProvider() {

    override fun onUpdate(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetIds: IntArray,
    ) {
        for (appWidgetId in appWidgetIds) {
            updateAppWidget(context, appWidgetManager, appWidgetId)
        }
    }

    override fun onReceive(context: Context, intent: Intent) {
        super.onReceive(context, intent)
        // Refresh manual saat Flutter mengirim broadcast ACTION_DATA_CHANGED
        if (intent.action == ACTION_DATA_CHANGED) {
            val mgr = AppWidgetManager.getInstance(context)
            val ids = mgr.getAppWidgetIds(
                android.content.ComponentName(context, NotesWidgetProvider::class.java)
            )
            for (id in ids) {
                updateAppWidget(context, mgr, id)
            }
        }
    }

    companion object {
        const val ACTION_DATA_CHANGED = "com.yusup28.note_app.WIDGET_UPDATE"

        fun updateAppWidget(
            context: Context,
            appWidgetManager: AppWidgetManager,
            appWidgetId: Int,
        ) {
            val notes = loadNotes(context)
            val views = RemoteViews(context.packageName, R.layout.notes_widget)

            if (notes.length() == 0) {
                views.setViewVisibility(R.id.notes_widget_list, android.view.View.GONE)
                views.setViewVisibility(R.id.notes_widget_empty, android.view.View.VISIBLE)
            } else {
                views.setViewVisibility(R.id.notes_widget_list, android.view.View.VISIBLE)
                views.setViewVisibility(R.id.notes_widget_empty, android.view.View.GONE)
                // Adapter menghubungkan RemoteViews ke collection (ListView)
                val intent = Intent(context, NotesWidgetService::class.java)
                intent.putExtra(AppWidgetManager.EXTRA_APPWIDGET_ID, appWidgetId)
                intent.data = Uri.parse(intent.toUri(Intent.URI_INTENT_SCHEME))
                views.setRemoteAdapter(R.id.notes_widget_list, intent)
                // Template intent: buka aplikasi saat item diketuk
                val openApp = Intent(context, MainActivity::class.java)
                val pi = PendingIntent.getActivity(
                    context, 0, openApp,
                    PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
                )
                views.setPendingIntentTemplate(R.id.notes_widget_list, pi)
            }

            appWidgetManager.updateAppWidget(appWidgetId, views)
        }

        /// Baca JSON array catatan dari SharedPreferences file 'notes_widget'.
        private fun loadNotes(context: Context): JSONArray {
            val prefs = context.getSharedPreferences("notes_widget", Context.MODE_PRIVATE)
            val raw = prefs.getString("notes_json", "[]") ?: "[]"
            return try {
                JSONArray(raw)
            } catch (e: Exception) {
                JSONArray()
            }
        }
    }
}
// ===FITUR 2: Home screen widget (pinned notes) END===