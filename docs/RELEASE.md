# Releasing 1.0.0

What cannot be done without Xcode and an Apple Developer account, in order.

1. `xcodegen generate`, then build the Release configuration in Xcode and run the test suite (`swift test --package-path Packages/NotchCore`).
2. Replace the screenshots in `docs/images` with real ones from the built app.
3. Replace `USERNAME` in `README.md` and `README.ar.md`.
4. Sign with a Developer ID certificate and notarize, or ship unsigned (the README already explains **Open Anyway**).
5. Updates (optional, after 1.0.0): add Sparkle as a Swift package, generate an EdDSA key with `generate_keys`, put the public key in `SUPublicEDKey` and the appcast address in `SUFeedURL`, wire `about.checkUpdates` and `about.autoUpdate`, then list Sparkle's license in `App/Resources/ThirdPartyLicenses.txt` and restore it to the README credits. Until then the app makes no update requests.
