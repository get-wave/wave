# Changelog

## [0.6.0](https://github.com/get-wave/wave/compare/v0.5.0...v0.6.0) (unreleased)

**Updating from 0.5.0 or older? Download this version by hand.** Those versions look for updates at an address that no longer exists. Drag the new Wave over the old one in Applications. Later updates will arrive on their own.

After you open it:

* macOS asks for Microphone and Accessibility again, because Wave has a new app ID.
* If you saved an API key, macOS asks once whether Wave can read it. Choose **Always Allow**.
* Your settings, history, snippets and downloaded models are carried over.

### New

* **Parakeet speech:** fast speech recognition that runs entirely on your Mac, in 25 European languages. Whisper is still there for 99 languages.
* **Cohere 2 Nano speech:** another on-device model, for 14 languages including Arabic, Chinese, Japanese, Korean and Vietnamese.
* **Dictionary terms work with Parakeet:** Parakeet Ultra now gets more of your names and jargon right.
* **Any AI provider:** use Groq, OpenAI, OpenRouter or any OpenAI-compatible service with your own key, or run models on your Mac with Ollama or LM Studio. Connect several and choose which one handles speech and which handles AI.
* **Transforms:** select text in any app and press ⌥1 to polish it or ⌥2 to turn it into a prompt. You can add your own.
* **Automatic cleanup:** Wave removes "um" and "uh" and keeps the correction when you say "Thursday, no wait, Friday". It's on by default and works without AI. To turn it off, go to Transforms → Automatic Polish.
* **Per-app profiles:** choose how dictation is cleaned up in each app, or paste it exactly as spoken.
* **Coding Agent:** turns speech into clear prompts, with file and function names written as code. One click sets it up for Cursor, iTerm2 and Terminal.
* **Learned corrections:** fix a word Wave got wrong and it gets it right next time. Corrections stay on your Mac.
* **Offline mode:** one switch blocks every cloud provider. Only update checks still go out.
* **Homebrew:** `brew install get-wave/tap/wave-dictation`

### Improved

* Text is pasted sooner after you let go of the shortcut.
* API keys are stored in the macOS Keychain.
* Recordings are deleted as soon as they're transcribed.
* A refreshed look, and setup now includes a speech model choice and a place to try dictation.

### Fixed

* AI Mode answers now paste into Google Docs and Electron apps such as Slack ([#14](https://github.com/get-wave/wave/issues/14)).

### Privacy and licence

* You can choose to share anonymous daily usage: words and features, never your text. It's off unless you turn it on.
* Wave is now open source under the MIT licence.

## [0.5.0](https://github.com/mxvsh/wave/compare/v0.4.2...v0.5.0) (2026-06-15)

### Features

* add dismiss/paste shortcuts, dock setting, and shortcut recorder fixes ([#17](https://github.com/mxvsh/wave/issues/17)) ([6867cec](https://github.com/mxvsh/wave/commit/6867cec9256c2fd4941568df8bcdd890a827376e))
* add home dashboard with usage stats and activity charts ([#18](https://github.com/mxvsh/wave/issues/18)) ([d864b6f](https://github.com/mxvsh/wave/commit/d864b6f6732d6618cc05ec271a95b750095f4bdc))

### Bug Fixes

* analytics url ([50a7899](https://github.com/mxvsh/wave/commit/50a7899669e5ec0f27fae19e00e0f54c2dba7b0a))
* domain url ([37a28f8](https://github.com/mxvsh/wave/commit/37a28f8b8fe74dad019bf9de8d5152a2eb164946))

## [0.4.2](https://github.com/mxvsh/wave/compare/v0.4.1...v0.4.2) (2026-04-19)

### Bug Fixes

* move Sparkle SUFeedURL and SUPublicEDKey into Info.plist ([132bad4](https://github.com/mxvsh/wave/commit/132bad46c6ab74cca960bb49806ccbade686f113))

## [0.4.1](https://github.com/mxvsh/wave/compare/v0.4.0...v0.4.1) (2026-04-19)

### Bug Fixes

* poll pasteboard and pre-delay for reliable text selection in IDEs ([268ad0a](https://github.com/mxvsh/wave/commit/268ad0a22439c6ac7729f89d77dee85bdf3f0374))

## [0.4.0](https://github.com/mxvsh/wave/compare/v0.3.8...v0.4.0) (2026-04-19)

### Features

* implement answer card ([2f1d330](https://github.com/mxvsh/wave/commit/2f1d330d5a017b80c6e16c71e13c2cf0156ec03c))

## [0.3.8](https://github.com/mxvsh/wave/compare/v0.3.7...v0.3.8) (2026-04-04)

## [0.3.7](https://github.com/mxvsh/wave/compare/v0.3.6...v0.3.7) (2026-04-04)

### Bug Fixes

* always use Cmd+V for paste to work in terminal and all apps ([421f754](https://github.com/mxvsh/wave/commit/421f754cc472074c5a03e5e24fecf85d25c4e216))

## [0.3.3](https://github.com/mxvsh/wave/compare/v0.3.2...v0.3.3) (2026-03-30)

### Bug Fixes

* suppress clipboard history recording during paste ([1ace2d3](https://github.com/mxvsh/wave/commit/1ace2d33e5a8f9b6e986522a3a5ca5f043779d8a))

## [0.3.2](https://github.com/mxvsh/wave/compare/v0.3.1...v0.3.2) (2026-03-30)

### Features

* add clear history option with confirmation dialog ([6b25789](https://github.com/mxvsh/wave/commit/6b257891c80c479453436df13482cff0cd57517a))

### Bug Fixes

* correct argument labels in PasteService ([033de68](https://github.com/mxvsh/wave/commit/033de6893be524bb136a473487403232ebbe5eb1))
* use Cmd+V fallback for paste to support terminal and web apps ([1a18850](https://github.com/mxvsh/wave/commit/1a18850f9753ba4b7aea8432d367e017c865bc02))

## [0.3.1](https://github.com/mxvsh/wave/compare/v0.3.0...v0.3.1) (2026-03-30)

### Features

* add option to disable pill during idle state ([a0ade79](https://github.com/mxvsh/wave/commit/a0ade79aba93409e8c2a3c3640d63efa08776dea))
* add pill hover tooltip and press-and-hold to speak ([cef8c77](https://github.com/mxvsh/wave/commit/cef8c77d54913d4fe7e6a2a4fef9f32d5784e6b9))
* move groq section to models tab with masked key display ([d9e2e8b](https://github.com/mxvsh/wave/commit/d9e2e8b9ee3d7856c749acf02826bab53c4c53a0))
* open general settings from menu bar and fix shortcuts label ([bd6baf5](https://github.com/mxvsh/wave/commit/bd6baf50b9ffb7a5cf884f8f5d8fa92bcba08f25))
* selection mode ([54a78b6](https://github.com/mxvsh/wave/commit/54a78b69c15bb8f2c9d6bfca08b4d82225e059cf))

### Bug Fixes

* restart hotkey service when accessibility permission is granted without requiring relaunch ([f29f84d](https://github.com/mxvsh/wave/commit/f29f84d))
* resolve infinite recursion crash in hideOverlayIfIdle ([57f4946](https://github.com/mxvsh/wave/commit/57f4946419d009cf3a240615ef77101638633f04))
* use main run loop for event tap so hotkey works on first launch after update ([10ac898](https://github.com/mxvsh/wave/commit/10ac8989fc3b9805e91007c4625c36fc655ab0bb))

## [0.3.0](https://github.com/mxvsh/wave/compare/v0.2.12...v0.3.0) (2026-03-30)

### Features

* AI Mode with separate shortcut, colored wave overlay, and LLM response via Groq
* Snippets — save reusable text snippets with name and value; AI Mode is aware of them
* Groq cloud transcription with API key verification and model fetching
* Language selection for transcription (auto-detect or ISO 639-1)
* Sidebar redesign using NavigationSplitView with Settings and Help sections
* LLM model picker with pricing table
* LLM system prompt customizable in Models settings
* Recent transcriptions in menu bar (up to 7, click to copy)
* Dictation history limited to 10 most recent on home page
* About and How to Use pages in sidebar
* Brand accent color (#7b6ef6) applied app-wide

### Bug Fixes

* Cmd+Z and Cmd+A now work correctly in text fields
* Left vs Right modifier keys correctly distinguished in shortcut detection
* Shortcut recorder saves combo on key press, confirmed with Enter
* App size reduced by removing PhosphorSwift bundle (84MB)

## [0.2.12](https://github.com/mxvsh/wave/compare/v0.2.11...v0.2.12) (2026-03-19)

### Bug Fixes

* set MACOSX_DEPLOYMENT_TARGET to 14 ([7c3171f](https://github.com/mxvsh/wave/commit/7c3171feb3da2faaf3e21c194f47c22638d9b670))

## [0.2.11](https://github.com/mxvsh/wave/compare/v0.2.10...v0.2.11) (2026-03-17)

## [0.2.10](https://github.com/mxvsh/wave/compare/v0.2.9...v0.2.10) (2026-03-11)

### Bug Fixes

* remove duplicate transcribe call ([ed013f7](https://github.com/mxvsh/wave/commit/ed013f799fbc6a4539679b3b346a0ab8087bec51))

## [0.2.9](https://github.com/mxvsh/wave/compare/v0.2.8...v0.2.9) (2026-03-11)

### Features

* mute system audio during dictation ([#3](https://github.com/mxvsh/wave/issues/3)) ([9c6dc44](https://github.com/mxvsh/wave/commit/9c6dc447b470292baa30c19f09c71dd3c6926423))

## [0.2.8](https://github.com/mxvsh/wave/compare/v0.2.7...v0.2.8) (2026-03-08)

### Bug Fixes

* bump CFBundleVersion alongside marketing version on release ([d2fa1d9](https://github.com/mxvsh/wave/commit/d2fa1d901ddc7a4ccd6ec2120306fe047a6f729e))
* include Info.plist in release version bump hook ([a725bf5](https://github.com/mxvsh/wave/commit/a725bf5032a949ba0e60b164fb463d7b08d7e113))
* resolve menu bar window, onboarding mic stuck, and debug bundle ID ([93a0f23](https://github.com/mxvsh/wave/commit/93a0f23e0f90ce525fa4062123887778f62fc51e))

## [0.2.7](https://github.com/mxvsh/wave/compare/v0.2.6...v0.2.7) (2026-03-08)

### Bug Fixes

* `Combine` import ([8b1cc99](https://github.com/mxvsh/wave/commit/8b1cc99f6437548242c1e40f9cd82a9678af6d60))

* docs: update contributing.md (b20c303)
* chore: separate debug package (b9abeac)
* feat: add live permission gating section to settings (9c9d9f5)

## [0.2.5](https://github.com/mxvsh/wave/compare/v0.2.4...v0.2.5) (2026-03-08)

### Bug Fixes

* **ci:** use macos-26 ([7870581](https://github.com/mxvsh/wave/commit/7870581827950dc4f398f9d554bab35e652da308))

## [0.2.4](https://github.com/mxvsh/wave/compare/v0.2.3...v0.2.4) (2026-03-08)

### Bug Fixes

* `v` prefix in Info.plist ([a29dda6](https://github.com/mxvsh/wave/commit/a29dda629907a3df985b7850eb677d94c29d4234))

## [0.2.3](https://github.com/mxvsh/wave/compare/v0.2.2...v0.2.3) (2026-03-08)

## [0.2.2](https://github.com/mxvsh/wave/compare/v0.2.1...v0.2.2) (2026-03-07)

### Bug Fixes

* download DMG directly into release-dir for appcast generation ([89e07f5](https://github.com/mxvsh/wave/commit/89e07f5d3bfac9877beb9af9336745da4a76d576))

## [0.2.1](https://github.com/mxvsh/wave/compare/v0.2.0...v0.2.1) (2026-03-07)
