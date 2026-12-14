package app.shuin.android.ui.capture

import androidx.compose.foundation.background
import androidx.compose.foundation.clickable
import androidx.compose.foundation.interaction.MutableInteractionSource
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.imePadding
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.safeDrawingPadding
import androidx.compose.foundation.layout.widthIn
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.text.BasicTextField
import androidx.compose.foundation.text.input.rememberTextFieldState
import androidx.compose.runtime.snapshotFlow
import androidx.compose.material3.Text
import androidx.compose.material3.TextButton
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.remember
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.focus.FocusRequester
import androidx.compose.ui.focus.focusRequester
import androidx.compose.ui.graphics.SolidColor
import androidx.compose.ui.res.stringResource
import androidx.compose.ui.semantics.heading
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.unit.dp
import app.shuin.android.R
import app.shuin.android.data.settings.Settings
import app.shuin.android.ui.notes.NotesViewModel
import app.shuin.android.ui.theme.Radius
import app.shuin.android.ui.theme.ShuinTheme
import app.shuin.android.ui.theme.Space
import app.shuin.core.CaptureDestination

/** A card over the dimmed app behind; tapping outside it cancels. */
@Composable
fun CaptureScreen(state: CaptureUiState, onText: (String) -> Unit, onSave: () -> Unit, onCancel: () -> Unit) {
    val colors = ShuinTheme.colors
    val focus = remember { FocusRequester() }
    LaunchedEffect(Unit) { focus.requestFocus() }
    Box(
        Modifier.fillMaxSize()
            .clickable(remember { MutableInteractionSource() }, indication = null, onClick = onCancel)
            .safeDrawingPadding().imePadding().padding(Space.l),
        contentAlignment = Alignment.TopCenter,
    ) {
        Column(
            Modifier.widthIn(max = 560.dp).fillMaxWidth().padding(top = Space.xxl)
                .background(colors.editor, RoundedCornerShape(Radius.card))
                .clickable(remember { MutableInteractionSource() }, indication = null) {}
                .padding(start = Space.l, end = Space.s, top = Space.l, bottom = Space.s),
        ) {
            Text(
                stringResource(R.string.capture_title), style = ShuinTheme.type.noteTitle, color = colors.text,
                modifier = Modifier.semantics { heading() },
            )
            Text(
                stringResource(R.string.capture_to, destinationText(state.destination)),
                style = ShuinTheme.type.notePreview, color = colors.secondaryText,
                modifier = Modifier.padding(top = 2.dp, end = Space.s),
            )
            val field = rememberTextFieldState(state.text)
            LaunchedEffect(field) { snapshotFlow { field.text.toString() }.collect(onText) }
            BasicTextField(
                state = field,
                textStyle = ShuinTheme.type.body.copy(color = colors.text),
                cursorBrush = SolidColor(colors.accent),
                modifier = Modifier.padding(top = Space.m, end = Space.s).fillMaxWidth()
                    .heightIn(min = 120.dp, max = 320.dp).focusRequester(focus),
                decorator = { inner ->
                    if (field.text.isEmpty()) {
                        Text(stringResource(R.string.capture_hint), style = ShuinTheme.type.body, color = colors.tertiaryText)
                    }
                    inner()
                },
            )
            if (state.failed) {
                Text(
                    stringResource(R.string.capture_failed), style = ShuinTheme.type.notePreview,
                    color = colors.destructive, modifier = Modifier.padding(top = Space.s),
                )
            }
            Row(
                Modifier.fillMaxWidth().padding(top = Space.s),
                horizontalArrangement = Arrangement.End,
            ) {
                TextButton(onClick = onCancel) { Text(stringResource(R.string.cancel), color = colors.secondaryText) }
                TextButton(onClick = onSave, enabled = state.canSave) {
                    Text(stringResource(R.string.action_save), color = if (state.canSave) colors.accent else colors.tertiaryText)
                }
            }
        }
    }
}

@Composable
private fun destinationText(destination: CaptureDestination): String = when (destination) {
    CaptureDestination.Daily -> stringResource(R.string.capture_to_daily)
    is CaptureDestination.Note -> when (val tag = destination.tag) {
        null -> stringResource(R.string.capture_to_note)
        Settings.INBOX_TAG -> stringResource(R.string.capture_to_inbox)
        else -> stringResource(R.string.capture_to_tag, NotesViewModel.tagLiteral(tag))
    }
}

/** The toast shown after a save. */
fun savedMessage(destination: CaptureDestination): Pair<Int, String?> = when (destination) {
    CaptureDestination.Daily -> R.string.capture_saved_daily to null
    is CaptureDestination.Note -> when (val tag = destination.tag) {
        null -> R.string.capture_saved_note to null
        Settings.INBOX_TAG -> R.string.capture_saved_inbox to null
        else -> R.string.capture_saved_tag to NotesViewModel.tagLiteral(tag)
    }
}
