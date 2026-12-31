package org.openarray30.android

import android.annotation.SuppressLint
import android.content.Context
import android.graphics.Canvas
import android.graphics.Paint
import android.graphics.RectF
import android.os.SystemClock
import android.view.HapticFeedbackConstants
import android.view.MotionEvent
import android.view.View
import android.view.ViewConfiguration

/** 畫出整個鍵盤。放開手指時觸發；第二指按下時會先送出前一指的鍵，快打才不會漏字。 */
@SuppressLint("ViewConstructor")
class KeyboardView(context: Context, private val onKey: (KeyAction) -> Unit) : View(context) {
    private class PlacedKey(val key: Key, val bounds: RectF)

    var onLongPressSpace: () -> Unit = {}
    var vibrates = true
    var rows: List<List<Key>> = emptyList()
        set(value) {
            if (field == value) return
            field = value
            placeKeys()
            invalidate()
        }

    private var placed: List<PlacedKey> = emptyList()
    private var pressed: PlacedKey? = null
    private var pointerId = -1
    /** 長按已經觸發過，放開時不再送出。 */
    private var consumed = false

    private val density = resources.displayMetrics.density
    private val gap = 2.5f * density
    private val radius = 6 * density
    private val background = Paint(Paint.ANTI_ALIAS_FLAG)
    private val label = Paint(Paint.ANTI_ALIAS_FLAG).apply { textAlign = Paint.Align.CENTER }
    private val detail = Paint(Paint.ANTI_ALIAS_FLAG).apply {
        textAlign = Paint.Align.CENTER
        color = context.getColor(R.color.secondary_text)
    }

    private val longPress = Runnable {
        when (pressed?.key?.action) {
            KeyAction.Backspace -> startRepeating()
            KeyAction.Space -> {
                consumed = true
                onLongPressSpace()
            }
            else -> Unit
        }
    }

    private val repeat = object : Runnable {
        override fun run() {
            consumed = true
            onKey(KeyAction.Backspace)
            postDelayed(this, REPEAT_INTERVAL)
        }
    }

    private fun startRepeating() = repeat.run()

    override fun onMeasure(widthSpec: Int, heightSpec: Int) = setMeasuredDimension(
        MeasureSpec.getSize(widthSpec), resources.getDimensionPixelSize(R.dimen.keyboard_height))

    override fun onSizeChanged(w: Int, h: Int, oldW: Int, oldH: Int) = placeKeys()

    private fun placeKeys() {
        cancelPress()
        if (width == 0 || rows.isEmpty()) return
        val rowHeight = height.toFloat() / rows.size
        // 各列以最寬的一列為準，較短的列置中，鍵的寬度才會一致。
        val widest = rows.dropLast(1).maxOf { row -> row.sumOf { it.weight.toDouble() } }.toFloat()
        placed = rows.flatMapIndexed { index, row ->
            val total = row.sumOf { it.weight.toDouble() }.toFloat()
            val unit = width / if (index == rows.lastIndex) total else widest
            var x = (width - total * unit) / 2
            row.map { key ->
                val bounds = RectF(x, index * rowHeight, x + key.weight * unit, (index + 1) * rowHeight)
                x = bounds.right
                PlacedKey(key, bounds)
            }
        }
    }

    override fun onDraw(canvas: Canvas) {
        for (item in placed) {
            val bounds = RectF(item.bounds).apply { inset(gap, gap) }
            background.color = context.getColor(
                when {
                    item === pressed -> R.color.pressed_key
                    item.key.isFunction && item.key.action != KeyAction.Space -> R.color.function_key
                    else -> R.color.key
                })
            canvas.drawRoundRect(bounds, radius, radius, background)
            label.color = context.getColor(R.color.text)
            label.textSize = minOf(bounds.height() * 0.42f, 20 * density)
            val labelWidth = label.measureText(item.key.label)
            val available = bounds.width() * 0.9f
            if (labelWidth > available) label.textSize *= available / labelWidth
            val center = bounds.centerY() - (label.ascent() + label.descent()) / 2
            val small = item.key.detail
            if (small == null) {
                canvas.drawText(item.key.label, bounds.centerX(), center, label)
            } else {
                detail.textSize = minOf(bounds.height() * 0.26f, 12 * density)
                canvas.drawText(item.key.label, bounds.centerX(), center - bounds.height() * 0.14f, label)
                canvas.drawText(small, bounds.centerX(), bounds.bottom - bounds.height() * 0.12f, detail)
            }
        }
    }

    private fun keyAt(x: Float, y: Float): PlacedKey? = placed.find { it.bounds.contains(x, y) }

    /** 測試與螢幕報讀用。 */
    fun boundsOf(action: KeyAction): RectF? = placed.find { it.key.action == action }?.bounds

    @SuppressLint("ClickableViewAccessibility")
    override fun onTouchEvent(event: MotionEvent): Boolean {
        when (event.actionMasked) {
            MotionEvent.ACTION_DOWN, MotionEvent.ACTION_POINTER_DOWN -> {
                release()
                val index = event.actionIndex
                pointerId = event.getPointerId(index)
                pressed = keyAt(event.getX(index), event.getY(index))
                if (pressed != null) {
                    if (vibrates) performHapticFeedback(HapticFeedbackConstants.KEYBOARD_TAP)
                    postDelayed(longPress, ViewConfiguration.getLongPressTimeout().toLong())
                }
                invalidate()
            }
            MotionEvent.ACTION_MOVE -> {
                val index = event.findPointerIndex(pointerId)
                if (index >= 0 && !consumed && pressed != null) {
                    // 稍微滑到鄰鍵時，以放開的位置為準。
                    keyAt(event.getX(index), event.getY(index))?.takeIf { it !== pressed }?.let {
                        removeCallbacks(longPress)
                        pressed = it
                        invalidate()
                    }
                }
            }
            MotionEvent.ACTION_UP -> release()
            MotionEvent.ACTION_POINTER_UP ->
                if (event.getPointerId(event.actionIndex) == pointerId) release()
            MotionEvent.ACTION_CANCEL -> cancelPress()
        }
        return true
    }

    private fun release() {
        val action = pressed?.key?.action
        val fires = !consumed
        cancelPress()
        if (action != null && fires) onKey(action)
    }

    private fun cancelPress() {
        removeCallbacks(longPress)
        removeCallbacks(repeat)
        pressed = null
        consumed = false
        invalidate()
    }

    override fun onDetachedFromWindow() {
        cancelPress()
        super.onDetachedFromWindow()
    }

    override fun dispatchHoverEvent(event: MotionEvent): Boolean {
        // 觸控探索：手指移到哪個鍵就報讀哪個鍵，放開時輸入。
        val item = keyAt(event.x, event.y)
        when (event.actionMasked) {
            MotionEvent.ACTION_HOVER_ENTER, MotionEvent.ACTION_HOVER_MOVE ->
                if (item !== pressed) {
                    pressed = item
                    contentDescription = item?.key?.description
                    @Suppress("DEPRECATION")
                    item?.let { announceForAccessibility(it.key.description) }
                    invalidate()
                }
            MotionEvent.ACTION_HOVER_EXIT -> release()
        }
        return true
    }

    /** 模擬點一下某個鍵。 */
    internal fun tap(action: KeyAction) {
        val bounds = checkNotNull(boundsOf(action)) { "找不到按鍵 $action" }
        val now = SystemClock.uptimeMillis()
        for (type in listOf(MotionEvent.ACTION_DOWN, MotionEvent.ACTION_UP)) {
            val event = MotionEvent.obtain(now, now, type, bounds.centerX(), bounds.centerY(), 0)
            onTouchEvent(event)
            event.recycle()
        }
    }

    private companion object {
        const val REPEAT_INTERVAL = 60L
    }
}
