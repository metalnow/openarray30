package org.openarray30.core

/** 標準（大千）注音鍵盤。 */
object Zhuyin {
    private const val KEYS = "1qaz2wsxedcrfv5tgbyhnujm8ik,9ol.0p;/-3467"
    private const val SYMBOLS = "ㄅㄆㄇㄈㄉㄊㄋㄌㄍㄎㄏㄐㄑㄒㄓㄔㄕㄖㄗㄘㄙㄧㄨㄩㄚㄛㄜㄝㄞㄟㄠㄡㄢㄣㄤㄥㄦˇˋˊ˙"
    private const val TONES = "3467"

    /** 各鍵屬於聲母、介音、韻母或聲調。 */
    private fun slot(key: Char): Int = when (KEYS.indexOf(key)) {
        in 0..20 -> 0
        in 21..23 -> 1
        in 24..36 -> 2
        else -> 3
    }

    fun isKey(key: Char) = key in KEYS
    fun isTone(key: Char) = key in TONES
    fun symbol(key: Char): String = SYMBOLS[KEYS.indexOf(key)].toString()
    fun display(keys: String): String = keys.map { SYMBOLS[KEYS.indexOf(it)] }.joinToString("")

    fun isSingleTonelessSyllable(keys: String): Boolean =
        keys.none(::isTone) && keys.zipWithNext().all { (a, b) -> slot(a) < slot(b) }
}
