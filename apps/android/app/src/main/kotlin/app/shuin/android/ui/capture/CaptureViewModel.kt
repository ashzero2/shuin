package app.shuin.android.ui.capture

import androidx.lifecycle.ViewModel
import androidx.lifecycle.viewModelScope
import app.shuin.android.data.NotesRepository
import app.shuin.android.data.settings.SettingsStore
import app.shuin.core.CaptureDestination
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.StateFlow
import kotlinx.coroutines.flow.asStateFlow
import kotlinx.coroutines.flow.update
import kotlinx.coroutines.launch

data class CaptureUiState(
    val text: String = "",
    val destination: CaptureDestination = CaptureDestination.Note(null),
    val saving: Boolean = false,
    val failed: Boolean = false,
) {
    val canSave: Boolean get() = text.isNotBlank() && !saving
}

class CaptureViewModel(
    private val repository: NotesRepository,
    private val settings: SettingsStore,
    initialText: String = "",
) : ViewModel() {
    // Read once: a Settings change while the sheet is open shouldn't move where the text goes.
    private val mutable = MutableStateFlow(CaptureUiState(initialText, settings.settings.value.captureDestination))
    val state: StateFlow<CaptureUiState> = mutable.asStateFlow()

    fun setText(text: String) = mutable.update { it.copy(text = text, failed = false) }

    /** [onDone] gets where the text went, or null when there was nothing to save. */
    fun save(onDone: (CaptureDestination?) -> Unit) {
        val current = mutable.value
        if (current.saving) return
        if (current.text.isBlank()) return onDone(null)
        mutable.update { it.copy(saving = true, failed = false) }
        viewModelScope.launch {
            val template = settings.settings.value.dailyTemplate
            val saved = runCatching { repository.capture(current.text, current.destination, template) }
            mutable.update { it.copy(saving = false, failed = saved.isFailure) }
            saved.onSuccess { onDone(if (it == null) null else current.destination) }
        }
    }

    companion object {
        /** Shared text with its subject as a first line, unless the text already contains the subject. */
        fun sharedText(subject: String?, text: String?): String {
            val body = text.orEmpty().trim()
            val title = subject.orEmpty().trim()
            return when {
                title.isEmpty() || body.contains(title) -> body
                body.isEmpty() -> title
                else -> "$title\n$body"
            }
        }
    }
}
