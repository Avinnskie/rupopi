package com.sakuflow.sakuflow

import android.content.Context
import android.graphics.Bitmap
import android.graphics.Canvas
import android.graphics.Color
import android.graphics.LinearGradient
import android.graphics.Paint
import android.graphics.Path
import android.graphics.RectF
import android.graphics.Shader
import android.graphics.Typeface
import org.json.JSONArray
import kotlin.math.cos
import kotlin.math.max
import kotlin.math.sin

/**
 * Mesin gambar kanvas minimalis untuk widget Android Rupopi.
 *
 * `RemoteViews` tidak mendukung tampilan grafik kustom secara langsung, jadi
 * grafik garis pengeluaran 7 hari, cincin progres target, dan titik streak
 * digambar tajam ke [Bitmap] sesuai kepadatan layar HP.
 */
internal object RupopiWidgetChartRenderer {

    private val LIGHT_TYPEFACE: Typeface =
        Typeface.create("sans-serif-light", Typeface.NORMAL)
    private val REGULAR_TYPEFACE: Typeface =
        Typeface.create("sans-serif", Typeface.NORMAL)

    fun parseLongSeries(raw: String?, fallbackSize: Int = 7): List<Long> {
        if (!raw.isNullOrBlank()) {
            try {
                val arr = JSONArray(raw)
                if (arr.length() > 0) {
                    return List(arr.length()) { i -> arr.optLong(i, 0L).coerceAtLeast(0L) }
                }
            } catch (_: Exception) {
                // Gunakan nol bila datanya belum lengkap.
            }
        }
        return List(fallbackSize) { 0L }
    }

    fun parseLabels(raw: String?, expected: Int): List<String> {
        if (!raw.isNullOrBlank()) {
            val parts = raw.split(",").map { it.trim() }.filter { it.isNotEmpty() }
            if (parts.size == expected) return parts
        }
        return listOf("S", "S", "R", "K", "J", "S", "M").take(expected)
    }

    /**
     * Grafik garis melengkung halus untuk tren pengeluaran 7 hari, lengkap
     * dengan pendar lembut di bawah kurva dan titik menyala pada hari ini.
     */
    fun drawExpenseSparkline(
        context: Context,
        values: List<Long>,
        labels: List<String>,
        isDark: Boolean,
        isHidden: Boolean,
        accentColor: Int = Color.parseColor("#FFC546"),
        widthDp: Int = 280,
        heightDp: Int = 56,
    ): Bitmap {
        val density = context.resources.displayMetrics.density.coerceIn(1.5f, 3.5f)
        val width = (widthDp * density).toInt().coerceAtLeast(160)
        val height = (heightDp * density).toInt().coerceAtLeast(48)
        val bitmap = Bitmap.createBitmap(width, height, Bitmap.Config.ARGB_8888)
        val canvas = Canvas(bitmap)

        val safeValues = if (values.size >= 2) values else listOf(0L, 0L, 0L, 0L, 0L, 0L, 0L)
        val count = safeValues.size
        val padLeft = 8f * density
        val padRight = 10f * density
        val padTop = 7f * density
        val labelSpace = if (labels.isNotEmpty()) 15f * density else 6f * density
        val chartBottom = height - labelSpace
        val chartHeight = (chartBottom - padTop).coerceAtLeast(12f * density)
        val chartWidth = (width - padLeft - padRight).coerceAtLeast(40f * density)

        // Garis dasar tipis yang tenang
        val basePaint = Paint(Paint.ANTI_ALIAS_FLAG).apply {
            color = if (isDark) Color.argb(30, 255, 255, 255) else Color.argb(24, 41, 34, 46)
            strokeWidth = 1f * density
            style = Paint.Style.STROKE
        }
        canvas.drawLine(padLeft, chartBottom, width - padRight, chartBottom, basePaint)

        // Hitung titik koordinat; saat disembunyikan atau semua 0 tampil garis tenang
        val maxVal = if (isHidden) 0L else (safeValues.maxOrNull() ?: 0L)
        val stepX = chartWidth / (count - 1).coerceAtLeast(1)
        val xs = FloatArray(count) { i -> padLeft + i * stepX }
        val ys = FloatArray(count) { i ->
            if (maxVal <= 0L) {
                chartBottom - chartHeight * 0.22f
            } else {
                val ratio = (safeValues[i].toFloat() / maxVal.toFloat()).coerceIn(0f, 1f)
                chartBottom - (0.14f + ratio * 0.82f) * chartHeight
            }
        }

        val linePath = Path().apply {
            moveTo(xs[0], ys[0])
            for (i in 0 until count - 1) {
                val midX = (xs[i] + xs[i + 1]) / 2f
                cubicTo(midX, ys[i], midX, ys[i + 1], xs[i + 1], ys[i + 1])
            }
        }

        // Gradien isi halus di bawah garis
        val fillPath = Path(linePath).apply {
            lineTo(xs.last(), chartBottom)
            lineTo(xs.first(), chartBottom)
            close()
        }
        val r = Color.red(accentColor)
        val g = Color.green(accentColor)
        val b = Color.blue(accentColor)
        val fillPaint = Paint(Paint.ANTI_ALIAS_FLAG).apply {
            style = Paint.Style.FILL
            shader = LinearGradient(
                0f,
                padTop,
                0f,
                chartBottom,
                Color.argb(if (isDark) 78 else 64, r, g, b),
                Color.argb(0, r, g, b),
                Shader.TileMode.CLAMP,
            )
        }
        canvas.drawPath(fillPath, fillPaint)

        // Garis kurva utama tipis dan tegas
        val strokePaint = Paint(Paint.ANTI_ALIAS_FLAG).apply {
            color = accentColor
            strokeWidth = 2.0f * density
            style = Paint.Style.STROKE
            strokeCap = Paint.Cap.ROUND
            strokeJoin = Paint.Join.ROUND
        }
        canvas.drawPath(linePath, strokePaint)

        // Halo dan titik menyala pada hari ini (ujung kanan)
        val lastX = xs.last()
        val lastY = ys.last()
        val haloPaint = Paint(Paint.ANTI_ALIAS_FLAG).apply {
            color = Color.argb(if (isDark) 64 else 52, r, g, b)
            style = Paint.Style.FILL
        }
        canvas.drawCircle(lastX, lastY, 6.2f * density, haloPaint)

        val dotPaint = Paint(Paint.ANTI_ALIAS_FLAG).apply {
            color = accentColor
            style = Paint.Style.FILL
        }
        canvas.drawCircle(lastX, lastY, 2.8f * density, dotPaint)

        // Label hari tipis di bawah sumbu
        if (labels.isNotEmpty()) {
            val labelPaint = Paint(Paint.ANTI_ALIAS_FLAG).apply {
                typeface = REGULAR_TYPEFACE
                textSize = 8.5f * density
                textAlign = Paint.Align.CENTER
            }
            val mutedColor = if (isDark) Color.parseColor("#767082") else Color.parseColor("#8D8696")
            val activeLabelColor = if (isDark) Color.parseColor("#E6E0EC") else Color.parseColor("#29222E")
            val labelY = height - 2.5f * density
            for (i in 0 until count) {
                val text = labels.getOrNull(i) ?: ""
                if (text.isEmpty()) continue
                labelPaint.color = if (i == count - 1) activeLabelColor else mutedColor
                canvas.drawText(text, xs[i], labelY, labelPaint)
            }
        }

        return bitmap
    }

    /**
     * Cincin progres minimalis (ala Charging / Daily Goal) dengan angka
     * persentase ringan di tengah dan tick halus di sekeliling jalur.
     */
    fun drawArcGauge(
        context: Context,
        percent: Int,
        isDark: Boolean,
        accentColor: Int = Color.parseColor("#FFC546"),
        sizeDp: Int = 92,
    ): Bitmap {
        val density = context.resources.displayMetrics.density.coerceIn(1.5f, 3.5f)
        val size = (sizeDp * density).toInt().coerceAtLeast(100)
        val bitmap = Bitmap.createBitmap(size, size, Bitmap.Config.ARGB_8888)
        val canvas = Canvas(bitmap)

        val clamped = percent.coerceIn(0, 100)
        val center = size / 2f
        val ringWidth = 5.5f * density
        val inset = ringWidth + 5f * density
        val arcRect = RectF(inset, inset, size - inset, size - inset)

        // Jalur latar halus
        val trackPaint = Paint(Paint.ANTI_ALIAS_FLAG).apply {
            color = if (isDark) Color.parseColor("#221F2B") else Color.parseColor("#ECE8E2")
            style = Paint.Style.STROKE
            strokeWidth = ringWidth
            strokeCap = Paint.Cap.ROUND
        }
        canvas.drawArc(arcRect, -90f, 360f, false, trackPaint)

        // Tick penanda kecil di bagian dalam cincin untuk rasa presisi
        val tickPaint = Paint(Paint.ANTI_ALIAS_FLAG).apply {
            color = if (isDark) Color.argb(38, 255, 255, 255) else Color.argb(34, 41, 34, 46)
            strokeWidth = 1f * density
            strokeCap = Paint.Cap.ROUND
        }
        val innerR1 = (size / 2f) - inset - 5.5f * density
        val innerR2 = innerR1 - 3f * density
        for (deg in 0 until 360 step 15) {
            val rad = Math.toRadians(deg.toDouble())
            canvas.drawLine(
                center + (innerR1 * cos(rad)).toFloat(),
                center + (innerR1 * sin(rad)).toFloat(),
                center + (innerR2 * cos(rad)).toFloat(),
                center + (innerR2 * sin(rad)).toFloat(),
                tickPaint,
            )
        }

        // Busur progres menyala
        if (clamped > 0) {
            val sweep = max(12f, clamped * 3.6f)
            val progressPaint = Paint(Paint.ANTI_ALIAS_FLAG).apply {
                color = accentColor
                style = Paint.Style.STROKE
                strokeWidth = ringWidth
                strokeCap = Paint.Cap.ROUND
            }
            canvas.drawArc(arcRect, -90f, sweep, false, progressPaint)
        }

        // Angka persentase tipis di tengah cincin
        val textPaint = Paint(Paint.ANTI_ALIAS_FLAG).apply {
            typeface = LIGHT_TYPEFACE
            color = if (isDark) Color.parseColor("#F6F1F8") else Color.parseColor("#1D1922")
            textSize = 20f * density
            textAlign = Paint.Align.CENTER
        }
        val metrics = textPaint.fontMetrics
        val baseline = center - (metrics.ascent + metrics.descent) / 2f
        canvas.drawText("$clamped%", center, baseline, textPaint)

        return bitmap
    }

    /**
     * Strip lingkaran harian minimalis untuk widget Streak (5 hari terakhir).
     */
    fun drawStreakStrip(
        context: Context,
        mask: String,
        labels: List<String>,
        showLabels: Boolean,
        isDark: Boolean,
        accentColor: Int = Color.parseColor("#FFC546"),
        widthDp: Int = 240,
        heightDp: Int = 44,
    ): Bitmap {
        val density = context.resources.displayMetrics.density.coerceIn(1.5f, 3.5f)
        val width = (widthDp * density).toInt().coerceAtLeast(120)
        val height = (heightDp * density).toInt().coerceAtLeast(28)
        val bitmap = Bitmap.createBitmap(width, height, Bitmap.Config.ARGB_8888)
        val canvas = Canvas(bitmap)

        val count = 5
        val slotW = width.toFloat() / count
        val radius = (if (showLabels) 10.5f else 9.0f) * density
        val cy = if (showLabels) radius + 3f * density else height / 2f

        // Garis penghubung tipis di belakang lingkaran streak (ala 09A)
        val bridgePaint = Paint(Paint.ANTI_ALIAS_FLAG).apply {
            color = if (isDark) Color.parseColor("#2B2736") else Color.parseColor("#EAE1CA")
            strokeWidth = 2.0f * density
            style = Paint.Style.STROKE
            strokeCap = Paint.Cap.ROUND
        }
        val firstCx = slotW * 0.5f
        val lastCx = slotW * (count - 0.5f)
        canvas.drawLine(firstCx, cy, lastCx, cy, bridgePaint)

        val doneFill = Paint(Paint.ANTI_ALIAS_FLAG).apply {
            color = accentColor
            style = Paint.Style.FILL
        }
        val pendingBgFill = Paint(Paint.ANTI_ALIAS_FLAG).apply {
            color = if (isDark) Color.parseColor("#111016") else Color.parseColor("#FFFDF9")
            style = Paint.Style.FILL
        }
        val checkPaint = Paint(Paint.ANTI_ALIAS_FLAG).apply {
            color = Color.parseColor("#141218")
            strokeWidth = 1.8f * density
            style = Paint.Style.STROKE
            strokeCap = Paint.Cap.ROUND
            strokeJoin = Paint.Join.ROUND
        }
        val pendingStroke = Paint(Paint.ANTI_ALIAS_FLAG).apply {
            color = if (isDark) Color.parseColor("#353042") else Color.parseColor("#DCD5C7")
            strokeWidth = 1.5f * density
            style = Paint.Style.STROKE
        }
        val todayStroke = Paint(Paint.ANTI_ALIAS_FLAG).apply {
            color = accentColor
            strokeWidth = 1.9f * density
            style = Paint.Style.STROKE
        }
        val labelPaint = Paint(Paint.ANTI_ALIAS_FLAG).apply {
            typeface = REGULAR_TYPEFACE
            textSize = 9.5f * density
            textAlign = Paint.Align.CENTER
        }
        val mutedText = if (isDark) Color.parseColor("#7D7789") else Color.parseColor("#857E8F")
        val todayText = if (isDark) Color.parseColor("#F6F1F8") else Color.parseColor("#1D1922")

        for (i in 0 until count) {
            val cx = slotW * (i + 0.5f)
            val done = i < mask.length && mask[i] == '1'
            val isToday = i == count - 1

            when {
                done -> {
                    canvas.drawCircle(cx, cy, radius, doneFill)
                    val s = radius * 0.42f
                    val check = Path().apply {
                        moveTo(cx - s, cy + s * 0.05f)
                        lineTo(cx - s * 0.15f, cy + s * 0.85f)
                        lineTo(cx + s * 1.15f, cy - s * 0.7f)
                    }
                    canvas.drawPath(check, checkPaint)
                }
                isToday -> {
                    canvas.drawCircle(cx, cy, radius, pendingBgFill)
                    canvas.drawCircle(cx, cy, radius, todayStroke)
                    val dot = Paint(Paint.ANTI_ALIAS_FLAG).apply {
                        color = accentColor
                        style = Paint.Style.FILL
                    }
                    canvas.drawCircle(cx, cy, 2.3f * density, dot)
                }
                else -> {
                    canvas.drawCircle(cx, cy, radius, pendingBgFill)
                    canvas.drawCircle(cx, cy, radius, pendingStroke)
                }
            }

            if (showLabels) {
                val label = labels.getOrNull(i) ?: ""
                labelPaint.color = if (isToday) todayText else mutedText
                canvas.drawText(label, cx, height - 2f * density, labelPaint)
            }
        }

        return bitmap
    }
}
