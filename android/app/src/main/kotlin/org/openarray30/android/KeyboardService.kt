package org.openarray30.android

import android.inputmethodservice.InputMethodService
import android.os.Handler
import android.os.Looper
import android.text.InputType
import android.util.Log
import android.view.KeyEvent
import android.view.View
import android.view.inputmethod.EditorInfo
import android.view.inputmethod.InputMethodManager
import kotlin.concurrent.thread
import org.openarray30.core.InputEngine
import org.openarray30.core.InputMode
import org.openarray30.core.LanguageData

open class KeyboardService : InputMethodService() {
    private lateinit var settings: Settings
    private var panel: InputPanel? = null
    /** 對照表載入完成前是 null。 */
    internal var engine: InputEngine? = null
        private set
    private var page = Page.CHINESE
    private var shifted = false

    override fun onCreate() {
        super.onCreate()
        settings = Settings(this)
        val main = Handler(Looper.getMainLooper())
        thread(name = "load-tables") {
            val data = try {
                LanguageData { name -> assets.open(name).use { it.readBytes() } }
            } catch (error: Exception) {
                Log.e("OpenArray30", "無法載入對照表", error)
                return@thread
            }
            main.post {
                engine = InputEngine(data).also {
                    it.switchMode(settings.mode)
                    it.options = settings.options
                }
                render()
            }
        }
    }

    override fun onCreateInputView(): View =
        InputPanel(this, ::onKey, ::onChoose).also {
            it.keyboard.onLongPressSpace = {
                getSystemService(InputMethodManager::class.java).showInputMethodPicker()
            }
            panel = it
            render()
        }

    override fun onStartInputView(info: EditorInfo, restarting: Boolean) {
        super.onStartInputView(info, restarting)
        engine?.reset()
        engine?.options = settings.options
        panel?.keyboard?.vibrates = settings.vibrates
        if (!restarting) {
            shifted = false
            page = initialPage(info.inputType)
        }
        render()
    }

    override fun onFinishInput() {
        engine?.reset()
        super.onFinishInput()
    }

    override fun onEvaluateFullscreenMode() = false

    override fun onUpdateSelection(
        oldSelStart: Int, oldSelEnd: Int, newSelStart: Int, newSelEnd: Int,
        candidatesStart: Int, candidatesEnd: Int,
    ) {
        super.onUpdateSelection(
            oldSelStart, oldSelEnd, newSelStart, newSelEnd, candidatesStart, candidatesEnd)
        val engine = engine ?: return
        // 使用者把游標移到別處：留下已打的內容，重新開始。
        val moved = newSelStart != candidatesEnd || newSelEnd != candidatesEnd
        if (engine.isComposing && candidatesEnd >= 0 && moved) {
            engine.reset()
            currentInputConnection?.finishComposingText()
            render()
        }
    }

    private fun onKey(action: KeyAction) {
        when (action) {
            is KeyAction.Code -> engine?.type(action.key)
            is KeyAction.Text -> {
                commit(engine?.symbol(action.text) ?: action.text)
                shifted = false
            }
            is KeyAction.Show -> {
                commitPending()
                page = action.page
                shifted = false
            }
            KeyAction.ToggleMode -> {
                commitPending()
                val mode = if (settings.mode == InputMode.ARRAY) InputMode.ZHUYIN else InputMode.ARRAY
                settings.mode = mode
                engine?.switchMode(mode)
            }
            KeyAction.Shift -> shifted = !shifted
            KeyAction.Space -> commit(engine?.takeIf { page == Page.CHINESE }?.space() ?: " ")
            KeyAction.Backspace ->
                if (engine?.backspace() != true) sendDownUpKeyEvents(KeyEvent.KEYCODE_DEL)
            KeyAction.Enter ->
                if (engine?.isComposing == true) {
                    commit(engine?.space().orEmpty())
                } else {
                    engine?.reset()
                    if (!sendDefaultEditorAction(true)) sendKeyChar('\n')
                }
        }
        updateComposingText()
        render()
    }

    private fun onChoose(index: Int) {
        commit(engine?.choose(index).orEmpty())
        updateComposingText()
        render()
    }

    private fun commit(text: String) {
        if (text.isNotEmpty()) currentInputConnection?.commitText(text, 1)
    }

    /** 換鍵盤前送出打到一半的字；無法轉換的字根直接捨棄。 */
    private fun commitPending() {
        val engine = engine ?: return
        while (engine.isComposing && engine.candidates.isNotEmpty()) commit(engine.space().orEmpty())
        engine.reset()
    }

    private var showsComposingText = false

    private fun updateComposingText() {
        val text = engine?.takeIf { it.isComposing }?.composingText.orEmpty()
        // 沒有要顯示或清除的內容時不打擾應用程式。
        if (text.isNotEmpty() || showsComposingText) currentInputConnection?.setComposingText(text, 1)
        showsComposingText = text.isNotEmpty()
    }

    private fun render() {
        val panel = panel ?: return
        panel.keyboard.rows = KeyLayout.rows(page, settings.mode, shifted)
        val engine = engine
        panel.hint.text = if (engine == null) "載入中…" else engine.hint.orEmpty()
        val candidates = engine?.candidates.orEmpty()
        panel.showCandidates(candidates.size, engine?.isComposing == true) { index ->
            CandidateListView.Item(candidates[index].text, engine?.annotation(candidates[index]))
        }
    }

    internal companion object {
        /** 密碼、網址與電子郵件用英文，數字欄位用數字鍵盤。 */
        fun initialPage(inputType: Int): Page {
            val variation = inputType and InputType.TYPE_MASK_VARIATION
            return when (inputType and InputType.TYPE_MASK_CLASS) {
                InputType.TYPE_CLASS_NUMBER, InputType.TYPE_CLASS_PHONE, InputType.TYPE_CLASS_DATETIME ->
                    Page.SYMBOLS
                InputType.TYPE_CLASS_TEXT -> when (variation) {
                    InputType.TYPE_TEXT_VARIATION_PASSWORD,
                    InputType.TYPE_TEXT_VARIATION_VISIBLE_PASSWORD,
                    InputType.TYPE_TEXT_VARIATION_WEB_PASSWORD,
                    InputType.TYPE_TEXT_VARIATION_EMAIL_ADDRESS,
                    InputType.TYPE_TEXT_VARIATION_WEB_EMAIL_ADDRESS,
                    InputType.TYPE_TEXT_VARIATION_URI -> Page.ENGLISH
                    else -> Page.CHINESE
                }
                else -> Page.CHINESE
            }
        }
    }
}
