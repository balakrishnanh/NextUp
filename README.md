# NextUp

A lightweight, native macOS menu bar calendar app inspired by Notion Calendar's menu bar widget. Built with Swift, AppKit, and EventKit (~15–25 MB RAM, no Electron, no Dock icon).

![NextUp menu bar dropdown](assets/screenshot.jpg)

## Features

- **Automatic next-event display** in the menu bar:
  - Ongoing event: `[color bar] Product Sync · now` (first 5 min), then `Product Sync · 24m left`
  - Upcoming event today: `[color bar] Design Review · in 15m`
  - No more timed events today: monochrome calendar icon
- **Dropdown schedule**:
  - Active event(s) under `Ending in X min` with inline location
  - `Today` (all-day + remaining timed events) and `Tomorrow`
  - Click any event to open it in Apple Calendar, Notion Calendar, or Google Calendar (Web)
- **Settings (`⌘,`)**:
  - Toggle individual calendars grouped by account
  - Launch at Login
  - Hide declined events
  - Default calendar app
  - Max menu bar title length (15–45 chars)

## Requirements

- macOS 14.0 (Sonoma) or later
- Swift 5.9+ (Xcode or Xcode Command Line Tools)

## Build & Install

```bash
./build.sh --launch
```

This runs the unit tests, builds a release binary, generates the app icon, bundles and ad-hoc signs `/Applications/NextUp.app`, and launches it. Pass `--skip-tests` to skip running `swift test`.

## Calendar Accounts

NextUp reads directly from macOS **EventKit**, which automatically includes any calendar accounts signed into **System Settings → Internet Accounts** (iCloud, Google, Exchange, CalDAV).

## Keyboard Shortcuts

| Shortcut | Action |
| --- | --- |
| `⌘1` | Open default calendar app |
| `⌘,` | Open Settings |
| `⌘Q` | Quit NextUp |

## License

MIT License — see [LICENSE](LICENSE).
