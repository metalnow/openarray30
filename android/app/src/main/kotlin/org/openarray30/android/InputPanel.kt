package org.openarray30.android

import android.annotation.SuppressLint
import android.content.Context
import android.os.Build
import android.util.TypedValue
import android.view.Gravity
import android.view.View
import android.view.WindowInsets
import android.widget.FrameLayout
import android.widget.HorizontalScrollView
import android.widget.LinearLayout
import android.widget.ScrollView
import android.widget.TextView

/** 整個輸入區：提示列、候選列，以及鍵盤或展開後的全部候選字。 */
@SuppressLint("ViewConstructor")
class InputPanel(
    context: Context,
    onKey: (KeyAction) -> Unit,
    onChoose: (Int) -> Unit,
) : LinearLayout(context) {
    val keyboard = KeyboardView(context, onKey)
    val hint = TextView(context)
    val bar = CandidateListView(context, wraps = false, onChoose)
    private val grid = CandidateListView(context, wraps = true, onChoose)
    private val barScroll = HorizontalScrollView(context)
    private val gridScroll = ScrollView(context)
    private val expand = TextView(context)
    private var allItems: () -> List<CandidateListView.Item> = { emptyList() }

    var isExpanded: Boolean = false
        set(value) {
            field = value
            grid.items = if (value) allItems() else emptyList()
            gridScroll.scrollTo(0, 0)
            gridScroll.visibility = if (value) View.VISIBLE else View.GONE
            keyboard.visibility = if (value) View.INVISIBLE else View.VISIBLE
            expand.text = if (value) "▲" else "▼"
            expand.contentDescription = if (value) "收起候選字" else "展開全部候選字"
        }

    init {
        orientation = VERTICAL
        setBackgroundColor(context.getColor(R.color.keyboard))
        val density = resources.displayMetrics.density
        val candidateHeight = resources.getDimensionPixelSize(R.dimen.candidate_height)

        hint.apply {
            setTextColor(context.getColor(R.color.accent))
            setTextSize(TypedValue.COMPLEX_UNIT_DIP, 14f)
            setPadding((10 * density).toInt(), (3 * density).toInt(), (10 * density).toInt(), 0)
            isSingleLine = true
            // 詞的字根可能很長，讓它可以左右捲動。
            setHorizontallyScrolling(true)
        }
        addView(HorizontalScrollView(context).apply {
            isHorizontalScrollBarEnabled = false
            addView(hint)
        }, LayoutParams(LayoutParams.MATCH_PARENT, (24 * density).toInt()))

        barScroll.isHorizontalScrollBarEnabled = false
        barScroll.addView(bar)
        expand.apply {
            gravity = Gravity.CENTER
            setTextColor(context.getColor(R.color.text))
            setTextSize(TypedValue.COMPLEX_UNIT_DIP, 18f)
            setOnClickListener { isExpanded = !isExpanded }
        }
        addView(LinearLayout(context).apply {
            addView(barScroll, LayoutParams(0, LayoutParams.MATCH_PARENT, 1f))
            addView(expand, LayoutParams((44 * density).toInt(), LayoutParams.MATCH_PARENT))
        }, LayoutParams(LayoutParams.MATCH_PARENT, candidateHeight))

        gridScroll.addView(grid)
        addView(FrameLayout(context).apply {
            addView(keyboard)
            addView(gridScroll, FrameLayout.LayoutParams(
                LayoutParams.MATCH_PARENT, resources.getDimensionPixelSize(R.dimen.keyboard_height)))
        })
        isExpanded = false

        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) {
            // 新版 Android 的視窗會延伸到導覽列後面。
            setOnApplyWindowInsetsListener { view, insets ->
                view.setPadding(0, 0, 0, insets.getInsets(WindowInsets.Type.navigationBars()).bottom)
                insets
            }
        }
    }

    /** @param item 依序號產生候選；只有展開時才會產生全部。 */
    fun showCandidates(count: Int, emphasizesFirst: Boolean, item: (Int) -> CandidateListView.Item) {
        allItems = { List(count, item) }
        bar.emphasizesFirst = emphasizesFirst
        grid.emphasizesFirst = emphasizesFirst
        bar.items = List(minOf(count, BAR_LIMIT), item)
        barScroll.scrollTo(0, 0)
        expand.visibility = if (count > 0) View.VISIBLE else View.INVISIBLE
        isExpanded = false
    }

    private companion object {
        const val BAR_LIMIT = 50
    }
}
