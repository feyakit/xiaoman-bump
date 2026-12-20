package com.xiaomanbump.xiaoman_bump

import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.Context
import android.content.Intent
import android.net.Uri
import android.widget.RemoteViews

class TideWidget : AppWidgetProvider() {
    override fun onUpdate(context: Context, manager: AppWidgetManager, ids: IntArray) {
        val view = RemoteViews(context.packageName, R.layout.tide_widget)
        for ((id,path) in mapOf(R.id.tide0 to "/medicine", R.id.tide1 to "/tools/kicks", R.id.tide2 to "/checkups")) {
            val intent = Intent(Intent.ACTION_VIEW, Uri.parse("xiaomantide://open$path"), context, MainActivity::class.java)
            view.setOnClickPendingIntent(id, PendingIntent.getActivity(context,id,intent,PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT))
        }
        manager.updateAppWidget(ids,view)
    }
}
