# Notchly: project specification

Version 1.0.0 · macOS 14 or later · MIT · Designed by Adnan Akhras

This file is the source of truth for building the app with Claude Code. Where it says **verify**, check the behavior on the real machine before relying on it.

## 1. What we are building

A menu-bar-less macOS app that lives in the MacBook notch. Closed, it looks like the notch and shows small live states. On hover it opens into a glass panel with seven tabs: Home, Music, Prayer, Tasks, Claude, Calendar, Clipboard. A settings window controls everything.

**Goals**

- Feels like part of macOS: soft curves, real blur, quick spring motion.
- Arabic first. Right-to-left layout, formal Arabic text.
- Useful at a glance. Home answers "what now?" without a click.
- Private. No account, no analytics, no server of ours.

**Not in 1.0**

Intel-specific tuning, App Store release, AirDrop shelf, Pomodoro, notes, AI features, iPhone companion, approving a Claude request from the notch (the user opens the session and reads the full request there), Google Tasks (shown as "قريبًا").

## 2. Stack and decisions

| Topic | Decision | Reason |
| --- | --- | --- |
| UI | SwiftUI inside an AppKit `NSPanel` | SwiftUI alone cannot place a window over the notch |
| Minimum OS | macOS 14 | `EventKit` full-access API, Observation |
| Project file | XcodeGen, `project.yml` | Claude Code can edit it safely; `.xcodeproj` is not committed |
| Logic | Local package `Packages/NotchCore`, no UI imports | Fast tests without launching the app |
| Sandbox | Off. Hardened Runtime on. | Media helper, event tap and Claude settings need it |
| Language | Swift 6 toolchain, Swift 5 language mode with strict concurrency warnings | Fewer blockers with AppKit callbacks |
| State | `@Observable` stores on the main actor | One source per feature |
| Storage | `UserDefaults` for settings, JSON files in Application Support, Keychain for tokens | No database needed at this size |

**Dependencies (only these)**

| Package | License | Use |
| --- | --- | --- |
| `github.com/batoulapps/adhan-swift` | MIT | Prayer times |
| `github.com/ungive/mediaremote-adapter` | BSD-3-Clause | Now Playing. Pin a release. |
| `github.com/sparkle-project/Sparkle` | MIT-style | Updates |

Copy each license into `Resources/ThirdPartyLicenses.txt`.

## 3. Folder layout

```
project.yml
App/
  AppDelegate.swift, NotchlyApp.swift
  Notch/        NotchPanel, NotchGeometry, NotchShape, NotchState, HoverMonitor
  Design/       Tokens, GlassBackground, Card, Ring, Switch styles
  Features/     Home, Music, Prayer, Tasks, Claude, Calendar, Clipboard
  Alerts/       AlertCenter, closed-state views
  Settings/     SettingsWindow, one file per page
  System/       MediaController, VolumeMonitor, BrightnessMonitor, MediaKeyTap
  Resources/    Assets.xcassets, Localizable.xcstrings, ThirdPartyLicenses.txt
Helper/         notchly-hook (small command-line tool, bundled in the app)
Packages/NotchCore/
  Sources/      PrayerEngine, ReminderPlanner, AlertQueue, ClaudeEvents,
                ClaudeSettingsEditor, ClipClassifier, TaskModels, TodoistClient,
                NotionClient
  Tests/
docs/design/    approved screens
docs/images/    README images
```

In `project.yml`, define `APP_NAME: Notchly` and `BUNDLE_ID: com.adnanakhras.notchly` once and use them everywhere.

## 4. The notch window

**Panel.** Borderless `NSPanel` with `.nonactivatingPanel`, clear background, no system shadow. Level just above the menu bar. Collection behavior: `canJoinAllSpaces`, `fullScreenAuxiliary`, `stationary`, `ignoresCycle`. It may become key only when a text field needs typing (clipboard search, new task). `LSUIElement` is true, so there is no Dock icon.

**Geometry.** Read the hardware notch from `NSScreen.safeAreaInsets.top`, `auxiliaryTopLeftArea` and `auxiliaryTopRightArea`. Never hard-code its size. The design assumes about 200 × 34 pt; stretch from the measured value. On a screen without a notch, draw one 200 × 34 pt at top center when the setting is on. Recompute on `didChangeScreenParametersNotification`.

**Clicks.** Only the visible shape may catch the mouse. Keep the panel's frame equal to the current shape, or set `ignoresMouseEvents` while the pointer is outside it. Menus beside the closed notch must stay clickable. Test this first.

**Opening.** Pointer inside the closed shape for the configured delay (default 0.2 s) opens it. Leaving for 0.35 s closes it. The global shortcut (default ⌥Space, changeable) toggles it. Esc closes it. Do not close while a menu, drag or text field is active. When the shortcut is already taken, say so in Settings.

**Motion.** One spring for size and corner radius together, response about 0.38, damping about 0.82. Content fades in slightly after the shape starts. With Reduce Motion on, cross-fade in 0.15 s with no scaling.

**Sizes**

| State | Size (pt) |
| --- | --- |
| Closed, idle | hardware notch |
| Closed, live state | notch + 104 on each side; 136 for volume, brightness, Claude and prayer reminders |
| Home | 1220 × 254, radius 46 |
| Other tabs | 740 × 268, radius 40 |

Home never exceeds the screen width minus 80 pt. When space is short, hide the last sections in the user's order instead of shrinking text.

**Shape.** The top corners flare outward into the screen edge ("ears"), the bottom corners are continuous curves. Port this path exactly; `W`, `H` are the body, `e` the ear (20 open, 14 closed), `r` the radius:

```
F = W + 2e,  p = min(1.5r, H - e),  c = 0.3p,  k = 0.34e
M F,0
C F-e+k,0      F-e,k        F-e,e
V H-p
C F-e,H-c      F-e-c,H      F-e-p,H
H e+p
C e+c,H        e,H-c        e,H-p
V e
C e,k          e-k,0        0,0  Z
```

Make it an animatable `Shape` (`W`, `H`, `r`, `e` in `animatableData`).

## 5. Design tokens

**Glass.** `NSVisualEffectView`, `behindWindow`, dark appearance, masked to the shape. Over it, a vertical gradient: black 94% at the top, 76% at 46 pt, 56% at the bottom, so the panel melts into the hardware notch. A 1 pt rim, white 4% at the top to 50% at the bottom. Soft shadow: black 50%, blur 26, offset y 14. On macOS 26 the system glass may be tried, but keep it only if it matches the images. Follow Reduce Transparency with a solid `#101014`.

| Token | Value |
| --- | --- |
| Text | `#FFFFFF` |
| Secondary text | `#C3C3C8` |
| Card fill | white 9%, inner line white 8% |
| Control fill | white 16% |
| Divider | white 14%, 1 pt |
| Orange (waiting, next) | `#FF9F0A` |
| Green (done, on) | `#30D158` |
| Red (today) | `#D9342B` |
| Blue (selected) | `#3B94FF` |
| Cyan (links, tasks) | `#64D2FF` |

**Type.** System font. Titles 14 semibold, body 14, small 12–13, prayer time on Home 42 semibold, countdown in the Prayer tab 64 semibold. Use monospaced digits for anything that ticks.

**Radii.** Card 22, clipboard row 16, task row 13, artwork on Home 22, artwork in Music 30. Settings window 30, its sidebar 22 inset by 10, groups 20.

**Music glow.** On Home and Music, a soft radial glow in the artwork's dominant color behind the artwork.

**Digits.** Western digits (0–9). 12-hour times without a suffix, as drawn. Week starts on Saturday. Month names are the Levantine ones (كانون الأول).

## 6. Closed states and priority

`AlertCenter` owns one queue. The highest active item is drawn; when it ends, the next one returns.

| Priority | State | Right side | Left side | Lasts |
| --- | --- | --- | --- | --- |
| 1 | Volume, brightness | الصوت / السطوع | bar and number | 2 s after the last change |
| 2 | Claude waiting | Claude | بانتظار موافقتك | until resolved |
| 3 | Adhan and prayer reminders | prayer name | بعد 3 ساعات / بعد ساعتين / بعد ساعة, with 1, 2 or 3 filled pips | 10 s |
| 4 | Task due | task title, truncated | الآن | 10 s |
| 5 | Claude finished or failed | project name | اكتملت المهمة / توقفت المهمة | 5 s |
| 6 | Copied | تم النسخ | color chip or type icon | 2 s |
| 7 | Prayer within 15 minutes | prayer name | بعد 12 دقيقة | until the prayer |
| 8 | Music playing | by the chosen look | | while playing |

The one-hour reminder, the last minutes and waiting states use orange. Durations scale with the alert-duration setting, except the ones that wait for an event.

## 7. Features

### 7.1 Home

Right to left: Music, next prayer, today's tasks, Claude usage, month calendar, last 3 clipboard items. The user can reorder and hide sections. Tapping a section's title opens its tab. A section with no data explains itself in one line with an action, for example "اربط حساب المهام".

### 7.2 Music

Bundle `mediaremote-adapter.pl` and `MediaRemoteAdapter.framework` (bundled, **not linked**). Since macOS 15.4 an app cannot read Now Playing directly, so run:

```
/usr/bin/perl <absolute>/mediaremote-adapter.pl <absolute>/MediaRemoteAdapter.framework stream --debounce=100
```

- Output is JSON per line with `type`, `diff` and `payload`. Merge diffs. Use `title`, `artist`, `playing`, `duration`, `elapsedTime`, `timestamp`, `playbackRate`, `artworkData`, `bundleIdentifier`, `supportedCommands`.
- Control with `send <command id>` using an id the current app supports, and `seek <microseconds>`.
- Advance the progress locally from `elapsedTime`, `timestamp` and `playbackRate`.
- Follow the adapter's README: a non-zero exit is fatal, do not restart in a loop. Show "تعذّر الوصول إلى الموسيقى" and offer a retry button.
- The waveform is decorative. Do not claim it analyzes sound. Stop it when paused and with Reduce Motion.
- Sign the framework and script resources with the app. **Verify** the signed, notarized build, not only Debug.
- Closed looks: artwork and waveform (default), song title, waveform only, nothing.

### 7.3 Prayer

`adhan-swift`, default method `muslimWorldLeague`, Shafi madhab, city Aleppo (36.2021, 37.1343, `Asia/Damascus`). Ship a small offline city list; location is optional. Always compute in the city's time zone.

Tab: countdown, city, reminder switch, the sun curve with six points (Fajr, sunrise, Dhuhr, Asr, Maghrib, Isha) and today's times. On Friday, Dhuhr is labeled الجمعة. After Isha, the next prayer is tomorrow's Fajr.

**Reminder rule.** Offsets 3 h, 2 h, 1 h and 0. With "تخطّي" on (default), a reminder fires only if its time is at or after the previous prayer's time. Sunrise is not a prayer for this rule.

Check values for Aleppo on 2026-12-18 (allow ±2 minutes): Fajr 06:05, sunrise 07:37, Dhuhr 12:28, Asr 15:01, Maghrib 17:19, Isha 18:46.

| Prayer | 3 h | 2 h | 1 h |
| --- | --- | --- | --- |
| Dhuhr | yes | yes | yes |
| Asr | skip | yes | yes |
| Maghrib | skip | yes | yes |
| Isha | skip | skip | yes |

Re-plan at midnight, after wake, and on clock, time-zone or city change. If the Mac slept through a reminder, do not show it late; show the current state. Include a per-prayer minute adjustment so the user can match the local timetable.

### 7.4 Tasks

One list from every connected source.

```swift
protocol TaskSource {
    var id: TaskSourceID { get }
    func tasks(for range: TaskRange) async throws -> [TaskItem]
    func setCompleted(_ id: String, _ done: Bool) async throws
    func create(_ draft: TaskDraft) async throws -> TaskItem
}
struct TaskItem { id, source, title, project, due: TaskDue?, isCompleted, url }
```

`TaskDue` distinguishes a date from a date with time. Never turn a date into midnight.

**Todoist.** Base `https://api.todoist.com/api/v1`, `Authorization: Bearer <personal token>`. `GET /tasks/filter?query=today` (also `overdue` and the next 7 days), results in `results` with `next_cursor`; `POST /tasks`, `POST /tasks/{id}/close`, `POST /tasks/{id}/reopen`. Closing a recurring task moves it to its next date, so refresh after closing. 1.0 uses a personal token; OAuth with PKCE can come later. Confirm the fields in the current reference: developer.todoist.com/api/v1.

**Notion.** Base `https://api.notion.com/v1`, token of an internal connection, required `Notion-Version` header (2026-03-11 when this was written; pin it). Query `POST /data_sources/{id}/query`, not the old database endpoint. The user shares the database with the connection, then picks it and maps columns: title, date, status or checkbox, and which status means done. Update with `PATCH /pages/{id}`, create with `POST /pages`. Limit: about 3 requests per second; honor `Retry-After`.

**Apple Reminders.** `EventKit`, `requestFullAccessToReminders`.

**Behavior**

- Refresh on open when older than 60 s, every 5 minutes in the background, after wake, and after a change.
- Completing is optimistic. Show "تراجع" for 4 s. If the request fails, put the task back and say why.
- Cache the last result so the panel opens instantly and works offline, marked "آخر تحديث قبل …".
- Tab filters: اليوم, القادمة, المتأخرة. Home shows 4 by default, unfinished first, then by time.
- An expired token shows "انتهت صلاحية الربط" with a reconnect button for that source only. Other sources keep working.
- A new task goes to the chosen default source. Do not parse natural language in 1.0: one title field and a date picker.
- Do not use the services' logos. Use the letter tiles as drawn.

### 7.5 Claude

Two official mechanisms of Claude Code, both in `~/.claude/settings.json`. Both call the bundled helper `notchly-hook`, installed at `~/Library/Application Support/Notchly/bin/`.

**Session state, from hooks** (command hooks with `"async": true`, so they never slow Claude down):

| Event | Matcher | State |
| --- | --- | --- |
| `SessionStart` | | known |
| `UserPromptSubmit` | | قيد العمل |
| `Notification` | `permission_prompt`, `elicitation_dialog`, `agent_needs_input` | بانتظار موافقتك |
| `PostToolUse` | | قيد العمل (clears waiting) |
| `Stop` | | اكتملت المهمة |
| `StopFailure` | | توقفت المهمة |
| `Interrupt` | | idle |
| `SessionEnd` | | removed |

`Interrupt` ignores `async`, so the helper must return at once. `SessionEnd` hooks share a very short time budget, so keep the helper tiny. A permission the user denies may not produce `PostToolUse`; also clear waiting on `Stop` and `Interrupt`.

**Usage, from the status line.** Claude Code sends the status line command JSON on stdin with `rate_limits.five_hour.used_percentage`, `rate_limits.five_hour.resets_at`, and the same for `seven_day`. `resets_at` is Unix seconds. This appears only for claude.ai subscribers and only after the first response in a session, and either window can be missing. Show "لا تتوفر بيانات بعد" instead of 0%. When `resets_at` has passed, show 0% as estimated until new data arrives. Also show when the numbers were last updated, since they refresh only while Claude Code is in use.

Never scrape claude.ai, read Claude's credentials, or call undocumented endpoints for usage.

**Helper.** Reads stdin, keeps only `session_id`, `cwd`, event name, matcher kind, time, and the rate-limit numbers, and writes one small file atomically to `~/Library/Application Support/Notchly/events/`. It must drop prompts, `last_assistant_message`, tool input and transcript paths. It always exits 0 and works when the app is closed. The app watches the folder, applies events in time order, and deletes them.

**An existing status line must survive.** If the user has one, save its command, run the helper as a wrapper that passes the same stdin to it and prints its output unchanged. Without one, print nothing extra.

**Connect flow**

1. Read the file. If it is not valid JSON, stop and explain. Never overwrite it.
2. Show a readable before and after.
3. On confirmation, back it up next to the original with a timestamp, merge, and write atomically.
4. Mark our entries by the helper's path. Disconnect removes only those and restores the previous status line.

Project name is the last part of `cwd`. Sessions silent for 24 hours disappear. "فتح الجلسة" activates the chosen terminal app; **verify** whether a specific window can be focused, and do not promise it if not. Usage alert at 80% by default, once per window.

### 7.6 Calendar

`EventKit`, `requestFullAccessToEvents`. Home shows the month with today in red. The tab shows this week and the selected day's events with the calendar's color. Respect hidden calendars. Clicking an event opens Calendar.

### 7.7 Clipboard

- Poll `NSPasteboard.general.changeCount` every 0.5 s; there is no change notification.
- Types: link, color (hex), code, image, file, text, password. Search, filter, click to copy again, pin.
- Skip items marked `org.nspasteboard.TransientType` or `AutoGeneratedType`. Items marked `org.nspasteboard.ConcealedType` are passwords: show dots, keep in memory only, delete after 60 s. **Never** guess passwords from text patterns and never promise to catch unmarked ones.
- Excluded apps list, retention (default one week), clear all with confirmation.
- History file readable only by the user (mode 0600). Images above 5 MB keep a thumbnail only.
- macOS has a pasteboard privacy setting. On 15.4 and later check `NSPasteboard.general.accessBehavior`; if access is denied, explain it and link to the settings pane instead of polling.

### 7.8 Volume and brightness

- Volume: CoreAudio listener on the default output device; follow device changes. Some displays expose no volume, so show nothing for them.
- Brightness: no public API. Load `DisplayServices` with `dlopen`, behind a protocol. If it fails, hide the feature.
- To replace the system indicator, a `CGEventTap` catches the media keys, the app changes the level itself and swallows the key. This needs Accessibility. Without permission, do not swallow anything: show our indicator next to the system's.
- If the tap is disabled by a timeout, re-enable it. Keys must keep working if the app crashes. Respect ⇧⌥ fine steps and mute.
- Compare against macOS 14, 15 and 26, where the system indicator differs.

## 8. Settings

Window 960 × 688, glass, sidebar on the right. One instance. Changes apply immediately.

| Page | Setting | Default |
| --- | --- | --- |
| عام | تشغيل التطبيق عند بدء تشغيل الجهاز (`SMAppService`) | off until the user turns it on |
| | إظهار النوتش على الشاشات الخارجية | on |
| | الفتح عند تمرير المؤشر فوقه | on |
| | التأخير قبل الفتح | 0.2 s (0–1) |
| | اختصار الفتح | ⌥Space |
| | الشاشة الافتراضية عند الفتح | الرئيسية |
| | شفافية الخلفية | 20% |
| | اللغة | العربية |
| الرئيسية | order and visibility of the 6 sections | as drawn |
| الموسيقى | مظهر النوتش عند تشغيل الموسيقى | الغلاف والموجة الصوتية |
| | مدة الظهور | طوال مدة التشغيل |
| | الإخفاء عند إيقاف الموسيقى | on |
| | تلوين الموجة وفق ألوان الغلاف | on |
| التنبيهات | الصوت، السطوع، تغيّر الأغنية | on |
| | نسخ عنصر جديد | off |
| | مدة ظهور التنبيه | 2 s (1–5) |
| | إخفاء مؤشر النظام للصوت والسطوع | off until permission |
| | تشغيل صوت مع التنبيه | off |
| | الاقتصار على تنبيهات الصلاة وClaude في وضع التركيز | see section 12 |
| الصلاة | التذكير بثلاث ساعات، بساعتين، بساعة، عند الأذان | on |
| | تخطّي التذكير ما لم يدخل وقت الصلاة السابقة | on |
| | صوت التنبيه، المدينة، طريقة الحساب | نغمة قصيرة، حلب، رابطة العالم الإسلامي |
| المهام | connections, عدد المهام في الرئيسية, مصدر المهام الجديدة | 4 |
| | إظهار المهام المكتملة، التنبيه عند حلول موعد المهمة | on |
| Claude | connection, alerts for waiting, done, error | on |
| | إظهار استهلاك آخر 5 ساعات والأسبوع، التنبيه عند بلوغ | on, 80% |
| | فتح الجلسات باستخدام | Terminal |
| الحافظة | عدد العناصر، مدة الاحتفاظ | 3, أسبوع |
| | اللصق كنص عادي | off |
| | إخفاء كلمات المرور، حذفها بعد | on, دقيقة |
| | التطبيقات المستثناة، مسح السجل | |
| حول المشروع | version, Adnan Akhras, links, updates, licenses | |

About links: behance.net/adnanakhras, instagram.com/adnanakhras_design, linkedin.com/in/adnan-akhras. Read the version from the bundle.

## 9. First run

Four short steps, each skippable: what the app does, city, tasks, Claude. Ask for a system permission only when its feature is turned on, with one sentence saying why. A denied permission shows a button to System Settings and never blocks the rest.

## 10. Language and accessibility

- `Localizable.xcstrings`, development language Arabic. Add English before the public release, because GitHub visitors will expect it.
- Formal Arabic with correct plurals: use the catalog's plural forms (ساعة، ساعتان، 3 ساعات، 11 ساعة).
- Media controls, progress bars, URLs, code and hex values stay left-to-right. Isolate Latin text inside Arabic lines.
- Every control has a VoiceOver label. Full keyboard use in the open panel. Contrast at least 4.5:1 over light and dark wallpapers.

## 11. Security and privacy

- Tokens in the Keychain, this device only. HTTPS only.
- Network hosts: `api.todoist.com`, `api.notion.com`, and the update feed. Nothing else.
- Logs use `OSLog` with private redaction. No clipboard text, task titles, prompts or tokens, not even in Debug.
- Treat task titles, song names and clipboard text as plain text. Never render them as markup or run them.
- `PrivacyInfo.xcprivacy` is optional outside the App Store. The README's privacy section must stay true.

Usage strings needed: calendars (full access), reminders (full access), location when in use. With Hardened Runtime add the calendar and location entitlements; **verify** Reminders access in a signed build.

## 12. Known risks

| Risk | Plan |
| --- | --- |
| Now Playing depends on a workaround that Apple can close | Protocol, quiet failure, feature can be turned off |
| Brightness uses a private framework | Same |
| Focus mode has no simple public API for this | Try it last. If it needs Full Disk Access or is unreliable, remove the setting from 1.0 and tell Adnan. |
| Claude Code may rename fields | Every field optional; tests with saved samples; check code.claude.com/docs/en/hooks and /statusline before starting milestone 7 |
| Unsigned builds are blocked on first open | README explains it. Developer ID signing and notarization need a paid Apple Developer account; Adnan decides. |
| The name is already used by other Mac notch apps | `APP_NAME` in one place. Decide before the first public release. |

## 13. Tests

Unit tests in `NotchCore`:

- Prayer times and the reminder table in 7.3, midnight, Friday, a time-zone change.
- Alert queue: interruption, return, expiry, two waiting sessions.
- Claude events: each event, missing fields, out-of-order files, a broken file.
- Settings editor: empty file, existing hooks, existing status line, invalid JSON, connect twice, disconnect restores the original byte-for-byte meaning.
- Clipboard classifier, concealed and transient items.
- Todoist and Notion clients with recorded sample JSON: paging, 401, 429, offline.
- Task dates: date only, date with time, overdue across midnight.

By hand: notch and external screens, full-screen apps, Spaces, sleep and wake, light and dark wallpapers, Reduce Motion, Reduce Transparency, VoiceOver.

Budgets: idle CPU under 1%, memory under 150 MB, panel visible within 100 ms of the delay ending.

## 14. Milestones

Finish one, let Adnan try it, then go on.

1. **Shell.** Project, panel, shape, glass, hover, motion, empty tabs, external screens. *Done when* it matches `docs/design/Main.png` in outline and menus beside the notch stay clickable.
2. **Design system and Settings.** Tokens, controls, all settings pages saving their values, string catalog. *Done when* each page matches its image.
3. **Prayer and Calendar.** *Done when* the check values in 7.3 pass and reminders appear at a simulated time.
4. **Music.** *Done when* Music, Spotify and a browser video all work, and the four closed looks switch live.
5. **Clipboard.** *Done when* a password copied from a password manager is masked and gone after a minute.
6. **Tasks.** Reminders first, then Todoist, then Notion. *Done when* completing, undoing and adding work in each, and offline shows the cache.
7. **Claude.** *Done when* a real session goes through working, waiting and done, usage matches Claude Code, and Disconnect leaves the settings file as it was.
8. **Volume and brightness.** *Done when* keys work with and without permission and after the app quits.
9. **Home and alerts.** Assemble Home, reorder, priorities. *Done when* it matches `docs/design/Main.png` and `docs/design/Closed.png`.
10. **Release.** First run, English, app icon, updates, licenses, README check against the real app, `1.0.0` build.

**App icon.** `docs/images/icon-1024.png` already follows the macOS grid. Generate the asset catalog sizes from it.

## 15. Definition of done for 1.0.0

- Every README claim is true in the built app. Remove any that is not.
- README images replaced with real screenshots.
- `USERNAME` in both README files replaced with the GitHub account.
- No placeholder text, no crash in a full day of use, all tests pass.
- The name is final.

## First message for Claude Code

> اقرأ CLAUDE.md و PROJECT.md وشوف الصور بمجلد docs/design. لخّصلي فهمك للمشروع بعشر أسطر، وقلّي شو بدك مني قبل ما تبلّش. بعدها نفّذ المرحلة 1 بس ووقف.
