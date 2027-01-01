package com.debitwatch.app

import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.widget.RemoteViews

/**
 * Home-screen widget. It shows three lines of text that the Flutter side
 * saves with shared_preferences (which stores keys with a "flutter." prefix
 * in the "FlutterSharedPreferences" file). It reads nothing else.
 */
class SummaryWidget : AppWidgetProvider() {
    override fun onUpdate(context: Context, manager: AppWidgetManager, ids: IntArray) {
        for (id in ids) manager.updateAppWidget(id, render(context))
    }

    companion object {
        fun refresh(context: Context) {
            val manager = AppWidgetManager.getInstance(context)
            val ids = manager.getAppWidgetIds(ComponentName(context, SummaryWidget::class.java))
            for (id in ids) manager.updateAppWidget(id, render(context))
        }

        private fun render(context: Context): RemoteViews {
            val prefs = context.getSharedPreferences("FlutterSharedPreferences", Context.MODE_PRIVATE)
            val views = RemoteViews(context.packageName, R.layout.summary_widget)
            views.setTextViewText(R.id.widget_label, prefs.getString("flutter.debitwatch.widget.label", "DebitWatch"))
            views.setTextViewText(R.id.widget_total, prefs.getString("flutter.debitwatch.widget.total", "₹0"))
            views.setTextViewText(
                R.id.widget_next,
                prefs.getString("flutter.debitwatch.widget.next", context.getString(R.string.widget_empty))
            )
            val open = PendingIntent.getActivity(
                context, 0, Intent(context, MainActivity::class.java),
                PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
            )
            views.setOnClickPendingIntent(R.id.widget_root, open)
            return views
        }
    }
}
