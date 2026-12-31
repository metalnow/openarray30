package org.openarray30.core

/** OpenVanilla `.cin` 格式的對照表。 */
class CinTable(bytes: ByteArray) {
    /** 字根鍵 → 顯示名稱（例如 `c` → `3⇣`）。 */
    val keyNames = HashMap<Char, String>()
    private val values = LinkedHashMap<String, MutableList<String>>()

    /** 依檔案順序排列、不重複的字碼。 */
    val codes: Set<String> get() = values.keys

    init {
        var section = ""
        bytes.inputStream().bufferedReader().forEachLine { line ->
            val fields = line.trim().split(whitespace, 2)
            if (fields.size < 2) return@forEachLine
            val (key, value) = fields
            when {
                key == "%chardef" || key == "%keyname" -> section = if (value == "begin") key else ""
                // `#` 開頭是註解，除非它正在定義 `#` 這個鍵（例如 `# ＃`）。
                key.startsWith("#") && (key.length > 1 || value.length > 1) -> Unit
                section == "%keyname" -> if (key.length == 1) keyNames[key[0]] = value
                section == "%chardef" -> values.getOrPut(key) { ArrayList(1) }.add(value)
            }
        }
    }

    fun lookup(code: String): List<String> = values[code] ?: emptyList()

    fun displayName(code: String): String =
        code.map { keyNames[it] ?: it.toString() }.joinToString("")

    private companion object {
        val whitespace = Regex("[ \t]+")
    }
}
