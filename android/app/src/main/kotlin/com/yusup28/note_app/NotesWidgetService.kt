package com.yusup28.note_app

// ===FITUR 2: Home screen widget (pinned notes) START===
import android.content.Context
import android.content.Intent
import android.widget.RemoteViews
import android.widget.RemoteViewsService
import org.json.JSONArray

/// RemoteViewsService yang menyediakan item list untuk AppWidget.
class NotesWidgetService : RemoteViewsService() {
    override fun onGetViewFactory(intent: Intent): RemoteViewsFactory {
        return NotesWidgetFactory(applicationContext, intent)
    }
}

class NotesWidgetFactory(
    private val context: Context,
    intent: Intent,
) : RemoteViewsService.RemoteViewsFactory {

    private val appWidgetId: Int =
        intent.getIntExtra(
            android.appwidget.AppWidgetManager.EXTRA_APPWIDGET_ID,
            android.appwidget.AppWidgetManager.INVALID_APPWIDGET_ID,
        )

    private var items: JSONArray = JSONArray()

    override fun onCreate() {
        loadData()
    }

    override fun onDestroy() {}

    override fun getCount(): Int = items.length()

    override fun onDataSetChanged() {
        loadData()
    }

    override fun getViewAt(position: Int): RemoteViews {
        val views = RemoteViews(context.packageName, R.layout.notes_widget_item)
        val obj = items.optJSONObject(position) ?: return views
        val title = obj.optString("title", "").ifEmpty { "(Tanpa judul)" }
        val body = obj.optString("plain_text", "")
        views.setTextViewText(R.id.widget_item_title, title)
        if (body.isEmpty()) {
            views.setViewVisibility(R.id.widget_item_body, android.view.View.GONE)
        } else {
            views.setViewVisibility(R.id.widget_item_body, android.view.View.VISIBLE)
            views.setTextViewText(R.id.widget_item_body, body)
        }
        return views
    }

    override fun getLoadingView(): RemoteViews? = null

    override fun getViewTypeCount(): Int = 1

    override fun getItemId(position: Int): Long = position.toLong()

    override fun hasStableIds(): Boolean = false

    private fun loadData() {
        val prefs = context.getSharedPreferences("notes_widget", Context.MODE_PRIVATE)
        val raw = prefs.getString("notes_json", "[]") ?: "[]"
        items = try {
            JSONArray(raw)
        } catch (e: Exception) {
            JSONArray()
        }
    }
}
// ===FITUR 2: Home screen widget (pinned notes) END===