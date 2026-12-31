package org.openarray30.android

import android.app.Activity
import android.content.Intent
import android.os.Build
import android.os.Bundle
import android.view.View
import android.view.WindowInsets
import android.view.inputmethod.InputMethodManager
import android.widget.Button
import android.widget.EditText
import android.widget.LinearLayout
import android.widget.RadioButton
import android.widget.RadioGroup
import android.widget.ScrollView
import android.widget.Switch
import android.widget.TextView
import org.openarray30.core.RootStyle

/** 啟用步驟、偏好設定與試打欄位。 */
class SettingsActivity : Activity() {
    private lateinit var settings: Settings
    private lateinit var status: TextView

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        settings = Settings(this)
        val padding = (20 * resources.displayMetrics.density).toInt()
        val content = LinearLayout(this).apply {
            orientation = LinearLayout.VERTICAL
            setPadding(padding, padding, padding, padding)
        }

        fun title(text: String) = content.addView(TextView(this).apply {
            this.text = text
            textSize = 18f
            setPadding(0, padding, 0, padding / 3)
        })
        fun toggle(text: String, key: String) = content.addView(@Suppress("UseSwitchCompatOrMaterialCode") Switch(this).apply {
            this.text = text
            textSize = 16f
            minHeight = padding * 5 / 2
            isChecked = settings.store.getBoolean(key, true)
            setOnCheckedChangeListener { _, value -> settings.store.edit().putBoolean(key, value).apply() }
        })

        status = TextView(this).apply { textSize = 16f }
        content.addView(status)
        content.addView(Button(this).apply {
            text = "1. 啟用「行列30」"
            setOnClickListener { startActivity(Intent(android.provider.Settings.ACTION_INPUT_METHOD_SETTINGS)) }
        })
        content.addView(Button(this).apply {
            text = "2. 切換到「行列30」"
            setOnClickListener { inputMethods.showInputMethodPicker() }
        })
        content.addView(EditText(this).apply { hint = "在這裡試打" })

        title("輸入")
        toggle("送字後顯示關聯詞", Settings.ASSOCIATES)
        toggle("按鍵震動", Settings.VIBRATES)
        title("行列字根")
        toggle("顯示行列字根", Settings.SHOWS_ROOTS)
        content.addView(RadioGroup(this).apply {
            val names = mapOf(
                RootStyle.POSITION to "鍵位（3⇣0⇡7⇡）", RootStyle.LETTER to "英文（CPU）", RootStyle.BOTH to "兩者都顯示")
            for (style in RootStyle.entries) {
                addView(RadioButton(context).apply {
                    id = View.generateViewId()
                    text = names[style]
                    setOnClickListener { settings.rootStyle = style }
                    if (style == settings.rootStyle) isChecked = true
                })
            }
        })
        title("小技巧")
        content.addView(TextView(this).apply {
            text = "長按空白鍵可以切換到其他輸入法。"
        })

        val scroll = ScrollView(this).apply { addView(content) }
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) {
            scroll.setOnApplyWindowInsetsListener { view, insets ->
                val bars = insets.getInsets(WindowInsets.Type.systemBars() or WindowInsets.Type.ime())
                view.setPadding(bars.left, bars.top, bars.right, bars.bottom)
                WindowInsets.CONSUMED
            }
        }
        setContentView(scroll)
    }

    override fun onResume() {
        super.onResume()
        val enabled = inputMethods.enabledInputMethodList.any { it.packageName == packageName }
        status.text = if (enabled) "已啟用。按第 2 步切換後就能使用。" else "先完成下面兩個步驟，就能開始使用。"
    }

    private val inputMethods get() = getSystemService(InputMethodManager::class.java)
}
