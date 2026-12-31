package org.openarray30.android

import android.annotation.SuppressLint
import android.content.Context
import android.graphics.Canvas
import android.graphics.Paint
import android.graphics.Rect
import android.graphics.RectF
import android.view.GestureDetector
import android.view.MotionEvent
import android.view.View

/** 候選字與下方的行列字根。[wraps] 為 true 時換行排列，否則排成一列。 */
@SuppressLint("ViewConstructor")
class CandidateListView(
    context: Context,
    private val wraps: Boolean,
    private val onChoose: (Int) -> Unit,
) : View(context) {
    class Item(val text: String, val annotation: String?)

    var items: List<Item> = emptyList()
        set(value) {
            field = value
            pressedIndex = -1
            requestLayout()
            invalidate()
        }
    /** 第一個候選就是空白鍵會送出的字，以強調色顯示。 */
    var emphasizesFirst = false

    private var bounds: List<RectF> = emptyList()
    private var pressedIndex = -1
    private val density = resources.displayMetrics.density
    private val rowHeight = resources.getDimension(R.dimen.candidate_height)
    private val textPaint = Paint(Paint.ANTI_ALIAS_FLAG).apply {
        textAlign = Paint.Align.CENTER
        textSize = 21 * density
    }
    private val annotationPaint = Paint(Paint.ANTI_ALIAS_FLAG).apply {
        textAlign = Paint.Align.CENTER
        textSize = 11 * density
        color = context.getColor(R.color.secondary_text)
    }
    private val pressedPaint = Paint().apply { color = context.getColor(R.color.pressed_key) }
    private val visible = Rect()

    private val gestures = GestureDetector(context, object : GestureDetector.SimpleOnGestureListener() {
        override fun onDown(e: MotionEvent): Boolean {
            pressedIndex = indexAt(e.x, e.y)
            invalidate()
            return pressedIndex >= 0
        }

        override fun onSingleTapUp(e: MotionEvent): Boolean {
            val index = indexAt(e.x, e.y)
            if (index >= 0) onChoose(index)
            return true
        }
    }).apply { setIsLongpressEnabled(false) }

    private fun indexAt(x: Float, y: Float) = bounds.indexOfFirst { it.contains(x, y) }

    override fun onMeasure(widthSpec: Int, heightSpec: Int) {
        val limit = if (wraps) MeasureSpec.getSize(widthSpec).toFloat() else Float.MAX_VALUE
        var x = 0f
        var y = 0f
        var right = 0f
        bounds = items.map { item ->
            val content = maxOf(
                textPaint.measureText(item.text), item.annotation?.let(annotationPaint::measureText) ?: 0f)
            val width = maxOf(content + 20 * density, 44 * density).coerceAtMost(limit)
            if (x > 0 && x + width > limit) {
                x = 0f
                y += rowHeight
            }
            RectF(x, y, x + width, y + rowHeight).also {
                x = it.right
                right = maxOf(right, x)
            }
        }
        setMeasuredDimension(
            if (wraps) limit.toInt() else right.toInt(), (y + rowHeight).toInt())
    }

    override fun onDraw(canvas: Canvas) {
        canvas.getClipBounds(visible)
        val clip = RectF(visible)
        bounds.forEachIndexed { index, box ->
            if (!RectF.intersects(clip, box)) return@forEachIndexed
            val item = items[index]
            if (index == pressedIndex) canvas.drawRect(box, pressedPaint)
            textPaint.color =
                context.getColor(if (index == 0 && emphasizesFirst) R.color.accent else R.color.text)
            val middle = box.centerY() - (textPaint.ascent() + textPaint.descent()) / 2
            if (item.annotation == null) {
                canvas.drawText(item.text, box.centerX(), middle, textPaint)
            } else {
                canvas.drawText(item.text, box.centerX(), middle - rowHeight * 0.15f, textPaint)
                canvas.drawText(
                    item.annotation, box.centerX(), box.bottom - rowHeight * 0.12f, annotationPaint)
            }
        }
    }

    @SuppressLint("ClickableViewAccessibility")
    override fun onTouchEvent(event: MotionEvent): Boolean {
        val handled = gestures.onTouchEvent(event)
        if (event.actionMasked == MotionEvent.ACTION_UP || event.actionMasked == MotionEvent.ACTION_CANCEL) {
            pressedIndex = -1
            invalidate()
        }
        return handled
    }
}
