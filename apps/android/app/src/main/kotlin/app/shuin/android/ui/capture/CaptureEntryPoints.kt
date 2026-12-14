package app.shuin.android.ui.capture

import android.annotation.SuppressLint
import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.Context
import android.content.Intent
import android.os.Build
import android.service.quicksettings.TileService
import android.widget.RemoteViews
import app.shuin.android.MainActivity
import app.shuin.android.R

/** The intents behind the widget, the tile and the launcher shortcuts (res/xml/shortcuts.xml). */
object CaptureIntents {
    fun capture(context: Context): Intent = Intent(context, CaptureActivity::class.java)
        .setAction(CaptureActivity.ACTION_CAPTURE)
        .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TASK)

    fun newNote(context: Context): Intent = Intent(context, MainActivity::class.java)
        .setAction(MainActivity.ACTION_NEW_NOTE)
        .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TOP)

    fun pending(context: Context, intent: Intent, code: Int): PendingIntent = PendingIntent.getActivity(
        context, code, intent, PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT,
    )
}

class CaptureWidget : AppWidgetProvider() {
    override fun onUpdate(context: Context, manager: AppWidgetManager, ids: IntArray) {
        val views = RemoteViews(context.packageName, R.layout.widget_capture).apply {
            setOnClickPendingIntent(R.id.widget_capture, CaptureIntents.pending(context, CaptureIntents.capture(context), 0))
            setOnClickPendingIntent(R.id.widget_new_note, CaptureIntents.pending(context, CaptureIntents.newNote(context), 1))
        }
        manager.updateAppWidget(ids, views)
    }
}

class CaptureTileService : TileService() {
    // startActivityAndCollapse(Intent) is the only form before API 34, and throws from 34 on.
    @SuppressLint("StartActivityAndCollapseDeprecated")
    override fun onClick() {
        val intent = CaptureIntents.capture(this)
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.UPSIDE_DOWN_CAKE) {
            startActivityAndCollapse(CaptureIntents.pending(this, intent, 2))
        } else {
            @Suppress("DEPRECATION")
            startActivityAndCollapse(intent)
        }
    }
}
