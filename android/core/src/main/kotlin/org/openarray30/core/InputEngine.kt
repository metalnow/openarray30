package org.openarray30.core

enum class InputMode { ARRAY, ZHUYIN }

data class EngineOptions(
    val associates: Boolean = true,
    val showsRoots: Boolean = true,
    val rootStyle: RootStyle = RootStyle.BOTH,
)

/**
 * 觸控鍵盤用的輸入狀態。候選字以點選為主，所以沒有選字鍵與分頁。
 *
 * 會送出文字的操作傳回該文字；傳回 null 代表這個鍵應交給應用程式處理。
 */
class InputEngine(private val data: LanguageData) {
    var options = EngineOptions()
    var mode = InputMode.ARRAY
        private set

    /** 送字後的字根提示，或錯誤訊息。 */
    var hint: String? = null
        private set
    var candidates: List<Conversion> = emptyList()
        private set

    private var keys = ""

    val isComposing: Boolean get() = keys.isNotEmpty()

    /** 尚未送出、要在應用程式裡加底線顯示的字根或注音。 */
    val composingText: String
        get() = if (mode == InputMode.ARRAY) data.array.displayName(keys) else Zhuyin.display(keys)

    /** 候選字下方的行列字根。行列模式打的就是字根，不必重複。 */
    fun annotation(candidate: Conversion): String? {
        if (!options.showsRoots || mode == InputMode.ARRAY) return null
        if (candidate.text.characters().size > MAXIMUM_ANNOTATED_LENGTH) return null
        return data.roots.annotation(candidate.text, options.rootStyle)
    }

    fun reset() {
        keys = ""
        hint = null
        candidates = emptyList()
    }

    fun switchMode(newMode: InputMode) {
        reset()
        mode = newMode
    }

    fun type(key: Char) {
        hint = null
        when (mode) {
            InputMode.ARRAY -> {
                // 第五鍵只能是罕用字的 `i`。
                val fits = keys.length < ARRAY_KEYS || (keys.length == ARRAY_KEYS && key == 'i')
                if (fits) keys += key
            }
            InputMode.ZHUYIN -> {
                if (Zhuyin.isTone(key)) {
                    if (keys.isEmpty()) return
                    if (Zhuyin.isTone(keys.last())) keys = keys.dropLast(1)
                }
                if (keys.length < MAXIMUM_ZHUYIN_KEYS) keys += key
            }
        }
        updateCandidates()
    }

    fun choose(index: Int): String {
        val chosen = candidates[index]
        val remaining = if (isComposing) keys.drop(chosen.keyCount) else ""
        return commit(chosen.text, remaining, explains = true)
    }

    /** 空白鍵：送出第一個候選；沒有在輸入時就是空白。 */
    fun space(): String? {
        if (!isComposing) {
            reset()
            return null
        }
        val first = candidates.firstOrNull()
        if (first == null) {
            hint = "無此字"
            return ""
        }
        // 行列打完整字根送出的字不必再提示字根。
        val explains = mode == InputMode.ZHUYIN || keys !in data.roots.fullCodes(first.text)
        return commit(first.text, keys.drop(first.keyCount), explains)
    }

    /** 標點或其他符號：先送出輸入中的字。無法轉換時不接受。 */
    fun symbol(text: String): String {
        if (!isComposing) {
            reset()
            return text
        }
        val first = candidates.firstOrNull()
        if (first == null || first.keyCount < keys.length) {
            hint = "無此字"
            return ""
        }
        reset()
        return first.text + text
    }

    /** @return 是否已處理；false 代表應刪除應用程式裡的文字。 */
    fun backspace(): Boolean {
        if (!isComposing) {
            reset()
            return false
        }
        hint = null
        keys = keys.dropLast(1)
        updateCandidates()
        return true
    }

    private fun commit(text: String, remaining: String, explains: Boolean): String {
        val typed = keys
        reset()
        if (options.showsRoots) {
            hint = if (explains) data.roots.explanation(text, options.rootStyle) else specialHint(text, typed)
        }
        if (remaining.isNotEmpty()) {
            keys = remaining
            updateCandidates()
        } else if (options.associates) {
            candidates = data.associatedPhrases.lookup(text.characters().last()).map { Conversion(it, 0) }
        }
        return text
    }

    private fun specialHint(text: String, typed: String): String? {
        val special = data.roots.specialCode(text) ?: return null
        return if (special == typed) null else "$text　特別碼 ${data.roots.format(special, options.rootStyle)}"
    }

    private fun updateCandidates() {
        candidates = when {
            keys.isEmpty() -> emptyList()
            mode == InputMode.ZHUYIN -> data.zhuyinPhrases.conversions(keys)
            else ->
                // 完整字碼優先，空白鍵才會送出它；再來是簡碼與詞彙。
                (data.array.lookup(keys) + data.arrayShortCode.lookup(keys) + data.arrayPhrase.lookup(keys))
                    .filter { it != ArrayRoots.EMPTY_SLOT }
                    .distinct()
                    .map { Conversion(it, keys.length) }
        }
    }

    private companion object {
        const val ARRAY_KEYS = 4
        const val MAXIMUM_ZHUYIN_KEYS = 60
        const val MAXIMUM_ANNOTATED_LENGTH = 4
    }
}
