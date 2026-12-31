package org.openarray30.android

import android.graphics.Bitmap
import android.graphics.Canvas
import android.os.Looper
import android.text.InputType
import android.view.View
import android.view.View.MeasureSpec
import android.view.inputmethod.BaseInputConnection
import android.view.inputmethod.EditorInfo
import android.widget.EditText
import java.io.File
import org.junit.Assert.assertEquals
import org.junit.Assert.assertNotNull
import org.junit.Assert.assertTrue
import org.junit.Before
import org.junit.Test
import org.junit.runner.RunWith
import org.openarray30.core.InputMode
import org.robolectric.Robolectric
import org.robolectric.RobolectricTestRunner
import org.robolectric.RuntimeEnvironment
import org.robolectric.Shadows.shadowOf
import org.robolectric.annotation.Config
import org.robolectric.annotation.GraphicsMode

/** 在模擬的 Android 上，透過真正的觸控事件操作輸入法服務。 */
@RunWith(RobolectricTestRunner::class)
@GraphicsMode(GraphicsMode.Mode.NATIVE)
@Config(sdk = [34], qualifiers = "w411dp-h891dp-420dpi")
class KeyboardTest {
    /** 接上假的文字欄位的輸入法服務。 */
    class TestService : KeyboardService() {
        lateinit var field: EditText
        private val connection by lazy { BaseInputConnection(field, true) }
        override fun getCurrentInputConnection() = connection
    }

    private lateinit var service: TestService
    private lateinit var panel: InputPanel

    @Before fun setUp() {
        service = Robolectric.setupService(TestService::class.java)
        service.field = EditText(service)
        panel = service.onCreateInputView() as InputPanel
        val deadline = System.currentTimeMillis() + 20_000
        while (service.engine == null && System.currentTimeMillis() < deadline) {
            Thread.sleep(20)
            shadowOf(Looper.getMainLooper()).idle()
        }
        assertNotNull("對照表沒有載入", service.engine)
        start(InputType.TYPE_CLASS_TEXT)
    }

    private fun start(inputType: Int) {
        service.onStartInputView(EditorInfo().apply { this.inputType = inputType }, false)
        layout()
    }

    private fun layout() {
        val width = RuntimeEnvironment.getApplication().resources.displayMetrics.widthPixels
        panel.measure(
            MeasureSpec.makeMeasureSpec(width, MeasureSpec.EXACTLY),
            MeasureSpec.makeMeasureSpec(0, MeasureSpec.UNSPECIFIED))
        panel.layout(0, 0, panel.measuredWidth, panel.measuredHeight)
    }

    private fun tap(vararg actions: KeyAction) = actions.forEach {
        layout()
        panel.keyboard.tap(it)
    }

    private fun typeCodes(keys: String) = keys.forEach { tap(KeyAction.Code(it)) }
    private val text get() = service.field.text.toString()
    private val candidates get() = panel.bar.items.map { it.text }

    private fun snapshot(name: String) {
        layout()
        val bitmap = Bitmap.createBitmap(panel.width, panel.height, Bitmap.Config.ARGB_8888)
        panel.draw(Canvas(bitmap))
        val file = File("build/previews/$name.png").apply { parentFile!!.mkdirs() }
        file.outputStream().use { bitmap.compress(Bitmap.CompressFormat.PNG, 100, it) }
    }

    @Test fun arrayTyping() {
        snapshot("array")
        typeCodes("lplh")
        assertEquals("9-0↑9-6-".replace("↑", "⇡"), text)
        snapshot("array-composing")
        tap(KeyAction.Space)
        assertEquals("的", text)
        assertTrue(candidates.isNotEmpty())
        snapshot("array-associated")
    }

    @Test fun zhuyinPhraseAndToggle() {
        tap(KeyAction.ToggleMode)
        assertEquals(InputMode.ZHUYIN, service.engine!!.mode)
        typeCodes("28vul")
        assertEquals("ㄉㄚㄒㄧㄠ", text)
        assertEquals("大小", candidates.first())
        snapshot("zhuyin")
        panel.isExpanded = true
        snapshot("zhuyin-expanded")
        panel.isExpanded = false
        tap(KeyAction.Enter)
        assertEquals("大小", text)
        assertTrue(panel.hint.text.startsWith("大小　"))
        snapshot("zhuyin-committed")
    }

    @Test fun modeIsRemembered() {
        tap(KeyAction.ToggleMode)
        assertEquals(InputMode.ZHUYIN, Settings(service).mode)
    }

    @Test fun backspaceEditsComposition() {
        typeCodes("ab")
        tap(KeyAction.Backspace)
        assertEquals("1-", text)
        tap(KeyAction.Backspace)
        assertEquals("", text)
    }

    @Test fun switchingModeCommitsPendingText() {
        tap(KeyAction.ToggleMode)
        typeCodes("284vul3")
        tap(KeyAction.ToggleMode)
        assertEquals("大小", text)
    }

    @Test fun punctuationSymbolsAndEnglish() {
        tap(KeyAction.Text("，"), KeyAction.Show(Page.SYMBOLS), KeyAction.Text("7"))
        snapshot("symbols")
        tap(KeyAction.Show(Page.ENGLISH), KeyAction.Shift, KeyAction.Text("A"), KeyAction.Text("b"))
        snapshot("english")
        tap(KeyAction.Space)
        assertEquals("，7Ab ", text)
    }

    @Test fun fieldTypesChoosePage() {
        val password = InputType.TYPE_CLASS_TEXT or InputType.TYPE_TEXT_VARIATION_PASSWORD
        assertEquals(Page.ENGLISH, KeyboardService.initialPage(password))
        assertEquals(Page.SYMBOLS, KeyboardService.initialPage(InputType.TYPE_CLASS_NUMBER))
        assertEquals(Page.CHINESE, KeyboardService.initialPage(InputType.TYPE_CLASS_TEXT))
        start(password)
        assertNotNull(panel.keyboard.boundsOf(KeyAction.Text("q")))
    }

    @Test fun movingCursorEndsComposition() {
        typeCodes("ab")
        service.onUpdateSelection(4, 4, 1, 1, 0, 4)
        assertEquals("", service.engine!!.composingText)
        typeCodes("a")
        assertEquals("1-", service.engine!!.composingText)
    }

    @Test @Config(qualifiers = "night") fun darkTheme() {
        tap(KeyAction.ToggleMode)
        typeCodes("jp")
        snapshot("zhuyin-dark")
    }

    @Test fun settingsScreenOpens() {
        val activity = Robolectric.setupActivity(SettingsActivity::class.java)
        val view = activity.findViewById<View>(android.R.id.content)
        view.measure(
            MeasureSpec.makeMeasureSpec(1080, MeasureSpec.EXACTLY),
            MeasureSpec.makeMeasureSpec(2340, MeasureSpec.EXACTLY))
        view.layout(0, 0, 1080, 2340)
        val bitmap = Bitmap.createBitmap(1080, 2340, Bitmap.Config.ARGB_8888)
        view.draw(Canvas(bitmap).apply { drawColor(android.graphics.Color.WHITE) })
        File("build/previews").mkdirs()
        File("build/previews/settings.png").outputStream().use {
            bitmap.compress(Bitmap.CompressFormat.PNG, 100, it)
        }
    }
}
