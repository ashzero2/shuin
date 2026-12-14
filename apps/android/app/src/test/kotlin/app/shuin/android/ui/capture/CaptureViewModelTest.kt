package app.shuin.android.ui.capture

import app.shuin.android.data.FakeNotesRepository
import app.shuin.android.data.settings.CaptureTarget
import app.shuin.android.data.settings.Settings
import app.shuin.android.data.settings.SettingsStore
import app.shuin.core.CaptureDestination
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.ExperimentalCoroutinesApi
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.StateFlow
import kotlinx.coroutines.flow.update
import kotlinx.coroutines.test.StandardTestDispatcher
import kotlinx.coroutines.test.advanceUntilIdle
import kotlinx.coroutines.test.resetMain
import kotlinx.coroutines.test.runTest
import kotlinx.coroutines.test.setMain
import org.junit.After
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertTrue
import org.junit.Before
import org.junit.Test

private class MemorySettings(initial: Settings) : SettingsStore {
    private val mutable = MutableStateFlow(initial)
    override val settings: StateFlow<Settings> = mutable
    override fun update(change: (Settings) -> Settings) = mutable.update(change)
}

@OptIn(ExperimentalCoroutinesApi::class)
class CaptureViewModelTest {
    private val dispatcher = StandardTestDispatcher()
    private val repository = FakeNotesRepository()

    @Before
    fun setUp() = Dispatchers.setMain(dispatcher)

    @After
    fun tearDown() = Dispatchers.resetMain()

    private fun viewModel(settings: Settings = Settings(), text: String = "") =
        CaptureViewModel(repository, MemorySettings(settings), text)

    @Test
    fun capturesGoToTheInboxByDefault() = runTest(dispatcher) {
        val vm = viewModel()
        vm.setText("Call Sam")
        var done: CaptureDestination? = null
        vm.save { done = it }
        advanceUntilIdle()
        assertEquals(listOf("Call Sam" to CaptureDestination.Note("inbox")), repository.captures)
        assertEquals(CaptureDestination.Note("inbox"), done)
    }

    @Test
    fun theDestinationFollowsSettings() {
        assertEquals(
            CaptureDestination.Daily, viewModel(Settings(captureTarget = CaptureTarget.DAILY)).state.value.destination,
        )
        assertEquals(
            CaptureDestination.Note("work"),
            viewModel(Settings(captureTarget = CaptureTarget.NEW_NOTE, captureTag = "work")).state.value.destination,
        )
        assertEquals(
            CaptureDestination.Note(null), viewModel(Settings(captureTarget = CaptureTarget.NEW_NOTE)).state.value.destination,
        )
    }

    @Test
    fun blankTextSavesNothing() = runTest(dispatcher) {
        val vm = viewModel()
        vm.setText("  \n ")
        assertFalse(vm.state.value.canSave)
        var called = false
        var done: CaptureDestination? = CaptureDestination.Daily
        vm.save { called = true; done = it }
        advanceUntilIdle()
        assertTrue(called)
        assertEquals(null, done)
        assertTrue(repository.captures.isEmpty())
    }

    @Test
    fun aFailedSaveKeepsTheText() = runTest(dispatcher) {
        val failing = object : app.shuin.android.data.NotesRepository by repository {
            override suspend fun capture(text: String, destination: CaptureDestination, dailyTemplate: String) =
                error("disk full")
        }
        val vm = CaptureViewModel(failing, MemorySettings(Settings()), "keep me")
        var called = false
        vm.save { called = true }
        advanceUntilIdle()
        assertFalse(called)
        assertTrue(vm.state.value.failed)
        assertEquals("keep me", vm.state.value.text)
        assertTrue(vm.state.value.canSave)
    }

    @Test
    fun sharedTextPutsTheSubjectFirst() {
        assertEquals("Article\nhttps://x.y", CaptureViewModel.sharedText("Article", "https://x.y"))
        assertEquals("Read Article now", CaptureViewModel.sharedText("Article", " Read Article now "))
        assertEquals("only text", CaptureViewModel.sharedText(null, "only text"))
        assertEquals("Only subject", CaptureViewModel.sharedText("Only subject", null))
        assertEquals("", CaptureViewModel.sharedText(" ", ""))
    }

    @Test
    fun sharedTextPrefillsTheField() {
        assertEquals("from share", viewModel(text = "from share").state.value.text)
    }
}
