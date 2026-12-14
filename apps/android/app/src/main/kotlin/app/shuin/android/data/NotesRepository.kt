package app.shuin.android.data

import app.shuin.core.CaptureDestination
import app.shuin.core.EditOutcome
import app.shuin.core.ExportedNote
import app.shuin.core.JournalDay
import app.shuin.core.NoteFilter
import app.shuin.core.NoteRow
import app.shuin.core.NoteSort
import app.shuin.core.SidebarCounts
import app.shuin.core.TagNode
import app.shuin.core.TodayResult
import kotlinx.coroutines.flow.Flow
import kotlinx.coroutines.flow.StateFlow

data class NoteQuery(
    val filter: NoteFilter = NoteFilter.All,
    val search: String = "",
    val sort: NoteSort = NoteSort.UPDATED,
)

data class SidebarData(val counts: SidebarCounts, val tags: List<TagNode>)

/** The note library. Suspending calls run off the main thread; [changes] tells readers when to re-query. */
interface NotesRepository {
    /** Increases after every change to the library, local or synced. */
    val changes: StateFlow<Long>

    /** A sync kept the server text of this note and moved this device's text to a conflicted copy. */
    val conflictedNotes: Flow<String>

    suspend fun notes(query: NoteQuery): List<NoteRow>
    suspend fun note(id: String): NoteRow?
    suspend fun create(body: String = ""): NoteRow

    /** A new note as it starts inside [tag] (none when null), RULES.md section 10. */
    suspend fun newNote(tag: String?): NoteRow

    /** Saves captured text (RULES.md section 10); null when it was blank. A new daily note uses [dailyTemplate]. */
    suspend fun capture(text: String, destination: CaptureDestination, dailyTemplate: String = ""): NoteRow?

    /** Carries open tasks into today (RULES.md section 11); makes today's note from [template] if [create]. */
    suspend fun openToday(template: String, create: Boolean = true): TodayResult

    /** How many items carryover would move into today; writes nothing. */
    suspend fun pendingCarryover(): Int

    /** Daily notes, newest day first, with their task counts. */
    suspend fun journal(): List<JournalDay>

    /** The normalised tag path, or null when [name] cannot be a tag. */
    suspend fun normalizedTag(name: String): String?
    suspend fun commitEdit(id: String, base: String, text: String): EditOutcome
    suspend fun setPinned(id: String, pinned: Boolean)
    suspend fun trash(id: String)
    suspend fun restore(id: String)
    suspend fun deleteForever(id: String)
    suspend fun emptyTrash()

    /** Deletes notes trashed before [beforeMillis], as Empty Trash would; returns how many. */
    suspend fun purgeTrash(beforeMillis: Long): Int

    /** Every note outside Trash, named for export (RULES.md section 7). */
    suspend fun exportNotes(): List<ExportedNote>
    suspend fun sidebar(): SidebarData
}
