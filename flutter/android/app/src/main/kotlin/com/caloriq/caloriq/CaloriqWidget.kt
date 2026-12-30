package com.caloriq.caloriq

import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.content.SharedPreferences
import android.graphics.Bitmap
import android.graphics.Canvas
import android.graphics.Color
import android.graphics.Paint
import android.graphics.Typeface
import android.widget.RemoteViews
import java.time.LocalDate
import kotlin.math.abs
import kotlin.math.roundToInt

private const val STORE = "caloriq_widget"

/** Home screen widget: the calories left today in a ring, and the macros. */
class CaloriqWidget : AppWidgetProvider() {
    override fun onUpdate(context: Context, manager: AppWidgetManager, ids: IntArray) = render(context, manager, ids)

    companion object {
        /** Keeps the figures sent by the app and redraws every widget. */
        fun save(context: Context, figures: Map<*, *>) {
            val editor = context.getSharedPreferences(STORE, Context.MODE_PRIVATE).edit().clear()
            figures.forEach { (key, value) -> if (value != null) editor.putString(key as String, value.toString()) }
            editor.apply()
            val manager = AppWidgetManager.getInstance(context)
            render(context, manager, manager.getAppWidgetIds(ComponentName(context, CaloriqWidget::class.java)))
        }

        private fun render(context: Context, manager: AppWidgetManager, ids: IntArray) {
            if (ids.isEmpty()) return
            val store = context.getSharedPreferences(STORE, Context.MODE_PRIVATE)
            // Figures of an earlier day mean that nothing was eaten yet today.
            val today = store.getString("date", null) == LocalDate.now().toString()
            val views = RemoteViews(context.packageName, R.layout.caloriq_widget)
            views.setImageViewBitmap(R.id.widget_ring, ring(context, store, today))
            views.setTextViewText(R.id.widget_protein, macro(store, today, "Protein", "protein"))
            views.setTextViewText(R.id.widget_carbs, macro(store, today, "Carbs", "carbs"))
            views.setTextViewText(R.id.widget_fat, macro(store, today, "Fat", "fat"))
            val open = context.packageManager.getLaunchIntentForPackage(context.packageName)
                ?: Intent(context, MainActivity::class.java)
            views.setOnClickPendingIntent(
                R.id.widget_root,
                PendingIntent.getActivity(context, 0, open, PendingIntent.FLAG_IMMUTABLE),
            )
            ids.forEach { manager.updateAppWidget(it, views) }
        }

        private fun SharedPreferences.number(key: String) = getString(key, null)?.toDoubleOrNull()

        private fun macro(store: SharedPreferences, today: Boolean, label: String, key: String): String {
            val eaten = if (today) store.number(key) else 0.0
            val goal = store.number("${key}Goal")
            val amount = eaten?.roundToInt()?.toString() ?: "—"
            return if (goal == null) "$label $amount g" else "$label $amount / ${goal.roundToInt()} g"
        }

        private fun ring(context: Context, store: SharedPreferences, today: Boolean): Bitmap {
            val eaten = if (today) store.number("eaten") else 0.0
            // Unknown calories make "left" an upper limit, "over" and "eaten" lower ones.
            val complete = !today || store.getString("complete", "true") == "true"
            val goal = store.number("goal")
            val over = goal != null && (eaten ?: 0.0) > goal
            val shown = if (goal == null) eaten else abs(goal - (eaten ?: 0.0))
            val prefix = if (complete || eaten == null) "" else if (goal != null && !over) "≤" else "≥"
            val label = if (goal == null) "eaten" else if (over) "over" else "left"
            val color = Color.parseColor(if (over) "#B91C1C" else "#047857")

            val size = (96 * context.resources.displayMetrics.density).roundToInt()
            val bitmap = Bitmap.createBitmap(size, size, Bitmap.Config.ARGB_8888)
            val canvas = Canvas(bitmap)
            val width = size * 0.1f
            val paint = Paint(Paint.ANTI_ALIAS_FLAG).apply {
                style = Paint.Style.STROKE
                strokeWidth = width
                strokeCap = Paint.Cap.ROUND
                this.color = Color.parseColor("#DCEBE4")
            }
            val edge = width / 2
            canvas.drawOval(edge, edge, size - edge, size - edge, paint)
            val fraction = if (goal != null && goal > 0) ((eaten ?: 0.0) / goal).coerceIn(0.0, 1.0) else 0.0
            if (fraction > 0) {
                paint.color = if (over) color else Color.parseColor("#10B981")
                canvas.drawArc(edge, edge, size - edge, size - edge, -90f, (fraction * 360).toFloat(), false, paint)
            }
            paint.style = Paint.Style.FILL
            paint.textAlign = Paint.Align.CENTER
            paint.color = color
            paint.typeface = Typeface.DEFAULT_BOLD
            paint.textSize = size * 0.22f
            canvas.drawText(prefix + (shown?.roundToInt()?.toString() ?: "—"), size / 2f, size * 0.54f, paint)
            paint.color = Color.parseColor("#4B5A53")
            paint.typeface = Typeface.DEFAULT
            paint.textSize = size * 0.13f
            canvas.drawText(label, size / 2f, size * 0.69f, paint)
            return bitmap
        }
    }
}
