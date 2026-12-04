<div align="center">

<img src="docs/assets/banner.svg" width="100%" alt="FerryClip: copy here, paste there. Clipboard sync between Android and Windows or Mac over your own network.">

<br>

<a href="https://github.com/Tanishktewetia/FerryClip/releases/latest"><img src="https://img.shields.io/github/v/release/Tanishktewetia/FerryClip?style=flat-square&label=release&color=4fd1f5&labelColor=0d1a30" alt="Latest release"></a>
<a href="https://github.com/Tanishktewetia/FerryClip/actions/workflows/ci.yml"><img src="https://img.shields.io/github/actions/workflow/status/Tanishktewetia/FerryClip/ci.yml?branch=main&style=flat-square&label=CI&labelColor=0d1a30" alt="CI status"></a>
<a href="https://github.com/Tanishktewetia/FerryClip/releases"><img src="https://img.shields.io/github/downloads/Tanishktewetia/FerryClip/total?style=flat-square&color=7aa7ff&labelColor=0d1a30" alt="Total downloads"></a>
<img src="https://img.shields.io/badge/transport-mutual%20TLS%201.3-5eead4?style=flat-square&labelColor=0d1a30" alt="Mutual TLS 1.3 transport">
<a href="LICENSE"><img src="https://img.shields.io/badge/license-MIT-c4a5ff?style=flat-square&labelColor=0d1a30" alt="MIT License"></a>

<a href="https://github.com/Tanishktewetia/FerryClip/releases/latest/download/FerryClip-Windows-Setup.exe"><img src="https://img.shields.io/badge/Windows-Download%20installer-0078D4?style=for-the-badge&logo=data:image/svg%2bxml;base64,PHN2ZyB4bWxucz0iaHR0cDovL3d3dy53My5vcmcvMjAwMC9zdmciIHZpZXdCb3g9IjAgMCAyNCAyNCI+PHBhdGggZmlsbD0iI2ZmZiIgZD0iTTIgMy41IDEwLjUgMi4zdjguOUgyek0xMS41IDIuMiAyMiAuN3YxMC41SDExLjV6TTIgMTIuMmg4LjV2OC45TDIgMTkuOXpNMTEuNSAxMi4ySDIydjEwLjZsLTEwLjUtMS41eiIvPjwvc3ZnPg==" alt="Download for Windows"></a>
<a href="https://github.com/Tanishktewetia/FerryClip/releases/latest/download/FerryClip-macOS.zip"><img src="https://img.shields.io/badge/macOS-Download%20app-1d1d1f?style=for-the-badge&logo=apple&logoColor=white" alt="Download for macOS"></a>
<a href="https://github.com/Tanishktewetia/FerryClip/releases/latest/download/FerryClip-Android.apk"><img src="https://img.shields.io/badge/Android-Download%20APK-3DDC84?style=for-the-badge&logo=android&logoColor=white" alt="Download for Android"></a>

<sub><a href="https://ferryclip.app">Website</a> · <a href="https://ferryclip.app/docs.html">Docs</a> · <a href="https://github.com/Tanishktewetia/FerryClip/releases">All releases</a> · <a href="https://github.com/Tanishktewetia/FerryClip/issues">Report a bug</a></sub>

<br>

<img src="docs/assets/screenshots/mac-dashboard.png" width="92%" alt="FerryClip for Mac: the Dashboard with a connected Android phone and recent clipboard items">

</div>

Copy a link on your computer and it is already on your phone. Copy an OTP on your phone, tap **Send to PC**, and paste it on your desktop. FerryClip moves clipboard text **directly between an Android phone and a Windows PC or Mac** over your local network, protected by mutually authenticated TLS 1.3. There is no cloud clipboard, no relay server and no account.

<img src="docs/assets/divider.svg" width="100%" alt="">

## ✨ Highlights

<table>
<tr>
<td width="33%" valign="top">

### 🔐 Private by design
Mutual TLS 1.3 between devices you paired yourself. Each side pins the other's certificate fingerprint. Nothing goes through a server.

</td>
<td width="33%" valign="top">

### 🔢 Six-digit pairing
Generate a short-lived code on Windows or Mac and type it on your phone. The code expires after 2 minutes and allows 3 tries.

</td>
<td width="33%" valign="top">

### 📡 Finds your computer
Automatic discovery over mDNS and UDP on Wi-Fi or a phone hotspot, with manual IP entry when a network blocks it.

</td>
</tr>
<tr>
<td valign="top">

### 💻 Many computers
Save and manage several computers independently. **Send to PC** reaches every connected one.

</td>
<td valign="top">

### 🗂️ Encrypted history
Optional, local and encrypted at rest, with search, date, source and pinned filters. History is never shared between devices.

</td>
<td valign="top">

### 🎯 Deliberate sending
Computer → phone is automatic while connected. Phone → computer only happens from the notification or Quick Settings tile.

</td>
</tr>
</table>

<img src="docs/assets/divider.svg" width="100%" alt="">

## 🖼️ Screenshots

### Mac

<table>
<tr>
<td width="50%"><img src="docs/assets/screenshots/mac-pairing.png" alt="Pairing: a six-digit code with a two-minute countdown"><p align="center"><sub><b>Pair a phone</b> with a one-time code</sub></p></td>
<td width="50%"><img src="docs/assets/screenshots/mac-history.png" alt="History with search, source filters, date filter and pinned clips"><p align="center"><sub><b>History</b> with search, filters and pins</sub></p></td>
</tr>
<tr>
<td><img src="docs/assets/screenshots/mac-devices.png" alt="Devices page showing a connected phone and its connection details"><p align="center"><sub><b>Devices</b> and live connection details</sub></p></td>
<td><img src="docs/assets/screenshots/mac-settings.png" alt="Settings for startup, sync and clipboard history"><p align="center"><sub><b>Settings</b> for startup, sync and history</sub></p></td>
</tr>
</table>

<details>
<summary><b>▶ Watch the Mac welcome guide</b></summary>
<br>
<p align="center"><img src="docs/assets/screenshots/mac-welcome-tour.webp" width="88%" alt="Animated tour of the five-step Mac welcome guide"></p>
</details>

### Android

<p align="center"><img src="docs/assets/screenshots/android-screens.png" width="100%" alt="Android app: welcome screen, pairing steps, the Send to PC notification and Quick Settings tile, and Settings"></p>
<p align="center"><sub>Welcome · Pairing · <b>Send to PC</b> from the notification shade · Settings</sub></p>

### Windows

<table>
<tr>
<td width="68%"><img src="docs/assets/screenshots/windows-dashboard.png" alt="Windows Dashboard with sync paused and recent clipboard items"></td>
<td width="32%" align="center"><img src="docs/assets/screenshots/windows-tray.png" alt="Windows tray menu: Open FerryClip, Pause sync, Pair new device, Quit FerryClip"><br><sub>Tray menu: open, pause, pair, quit</sub></td>
</tr>
</table>

<sub>Mac screenshots are rendered by the app's built-in snapshot mode with sample data.</sub>

<img src="docs/assets/divider.svg" width="100%" alt="">

## 🏗️ Architecture

<p align="center"><img src="docs/assets/architecture.svg" width="100%" alt="Architecture: the Android app discovers a Windows or Mac computer on the local network, pairs once with a six-digit code, then syncs clipboard text over mutual TLS 1.3 on TCP 48653 using CSP1 frames, with no cloud relay"></p>

The Windows app (.NET 10, WPF) and the Mac app (Swift, SwiftUI) speak exactly the same wire protocol, so the Android app pairs with either one the same way and never needs to know which it is talking to.

### Pairing and sync, step by step

```mermaid
sequenceDiagram
    autonumber
    participant P as 📱 Android
    participant C as 💻 Windows or Mac
    C-->>P: Advertise _clipsync._tcp (mDNS) and FERRYCLIP-LAN/1 (UDP)
    Note over C: You click Generate code<br/>(random six digits, valid 2 min)
    P->>C: TLS 1.3 handshake on TCP 48653, both sides present certificates
    C->>P: PAIR | computer fingerprint
    P->>C: CONFIRM | six-digit code
    Note over C: Wrong code? 3 tries, then the code is closed
    C->>P: PAIRED | computer name
    Note over P,C: Each side pins the other's SHA-256 certificate fingerprint
    P->>C: HELLO (CSP1 session, Lamport clock)
    C->>P: STATE: text you copied on the computer
    P->>C: STATE: text you chose to Send to PC
    loop While connected
        C->>P: PING / PONG
    end
```

### Security model

| | Android | Windows | Mac |
| --- | --- | --- | --- |
| **Transport** | TLS 1.3 client, pinned computer fingerprint | `SslStream` TLS 1.3 server, client certificate required | Network.framework TLS 1.3 server, client certificate required |
| **Device identity** | Key in Android Keystore | Self-signed certificate, protected with Windows Data Protection | Self-signed identity in a file only your user can read |
| **History at rest** | AES-GCM, key in Android Keystore | Current-user Windows Data Protection | AES-GCM (CryptoKit), key readable only by your user |
| **Sensitive clips in history** | Android-flagged passwords and OTPs can be kept out of history | Password-manager exclusion formats are marked sensitive and masked | Concealed password-manager clips are marked sensitive; transient clips are ignored |

<img src="docs/assets/divider.svg" width="100%" alt="">

## 🚀 Quick start

1. **Install the desktop app** on Windows or Mac, and open it. On Windows, FerryClip lives in the tray; on Mac, in the menu bar.
2. **Install the Android app** from the APK and follow the welcome guide. Android 7.0 (API 24) or newer is supported; Android 10 or newer is required for TLS 1.3 sync.
3. **Pair:** click **Generate code** on the computer and enter the six digits on your phone. Both devices must be on the same Wi-Fi, phone hotspot or local VPN.

That's it. Copy on the computer and paste on the phone; to go the other way, copy on the phone and tap **Send to PC** in the notification or Quick Settings tile.

## 📦 Downloads

The current release is [FerryClip v1.1.0](https://github.com/Tanishktewetia/FerryClip/releases/tag/v1.1.0). Fixed-name downloads always point at the [latest release](https://github.com/Tanishktewetia/FerryClip/releases/latest):

| Platform | Download | Requirements |
| --- | --- | --- |
| **Windows** (recommended) | [FerryClip-Windows-Setup.exe](https://github.com/Tanishktewetia/FerryClip/releases/latest/download/FerryClip-Windows-Setup.exe) | Windows desktop |
| Windows portable | [FerryClip-Windows-Portable.zip](https://github.com/Tanishktewetia/FerryClip/releases/latest/download/FerryClip-Windows-Portable.zip) | Windows desktop |
| **Mac** | [FerryClip-macOS.zip](https://github.com/Tanishktewetia/FerryClip/releases/latest/download/FerryClip-macOS.zip) | macOS 13 Ventura or newer, Apple silicon and Intel |
| **Android** | [FerryClip-Android.apk](https://github.com/Tanishktewetia/FerryClip/releases/latest/download/FerryClip-Android.apk) | Android 7.0+, Android 10+ for TLS 1.3 sync |
| Checksums | [SHA256SUMS-windows.txt](https://github.com/Tanishktewetia/FerryClip/releases/latest/download/SHA256SUMS-windows.txt) · [SHA256SUMS-macos.txt](https://github.com/Tanishktewetia/FerryClip/releases/latest/download/SHA256SUMS-macos.txt) | |

<details>
<summary><b>First launch on Windows and Mac (unsigned builds)</b></summary>

<br>

The Windows installer and portable build are currently unsigned. SmartScreen may show an unknown-publisher warning: select **More info**, then **Run anyway** if you choose to proceed. The Android APK is signed with the project's release key; Android may ask you to allow your browser or file manager to install unknown apps.

The Mac app is ad-hoc signed but not notarized, because notarization requires a paid Apple Developer account. Move **FerryClip.app** to Applications and open it; macOS blocks the first launch. Open **System Settings → Privacy & Security** and select **Open Anyway** (on macOS 13 and 14 you can also Control-click the app and choose **Open**). When macOS asks, allow **Local Network** access so your phone can reach the Mac.

**Android upgrade note:** If you installed an earlier debug-signed FerryClip build, uninstall it once before installing v1.0.0 or newer. Android does not accept the release key as an update to the old debug key. Uninstalling removes saved pairing information and clipboard history.

</details>

<details>
<summary><b>Verify your download</b></summary>

<br>

Download `SHA256SUMS-windows.txt` alongside the Windows file. In PowerShell, run `Get-FileHash -Algorithm SHA256 .\FerryClip-Windows-Setup.exe` (or substitute the portable ZIP), then compare the resulting hash with the matching filename in the checksum file. On Mac, run `shasum -a 256 FerryClip-macOS.zip` in Terminal and compare it with `SHA256SUMS-macos.txt`. A match detects file changes but does not independently prove who published the file.

To inspect the APK signer, run `apksigner verify --print-certs FerryClip-Android.apk` from Android SDK Build Tools. The command verifies APK signing and prints certificate details. The release certificate SHA-256 fingerprint is:

```
81:fc:dc:7f:e4:2f:86:7f:5e:32:ef:43:5c:45:9c:d1:31:3a:18:a1:23:1e:de:0c:9e:b5:be:7c:2a:7c:ba:8d
```

Compare it with the reported signer certificate SHA-256 digest.

</details>

<details>
<summary><b>Desktop tips</b></summary>

<br>

- **Windows:** left-click or double-click the tray icon to open the Dashboard. Right-click for **Open FerryClip**, **Pause sync**/**Resume sync**, **Pair new device** and **Quit FerryClip**; hover over the icon to see the connection status. On first launch, a short welcome guide helps with installing the Android app, pairing and finding the tray icon; reopen it anytime from **Help & Docs → Show welcome guide again**.
- **Mac:** FerryClip lives in the menu bar with the same actions and the same screens as the Windows app.

</details>

<img src="docs/assets/divider.svg" width="100%" alt="">

## 🛠️ Build from source

Requirements from the project configuration: **.NET 10 SDK**, **JDK 17**, **Android SDK Platform 34** and PowerShell on Windows; Xcode or the Command Line Tools for the Mac app. Gradle Wrapper 8.11.1 and Android Gradle Plugin 8.7.3 are configured in the repository. Node.js is only needed for the static website.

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

<details>
<summary><b>Project structure</b></summary>

<br>

```
android/
  app/                  Android app: Compose UI, discovery, TLS client, history, Send to PC tile
  core/                 Shared Kotlin protocol: CSP1 frames, sessions, Lamport clock
windows/
  ClipSync.Core/        Shared .NET protocol library (net10.0)
  ClipSync.Windows/     WPF app: TLS server, mDNS + UDP discovery, clipboard watcher, tray
  installer/            Inno Setup script
macos/
  Sources/FerryClipCore Swift protocol, identity, peer store, TLS server
  Sources/FerryClip     SwiftUI menu bar app
  Tests/                Swift tests
site/                   Static website (ferryclip.app)
scripts/                Build, packaging and dev helpers
docs/                   Release process and README assets
```

</details>

<img src="docs/assets/divider.svg" width="100%" alt="">

## 🔒 Privacy and troubleshooting

Clipboard data transfers directly over the local network using TLS 1.3. Android history uses an Android Keystore-protected key; Windows history uses current-user Windows Data Protection; Mac history uses AES-GCM with a key stored in a file readable only by your user account. History is local to each device. Pausing sync stops transfer in both directions. Android background recovery can depend on notification and battery settings.

For diagnostics, use **Advanced → Diagnostics** on Android and **Settings → Open log folder** on Mac. If FerryClip works over a phone hotspot but not on home Wi-Fi, the router is probably isolating Wi-Fi clients (AP or client isolation); turn that setting off. When reporting an issue, include app versions, network mode, test steps, and expected versus actual behavior. Do not include clipboard contents or other private data.

<details>
<summary><b>Uninstall</b></summary>

<br>

- **Windows installer:** Uninstall FerryClip from **Windows Settings → Apps**. The uninstaller asks whether to delete saved data; the default is **No**. Data folders are `%LOCALAPPDATA%\FerryClip` and `%APPDATA%\ClipSync`; they can contain settings, pairing information, encrypted clipboard history, and logs.
- **Windows portable:** Turn off **Start with Windows** in FerryClip first, then delete the portable files. To remove saved data too, delete the two folders above.
- **Mac:** Turn off **Open at login** in FerryClip, quit it from the menu bar, and move **FerryClip.app** to the Trash. To remove saved data too, delete `~/Library/Application Support/FerryClip` and `~/Library/Logs/FerryClip`.
- **Android:** Uninstall FerryClip as usual from Android settings or the launcher. Android app data, including pairing and history, is removed on uninstall.

</details>

## Code signing policy

The Windows binaries are currently unsigned. The project is applying for free code signing from SignPath Foundation and has not yet been approved. The Mac app is ad-hoc signed and not notarized. Author, Reviewer, and Approver: [Tanishk Tewetia](https://github.com/Tanishktewetia).

This program will not transfer any information to other networked systems unless specifically requested by the user or the person installing or operating it. Clipboard sync and local discovery communicate with the user's paired devices on their local network; opening project/help links or downloading releases is initiated by the user outside the app's sync traffic.

<!-- After SignPath Foundation approval, add: Free code signing provided by SignPath.io, certificate by SignPath Foundation -->

## 🤝 Contributing

Bug reports, questions, and contributions are welcome. Please [open an issue](https://github.com/Tanishktewetia/FerryClip/issues) with reproduction steps and relevant diagnostic details.

## License

FerryClip is licensed under the [MIT License](LICENSE). Third-party components and their license texts are listed in [THIRD_PARTY_NOTICES.md](THIRD_PARTY_NOTICES.md).

The FerryClip name and logo are not licensed for use in modified or unofficial versions.

<br>

<p align="center"><img src="docs/assets/logo-128.png" width="56" alt="FerryClip logo"></p>
<p align="center"><sub>Made for people who are tired of emailing themselves links.</sub></p>
