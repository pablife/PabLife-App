package com.pablife.app.widgets

import android.app.PendingIntent
import android.content.Context
import android.net.Uri
import com.pablife.app.MainActivity
import es.antonborri.home_widget.HomeWidgetLaunchIntent

/** Toque no widget: abre o app na tela certa. */
object WidgetLinks {
    fun open(context: Context, target: String): PendingIntent =
        HomeWidgetLaunchIntent.getActivity(
            context,
            MainActivity::class.java,
            Uri.parse("pablife://widget?abrir=$target"),
        )
}
