<div align="center">

<img src="docs/images/icon-256.png" width="128" alt="Notchly app icon">

# Notchly

**Music, prayer times, tasks and Claude, right in the MacBook notch.**

[![Version](https://img.shields.io/badge/version-1.1.0-0A47EA)](https://github.com/adnanakhras2016-creator/notchly/releases)
[![macOS](https://img.shields.io/badge/macOS-14%2B-111111)](#requirements)
[![Swift](https://img.shields.io/badge/Swift-SwiftUI%20%2B%20AppKit-FF6A2B)](https://www.swift.org)
[![License](https://img.shields.io/badge/license-MIT-30D158)](LICENSE)

[العربية](README.ar.md) · [Download](https://github.com/adnanakhras2016-creator/notchly/releases/latest) · [Report a bug](https://github.com/adnanakhras2016-creator/notchly/issues) · [Privacy](PRIVACY.md) · [Security](SECURITY.md)

</div>

![Notchly open on the desktop](docs/images/cover.png)

![The home panel, open](docs/screenshots/notch-home.png)

Notchly turns the notch into a small glass panel. Hover over it to see your day at a glance, then move away and it disappears. The interface is designed right-to-left, for Arabic first.

## Features

- **Home.** One panel with the current song, the next prayer, today's tasks, your Claude usage, this month's calendar and the last three things you copied.
- **Music.** Artwork, progress and controls for whatever is playing on your Mac. Choose what the closed notch shows: artwork and waveform, song title, waveform only, or nothing.
- **Prayer times.** Calculated on your Mac for your city, with reminders three, two and one hour before, and at the adhan. A reminder is skipped when the previous prayer's time has not started yet.
- **Tasks.** Today's tasks from Todoist, Notion and Apple Reminders in one list. Check them off or add a new one without leaving the notch.
- **Claude Code.** See which sessions are working, finished or waiting for your approval, plus your 5-hour and weekly usage.
- **Clipboard.** Links, code, colors and text, recognized and searchable. Passwords marked by your password manager are masked, never written to disk, and removed after a minute.
- **Calendar.** Your week and your events from Apple Calendar.
- **Volume and brightness.** Shown in the notch, in place of the system indicator.

![Prayer, Claude, tasks and clipboard tabs](docs/images/tabs.png)

![Live states of the closed notch](docs/images/alerts.png)

## Settings

Screenshots of the real app.

| **General** | **Home** |
| --- | --- |
| ![General](docs/screenshots/settings-general.png) | ![Home](docs/screenshots/settings-home.png) |
| **Music** | **Alerts** |
| ![Music](docs/screenshots/settings-music.png) | ![Alerts](docs/screenshots/settings-alerts.png) |
| **Prayer** | **Tasks** |
| ![Prayer](docs/screenshots/settings-prayer.png) | ![Tasks](docs/screenshots/settings-tasks.png) |
| **Integrations** | **Claude** |
| ![Integrations](docs/screenshots/settings-integrations.png) | ![Claude](docs/screenshots/settings-claude.png) |
| **Clipboard** | **About** |
| ![Clipboard](docs/screenshots/settings-clipboard.png) | ![About](docs/screenshots/settings-about.png) |

## Requirements

- macOS 14 Sonoma or later
- Any Mac. Without a hardware notch, or on an external display, Notchly draws one at the top of the screen.
- For Claude features: [Claude Code](https://code.claude.com). Usage percentages need a Claude subscription plan; they are not available with an API key.

## Install

1. Download the latest version from [Releases](https://github.com/adnanakhras2016-creator/notchly/releases/latest).
2. Move **Notchly** to your Applications folder and open it.
3. If macOS blocks it the first time, open **System Settings › Privacy & Security** and choose **Open Anyway**.

### Build from source

You need Xcode 16 or later and [XcodeGen](https://github.com/yonaskolb/XcodeGen).

```bash
git clone https://github.com/adnanakhras2016-creator/notchly.git
cd notchly
brew install xcodegen
xcodegen generate
open Notchly.xcodeproj
```

Choose your own team under **Signing & Capabilities**, then press **Run**.

## Permissions

Notchly asks for a permission only when you turn on the feature that needs it. Everything else keeps working if you say no.

| Permission | Used for |
| --- | --- |
| Calendars | Showing your events |
| Reminders | Showing and completing tasks from Apple Reminders |
| Accessibility | Replacing the system volume and brightness indicator |

## Connect Claude Code

Open **Settings › Claude** and choose **Connect**. Notchly shows you the exact change to `~/.claude/settings.json`, keeps a backup, and writes it only after you confirm. Your existing hooks and status line keep working. **Disconnect** removes only what Notchly added.

## Connect your tasks

Open **Settings › Tasks** and connect one source or several.

- **Todoist:** paste your personal API token from Todoist's integration settings.
- **Notion:** create an internal connection in Notion, share your tasks database with it, paste its token, then pick the database and match its title, date and status columns.
- **Apple Reminders:** allow access when macOS asks.

Tokens are stored in the macOS Keychain and sent only to the service they belong to.

## Settings

![Settings window](docs/images/settings.png)

Reorder or hide any section, pick how music appears, choose which alerts can interrupt you, and set your city and calculation method.

## Privacy

Notchly has no account, no analytics and no server. Your clipboard, calendar and Claude activity stay on your Mac. It never stores your Claude prompts or replies. It connects to the internet only to sync the task services you connect and to nothing else.

## Contributing

Issues and pull requests are welcome. For a larger change, please open an issue first so we can agree on the approach. `PROJECT.md` explains the architecture and the design rules.

## Credits

Designed and created by **Adnan Akhras**: [Behance](https://www.behance.net/adnanakhras) · [Instagram](https://www.instagram.com/adnanakhras_design) · [LinkedIn](https://www.linkedin.com/in/adnan-akhras)

Built with [adhan-swift](https://github.com/batoulapps/adhan-swift) (MIT), [mediaremote-adapter](https://github.com/ungive/mediaremote-adapter) (BSD-3-Clause).

Notchly is an independent project. It is not affiliated with Apple or Anthropic.

## License

[MIT](LICENSE) © 2026 Adnan Akhras
