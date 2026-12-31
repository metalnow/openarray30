package org.openarray30.core

/** 行列字根的顯示方式：`3⇣0⇡7⇡`、`CPU`，或兩者都顯示。 */
enum class RootStyle { POSITION, LETTER, BOTH }

/** 反查：由字找出行列的拆碼、簡碼與特別碼。 */
class ArrayRoots(private val main: CinTable, shortCode: CinTable, special: CinTable) {
    private val codes = HashMap<String, MutableList<String>>()
    private val shortCodes = HashMap<String, String>()
    private val specialCodes = HashMap<String, String>()

    init {
        for (code in special.codes) {
            for (char in special.lookup(code)) specialCodes.putIfAbsent(char, code)
        }
        for (code in main.codes) {
            if (code.last().isDigit()) continue
            for (char in main.lookup(code)) codes.getOrPut(char) { ArrayList(1) }.add(code)
        }
        for (code in shortCode.codes) {
            for (char in shortCode.lookup(code)) {
                if (char != EMPTY_SLOT) shortCodes.putIfAbsent(char, code)
            }
        }
    }

    /** 完整拆碼（不含特別碼）。多種拆法時，最長的排在最前面。 */
    fun fullCodes(char: String): List<String> {
        val all = codes[char] ?: return emptyList()
        return all.filter { it != specialCodes[char] }.ifEmpty { all }.sortedByDescending { it.length }
    }

    fun specialCode(char: String): String? = specialCodes[char]

    fun format(code: String, style: RootStyle): String = when (style) {
        RootStyle.POSITION -> main.displayName(code)
        RootStyle.LETTER -> code.uppercase()
        RootStyle.BOTH -> "${main.displayName(code)} ${code.uppercase()}"
    }

    /** 候選字旁的簡短註記。詞會逐字列出，查不到的字以 `—` 表示。 */
    fun annotation(text: String, style: RootStyle): String? {
        val characters = text.characters()
        // 詞裡若同時顯示兩種寫法會太長，只留鍵位。
        val used = if (characters.size > 1 && style == RootStyle.BOTH) RootStyle.POSITION else style
        val parts = characters.map { char -> fullCodes(char).firstOrNull()?.let { format(it, used) } }
        if (parts.all { it == null }) return null
        return parts.joinToString(" · ") { it ?: "—" }
    }

    /** 送字後的學習提示，例如 `溫　3⇣0⇡7⇡ CPU　簡碼 3⇣0⇣ C/　特別碼 7⇡3⇣ UC`。 */
    fun explanation(text: String, style: RootStyle): String? {
        if (text.characters().size > 1) return annotation(text, style)?.let { "$text　$it" }
        val full = fullCodes(text).ifEmpty { return null }
        return buildList {
            add(text)
            add(full.joinToString("、") { format(it, style) })
            shortCodes[text]?.let { add("簡碼 ${format(it, style)}") }
            specialCodes[text]?.let { add("特別碼 ${format(it, style)}") }
        }.joinToString("　")
    }

    companion object {
        const val EMPTY_SLOT = "⎔"
    }
}

/** 以 Unicode 字元（而非 UTF-16 單位）拆開；罕用字會佔兩個單位。 */
fun String.characters(): List<String> =
    codePoints().toArray().map { String(Character.toChars(it)) }
