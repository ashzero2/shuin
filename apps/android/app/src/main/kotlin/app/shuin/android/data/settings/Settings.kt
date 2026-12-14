package app.shuin.android.data.settings

import android.content.Context
import androidx.core.content.edit
import app.shuin.core.CaptureDestination
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.StateFlow
import kotlinx.coroutines.flow.asStateFlow
import kotlinx.coroutines.flow.update

enum class ThemeMode { SYSTEM, LIGHT, DARK }

enum class NoteFont { SOURCE_SANS, SERIF, MONO }

enum class LineSpacing(val dp: Float) { TIGHT(2f), NORMAL(4f), RELAXED(8f) }

enum class TrashRetention(val days: Int?) { NEVER(null), THIRTY_DAYS(30) }

/** Where quick capture saves (RULES.md section 10). */
enum class CaptureTarget { NEW_NOTE, INBOX, DAILY }

/** The same settings as the Mac app, minus line width (a phone is the column). */
data class Settings(
    val theme: ThemeMode = ThemeMode.SYSTEM,
    val font: NoteFont = NoteFont.SOURCE_SANS,
    val textSizeSp: Int = DEFAULT_TEXT_SIZE,
    val lineSpacing: LineSpacing = LineSpacing.NORMAL,
    val checksSpelling: Boolean = true,
    val syncPaused: Boolean = false,
    val trashRetention: TrashRetention = TrashRetention.NEVER,
    val captureTarget: CaptureTarget = CaptureTarget.INBOX,
    /** A normalised tag path for [CaptureTarget.NEW_NOTE], or empty for none. */
    val captureTag: String = "",
    /** Starts each new daily note (RULES.md section 11); per device, like the Mac. */
    val dailyTemplate: String = "",
    /** The one-time question before carryover first runs on its own has been answered. */
    val carryoverAsked: Boolean = false,
) {
    val captureDestination: CaptureDestination
        get() = when (captureTarget) {
            CaptureTarget.NEW_NOTE -> CaptureDestination.Note(captureTag.ifEmpty { null })
            CaptureTarget.INBOX -> CaptureDestination.Note(INBOX_TAG)
            CaptureTarget.DAILY -> CaptureDestination.Daily
        }

    companion object {
        /** Capture.inboxTag in the shared core. */
        const val INBOX_TAG = "inbox"
        const val DEFAULT_TEXT_SIZE = 18
        val TEXT_SIZES = 14..24
    }
}

interface SettingsStore {
    val settings: StateFlow<Settings>

    fun update(change: (Settings) -> Settings)
}

/** Backed by SharedPreferences; reads happen once, at construction. */
class PreferencesSettingsStore(context: Context) : SettingsStore {
    private val prefs = context.getSharedPreferences("settings", Context.MODE_PRIVATE)
    private val mutable = MutableStateFlow(load())
    override val settings: StateFlow<Settings> = mutable.asStateFlow()

    override fun update(change: (Settings) -> Settings) {
        mutable.update(change)
        save(mutable.value)
    }

    private fun load(): Settings {
        val d = Settings()
        return Settings(
            theme = enumOr(prefs.getString(THEME, null), d.theme),
            font = enumOr(prefs.getString(FONT, null), d.font),
            textSizeSp = prefs.getInt(TEXT_SIZE, d.textSizeSp).coerceIn(Settings.TEXT_SIZES),
            lineSpacing = enumOr(prefs.getString(LINE_SPACING, null), d.lineSpacing),
            checksSpelling = prefs.getBoolean(SPELLING, d.checksSpelling),
            syncPaused = prefs.getBoolean(SYNC_PAUSED, d.syncPaused),
            trashRetention = enumOr(prefs.getString(TRASH, null), d.trashRetention),
            captureTarget = enumOr(prefs.getString(CAPTURE_TARGET, null), d.captureTarget),
            captureTag = prefs.getString(CAPTURE_TAG, null) ?: d.captureTag,
            dailyTemplate = prefs.getString(DAILY_TEMPLATE, null) ?: d.dailyTemplate,
            carryoverAsked = prefs.getBoolean(CARRYOVER_ASKED, d.carryoverAsked),
        )
    }

    private fun save(s: Settings) = prefs.edit {
        putString(THEME, s.theme.name)
        putString(FONT, s.font.name)
        putInt(TEXT_SIZE, s.textSizeSp)
        putString(LINE_SPACING, s.lineSpacing.name)
        putBoolean(SPELLING, s.checksSpelling)
        putBoolean(SYNC_PAUSED, s.syncPaused)
        putString(TRASH, s.trashRetention.name)
        putString(CAPTURE_TARGET, s.captureTarget.name)
        putString(CAPTURE_TAG, s.captureTag)
        putString(DAILY_TEMPLATE, s.dailyTemplate)
        putBoolean(CARRYOVER_ASKED, s.carryoverAsked)
    }

    private inline fun <reified E : Enum<E>> enumOr(name: String?, fallback: E): E =
        enumValues<E>().firstOrNull { it.name == name } ?: fallback

    private companion object {
        const val THEME = "theme"
        const val FONT = "font"
        const val TEXT_SIZE = "textSize"
        const val LINE_SPACING = "lineSpacing"
        const val SPELLING = "checksSpelling"
        const val SYNC_PAUSED = "syncPaused"
        const val TRASH = "trashRetention"
        const val CAPTURE_TARGET = "captureTarget"
        const val CAPTURE_TAG = "captureTag"
        const val DAILY_TEMPLATE = "dailyTemplate"
        const val CARRYOVER_ASKED = "carryoverAsked"
    }
}
