package app.shuin.android.data

import app.shuin.core.CaptureDestination
import app.shuin.core.EditOutcome
import app.shuin.core.ExportedNote
import app.shuin.core.JournalDay
import app.shuin.core.NoteFilter
import app.shuin.core.NoteRow
import app.shuin.core.SidebarCounts
import app.shuin.core.TagNode
import app.shuin.core.TodayResult
import kotlinx.coroutines.CompletableDeferred
import kotlinx.coroutines.delay
import kotlinx.coroutines.flow.MutableSharedFlow
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.StateFlow
import kotlinx.coroutines.flow.update

/** In-memory library for ViewModel tests; titles and tags are what the tests set, not derived. */
class FakeNotesRepository : NotesRepository {
    private val version = MutableStateFlow(0L)
    override val changes: StateFlow<Long> = version
    override val conflictedNotes = MutableSharedFlow<String>(extraBufferCapacity = 16)

    val notes = mutableMapOf<String, NoteRow>()
    val queries = mutableListOf<NoteQuery>()
    val commits = mutableListOf<Triple<String, String, String>>()
    var tags: List<TagNode> = emptyList()
    /** When set, the next commitEdit returns it instead of saving. */
    var nextOutcome: EditOutcome? = null

    /** When set, commitEdit waits on it after recording the commit, like a slow store round trip. */
    var commitGate: CompletableDeferred<Unit>? = null

    /** Time a commit takes to come back after it has written, like the real store's trip off the main thread. */
    var commitReturnDelayMs = 0L
    private var ids = 0

    fun add(id: String, body: String = "", title: String = id, pinned: Boolean = false, trashed: Boolean = false) {
        notes[id] = NoteRow(id, title, "", pinned, false, trashed, false, 0, 0, body)
        version.update { it + 1 }
    }

    override suspend fun notes(query: NoteQuery): List<NoteRow> {
        queries += query
        return notes.values.filter {
            when (query.filter) {
                NoteFilter.Trash -> it.trashed
                NoteFilter.Pinned -> it.pinned && !it.trashed
                else -> !it.trashed
            }
        }.filter { query.search.isEmpty() || it.title.contains(query.search) }
    }

    override suspend fun note(id: String) = notes[id]

    override suspend fun create(body: String): NoteRow {
        val id = "new-${++ids}"
        add(id, body, title = "")
        return notes.getValue(id)
    }

    /** The tag each [newNote] was asked for; the body rule itself is pinned by spec/fixtures/capture.json. */
    val newNoteTags = mutableListOf<String?>()

    override suspend fun newNote(tag: String?): NoteRow {
        newNoteTags += tag
        return create(tag?.let { "\n#" + if (' ' in it) "$it#" else it }.orEmpty())
    }

    val captures = mutableListOf<Pair<String, CaptureDestination>>()

    override suspend fun capture(text: String, destination: CaptureDestination, dailyTemplate: String): NoteRow? {
        captures += text to destination
        if (text.isBlank()) return null
        return create(text)
    }

    /** Days for [journal], newest first; carryover itself is pinned by spec/fixtures/daily.json. */
    var journalDays: List<JournalDay> = emptyList()
    var pending = 0
    val todayOpens = mutableListOf<Pair<String, Boolean>>()

    override suspend fun openToday(template: String, create: Boolean): TodayResult {
        todayOpens += template to create
        val moved = pending.also { pending = 0 }
        val existing = notes["today"]
        if (existing == null && !create && moved == 0) return TodayResult(null, false, 0)
        if (existing != null) return TodayResult(existing, false, moved)
        add("today", "# today\n$template", title = "today")
        return TodayResult(notes.getValue("today"), true, moved)
    }

    override suspend fun pendingCarryover() = pending

    override suspend fun journal() = journalDays

    /** Names containing `#` are rejected, like the core does; others are trimmed. */
    override suspend fun normalizedTag(name: String): String? =
        name.trim().takeIf { it.isNotEmpty() && '#' !in it }

    override suspend fun commitEdit(id: String, base: String, text: String): EditOutcome {
        commits += Triple(id, base, text)
        commitGate?.await()
        nextOutcome?.let { nextOutcome = null; return it }
        val note = notes[id] ?: return EditOutcome.Missing
        notes[id] = note.copy(body = text)
        version.update { it + 1 }
        if (commitReturnDelayMs > 0) delay(commitReturnDelayMs)
        return EditOutcome.Saved
    }

    override suspend fun setPinned(id: String, pinned: Boolean) = change(id) { it.copy(pinned = pinned) }
    override suspend fun trash(id: String) = change(id) { it.copy(trashed = true) }
    override suspend fun restore(id: String) = change(id) { it.copy(trashed = false) }

    override suspend fun deleteForever(id: String) {
        notes.remove(id)
        version.update { it + 1 }
    }

    override suspend fun emptyTrash() {
        notes.values.removeAll { it.trashed }
        version.update { it + 1 }
    }

    val purges = mutableListOf<Long>()

    override suspend fun purgeTrash(beforeMillis: Long): Int {
        purges += beforeMillis
        return 0
    }

    override suspend fun exportNotes() = notes.values.filter { !it.trashed }
        .map { ExportedNote("${it.title}.md", it.body.orEmpty()) }

    override suspend fun sidebar() = SidebarData(
        SidebarCounts(notes.values.count { !it.trashed }, 0, 0, 0, 0, notes.values.count { it.trashed }),
        tags,
    )

    private fun change(id: String, transform: (NoteRow) -> NoteRow) {
        notes[id] = transform(notes.getValue(id))
        version.update { it + 1 }
    }
}
