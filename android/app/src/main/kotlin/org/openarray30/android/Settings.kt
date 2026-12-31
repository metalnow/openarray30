package org.openarray30.android

import android.content.Context
import android.content.SharedPreferences
import org.openarray30.core.EngineOptions
import org.openarray30.core.InputMode
import org.openarray30.core.RootStyle

class Settings(context: Context) {
    val store: SharedPreferences = context.getSharedPreferences("settings", Context.MODE_PRIVATE)

    val options: EngineOptions
        get() = EngineOptions(
            associates = store.getBoolean(ASSOCIATES, true),
            showsRoots = store.getBoolean(SHOWS_ROOTS, true),
            rootStyle = rootStyle,
        )

    var rootStyle: RootStyle
        get() = RootStyle.entries.find { it.name == store.getString(ROOT_STYLE, null) } ?: RootStyle.BOTH
        set(value) = store.edit().putString(ROOT_STYLE, value.name).apply()

    val vibrates: Boolean get() = store.getBoolean(VIBRATES, true)

    /** 記住上次使用行列或注音。 */
    var mode: InputMode
        get() = InputMode.entries.find { it.name == store.getString(MODE, null) } ?: InputMode.ARRAY
        set(value) = store.edit().putString(MODE, value.name).apply()

    companion object {
        const val ASSOCIATES = "associates"
        const val SHOWS_ROOTS = "showsRoots"
        const val VIBRATES = "vibrates"
        private const val ROOT_STYLE = "rootStyle"
        private const val MODE = "mode"
    }
}
