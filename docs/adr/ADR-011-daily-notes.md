# ADR-011: Daily notes and carryover

- **Status:** Accepted
- **Date:** 2026-12-14
- **Amends:** ADR-010 (the daily capture destination now creates the note through section 11)

## Context

Tracking done, open and carried-over work meant making a note per day by hand and copying
leftovers forward. Obsidian needs plugins for this and they duplicate open tasks across days,
NotePlan and Logseq leave it to the user, and Bear has no daily notes at all.

## Decision

- **One daily note per day** (`# YYYY-MM-DD` + `#daily`, section 10's identity), made for you.
  The **Today** sidebar item opens it; its list column becomes a journal (month calendar plus
  the daily notes, newest first). It replaces the old Today view of notes edited today.
- **Carryover, Bullet Journal style** (`spec/RULES.md` section 11, `ShuinCore.Daily`): open tasks
  in earlier daily notes move into today under `## Carried over`, and the old line becomes `[>]`.
  It is idempotent, so running it again or on a second device adds nothing twice.
- **History is where a task sits:** `[x]` in day D's note is done on D, `[>]` slipped from D.
  No dates are stamped into text; per-day counts are computed from the bodies, no new columns.
- **A per-device template** with `{{date}}`, `{{weekday}}` and `{{carryover}}`; a day that is only
  its template and left untouched is discarded like any untouched new note.
- Carryover runs when the app starts, becomes active, the day changes, and when Today opens.

## Rejected

- **Copying open tasks without marking them** (Obsidian plugins): the same task shows open on many days.
- **A review prompt every morning** (NotePlan): a daily chore; the `[>]` record keeps the reflection.
- **Completion date stamps:** noise in the text; the day's note already says when.
- **Deterministic daily-note IDs for sync** in v1: deferred; two devices may still each create
  the same day once, which capture could already do.

## Consequences

`[>]` is a new task state every editor draws (`LineSyntax.ListMarker.migrated`, JNI list kind 4).
Archived daily notes are carried from too, since they are outside Trash; a Conflicted copy is not
a daily note (its title changes).
