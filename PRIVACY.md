# Privacy

Notchly runs on your Mac. It has no server, no account, no analytics and no crash reporting. Nothing about you is sent to the author.

[العربية](#الخصوصية)

## What stays on your Mac

| Data | Where | Notes |
| --- | --- | --- |
| Settings | macOS preferences (UserDefaults) | Never leaves the Mac. |
| Clipboard history | `~/Library/Application Support/<app>/history.json`, permissions `600` | Kept for the period you choose in Settings. Items marked as concealed or transient by the app that copied them (password managers) are held in memory only, never written to disk, and removed after a minute. |
| Claude Code events | `~/Library/Application Support/<app>/events/` | Small files written by the hook helper: session state and usage numbers. Prompts and replies are not stored. |
| Tokens and passwords | macOS Keychain | Todoist, Notion, Trello, Microsoft, Gmail app password, Slack, Figma and Toggl. Never written to a file, never logged. |
| Prayer times | Calculated on the Mac | No location request and no network call. You choose a city. |
| Now Playing, volume, brightness | Read from the system | Not stored, not sent anywhere. |

Notchly does not log tokens, clipboard contents, Claude prompts or task titles.

## What leaves your Mac, and only if you connect the service

Nothing is contacted until you connect a service in Settings. Each service is contacted directly from your Mac, with your own credentials. Disconnecting removes the credentials from the Keychain.

| Service | Host | What is read or written |
| --- | --- | --- |
| Todoist | `api.todoist.com` | Your open tasks. Completing or adding a task. |
| Notion | `api.notion.com` | Tasks from the database you choose. Completing or adding a task. |
| Trello | `api.trello.com` | Cards with a due date. Marking one complete. |
| Microsoft To Do | `login.microsoftonline.com`, `graph.microsoft.com` | Your task lists and tasks. Completing or adding a task. |
| Gmail | `imap.gmail.com` (IMAP over TLS) | Only the number of unread messages. No message is opened. |
| Slack | `slack.com` | Unread counts of direct messages. Message text is not read. |
| Figma | `api.figma.com` | Comments on the files whose links you add. |
| Toggl | `api.track.toggl.com` | The running timer. Starting and stopping it. |

Apple Calendar and Apple Reminders are read through the system (EventKit) after you grant access. Google Calendar appears the same way once you add the account in macOS Internet Accounts; Notchly never talks to Google for it. Calendar events are not changed and not sent anywhere.

## Permissions Notchly asks for

- **Calendars and Reminders:** to show your events and tasks.
- **Accessibility (optional):** to hide the system volume and brightness indicator and to tell your key presses from automatic changes. It watches system-defined media keys only. Without it, everything else works.
- **Launch at login (optional).**

## Claude Code

Connecting adds hooks and a status line to `~/.claude/settings.json`, after you confirm. The helper writes only the fields Notchly needs. Disconnecting restores your original settings.

## Updates

Notchly does not check for updates yet, so it makes no update requests.

## Questions

Open an issue at [github.com/adnanakhras2016-creator/notchly/issues](https://github.com/adnanakhras2016-creator/notchly/issues).

---

# الخصوصية

يعمل Notchly على جهازك. لا خادم له، ولا حساب، ولا تحليلات، ولا تقارير أعطال. لا يُرسَل شيء عنك إلى المطوّر.

- **على جهازك فقط:** الإعدادات، وسجل الحافظة (ملف بصلاحيات `600`، وكلمات المرور التي يضع عليها مدير كلمات المرور علامة «مخفي» تبقى في الذاكرة فقط وتُحذف بعد دقيقة)، وأحداث Claude Code (حالة الجلسات وأرقام الاستهلاك بدون نص المحادثة)، وأوقات الصلاة (تُحسب محليًا بدون موقع ولا شبكة).
- **الأسرار:** الرموز وكلمات مرور التطبيقات تُحفظ في سلسلة مفاتيح macOS، ولا تُسجَّل ولا تُكتب في ملف.
- **الاتصال بالشبكة:** لا يتصل التطبيق بأي خدمة إلا بعد أن تربطها أنت من الإعدادات، ويتصل بها مباشرة من جهازك بحسابك: Todoist وNotion وTrello وMicrosoft To Do وGmail (عدد الرسائل غير المقروءة فقط) وSlack (عدد غير المقروء) وFigma (التعليقات) وToggl (المؤقت). فك الربط يحذف بياناتك من سلسلة المفاتيح.
- **التقويم والتذكيرات:** تُقرأ عبر النظام بعد موافقتك. تقويم Google يظهر عبر حسابات الإنترنت في macOS، ولا يتصل Notchly بـGoogle.
- **الأذونات:** التقويم والتذكيرات، وإمكانية الوصول (اختيارية، لإخفاء مؤشر النظام للصوت والسطوع فقط).
- **التحديثات:** لا يفحص التطبيق التحديثات بعد، فلا طلبات تحديث.
