package org.openarray30.android

import org.openarray30.core.InputMode
import org.openarray30.core.Zhuyin

sealed interface KeyAction {
    /** 字根或注音鍵。 */
    data class Code(val key: Char) : KeyAction
    /** 直接輸入的文字：標點、數字、英文。 */
    data class Text(val text: String) : KeyAction
    data class Show(val page: Page) : KeyAction
    data object ToggleMode : KeyAction
    data object Shift : KeyAction
    data object Space : KeyAction
    data object Backspace : KeyAction
    data object Enter : KeyAction
}

enum class Page { CHINESE, ENGLISH, SYMBOLS }

/** @property detail 主標籤下方的小字。 */
data class Key(
    val label: String,
    val action: KeyAction,
    val detail: String? = null,
    val weight: Float = 1f,
    /** 唸給螢幕報讀使用者聽的名稱。 */
    val description: String = label,
) {
    val isFunction: Boolean get() = action !is KeyAction.Code && action !is KeyAction.Text
}

object KeyLayout {
    private val arrayRows = listOf("qwertyuiop", "asdfghjkl;", "zxcvbnm,./")
    private val zhuyinRows = listOf("1234567890-", "qwertyuiop", "asdfghjkl;", "zxcvbnm,./")
    private val englishRows = listOf("1234567890", "qwertyuiop", "asdfghjkl")
    private val symbolRows = listOf(
        "1234567890", "，。、；：？！…—～", "「」『』（）《》〈〉", "@#$%&*+-=/", "_\\|'\"()[].",
    )

    fun rows(page: Page, mode: InputMode, shifted: Boolean): List<List<Key>> = when (page) {
        Page.CHINESE -> when (mode) {
            InputMode.ARRAY -> arrayRows.mapIndexed { row, keys ->
                keys.mapIndexed { column, key ->
                    val position = "${(column + 1) % 10}${"↑-↓"[row]}"
                    Key(position, KeyAction.Code(key), detail = key.uppercase())
                }
            }
            InputMode.ZHUYIN -> zhuyinRows.map { keys ->
                keys.map { Key(Zhuyin.symbol(it), KeyAction.Code(it)) }
            }
        } + listOf(bottomRow(page, mode))
        Page.ENGLISH -> {
            fun letter(char: Char): Key {
                val text = if (shifted) char.uppercase() else char.toString()
                return Key(text, KeyAction.Text(text))
            }
            val third = listOf(
                Key(if (shifted) "⬆" else "⇧", KeyAction.Shift, weight = 1.5f, description = "大寫"),
            ) + "zxcvbnm".map(::letter) + Key("'", KeyAction.Text("'"), weight = 1.5f)
            englishRows.map { it.map(::letter) } + listOf(third, bottomRow(page, mode))
        }
        Page.SYMBOLS ->
            symbolRows.map { row -> row.map { Key(it.toString(), KeyAction.Text(it.toString())) } } +
                listOf(bottomRow(page, mode))
    }

    private fun bottomRow(page: Page, mode: InputMode): List<Key> {
        val isArray = mode == InputMode.ARRAY
        val current = if (isArray) "行列" else "注音"
        val modeKey =
            if (page == Page.CHINESE) {
                val other = if (isArray) "注音" else "行列"
                Key(if (isArray) "注" else "行", KeyAction.ToggleMode, weight = 1.2f, description = "切換到$other")
            } else {
                Key("中", KeyAction.Show(Page.CHINESE), weight = 1.2f, description = "中文")
            }
        val (comma, period) = if (page == Page.ENGLISH) "," to "." else "，" to "。"
        return listOf(
            if (page == Page.SYMBOLS) Key("英", KeyAction.Show(Page.ENGLISH), weight = 1.2f, description = "英文")
            else Key("123", KeyAction.Show(Page.SYMBOLS), weight = 1.2f, description = "數字與符號"),
            modeKey,
            if (page == Page.CHINESE) Key("英", KeyAction.Show(Page.ENGLISH), description = "英文")
            else Key(comma, KeyAction.Text(comma)),
            if (page == Page.CHINESE) Key(comma, KeyAction.Text(comma)) else Key(period, KeyAction.Text(period)),
            Key(if (page == Page.CHINESE) current else "空白", KeyAction.Space, weight = 2.6f, description = "空白"),
        ) + (if (page == Page.CHINESE) listOf(Key(period, KeyAction.Text(period))) else emptyList()) + listOf(
            Key("⌫", KeyAction.Backspace, weight = 1.3f, description = "刪除"),
            Key("⏎", KeyAction.Enter, weight = 1.3f, description = "換行"),
        )
    }
}
