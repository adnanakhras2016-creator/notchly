# Security

[العربية](#الأمان)

## Reporting a vulnerability

Please do not open a public issue for a security problem. Use GitHub's private reporting instead: open the **Security** tab of this repository and choose **Report a vulnerability**. Include the version, macOS version, and the steps to reproduce.

You can expect a first reply within 7 days. Fixes ship in the next release, and the report is credited unless you prefer otherwise.

## Supported versions

Only the latest release receives fixes.

## How Notchly handles secrets

- Tokens and passwords are stored in the macOS Keychain. They are not written to files or logs.
- The clipboard history file is created with permissions `600`. Items marked concealed or transient are never written to disk.
- Network requests use HTTPS, or TLS for Gmail's IMAP. The task client refuses plain HTTP.
- Logs never contain tokens, clipboard contents, Claude prompts or task titles.
- `~/.claude/settings.json` is edited only by the Connect and Disconnect actions, after you confirm. Disconnect restores your original settings.

## Things worth knowing

- **Private APIs.** Brightness reading and Now Playing use mechanisms Apple does not document. Each sits behind a protocol and fails quietly if it stops working. They are listed in `PROJECT.md`, section 12.
- **Bundled Now Playing helper.** A small third-party script (`mediaremote-adapter.pl`) runs under the system's Perl to read Now Playing. It is bundled inside the app and is not downloaded at runtime.
- **Accessibility permission (optional).** It is used for an event tap on system-defined media keys only, to hide the system volume and brightness indicator. Revoke it any time in System Settings.
- **Unsigned builds.** Releases are not signed with a Developer ID or notarized yet. macOS will warn on first open. Verify the download against the `SHA256` file attached to each release:

  ```bash
  shasum -a 256 Notchly-<version>.dmg
  ```

## Building from source

Build from this repository to be sure of what you run. `Scripts/build-dev.sh` produces an ad-hoc signed app without Xcode.

---

# الأمان

## الإبلاغ عن ثغرة

لا تفتح Issue عامة لمشكلة أمنية. استخدم الإبلاغ الخاص من GitHub: تبويب **Security** في المستودع ثم **Report a vulnerability**، واذكر رقم النسخة ونسخة macOS وخطوات إعادة المشكلة. الرد الأول خلال 7 أيام، والإصلاح في الإصدار التالي.

## الأسرار

- الرموز وكلمات المرور في سلسلة مفاتيح macOS، لا في ملفات ولا في السجلات.
- ملف سجل الحافظة بصلاحيات `600`، والعناصر المعلَّمة «مخفية» لا تُكتب على القرص.
- كل الاتصالات عبر HTTPS (وTLS لـGmail).
- لا يُعدَّل `~/.claude/settings.json` إلا بزر «ربط» بعد موافقتك، وفك الربط يعيده كما كان.

## أمور تستحق المعرفة

- **واجهات غير موثّقة:** قراءة السطوع وما يُشغَّل الآن، كلٌّ خلف طبقة تفشل بهدوء، ومذكورة في `PROJECT.md` القسم 12.
- **سكربت مضمَّن لـNow Playing:** `mediaremote-adapter.pl` داخل التطبيق، ولا يُحمَّل من الإنترنت.
- **إذن إمكانية الوصول (اختياري):** لمراقبة مفاتيح الوسائط فقط، ويمكن سحبه في أي وقت.
- **غير موقّع بعد:** تحقق من التحميل بملف `SHA256` المرفق مع كل إصدار.
