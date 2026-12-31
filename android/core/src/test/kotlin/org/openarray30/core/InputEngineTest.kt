package org.openarray30.core

import java.io.File
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNotNull
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Test

class InputEngineTest {
    private fun engine(mode: InputMode, options: EngineOptions = EngineOptions()) =
        InputEngine(data).also {
            it.switchMode(mode)
            it.options = options
        }

    private fun InputEngine.typeAll(keys: String) = apply { keys.forEach(::type) }
    private val InputEngine.texts get() = candidates.map { it.text }

    @Test fun arrayFullCode() {
        val e = engine(InputMode.ARRAY).typeAll("lplh")
        assertEquals("9-0⇡9-6-", e.composingText)
        assertEquals("的", e.space())
        assertFalse(e.isComposing)
        assertNull(e.hint)
    }

    @Test fun arrayShortCodeExplainsRoots() {
        val e = engine(InputMode.ARRAY).typeAll("c/")
        assertFalse("⎔" in e.texts)
        assertEquals("溫", e.choose(e.texts.indexOf("溫")))
        assertTrue(e.hint!!, e.hint!!.startsWith("溫　3⇣0⇡7⇡ CPU"))
    }

    @Test fun arraySpecialCodeHint() {
        val e = engine(InputMode.ARRAY).typeAll("cpu")
        assertEquals("溫", e.space())
        assertEquals("溫　特別碼 7⇡3⇣ UC", e.hint)
    }

    @Test fun arrayPhrase() = assertTrue("米糕" in engine(InputMode.ARRAY).typeAll(",,,").texts)

    @Test fun arrayFifthKeyIsOnlyI() {
        val e = engine(InputMode.ARRAY).typeAll("aaaab")
        assertEquals("1-1-1-1-", e.composingText)
        e.type('i')
        assertEquals("1-1-1-1-8⇡", e.composingText)
    }

    @Test fun zhuyinTonelessPhrase() {
        val e = engine(InputMode.ZHUYIN).typeAll("28vul")
        assertEquals("ㄉㄚㄒㄧㄠ", e.composingText)
        assertEquals("大小", e.texts.first())
        assertNotNull(e.annotation(e.candidates.first()))
        assertEquals("大小", e.space())
        assertTrue(e.hint!!.startsWith("大小　"))
    }

    @Test fun zhuyinSentence() {
        assertEquals("我們今天", engine(InputMode.ZHUYIN).typeAll("jiaprupwu0").texts.first())
        assertEquals("我們今天", engine(InputMode.ZHUYIN).typeAll("ji3ap6rupwu0").texts.first())
    }

    @Test fun zhuyinPartialChoiceKeepsRest() {
        val e = engine(InputMode.ZHUYIN).typeAll("284vul3")
        assertEquals("大", e.choose(e.texts.indexOf("大")))
        assertEquals("ㄒㄧㄠˇ", e.composingText)
        assertEquals("小", e.space())
    }

    @Test fun zhuyinSingleSyllable() {
        val e = engine(InputMode.ZHUYIN).typeAll("jp")
        assertEquals("溫", e.texts.first())
        assertEquals("問", e.also { it.type('4') }.texts.first())
        val xian = engine(InputMode.ZHUYIN).typeAll("vu0").texts
        assertEquals("先", xian.first())
        assertTrue("西安" in xian.take(4))
    }

    @Test fun zhuyinToneNeedsSyllableAndReplacesTone() {
        val e = engine(InputMode.ZHUYIN).typeAll("4")
        assertFalse(e.isComposing)
        assertEquals("ㄨˋ", e.typeAll("j34").composingText)
    }

    @Test fun symbolsCommitComposition() {
        val e = engine(InputMode.ZHUYIN)
        assertEquals("，", e.symbol("，"))
        assertEquals("大小，", e.typeAll("284vul3").symbol("，"))
        assertEquals("", e.typeAll("2").typeAll("28v").symbol("，"))
        assertEquals("無此字", e.hint)
    }

    @Test fun associationsAndIdleKeys() {
        val e = engine(InputMode.ARRAY).typeAll("lplh")
        e.space()
        val phrase = e.texts.first()
        assertEquals(phrase, e.choose(0))
        assertNull(e.space())
        assertTrue(e.candidates.isEmpty())
        assertFalse(e.backspace())
        assertTrue(e.typeAll("a").backspace())
        assertFalse(e.isComposing)
    }

    @Test fun optionsDisableExtras() {
        val e = engine(InputMode.ZHUYIN, EngineOptions(associates = false, showsRoots = false)).typeAll("jp")
        assertNull(e.annotation(e.candidates.first()))
        e.space()
        assertTrue(e.candidates.isEmpty())
        assertNull(e.hint)
    }

    @Test fun toneMatching() {
        assertTrue(PhraseDictionary.matches("284vul3", "28vul"))
        assertTrue(PhraseDictionary.matches("284vul3", "28vul3"))
        assertFalse(PhraseDictionary.matches("284vul3", "283vul3"))
        assertFalse(PhraseDictionary.matches("jp", "jp4"))
        assertFalse(PhraseDictionary.matches("284vul3", "284"))
    }

    @Test fun randomKeysNeverCrash() {
        val keys = "1qaz2wsxedcrfv5tgbyhnujm8ik,9ol.0p;/-3467"
        val e = InputEngine(data)
        repeat(5_000) { step ->
            if (step % 97 == 0) e.switchMode(InputMode.entries.random())
            when ((0..9).random()) {
                in 0..6 -> e.type((if (e.mode == InputMode.ARRAY) "qwertyuiopasdfghjkl;zxcvbnm,./" else keys).random())
                7 -> e.space()
                8 -> e.backspace()
                else -> if (e.candidates.isNotEmpty()) e.choose(e.candidates.indices.random())
            }
            e.composingText
            e.candidates.take(9).forEach(e::annotation)
            assertFalse("⎔" in e.texts)
        }
    }

    private companion object {
        val data = LanguageData { File(System.getProperty("dataTables"), it).readBytes() }
    }
}
