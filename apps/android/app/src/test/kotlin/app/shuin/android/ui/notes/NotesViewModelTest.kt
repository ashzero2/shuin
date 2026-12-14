package app.shuin.android.ui.notes

import app.shuin.android.data.FakeNotesRepository
import app.shuin.android.data.settings.Settings
import app.shuin.android.data.settings.SettingsStore
import app.shuin.android.data.sync.FakeSyncController
import app.shuin.android.data.sync.SyncNotice
import app.shuin.core.JournalDay
import app.shuin.core.NoteFilter
import app.shuin.core.NoteSort
import app.shuin.core.TagNode
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.ExperimentalCoroutinesApi
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.StateFlow
import kotlinx.coroutines.flow.update
import kotlinx.coroutines.launch
import kotlinx.coroutines.test.StandardTestDispatcher
import kotlinx.coroutines.test.TestScope
import kotlinx.coroutines.test.advanceTimeBy
import kotlinx.coroutines.test.advanceUntilIdle
import kotlinx.coroutines.test.resetMain
import kotlinx.coroutines.test.runTest
import kotlinx.coroutines.test.setMain
import org.junit.After
import org.junit.Assert.assertEquals
import org.junit.Assert.assertNull
import org.junit.Before
import org.junit.Test

private class MemorySettings : SettingsStore {
    private val mutable = MutableStateFlow(Settings())
    override val settings: StateFlow<Settings> = mutable
    override fun update(change: (Settings) -> Settings) = mutable.update(change)
}

@OptIn(ExperimentalCoroutinesApi::class)
class NotesViewModelTest {
    private val dispatcher = StandardTestDispatcher()
    private val repository = FakeNotesRepository()
    private val sync = FakeSyncController()
    private val settings = MemorySettings()

    @Before
    fun setUp() = Dispatchers.setMain(dispatcher)

    @After
    fun tearDown() = Dispatchers.resetMain()

    private fun TestScope.subscribed(vm: NotesViewModel) {
        backgroundScope.launch { vm.state.collect {} }
        advanceUntilIdle()
    }

    @Test
    fun listsNotesForTheSelectedPlace() = runTest(dispatcher) {
        repository.add("a")
        repository.add("b", pinned = true)
        repository.add("c", trashed = true)
        val vm = NotesViewModel(repository, sync, settings)
        subscribed(vm)
        assertEquals(setOf("a", "b"), vm.state.value.notes?.map { it.id }?.toSet())

        vm.select(SidebarItem.Trash)
        advanceUntilIdle()
        assertEquals(listOf("c"), vm.state.value.notes?.map { it.id })
        assertEquals(NoteFilter.Trash, repository.queries.last().filter)
    }

    @Test
    fun theListUpdatesWhenTheLibraryChanges() = runTest(dispatcher) {
        val vm = NotesViewModel(repository, sync, settings)
        subscribed(vm)
        assertEquals(emptyList<String>(), vm.state.value.notes?.map { it.id })
        repository.add("later")
        advanceUntilIdle()
        assertEquals(listOf("later"), vm.state.value.notes?.map { it.id })
    }

    @Test
    fun searchIsDebouncedAndTrimmed() = runTest(dispatcher) {
        val vm = NotesViewModel(repository, sync, settings)
        subscribed(vm)
        val before = repository.queries.size
        vm.openSearch()
        vm.setSearch(" gro")
        vm.setSearch(" groc ")
        advanceTimeBy(100)
        assertEquals(before, repository.queries.size)
        advanceUntilIdle()
        assertEquals("groc", repository.queries.last().search)

        vm.closeSearch()
        advanceUntilIdle()
        assertEquals("", repository.queries.last().search)
    }

    @Test
    fun sortReachesTheQuery() = runTest(dispatcher) {
        val vm = NotesViewModel(repository, sync, settings)
        subscribed(vm)
        vm.setSort(NoteSort.TITLE)
        advanceUntilIdle()
        assertEquals(NoteSort.TITLE, repository.queries.last().sort)
    }

    @Test
    fun aNewNoteInsideATagStartsTagged() = runTest(dispatcher) {
        val vm = NotesViewModel(repository, sync, settings)
        subscribed(vm)
        var created: String? = null
        vm.select(SidebarItem.Tag("work/shuin", "shuin"))
        vm.newNote { created = it }
        advanceUntilIdle()
        assertEquals("\n#work/shuin", repository.notes.getValue(created!!).body)

        vm.select(SidebarItem.Tag("big idea", "big idea"))
        vm.newNote { created = it }
        advanceUntilIdle()
        assertEquals("\n#big idea#", repository.notes.getValue(created!!).body)
        assertEquals(listOf("work/shuin", "big idea"), repository.newNoteTags)
    }

    @Test
    fun aNewNoteOutsideATagStartsEmpty() = runTest(dispatcher) {
        val vm = NotesViewModel(repository, sync, settings)
        subscribed(vm)
        var created: String? = null
        vm.newNote { created = it }
        advanceUntilIdle()
        assertEquals(listOf<String?>(null), repository.newNoteTags)
        assertEquals("", repository.notes.getValue(created!!).body)
    }

    @Test
    fun aNewNoteFromTrashShowsAllNotes() = runTest(dispatcher) {
        val vm = NotesViewModel(repository, sync, settings)
        subscribed(vm)
        vm.select(SidebarItem.Trash)
        vm.newNote {}
        advanceUntilIdle()
        assertEquals(SidebarItem.All, vm.state.value.selection)
    }

    @Test
    fun tagTreeRowsExpandAndCollapse() = runTest(dispatcher) {
        repository.tags = listOf(
            TagNode("work", "work", 2, listOf(TagNode("shuin", "work/shuin", 1, emptyList()))),
            TagNode("home", "home", 1, emptyList()),
        )
        val vm = NotesViewModel(repository, sync, settings)
        subscribed(vm)
        assertEquals(listOf("work", "home"), vm.state.value.tags.map { it.path })

        vm.toggleTag("work")
        advanceUntilIdle()
        val rows = vm.state.value.tags
        assertEquals(listOf("work", "work/shuin", "home"), rows.map { it.path })
        assertEquals(listOf(0, 1, 0), rows.map { it.depth })

        vm.toggleTag("work")
        advanceUntilIdle()
        assertEquals(listOf("work", "home"), vm.state.value.tags.map { it.path })
    }

    @Test
    fun trashAndRestore() = runTest(dispatcher) {
        repository.add("a")
        val vm = NotesViewModel(repository, sync, settings)
        subscribed(vm)
        vm.trash("a")
        advanceUntilIdle()
        assertEquals(emptyList<String>(), vm.state.value.notes?.map { it.id })
        vm.restore("a")
        advanceUntilIdle()
        assertEquals(listOf("a"), vm.state.value.notes?.map { it.id })
        assertNull(vm.state.value.notes?.firstOrNull { it.trashed })
    }

    @Test
    fun syncNoticesShowOneAtATimeAndShowFindsTheCopies() = runTest(dispatcher) {
        val first = SyncNotice.ConflictedCopies(1, 2)
        val second = SyncNotice.Refused(2, 1, "note too large")
        sync.mutableNotices.value = listOf(first, second)
        val vm = NotesViewModel(repository, sync, settings)
        subscribed(vm)
        vm.select(SidebarItem.Trash)
        advanceUntilIdle()
        assertEquals(first, vm.state.value.notice)

        vm.showConflictedCopies()
        vm.dismiss(first)
        advanceUntilIdle()
        assertEquals(second, vm.state.value.notice)
        assertEquals(SidebarItem.All, vm.state.value.selection)
        assertEquals(true, vm.state.value.searching)
        assertEquals("Conflicted copy", vm.state.value.search)
    }

    @Test
    fun pullToRefreshAsksForASync() = runTest(dispatcher) {
        val vm = NotesViewModel(repository, sync, settings)
        vm.refresh()
        assertEquals(1, sync.syncRequests)
    }

    @Test
    fun newNoteInTodayOpensTodaysNoteFromTheTemplate() = runTest(dispatcher) {
        settings.update { it.copy(dailyTemplate = "## Plan") }
        val vm = NotesViewModel(repository, sync, settings)
        subscribed(vm)
        vm.select(SidebarItem.Today)
        var opened: String? = null
        vm.newNote { opened = it }
        advanceUntilIdle()
        assertEquals("today", opened)
        assertEquals(listOf("## Plan" to true), repository.todayOpens)
        assertEquals(SidebarItem.Today, vm.state.value.selection)
        assertEquals(true, settings.settings.value.carryoverAsked)
    }

    @Test
    fun journalLoadsOnlyInToday() = runTest(dispatcher) {
        repository.journalDays = listOf(JournalDay("d1", "2026-12-13", done = 1, open = 0, migrated = 2))
        val vm = NotesViewModel(repository, sync, settings)
        backgroundScope.launch { vm.journal.collect {} }
        advanceUntilIdle()
        assertNull(vm.journal.value.days)
        vm.select(SidebarItem.Today)
        advanceUntilIdle()
        assertEquals(repository.journalDays, vm.journal.value.days)
        var opened: String? = null
        vm.openDay(java.time.LocalDate.parse("2026-12-13")) { opened = it }
        assertEquals("d1", opened)
    }

    @Test
    fun carryoverAsksOnceThenRunsOnItsOwn() = runTest(dispatcher) {
        repository.pending = 2
        val vm = NotesViewModel(repository, sync, settings)
        backgroundScope.launch { vm.journal.collect {} }
        vm.carryOverIfNeeded()
        advanceUntilIdle()
        assertEquals(2, vm.journal.value.carryoverPrompt)
        assertEquals(emptyList<Pair<String, Boolean>>(), repository.todayOpens)

        vm.answerCarryover(bringIn = false) {}
        vm.carryOverIfNeeded()
        advanceUntilIdle()
        assertNull(vm.journal.value.carryoverPrompt)
        assertEquals("Not now moves nothing", emptyList<Pair<String, Boolean>>(), repository.todayOpens)

        settings.update { it.copy(carryoverAsked = true) }
        val later = NotesViewModel(repository, sync, settings)
        later.carryOverIfNeeded()
        advanceUntilIdle()
        assertEquals("once asked, it carries without making a note", listOf("" to false), repository.todayOpens)
    }
}
