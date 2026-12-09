# NextUp

A lightweight, native macOS menu bar calendar app inspired by Notion Calendar's menu bar widget. Built with Swift, AppKit, and EventKit (~15–25 MB RAM, no Electron, no Dock icon).

## Features
- **Automatic next-event display** in the menu bar:
  - Ongoing event: `[color bar] CHEM 111 Lecture · now` (first 5 min), then `· 42m left`
  - Upcoming event today: `[color bar] MATH 411 Lecture · in 15m`
  - No more timed events today: monochrome calendar icon
- **Dropdown schedule**:
  - Active event(s) under `Ending in X min` with inline location
  - `Today` (all-day + remaining timed events) and `Tomorrow`
  - Click any event to open it in Apple Calendar, Notion Calendar, or Google Calendar (Web)
- **Settings (`⌘,`)**:
  - Toggle individual calendars grouped by account
  - Launch at Login, Hide declined events, Default calendar app, Max menu bar title length

## Adding Google / iCloud Calendars
NextUp reads directly from macOS **EventKit**, which automatically includes any calendar accounts signed into **System Settings → Internet Accounts** (iCloud, Google, Exchange, CalDAV).

## Build & Install
```bash
./build.sh --launch
```
This runs the unit tests, builds a release binary, bundles and ad-hoc signs `/Applications/NextUp.app`, and launches it.
