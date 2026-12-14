# ADR-010: Quick capture

- **Status:** Accepted
- **Date:** 2026-12-03

## Context

Getting text in took opening the app and pressing New Note. Capture is where note apps win or lose
daily use, and Bear, Drafts and Obsidian all have a way in from outside the app. ADR-007 had
rejected starting a new note with the open tag; Android did it anyway, and the Mac did not.

## Decision

- **New notes start with the open tag** on both apps (`\n#tag`, caret on the title line), and a new
  note left exactly as it started is discarded when you leave it. This supersedes ADR-007's rejection.
- **One capture rule set** in `spec/RULES.md` section 10, implemented once in `ShuinCore.Capture` and
  `NoteStore.capture(_:to:)`: destinations are a new note with an optional tag, Inbox (`#inbox`) and
  the daily note (`# YYYY-MM-DD` plus `#daily`, text appended as a paragraph). Settings pick the default
  per device; the capture panel can change it per capture.
- **Mac:** a floating, non-activating panel using the note editor, opened by a global shortcut chosen
  from presets (Carbon `RegisterEventHotKey`, no Accessibility permission), an optional menu bar item,
  the Services menu ("Capture to Shuin") and a `shuin://capture?text=&to=&tag=` URL that saves without
  UI, for Shortcuts and scripts. Settings gain a Capture tab.
- **Android:** a capture dialog reached from the share sheet, a home-screen widget, launcher shortcuts
  and a Quick Settings tile.

## Rejected

- **App Intents for Shortcuts:** their metadata needs Xcode's build step; the URL covers Shortcuts.
- **A free-form shortcut recorder:** a handful of presets, and a warning when one is taken.
- **Timestamps on daily-note entries:** they break lists and todos captured as the first line.
- **Glance for the widget:** a new dependency for two buttons; `RemoteViews` is enough.

## Consequences

The shortcut only works while Shuin is running; it does not launch the app. Services and the URL
scheme need the packaged app (`package.sh` writes them into `Info.plist`), so `swift run` builds
test them through the self-test instead.
