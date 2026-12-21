# Notchly

macOS notch app (SwiftUI + AppKit, macOS 14+). The full specification is in `PROJECT.md`. Read the sections for the milestone you are on before writing code. The approved design is in `docs/design/*.png`.

## Rules

- Work one milestone at a time, in the order of `PROJECT.md` section 14. Stop after each one, say how to try it, and wait for Adnan's go-ahead.
- Talk to Adnan in Syrian Arabic. He is a UI/UX designer: explain results by what he will see, not by code.
- All interface text is formal Arabic (fusha), right-to-left, from the string catalog. Never hard-code a string in a view.
- The app's name comes from `APP_NAME` in `project.yml`. Never write it anywhere else in the source; it may change.
- Match the design images. If something cannot be built as drawn, show the closest option and ask.
- Never copy code from GPL projects (boring.notch, the "Notchi" companion app and similar). This project is MIT.
- Never edit `~/.claude/settings.json` from a script or a test. Only the app's Connect flow touches it, after the user confirms. Use a temporary folder in tests.
- Secrets live in the Keychain. Never log tokens, clipboard contents, Claude prompts or task titles.
- A private API must sit behind a protocol, fail quietly, and be listed in `PROJECT.md` section 12.

## Commands

```bash
xcodegen generate
xcodebuild -project Notchly.xcodeproj -scheme Notchly -configuration Debug build
swift test --package-path Packages/NotchCore
```

After changing `project.yml` or adding a file, run `xcodegen generate` again.
