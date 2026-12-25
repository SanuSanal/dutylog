package com.unidexis.dutylog

import android.app.AlarmManager
import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.content.SharedPreferences
import android.net.Uri
import android.os.Build
import android.os.Bundle
import android.view.View
import android.widget.RemoteViews
import androidx.core.widget.RemoteViewsCompat
import es.antonborri.home_widget.HomeWidgetBackgroundIntent
import es.antonborri.home_widget.HomeWidgetPlugin
import es.antonborri.home_widget.HomeWidgetProvider
import java.text.SimpleDateFormat
import java.util.Calendar
import java.util.Date
import java.util.Locale
import org.json.JSONObject

/**
 * Shows today's duty for every roster, one card at a time. The cards come from what
 * lib/service/widget_service.dart saved, so a new day needs no connection.
 */
class DutyWidget : HomeWidgetProvider() {

    private class Card(
        val name: String,
        val title: String,
        val next: String,
        val color: Int,
        val onColor: Int,
        val scene: Int?,
        val link: Uri?,
    )

    override fun onReceive(context: Context, intent: Intent) {
        when (intent.action) {
            ACTION_NEW_DAY, Intent.ACTION_TIME_CHANGED, Intent.ACTION_TIMEZONE_CHANGED -> {
                val manager = AppWidgetManager.getInstance(context)
                val ids = manager.getAppWidgetIds(ComponentName(context, DutyWidget::class.java))
                if (ids.isNotEmpty()) onUpdate(context, manager, ids)
            }
            else -> super.onReceive(context, intent)
        }
    }

    override fun onUpdate(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetIds: IntArray,
        widgetData: SharedPreferences,
    ) {
        appWidgetIds.forEach { draw(context, appWidgetManager, it, widgetData) }
        scheduleNewDay(context)
        refreshIfOld(context, widgetData)
    }

    override fun onAppWidgetOptionsChanged(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetId: Int,
        newOptions: Bundle,
    ) = draw(context, appWidgetManager, appWidgetId, HomeWidgetPlugin.getData(context))

    /** The last widget was removed. */
    override fun onDisabled(context: Context) {
        super.onDisabled(context)
        context.getSystemService(AlarmManager::class.java).cancel(newDayIntent(context))
        HomeWidgetPlugin.getData(context).edit().remove(KEY_DATA).remove(KEY_ASKED).apply()
    }

    private fun draw(
        context: Context,
        manager: AppWidgetManager,
        id: Int,
        data: SharedPreferences,
    ) {
        val options = manager.getAppWidgetOptions(id)
        val width = options.getInt(AppWidgetManager.OPTION_APPWIDGET_MIN_WIDTH)
        val height = options.getInt(AppWidgetManager.OPTION_APPWIDGET_MAX_HEIGHT)
        val layout = when {
            width >= 200 && height >= 320 -> R.layout.duty_card_large
            width >= 240 -> R.layout.duty_card_medium
            else -> R.layout.duty_card_small
        }
        val cards = loadCards(context, data, layout == R.layout.duty_card_small)

        if (cards.size == 1) {
            val views = render(context, layout, cards[0])
            views.setOnClickPendingIntent(
                R.id.card,
                PendingIntent.getActivity(
                    context,
                    0,
                    openApp(context).setData(cards[0].link),
                    PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
                ),
            )
            manager.updateAppWidget(id, views)
            return
        }

        val views = RemoteViews(context.packageName, R.layout.duty_widget_stack)
        val items = RemoteViewsCompat.RemoteCollectionItems.Builder().setHasStableIds(true)
        cards.forEachIndexed { index, card ->
            val item = render(context, layout, card)
            item.setOnClickFillInIntent(R.id.card, Intent().setData(card.link))
            items.addItem(index.toLong(), item)
        }
        RemoteViewsCompat.setRemoteAdapter(context, views, id, R.id.stack, items.build())
        // Each card fills in its own link, which needs a mutable intent.
        val mutable = if (Build.VERSION.SDK_INT >= 31) PendingIntent.FLAG_MUTABLE else 0
        views.setPendingIntentTemplate(
            R.id.stack,
            PendingIntent.getActivity(
                context, 1, openApp(context), PendingIntent.FLAG_UPDATE_CURRENT or mutable),
        )
        manager.updateAppWidget(id, views)
    }

    private fun render(context: Context, layout: Int, card: Card) =
        RemoteViews(context.packageName, layout).apply {
            for ((view, text) in
                listOf(R.id.name to card.name, R.id.title to card.title, R.id.next to card.next)) {
                setTextViewText(view, text)
                setTextColor(view, card.onColor)
                setViewVisibility(view, if (text.isEmpty()) View.GONE else View.VISIBLE)
            }
            setInt(R.id.background, "setColorFilter", card.color)
            if (layout == R.layout.duty_card_large) {
                setInt(R.id.fade, "setColorFilter", card.color)
                setViewVisibility(R.id.scene, if (card.scene == null) View.GONE else View.VISIBLE)
                card.scene?.let { setImageViewResource(R.id.scene, it) }
            }
        }

    private fun loadCards(context: Context, data: SharedPreferences, small: Boolean): List<Card> {
        val stored = data.getString(KEY_DATA, null)?.let(::JSONObject)
        val rosters = stored?.getJSONArray("rosters")
        val navy = context.getColor(R.color.ic_launcher_background)
        val white = context.getColor(android.R.color.white)
        if (rosters == null || rosters.length() == 0) {
            return listOf(
                Card("DutyLog", "No roster yet", "Tap to set one up", navy, white, null, null))
        }

        val types = stored.getJSONObject("types")
        val now = Date()
        val today = ISO.format(now)
        return List(rosters.length()) { position ->
            val roster = rosters.getJSONObject(position)
            val name = roster.getString("name")
            val link = Uri.parse("dutylog://roster/${roster.getInt("index")}")
            val duties = roster.optJSONObject("duties")
            if (duties == null || today > duties.getString("until")) {
                return@List Card(name, "Not up to date", "Tap to open DutyLog", navy, white, null, link)
            }

            val days = duties.getJSONObject("days")
            // A day without an entry counts as off, unless there are none at all.
            val type = types.getJSONObject(days.optString(today, "O"))
            val isEmpty = days.length() == 0
            val next = days.keys().asSequence()
                .filter { it > today && days.getString(it) != "O" }.minOrNull()
            Card(
                name = if (small) name else "$name · ${format("EEEE d MMMM", now)}",
                title = if (isEmpty) "Not added" else type.getString("label"),
                next = when {
                    isEmpty -> "No duties added yet"
                    next == null -> "No upcoming duty"
                    else -> {
                        val label = types.getJSONObject(days.getString(next)).getString("label")
                        val pattern = if (small) "EEE d MMM" else "EEEE d MMMM"
                        "Next: $label, ${format(pattern, ISO.parse(next)!!)}"
                    }
                },
                color = type.getLong("color").toInt(),
                onColor = type.getLong("onColor").toInt(),
                scene = scene(type.getString("name")),
                link = link,
            )
        }
    }

    // Named one by one, so that release builds keep them.
    private fun scene(type: String) = when (type) {
        "morning" -> R.drawable.scene_morning
        "day" -> R.drawable.scene_day
        "evening" -> R.drawable.scene_evening
        "night" -> R.drawable.scene_night
        "off" -> R.drawable.scene_off
        else -> null
    }

    /** Redraws just after midnight, or when the phone next wakes up. */
    private fun scheduleNewDay(context: Context) {
        val midnight = Calendar.getInstance().apply {
            add(Calendar.DAY_OF_YEAR, 1)
            set(Calendar.HOUR_OF_DAY, 0)
            set(Calendar.MINUTE, 0)
            set(Calendar.SECOND, 1)
        }
        context.getSystemService(AlarmManager::class.java).setWindow(
            AlarmManager.RTC, midnight.timeInMillis, 10 * 60_000L, newDayIntent(context))
    }

    private fun newDayIntent(context: Context) = PendingIntent.getBroadcast(
        context,
        0,
        Intent(context, DutyWidget::class.java).setAction(ACTION_NEW_DAY),
        PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
    )

    /** Every refresh ends in another update, so the time asked must stop the loop. */
    private fun refreshIfOld(context: Context, data: SharedPreferences) {
        val now = System.currentTimeMillis()
        if (now - data.getLong(KEY_ASKED, 0) in 0 until REFRESH_AFTER) return
        data.edit().putLong(KEY_ASKED, now).apply()
        HomeWidgetBackgroundIntent.getBroadcast(context).send()
    }

    private fun openApp(context: Context) = Intent(context, MainActivity::class.java)
        .setAction(Intent.ACTION_VIEW)
        .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TOP)

    private fun format(pattern: String, date: Date) =
        SimpleDateFormat(pattern, Locale.ENGLISH).format(date)

    private companion object {
        const val ACTION_NEW_DAY = "com.unidexis.dutylog.NEW_DAY"
        const val KEY_DATA = "duties"
        const val KEY_ASKED = "refreshAsked"
        const val REFRESH_AFTER = 2 * 60 * 60_000L
        val ISO get() = SimpleDateFormat("yyyy-MM-dd", Locale.ROOT)
    }
}
