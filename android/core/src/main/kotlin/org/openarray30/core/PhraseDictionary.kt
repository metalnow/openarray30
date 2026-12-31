package org.openarray30.core

/** 一個候選，以及它用掉開頭的幾個鍵。 */
data class Conversion(val text: String, val keyCount: Int)

/**
 * 注音詞庫與轉換。輸入是沒有分隔的注音鍵，聲調可省略；有打聲調就必須相符。
 *
 * 檔案格式見 Tools/build-phrases.py。內容保持原始位元組並以二分搜尋查詢。
 * 與 macOS 版的 PhraseDictionary.swift 行為一致。
 */
class PhraseDictionary(private val bytes: ByteArray) {
    private class Entry(val code: String, val text: String, val score: Int)
    private class Segment(val end: Int, val entries: List<Entry>)

    private val lineStarts: IntArray

    init {
        var starts = IntArray(1 shl 18)
        var count = 0
        var isLineStart = true
        for (index in bytes.indices) {
            val byte = bytes[index]
            if (isLineStart && byte != COMMENT && byte != NEWLINE) {
                if (count == starts.size) starts = starts.copyOf(count * 2)
                starts[count++] = index
            }
            isLineStart = byte == NEWLINE
        }
        lineStarts = starts.copyOf(count)
    }

    /** 開頭可能的轉換，依建議順序排列：最佳整句，再來是由長到短的詞與單字。 */
    fun conversions(keys: String): List<Conversion> {
        val single = Zhuyin.isSingleTonelessSyllable(keys)
        val result = ArrayList<Conversion>()
        if (!single) bestConversion(keys)?.let(result::add)
        for (segment in segments(0, keys).asReversed()) {
            val entries =
                if (single && segment.end == keys.length) tone1First(segment.entries) else segment.entries
            entries.mapTo(result) { Conversion(it.text, segment.end) }
        }
        return result.distinctBy { it.text }
    }

    /** 以詞頻找出分數最好的斷詞。開頭能轉換多遠就轉換多遠。 */
    private fun bestConversion(keys: String): Conversion? {
        val best = arrayOfNulls<Pair<Int, String>>(keys.length + 1)
        best[0] = 0 to ""
        for (start in keys.indices) {
            val (score, text) = best[start] ?: continue
            for (segment in segments(start, keys)) {
                val top = segment.entries.first()
                val total = score + top.score
                val current = best[segment.end]
                if (current == null || total < current.first) best[segment.end] = total to text + top.text
            }
        }
        val end = best.indexOfLast { it != null }
        return if (end > 0) Conversion(best[end]!!.second, end) else null
    }

    /** 沒打聲調時先列常用的一聲字，其餘依常用度；兩個字以上的詞（ㄒㄧㄢ → 西安）排在第二。 */
    private fun tone1First(entries: List<Entry>): List<Entry> {
        val (characters, words) = entries.partition { it.text.codePointCount(0, it.text.length) == 1 }
        val (first, rest) =
            characters.partition { it.score < COMMON_SCORE && it.code.none(Zhuyin::isTone) }
        val ordered = first + rest
        return ordered.take(1) + words + ordered.drop(1)
    }

    /** 從 [start] 開始的所有詞，依結束位置由短到長；每組依常用度排列。 */
    private fun segments(start: Int, keys: String): List<Segment> {
        val result = ArrayList<Segment>()
        val plain = StringBuilder()
        for (index in start until keys.length) {
            if (Zhuyin.isTone(keys[index])) {
                // 詞不會以聲調開頭。
                if (plain.isEmpty()) break
            } else {
                plain.append(keys[index])
            }
            val first = lowerBound(plain)
            if (first == lineStarts.size || compare(first, plain) != 0) break
            val typed = keys.substring(start, index + 1)
            val entries = entries(plain, first).filter { matches(it.code, typed) }
            if (entries.isNotEmpty()) result.add(Segment(index + 1, entries))
        }
        return result
    }

    private fun entries(plain: CharSequence, first: Int): List<Entry> {
        val result = ArrayList<Entry>()
        for (index in first until lineStarts.size) {
            val start = lineStarts[index]
            if (compare(index, plain) != 0 || bytes[start + plain.length] != TAB) break
            var end = start
            while (end < bytes.size && bytes[end] != NEWLINE) end++
            val fields = String(bytes, start, end - start, Charsets.UTF_8).split('\t')
            result.add(Entry(fields[1], fields[2], fields[3].toInt()))
        }
        return result
    }

    /** 比較某一行的開頭與 [plain]；開頭相同時傳回 0。 */
    private fun compare(line: Int, plain: CharSequence): Int {
        val start = lineStarts[line]
        for (offset in plain.indices) {
            // 較短的字碼會先遇到 tab，比任何鍵都小。
            val difference = bytes[start + offset] - plain[offset].code
            if (difference != 0) return difference
        }
        return 0
    }

    private fun lowerBound(plain: CharSequence): Int {
        var low = 0
        var high = lineStarts.size
        while (low < high) {
            val middle = (low + high) ushr 1
            if (compare(middle, plain) < 0) low = middle + 1 else high = middle
        }
        return low
    }

    companion object {
        private const val TAB = '\t'.code.toByte()
        private const val NEWLINE = '\n'.code.toByte()
        private const val COMMENT = '#'.code.toByte()
        private const val COMMON_SCORE = 6500

        /** 省略的聲調可以是任何一聲，打出來的必須一致。 */
        internal fun matches(code: String, typed: String): Boolean {
            var index = 0
            for (key in code) {
                val next = typed.getOrNull(index)
                if (next == key) index++
                else if (!Zhuyin.isTone(key) || (next != null && Zhuyin.isTone(next))) return false
            }
            return index == typed.length
        }
    }
}
