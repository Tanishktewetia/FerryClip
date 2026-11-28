# FerryClip

<p align="center"><img src="branding/FerryClip-logo.png" width="80" height="80" alt="FerryClip logo"></p>

<p align="center"><strong>Clipboard sync between Android and Windows or Mac over your local network.</strong></p>

<p align="center">
  <img src="https://img.shields.io/badge/Windows-desktop-30343B?logo=windows&logoColor=white" alt="Windows desktop">
  <img src="https://img.shields.io/badge/macOS-13%2B-30343B?logo=apple&logoColor=white" alt="macOS 13 and newer">
  <img src="https://img.shields.io/badge/Android-7%2B-138A82?logo=android&logoColor=white" alt="Android 7.0 and newer">
  <img src="https://img.shields.io/badge/Transport-TLS%201.3-C18B42" alt="TLS 1.3 transport">
  <a href="LICENSE"><img src="https://img.shields.io/badge/License-MIT-green.svg" alt="MIT License"></a>
</p>

FerryClip transfers clipboard text directly between an Android phone and a Windows PC or Mac over a reachable local network, protected by mutually authenticated TLS 1.3. There is no cloud clipboard or relay. Android 7.0 (API 24) and newer are supported; Android 10 or newer is required for TLS 1.3 sync. The Mac app needs macOS 13 Ventura or newer and runs natively on Apple silicon and Intel.

## Features

- Pair with a short-lived six-digit code generated on Windows or Mac.
- Save and manage multiple computers independently; Send to PC reaches every connected one.
- Recover connections over local Wi-Fi and hotspot networks, with manual IP entry when needed.
- Sync text from Windows or Mac to Android while connected; sending from Android requires a deliberate notification or Quick Settings action.
- Keep optional clipboard history locally, encrypted at rest, with search, date, source, and pinned filters plus privacy and retention settings. History is not shared between devices.
- Left-click or double-click the Windows tray icon to open the Dashboard. Right-click for **Open FerryClip**, **Pause sync**/**Resume sync**, **Pair new device**, and **Quit FerryClip**; hover over the icon to see the connection status. On first launch, a short welcome guide helps with installing the Android app, pairing, and finding the tray icon; reopen it anytime from **Help & Docs → Show welcome guide again**.
- On Mac, FerryClip lives in the menu bar with the same actions and the same screens as the Windows app.

## Downloads

The current release is [FerryClip v1.0.1](https://github.com/Tanishktewetia/FerryClip/releases/tag/v1.0.1). Fixed-name downloads are available from the [latest release](https://github.com/Tanishktewetia/FerryClip/releases/latest):

- **Windows installer (recommended):** [FerryClip-Windows-Setup.exe](https://github.com/Tanishktewetia/FerryClip/releases/latest/download/FerryClip-Windows-Setup.exe)
- Windows portable: [FerryClip-Windows-Portable.zip](https://github.com/Tanishktewetia/FerryClip/releases/latest/download/FerryClip-Windows-Portable.zip)
- Mac (Apple silicon and Intel, macOS 13+): [FerryClip-macOS.zip](https://github.com/Tanishktewetia/FerryClip/releases/latest/download/FerryClip-macOS.zip)
- Android: [FerryClip-Android.apk](https://github.com/Tanishktewetia/FerryClip/releases/latest/download/FerryClip-Android.apk)
- Windows checksums: [SHA256SUMS-windows.txt](https://github.com/Tanishktewetia/FerryClip/releases/latest/download/SHA256SUMS-windows.txt)
- Mac checksum: [SHA256SUMS-macos.txt](https://github.com/Tanishktewetia/FerryClip/releases/latest/download/SHA256SUMS-macos.txt)
- [All GitHub Releases](https://github.com/Tanishktewetia/FerryClip/releases) · [Project website](https://www.ferryclip.app)

The Windows installer and portable build are currently unsigned. SmartScreen may show an unknown-publisher warning: select **More info**, then **Run anyway** if you choose to proceed. The Android APK is signed with the project’s release key; Android may ask you to allow your browser or file manager to install unknown apps.

The Mac app is ad-hoc signed but not notarized, because notarization requires a paid Apple Developer account. Move **FerryClip.app** to Applications and open it; macOS blocks the first launch. Open **System Settings → Privacy & Security** and select **Open Anyway** (on macOS 13 and 14 you can also Control-click the app and choose **Open**). When macOS asks, allow **Local Network** access so your phone can reach the Mac.

### Verify your download

Download `SHA256SUMS-windows.txt` alongside the Windows file. In PowerShell, run `Get-FileHash -Algorithm SHA256 .\FerryClip-Windows-Setup.exe` (or substitute the portable ZIP), then compare the resulting hash with the matching filename in the checksum file. On Mac, run `shasum -a 256 FerryClip-macOS.zip` in Terminal and compare it with `SHA256SUMS-macos.txt`. A match detects file changes but does not independently prove who published the file.

To inspect the APK signer, run `apksigner verify --print-certs FerryClip-Android.apk` from Android SDK Build Tools. The command verifies APK signing and prints certificate details. The release certificate SHA-256 fingerprint is `81:fc:dc:7f:e4:2f:86:7f:5e:32:ef:43:5c:45:9c:d1:31:3a:18:a1:23:1e:de:0c:9e:b5:be:7c:2a:7c:ba:8d`; compare it with the reported signer certificate SHA-256 digest.

**Android upgrade note:** If you installed an earlier debug-signed FerryClip build, uninstall it once before installing v1.0.0. Android does not accept the release key as an update to the old debug key. Uninstalling removes saved pairing information and clipboard history.

## Code signing policy

The Windows binaries are currently unsigned. The project is applying for free code signing from SignPath Foundation and has not yet been approved. The Mac app is ad-hoc signed and not notarized. Author, Reviewer, and Approver: [Tanishk Tewetia](https://github.com/Tanishktewetia).

This program will not transfer any information to other networked systems unless specifically requested by the user or the person installing or operating it. Clipboard sync and local discovery communicate with the user’s paired devices on their local network; opening project/help links or downloading releases is initiated by the user outside the app’s sync traffic.

<!-- After SignPath Foundation approval, add: Free code signing provided by SignPath.io, certificate by SignPath Foundation -->

## Uninstall

- **Windows installer:** Uninstall FerryClip from **Windows Settings → Apps**. The uninstaller asks whether to delete saved data; the default is **No**. Data folders are `%LOCALAPPDATA%\FerryClip` and `%APPDATA%\ClipSync`; they can contain settings, pairing information, encrypted clipboard history, and logs.
- **Windows portable:** Turn off **Start with Windows** in FerryClip first, then delete the portable files. To remove saved data too, delete the two folders above.
- **Mac:** Turn off **Open at login** in FerryClip, quit it from the menu bar, and move **FerryClip.app** to the Trash. To remove saved data too, delete `~/Library/Application Support/FerryClip` and `~/Library/Logs/FerryClip`.
- **Android:** Uninstall FerryClip as usual from Android settings or the launcher. Android app data, including pairing and history, is removed on uninstall.

## Build from source

Requirements from the project configuration: **.NET 10 SDK**, **JDK 17**, **Android SDK Platform 34**, and PowerShell on Windows; Xcode or the Command Line Tools for the Mac app. Gradle Wrapper 8.11.1 and Android Gradle Plugin 8.7.3 are configured in the repository. Node.js is only needed for the static website.

```powershell
# Build the Windows exe, portable ZIP, and Inno Setup installer
.\scripts\build-windows-installer.ps1

# Build the locally signed Android APKs (requires your local release key)
.\scripts\build-android.ps1

# Optional: build and preview the static website
node site/build.cjs
node site/serve.cjs
```

### macOS

The Mac app in `macos/` is a native Swift menu bar app (macOS 13+). It speaks the same protocol as the Windows app, so the Android app pairs with it the same way. Build it with Xcode or just the Command Line Tools (`xcode-select --install`):

```bash
scripts/build-macos.sh          # → dist/FerryClip.app and dist/FerryClip-macOS.zip (universal, ad-hoc signed)
cd macos && swift test          # Swift tests (needs Xcode): protocol, pairing, TLS server, history filters
```

The app version comes from the Windows csproj, so both desktop apps ship the same version. Data lives in `~/Library/Application Support/FerryClip`, and logs in `~/Library/Logs/FerryClip`.

Android build outputs include both `FerryClip-<versionName>.apk` and the fixed-name `FerryClip-Android.apk` under `dist/`. Windows and Mac outputs are also written to `dist/`. CI builds Windows release artifacts, the universal Mac app with its tests, and Android debug builds; it does not access the local Android signing key.

## Privacy and troubleshooting

Clipboard data transfers directly over the local network using TLS 1.3. Android history uses an Android Keystore-protected key; Windows history uses current-user Windows Data Protection; Mac history uses AES-GCM with a key stored in a file readable only by your user account. History is local to each device. Pausing sync stops transfer in both directions. Android background recovery can depend on notification and battery settings.

For diagnostics, use **Advanced → Diagnostics** on Android and **Settings → Open log folder** on Mac. If FerryClip works over a phone hotspot but not on home Wi-Fi, the router is probably isolating Wi-Fi clients (AP or client isolation); turn that setting off. When reporting an issue, include app versions, network mode, test steps, and expected versus actual behavior. Do not include clipboard contents or other private data.

## Contributing and issues

Bug reports, questions, and contributions are welcome. Please [open an issue](https://github.com/Tanishktewetia/FerryClip/issues) with reproduction steps and relevant diagnostic details.

## License

[![License: MIT](https://img.shields.io/badge/License-MIT-green.svg)](LICENSE)

FerryClip is licensed under the [MIT License](LICENSE). Third-party components and their license texts are listed in [THIRD_PARTY_NOTICES.md](THIRD_PARTY_NOTICES.md).

The FerryClip name and logo are not licensed for use in modified or unofficial versions.
