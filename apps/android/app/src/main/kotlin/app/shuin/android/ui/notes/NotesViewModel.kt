package app.shuin.android.ui.notes

import androidx.lifecycle.ViewModel
import androidx.lifecycle.viewModelScope
import app.shuin.android.data.NoteQuery
import app.shuin.android.data.NotesRepository
import app.shuin.android.data.SidebarData
import app.shuin.android.data.settings.SettingsStore
import app.shuin.android.data.sync.SyncController
import app.shuin.android.data.sync.SyncNotice
import app.shuin.android.data.sync.SyncState
import app.shuin.core.JournalDay
import app.shuin.core.NoteRow
import app.shuin.core.NoteSort
import app.shuin.core.SidebarCounts
import app.shuin.core.TagNode
import kotlinx.coroutines.ExperimentalCoroutinesApi
import kotlinx.coroutines.FlowPreview
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.SharingStarted
import kotlinx.coroutines.flow.StateFlow
import kotlinx.coroutines.flow.combine
import kotlinx.coroutines.flow.debounce
import kotlinx.coroutines.flow.mapLatest
import kotlinx.coroutines.flow.stateIn
import kotlinx.coroutines.flow.update
import kotlinx.coroutines.launch
import java.time.LocalDate
import java.time.YearMonth

data class NotesUiState(
    val selection: SidebarItem = SidebarItem.All,
    val searching: Boolean = false,
    val search: String = "",
    /** Bumped when the view model sets the search text itself, so the field reloads it. */
    val searchRevision: Int = 0,
    val sort: NoteSort = NoteSort.UPDATED,
    /** Null until the first query returns, so the list doesn't flash its empty state. */
    val notes: List<NoteRow>? = null,
    val counts: SidebarCounts? = null,
    val tags: List<TagRow> = emptyList(),
    val sync: SyncState = SyncState(),
    val notice: SyncNotice? = null,
)

/** The Today view's calendar and days (ADR-011); [days] is null outside Today and until loaded. */
data class JournalUiState(
    val month: YearMonth = YearMonth.now(),
    val today: LocalDate = LocalDate.now(),
    val days: List<JournalDay>? = null,
    /** Open tasks in earlier days, asked about once before carryover first runs on its own. */
    val carryoverPrompt: Int? = null,
)

@OptIn(ExperimentalCoroutinesApi::class, FlowPreview::class)
class NotesViewModel(
    private val repository: NotesRepository,
    private val sync: SyncController,
    private val settings: SettingsStore,
) : ViewModel() {
    private val selection = MutableStateFlow<SidebarItem>(SidebarItem.All)
    private val month = MutableStateFlow(YearMonth.now())
    private val prompt = MutableStateFlow<Int?>(null)
    // "Not now" on that prompt lasts until the app restarts, not just until the next resume.
    private var carryoverDeferred = false

    val journal: StateFlow<JournalUiState> =
        combine(selection, repository.changes, month, prompt) { item, _, shown, asking -> Triple(item, shown, asking) }
            .mapLatest { (item, shown, asking) ->
                val days = if (item == SidebarItem.Today) repository.journal() else null
                JournalUiState(shown, LocalDate.now(), days, asking)
            }
            .stateIn(viewModelScope, SharingStarted.WhileSubscribed(STOP_TIMEOUT_MS), JournalUiState())
    private val searching = MutableStateFlow(false)
    private val search = MutableStateFlow("")
    private val searchRevision = MutableStateFlow(0)
    private val sort = MutableStateFlow(NoteSort.UPDATED)
    private val expanded = MutableStateFlow(emptySet<String>())

    private val query = combine(selection, search.debounce { if (it.isEmpty()) 0 else SEARCH_DEBOUNCE_MS }, sort) {
            item, text, order ->
        NoteQuery(item.filter, text.trim(), order)
    }

    private val notes = combine(query, repository.changes) { q, _ -> q }.mapLatest { repository.notes(it) }

    private val sidebar = repository.changes.mapLatest { repository.sidebar() }

    private val filters = combine(selection, searching, search, sort, searchRevision) { item, isSearching, text, order, revision ->
        NotesUiState(selection = item, searching = isSearching, search = text, searchRevision = revision, sort = order)
    }

    val state: StateFlow<NotesUiState> =
        combine(filters, notes, sidebar, expanded, combine(sync.state, sync.notices, ::Pair)) { base, list, data, open, status ->
            base.copy(
                notes = list, counts = data.counts, tags = flatten(data, open),
                sync = status.first, notice = status.second.firstOrNull(),
            )
        }.stateIn(viewModelScope, SharingStarted.WhileSubscribed(STOP_TIMEOUT_MS), NotesUiState(sync = sync.state.value))

    fun refresh() = sync.syncNow()

    fun dismiss(notice: SyncNotice) = sync.dismiss(notice)

    fun showConflictedCopies() {
        select(SidebarItem.All)
        searching.value = true
        search.value = CONFLICTED_COPY_TITLE
        searchRevision.update { it + 1 }
    }

    fun select(item: SidebarItem) {
        selection.value = item
        closeSearch()
    }

    fun openSearch() {
        searching.value = true
    }

    fun setSearch(text: String) {
        search.value = text
    }

    fun closeSearch() {
        searching.value = false
        search.value = ""
    }

    fun setSort(order: NoteSort) {
        sort.value = order
    }

    fun toggleTag(path: String) = expanded.update { if (path in it) it - path else it + path }

    /** Inside a tag a new note starts tagged; in Today it is today's note; other views fall back to all notes. */
    fun newNote(onCreated: (String) -> Unit) {
        val current = selection.value
        if (current == SidebarItem.Today) return openToday(onCreated)
        val tag = (current as? SidebarItem.Tag)?.path
        if (current !is SidebarItem.Tag && current != SidebarItem.All) select(SidebarItem.All)
        closeSearch()
        viewModelScope.launch { onCreated(repository.newNote(tag).id) }
    }

    /** Carries open tasks over, then opens today's daily note, made from the template if missing. */
    fun openToday(onOpen: (String) -> Unit) {
        prompt.value = null
        settings.update { it.copy(carryoverAsked = true) }
        month.value = YearMonth.now()
        viewModelScope.launch {
            repository.openToday(settings.settings.value.dailyTemplate).note?.let { onOpen(it.id) }
        }
    }

    /** A day with a note opens it; today is made if missing; other empty days do nothing. */
    fun openDay(day: LocalDate, onOpen: (String) -> Unit) {
        if (day == LocalDate.now()) return openToday(onOpen)
        journal.value.days?.firstOrNull { it.day == day.toString() }?.let { onOpen(it.id) }
    }

    fun shiftMonth(by: Long) = month.update { it.plusMonths(by) }

    fun showThisMonth() {
        month.value = YearMonth.now()
    }

    /** On launch and each return to the app; asks once before the first automatic run. */
    fun carryOverIfNeeded() {
        if (carryoverDeferred || prompt.value != null) return
        viewModelScope.launch {
            if (!settings.settings.value.carryoverAsked) {
                val pending = repository.pendingCarryover()
                if (pending > 0) prompt.value = pending else settings.update { it.copy(carryoverAsked = true) }
                return@launch
            }
            repository.openToday(settings.settings.value.dailyTemplate, create = false)
        }
    }

    fun answerCarryover(bringIn: Boolean, onOpen: (String) -> Unit) {
        prompt.value = null
        if (bringIn) openToday(onOpen) else carryoverDeferred = true
    }

    fun setPinned(id: String, pinned: Boolean) = launch { repository.setPinned(id, pinned) }
    fun trash(id: String) = launch { repository.trash(id) }
    fun restore(id: String) = launch { repository.restore(id) }
    fun deleteForever(id: String) = launch { repository.deleteForever(id) }
    fun emptyTrash() = launch { repository.emptyTrash() }

    private fun launch(block: suspend () -> Unit) {
        viewModelScope.launch { block() }
    }

    private fun flatten(data: SidebarData, open: Set<String>): List<TagRow> {
        val rows = ArrayList<TagRow>()
        fun walk(nodes: List<TagNode>, depth: Int) {
            for (node in nodes) {
                val isOpen = node.path in open
                rows += TagRow(node.path, node.name, depth, node.count, node.children.isNotEmpty(), isOpen)
                if (isOpen) walk(node.children, depth + 1)
            }
        }
        walk(data.tags, 0)
        return rows
    }

    companion object {
        private const val SEARCH_DEBOUNCE_MS = 150L
        // The shared store writes this title in English (ShuinStore conflictedCopy), so it isn't localized.
        private const val CONFLICTED_COPY_TITLE = "Conflicted copy"
        private const val STOP_TIMEOUT_MS = 5_000L

        /** A path with spaces needs Bear's closing `#` to stay one tag. */
        fun tagLiteral(path: String) = if (' ' in path) "$path#" else path
    }
}
