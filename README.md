<img src=".github/res/Sentry-Logo.png" width="200" alt="App icon" align="left"/>

<div>
<h3 style="font-size: 2.5rem; letter-spacing: 1px;">Sentry</h3>
<p style="font-size: 1.15rem; font-weight: 500;">
    <strong>Secure your workflow without stopping it.</strong><br>
    Sentry allows you to "lock" your Mac effectively—preventing unauthorized access with a Kiosk-style shield—while keeping the system technically unlocked. This ensures that long-running tasks like <strong>compiling code, downloading large files, or rendering video</strong> continue uninterrupted in the background, which would otherwise be paused by native macOS sleep.
  </p>

<br/><br/>

<div align="center">

[![GitHub License](https://img.shields.io/github/license/arya2004/sentry)](LICENSE)
  [![Downloads](https://img.shields.io/github/downloads/arya2004/sentry/total.svg)](https://github.com/arya2004/sentry/releases)
  [![Issues](https://img.shields.io/github/issues/arya2004/sentry.svg)](https://github.com/arya2004/sentry/issues)
  [![Pull Requests](https://img.shields.io/github/issues-pr/arya2004/sentry.svg)](https://github.com/arya2004/sentry/pulls)
  [![macOS Version](https://img.shields.io/badge/macOS-13.0%2B-blue.svg)](https://www.apple.com/macos/)

<br/>

<a href="https://github.com/arya2004/sentry/releases"><img src=".github/res/macOS-Download.png" width="160" alt="Download for macOS"/></a>

<br/>

<img src=".github/res/Screenshot.png" width="100%" alt="Sentry Preview"/><br/>

</div>

<hr>

This fork of [Sentry by Monu Kumar](https://github.com/monuk7735/sentry) was modified by arya2004 on December 17, 2026 to add Frost Mode and use GitHub Releases for manual updates.

## Features

- **Frost Mode** - Keeps your desktop live and the pointer moving while blocking typing, clicks, drags and scrolling.
- **Caffeine Mode & System Sleep Prevention** - Prevents display sleep and optionally disables system CPU sleep (`pmset -a disablesleep 1`) natively without `sudo` privileges, keeping your long-running tasks active.
- **Interactive Onboarding Welcome Guide** - Smooth 2-screen welcome flow showcasing core features with quick interactive setup buttons.
- **Redesigned Settings & Aesthetic UI** - Modern translucent window styling with compact category tabs, live toggles, and terminal code snippets.
- **Interactive Shortcut Recorder** - Record global hotkeys with live modifier key badges (`⌘`, `⌥`, `⌃`, `⇧`) and instant validation warnings.
- **Lock Screen Clock & Date** - Displays a modern, macOS-style clock and date widget on the lock screen overlay.
- **Video Screensaver** - Choose a local video to loop silently behind Sentry's lock screen, with a live preview in Settings.
- **CLI Command Monitoring** - Pipe long-running logs and command outputs directly to the lock screen with the integrated `sentry-cli` companion.
- **Kiosk-Style Security** - Hides the Dock, Menu Bar, and disables process switching (`Cmd+Tab`) while locked to prevent unauthorized access.
- **Biometric Unlock** - Integrated directly with **Touch ID** for seamless, fast unlocking.
- **Smart Fallback** - Detects when Touch ID is unavailable (e.g., Clamshell mode) and provides clear instructions to use standard system lock (`Cmd+Ctrl+Q`).
- **Multi-Display Support** - Automatically detects and covers all connected displays, including new connections while locked.
- **Resilient Focus** - Aggressively maintains focus to prevent being bypassed by system shortcuts or other apps.
- **Menu Bar App** - Unobtrusive menu bar extra for instant access to lock screen, caffeine mode, and settings.
- **Launch at Login** - Optionally start Sentry automatically in the menu bar when you log in to your Mac.
- **Updates** - Choose **View Releases** in the menu bar or Settings to download updates for this fork.
- **SwiftUI & AppKit** - Built natively for high performance on macOS.

## Global Shortcuts

Sentry works silently in the background with customizable global shortcuts. By default:

| Shortcut | Description |
| :--- | :--- |
| **Option + Shift + L** | Activates **Sentry Lock**. |
| **Option + Shift + K** | Toggles **Caffeine Mode**. |

> **Note:** You can easily record new custom shortcuts or reset defaults via Sentry's interactive shortcut recorder in Settings.

## Frost Mode

Choose **Frost Mode** from the Sentry menu. If macOS asks for permission, enable Sentry under **System Settings → Privacy & Security → Accessibility**, then choose Frost Mode again. The first time you start Frost, Sentry shows the exit shortcut.

While Frost is active, the display stays awake. Apps keep updating, the pointer moves normally, and there’s no overlay or change to the menu bar icon. Everyone can still read your screen and incoming notifications.

- Press **Option + Shift + F** to bring up your configured Sentry lock screen, then authenticate as usual. This shortcut is fixed and only works during Frost.
- Press **Control + Command + Q** to lock macOS directly.

Frost is intended to prevent casual input. macOS can bypass app-level input filters, and quitting Sentry removes the filter. Use the macOS lock screen when you need privacy or security.

## CLI Integration

Sentry includes a lightweight command-line companion (`sentry-cli`) that allows piping logs, stdout, or running subcommands directly on your lock screen so you can monitor progress in real-time.

### Installation
Go to Sentry **Settings** → **CLI Tool** tab and click **Install CLI Tool** to link it to `/usr/local/bin/sentry-cli`.

### Examples
* **Pipe stdout of a command:**
  ```bash
  make build | sentry-cli --title "Build"
  ```
* **Run a command as a subcommand:**
  ```bash
  sentry-cli --title "Testing" -- npm test
  ```
* **Automatically clear progress when finished:**
  Pass the `-c` or `--clear` option:
  ```bash
  sentry-cli -c --title "Deploy" -- ./deploy.sh
  ```

## Installation

1. Download the DMG from [GitHub Releases](https://github.com/arya2004/sentry/releases).
2. Open the DMG and drag Sentry to Applications.
3. Launch Sentry from Applications. The app runs in the menu bar.

This fork runs outside App Sandbox to support Frost’s system-wide Accessibility input filter. Version 2.3.0 is ad hoc signed and has not been notarized by Apple. macOS may block it on first launch. Verify the checksum against the release before opening the app. If you trust the build, use **System Settings → Privacy & Security → Open Anyway**.

## Usage

1. Launch **Sentry**.
2. Explore the interactive **Welcome Guide** to test core features.
3. Lock your screen using the **Global Shortcut** (`Option + Shift + L`) or click "Lock Screen" in the menu bar.
4. Toggle **Caffeine Mode** (`Option + Shift + K`) to prevent display & system sleep during long render/compile tasks.
5. To unlock, simply use **Touch ID**.

### Video Screensaver

Open **Settings > Screensaver > Choose Video** and select a video supported by macOS, such as an MP4 or MOV file. Sentry stores its own copy, so moving the original does not affect playback. The video loops silently across the custom Sentry lock overlay on each connected display, behind the clock and unlock controls.

Use **Replace Video** to change it or the trash button to return to the black background. Videos do not change the native macOS lock screen; select **Use Sentry Overlay** if that option appears.

## Roadmap

- [x] ~~Implement Kiosk Mode (Sandboxed Input Capture).~~
- [x] ~~Multi-Display Support with dynamic connection handling.~~
- [x] ~~Touch ID Authentication.~~
- [x] ~~Global keyboard shortcut recording and live validation.~~
- [x] ~~Lock screen clock widget and command progress monitoring.~~
- [x] ~~Caffeine mode with system sleep prevention (`pmset -a disablesleep`).~~
- [x] ~~Interactive 2-screen onboarding welcome guide.~~
- [x] ~~Customizable lock screen backgrounds.~~
- [ ] Intruder selfie capture (Future).

## Troubleshooting

**Touch ID not recognized?**
If Sentry fails to detect Touch ID or you are unable to unlock for any reason:
- Press **Command + Control + Q**.
- This will instantly trigger the native macOS system lock, securing your machine regardless of Sentry's state.

## Contributing

Contributions are welcome! Feel free to open issues or submit pull requests.

## License

This project is licensed under the [GPLv3 License](LICENSE).
