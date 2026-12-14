package app.shuin.android.ui.notes

import android.text.format.DateFormat
import androidx.compose.foundation.background
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.PaddingValues
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.aspectRatio
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.items
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.material3.HorizontalDivider
import androidx.compose.material3.Icon
import androidx.compose.material3.IconButton
import androidx.compose.material3.Text
import androidx.compose.material3.TextButton
import androidx.compose.runtime.Composable
import androidx.compose.runtime.remember
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.draw.rotate
import androidx.compose.ui.platform.LocalConfiguration
import androidx.compose.ui.res.painterResource
import androidx.compose.ui.res.pluralStringResource
import androidx.compose.ui.res.stringResource
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.unit.dp
import app.shuin.android.R
import app.shuin.android.ui.theme.ShuinTheme
import app.shuin.android.ui.theme.Space
import app.shuin.core.JournalDay
import java.time.LocalDate
import java.time.format.DateTimeFormatter
import java.time.format.TextStyle
import java.time.temporal.WeekFields

/** The Today view (ADR-011): a month of days above the daily notes, newest first. */
@Composable
fun Journal(
    state: JournalUiState,
    days: List<JournalDay>,
    onOpenDay: (LocalDate) -> Unit,
    onShiftMonth: (Long) -> Unit,
    onThisMonth: () -> Unit,
) {
    val byDay = remember(days) { days.associateBy { it.day } }
    LazyColumn(Modifier.fillMaxSize(), contentPadding = PaddingValues(bottom = 96.dp)) {
        item(key = "calendar") { JournalCalendar(state, byDay, onOpenDay, onShiftMonth, onThisMonth) }
        item(key = "rule") { HorizontalDivider(color = ShuinTheme.colors.divider, modifier = Modifier.padding(top = Space.s)) }
        if (days.isEmpty()) {
            item(key = "empty") {
                EmptyState(
                    stringResource(R.string.empty_today_title), stringResource(R.string.empty_today_detail),
                    Modifier.padding(top = Space.xxl),
                )
            }
        }
        items(days, key = { it.id }) { day -> JournalRow(day, state.today, onOpenDay) }
    }
}

@Composable
private fun JournalCalendar(
    state: JournalUiState,
    byDay: Map<String, JournalDay>,
    onOpenDay: (LocalDate) -> Unit,
    onShiftMonth: (Long) -> Unit,
    onThisMonth: () -> Unit,
) {
    val colors = ShuinTheme.colors
    val locale = LocalConfiguration.current.locales[0]
    val firstDay = WeekFields.of(locale).firstDayOfWeek
    val month = state.month
    val title = remember(month, locale) {
        val pattern = DateFormat.getBestDateTimePattern(locale, "LLLLy")
        month.format(DateTimeFormatter.ofPattern(pattern, locale))
    }
    Column(Modifier.padding(horizontal = Space.l)) {
        Row(verticalAlignment = Alignment.CenterVertically) {
            Text(title, style = ShuinTheme.type.label, color = colors.text, modifier = Modifier.weight(1f))
            IconButton(onClick = { onShiftMonth(-1) }) {
                Icon(
                    painterResource(R.drawable.ic_chevron_right), stringResource(R.string.journal_previous_month),
                    tint = colors.secondaryText, modifier = Modifier.rotate(180f),
                )
            }
            TextButton(onClick = onThisMonth) {
                Text(stringResource(R.string.sidebar_today), style = ShuinTheme.type.count, color = colors.secondaryText)
            }
            IconButton(onClick = { onShiftMonth(1) }) {
                Icon(painterResource(R.drawable.ic_chevron_right), stringResource(R.string.journal_next_month), tint = colors.secondaryText)
            }
        }
        Row {
            for (i in 0 until 7) {
                val weekday = firstDay.plus(i.toLong())
                Text(
                    weekday.getDisplayName(TextStyle.NARROW, locale), style = ShuinTheme.type.noteDate,
                    color = colors.tertiaryText, textAlign = TextAlign.Center, modifier = Modifier.weight(1f),
                )
            }
        }
        val first = month.atDay(1)
        val lead = (first.dayOfWeek.value - firstDay.value + 7) % 7
        val start = first.minusDays(lead.toLong())
        for (week in 0 until 6) {
            Row {
                for (d in 0 until 7) {
                    val date = start.plusDays(week * 7L + d)
                    DayCell(date, date.month == month.month, state.today, byDay[date.toString()], onOpenDay, Modifier.weight(1f))
                }
            }
        }
    }
}

@Composable
private fun DayCell(
    date: LocalDate,
    inMonth: Boolean,
    today: LocalDate,
    note: JournalDay?,
    onOpenDay: (LocalDate) -> Unit,
    modifier: Modifier,
) {
    val colors = ShuinTheme.colors
    val isToday = date == today
    val canOpen = note != null || isToday
    val textColor = when {
        isToday -> colors.accent
        !inMonth -> colors.tertiaryText
        else -> colors.text
    }
    Column(
        modifier
            .aspectRatio(1.6f)
            .clip(CircleShape)
            .then(if (canOpen) Modifier.clickable(role = Role.Button) { onOpenDay(date) } else Modifier),
        horizontalAlignment = Alignment.CenterHorizontally,
        verticalArrangement = Arrangement.Center,
    ) {
        Text(
            date.dayOfMonth.toString(),
            style = ShuinTheme.type.count.copy(fontWeight = if (isToday) FontWeight.Bold else FontWeight.Normal),
            color = textColor,
        )
        Spacer(Modifier.height(2.dp))
        // One dot for a day with a note; shuin red when some of its tasks slipped to a later day.
        val dot = when {
            note == null -> null
            note.migrated > 0 -> colors.accent
            else -> colors.tertiaryText
        }
        Box(Modifier.size(4.dp).clip(CircleShape).then(if (dot != null) Modifier.background(dot) else Modifier))
    }
}

@Composable
private fun JournalRow(day: JournalDay, today: LocalDate, onOpenDay: (LocalDate) -> Unit) {
    val colors = ShuinTheme.colors
    val date = LocalDate.parse(day.day)
    val locale = LocalConfiguration.current.locales[0]
    val title = when (date) {
        today -> stringResource(R.string.sidebar_today)
        today.minusDays(1) -> stringResource(R.string.journal_yesterday)
        else -> date.format(DateTimeFormatter.ofPattern(DateFormat.getBestDateTimePattern(locale, "EEEdMMM"), locale))
    }
    Column(
        Modifier
            .fillMaxWidth()
            .clickable(role = Role.Button) { onOpenDay(date) }
            .padding(horizontal = Space.l, vertical = Space.m),
    ) {
        Text(title, style = ShuinTheme.type.noteTitle, color = colors.text)
        Spacer(Modifier.height(2.dp))
        Row {
            Text(summary(day), style = ShuinTheme.type.notePreview, color = colors.secondaryText)
            if (day.migrated > 0) {
                Text(
                    stringResource(R.string.journal_separator) + pluralStringResource(R.plurals.journal_slipped, day.migrated, day.migrated),
                    style = ShuinTheme.type.notePreview, color = colors.accent,
                )
            }
        }
    }
    HorizontalDivider(color = colors.divider, modifier = Modifier.padding(start = Space.l))
}

@Composable
private fun summary(day: JournalDay): String = when {
    day.done == 0 && day.open == 0 && day.migrated == 0 -> stringResource(R.string.journal_no_tasks)
    else -> pluralStringResource(R.plurals.journal_done, day.done, day.done) + stringResource(R.string.journal_separator) +
        pluralStringResource(R.plurals.journal_open, day.open, day.open)
}
