# 📺 JioTV+ for Android TV & Fire TV

<p align="center">
  <img src="assets/images/banner.png" alt="JioTV+ Banner" width="100%" style="border-radius: 12px; max-height: 380px; object-fit: cover; box-shadow: 0 8px 24px rgba(0,0,0,0.5);" />
</p>

<p align="center">
  <strong>A modern 10-Foot Live Television experience engineered for Android TV, Google TV, and Amazon Fire TV Stick.</strong>
</p>

<p align="center">
  <a href="https://github.com/credistkimi/Jio-TV-Android-Tv-App/releases/latest"><img src="https://img.shields.io/github/v/release/credistkimi/Jio-TV-Android-Tv-App?style=for-the-badge&color=00C853&label=Latest%20Release" alt="Latest Release"></a>
  <a href="https://github.com/credistkimi/Jio-TV-Android-Tv-App"><img src="https://img.shields.io/badge/Platform-Android%20TV%20%7C%20Fire%20TV-FF4500?style=for-the-badge&logo=android" alt="Platform"></a>
  <a href="https://flutter.dev"><img src="https://img.shields.io/badge/Framework-Flutter%203.8+-02569B?style=for-the-badge&logo=flutter" alt="Flutter"></a>
  <a href="https://kotlinlang.org"><img src="https://img.shields.io/badge/Native%20Media3%20%26%20TIF-Kotlin-7F52FF?style=for-the-badge&logo=kotlin" alt="Kotlin"></a>
  <a href="https://github.com/credistkimi/Jio-TV-Android-Tv-App/releases/latest/download/app-release.apk"><img src="https://img.shields.io/badge/Download-app--release.apk-00C853?style=for-the-badge&logo=android" alt="Download APK"></a>
</p>

---

## 📌 Table of Contents

- [🆕 What's New in v1.1.1](#-whats-new-in-v111)
- [✨ Key Features](#-key-features)
  - [📺 Live Channels & For You Stage](#-live-channels--for-you-stage)
  - [🧭 Digital TV (2D EPG Guide)](#-digital-tv-2d-epg-guide)
  - [⏪ 7-Day Catch-Up TV](#-7-day-catch-up-tv)
  - [🔥 Amazon Fire TV & Android TV "Live TV" (TIF) Integration](#-amazon-fire-tv--android-tv-live-tv-tif-integration)
  - [⚡ Native Media3 ExoPlayer & Local Stream Proxy](#-native-media3-exoplayer--local-stream-proxy)
  - [🎬 Advanced Video Player (OSD)](#-advanced-video-player-osd)
  - [🔄 Built-in In-App OTA Updates](#-built-in-in-app-ota-updates)
  - [🎮 10-Foot TV Remote Navigation](#-10-foot-tv-remote-navigation)
- [📥 How to Download & Install APK from Releases](#-how-to-download--install-apk-from-releases)
  - [Method 1: Using the "Downloader" App (Recommended for Fire TV / Google TV)](#method-1-using-the-downloader-app-recommended-for-fire-tv--google-tv)
  - [Method 2: Using "Send Files to TV" (SFTV) from Phone or PC](#method-2-using-send-files-to-tv-sftv-from-phone-or-pc)
  - [Method 3: Using a USB Pen Drive](#method-3-using-a-usb-pen-drive)
  - [Method 4: Using ADB (For Power Users & Developers)](#method-4-using-adb-for-power-users--developers)
- [📡 Setup Amazon Fire TV Native Live TV Guide](#-setup-amazon-fire-tv-native-live-tv-guide)
- [🎮 TV Remote Control Shortcuts](#-tv-remote-control-shortcuts)
- [🛠️ Build from Source (For Developers)](#️-build-from-source-for-developers)
- [❓ Frequently Asked Questions (FAQ)](#-frequently-asked-questions-faq)
- [⚖️ Legal Disclaimer](#-legal-disclaimer)

---

## 🆕 What's New in v1.1.1

- **Native Media3 ExoPlayer Bridge (`TvMedia` / `TvPlayback`)**: Switch video quality, alternate audio commentary languages, and subtitles seamlessly on the same live buffer without restarting the stream, with automatic `BEHIND_LIVE_WINDOW` recovery.
- **Automatic Live Session Renewal**: `LiveSession` transparently refreshes expiring `__hdnea__` stream tokens before expiration and recovers gracefully on stream stalls or transient errors.
- **In-App GitHub Release Updater (`TvUpdates`)**: Automatically checks [GitHub Releases](https://github.com/credistkimi/Jio-TV-Android-Tv-App/releases) on startup (when not watching) or manually in **Settings → System & Diagnostics → Check for updates**, verifying SHA-256 digest, package name, signing certificate, and version code before launching the Android installer.
- **Refined 10-Foot TV UI & EPG**:
  - Compact **For You** billboard with live preview autoplay and row-position retention across category rows.
  - Redesigned 7-row **Digital TV** 2D EPG grid with Language & Category dropdown filters, quick filter pills (`ALL`, `Favorites`, `HD Channels`, `SD Channels`), and 30-minute timeline navigation.
  - Enhanced **Player OSD** with 12 D-pad actions, **Similar Channels** quick browser (`Down`), **Mini-Guide** (`Up`), and **±30s Catch-Up seek**.
  - Improved TV OTP focus flow starting directly on `1` with responsive D-pad navigation.

---

## ✨ Key Features

### 📺 Live Channels & For You Stage
- Browse **1,000+ linear TV channels** across HD and 4K feeds, organized by genres (Entertainment, Sports, News, Movies, Kids, Music, Infotainment, Devotional, Lifestyle, and Regional) and **15+ Indian languages**.
- **Compact Hero Billboard**: Live program artwork, metadata, and optional muted live-video preview autoplay (configurable delay in Settings).
- **Row Position Retention**: Remembers your horizontal scroll position when moving between category rows.
- **Channel Favorites & Search**: Mark favorite channels with one click and search channels by name or number using the TV on-screen keyboard.

### 🧭 Digital TV (2D EPG Guide)
- **7-Row Synchronized Timeline Grid**: Inspect live and upcoming shows across a 30-minute scrolling time window.
- **Quick Filters & Dropdowns**: Filter instantly by `ALL`, `Favorites`, `HD Channels`, `SD Channels`, specific languages, or genres.
- **Direct Catch-Up & Live Launch**: Select any live or past eligible program directly from the guide to launch playback.

### ⏪ 7-Day Catch-Up TV
- Browse past broadcasts up to **7 days back** per channel by date and time.
- Launch past shows directly with **±30-second Rewind / Fast-Forward** support via media keys.

### 🔥 Amazon Fire TV & Android TV "Live TV" (TIF) Integration
- **Native System Integration**: Powered by Android's **TV Input Framework (TIF)** and Amazon Fire TV extensions.
- **Live Guide Sync**: Channels appear in Amazon Fire TV's native **"Live"** tab and Channel Guide under **Settings > Live TV > Sync Sources > JioTV+**.
- **System Deep Linking**: Selecting a channel in the Fire TV guide tunes directly into the JioTV+ player.

### ⚡ Native Media3 ExoPlayer & Local Stream Proxy
- **Embedded Local Proxy (`StreamProxyIO`)**: Runs on `127.0.0.1` to sign AES-128 `#EXT-X-KEY` DRM requests with required headers (`ssotoken`, `uniqueId`, `channelId`, `srno`) and rewrite variant/audio playlists and segments.
- **Zero-Interruption Track Switching**: Native Media3 `ExoPlayer` surface lets you switch Quality, Audio tracks, and Subtitles without tearing down the player.
- **Auto Token Renewal & Recovery**: Renews expiring stream URLs in the background and automatically retries transient playback errors.

### 🎬 Advanced Video Player (OSD)
- **12 Quick OSD Controls**: `Favorite`, `Previous`, `Play/Pause`, `Next`, `Mute`, `Guide`, `Quality`, `Audio`, `Subtitles`, `Channel Info`, `Fit/Fill` aspect ratio, and `Back`.
- **Similar Channels Strip**: Press **Down** while the OSD is open to browse and tune similar channels in the same category without leaving playback.
- **Mini-Guide Panel**: Press **Up** (or select `Guide`) to inspect the current channel's schedule and jump to catch-up shows or return to Live.

### 🔄 Built-in In-App OTA Updates
- Checks [GitHub Releases](https://github.com/credistkimi/Jio-TV-Android-Tv-App/releases/latest) at startup (skipped while a video is playing) and on demand in **Settings → System & Diagnostics → Check for updates**.
- Downloads `app-release.apk` with **SHA-256 digest verification**, package ID & signing certificate checks, and triggers the native Android package installer via `FileProvider`.
- See [TV_RELEASES.md](TV_RELEASES.md) for full release and signing notes.

### 🎮 10-Foot TV Remote Navigation
- **100% D-Pad Driven**: Designed for standard Android TV / Fire TV remotes with clear focus rings and elevation cues — no air-mouse required.
- **TV OTP Login & Guest Mode**: On-screen 3×4 D-pad keypad plus physical remote `0–9` number entry for mobile OTP login, plus **Explore as Guest**.

---

## 📥 How to Download & Install APK from Releases

> [!TIP]
> **Direct APK Download on GitHub:**
> 1. Open **[Releases](https://github.com/credistkimi/Jio-TV-Android-Tv-App/releases)** on this repository.
> 2. Under the **Latest Release**, expand **Assets** and download **`app-release.apk`**.

---

### Method 1: Using the "Downloader" App (Recommended for Fire TV / Google TV)

#### Step 1: Install the "Downloader" App
1. On your TV home screen, open the **Search** / **App Store** (Amazon Appstore on Fire TV, Google Play Store on Android TV / Google TV).
2. Search for **`Downloader`** (by AFTVnews) and install it.

#### Step 2: Enable "Install Unknown Apps"
1. Open your TV **Settings**:
   - **On Fire TV:** `Settings > My Fire TV > Developer Options > Install unknown apps > Downloader > Turn ON`.
     *(If Developer Options is hidden: `Settings > My Fire TV > About`, select your device name, and press **OK** 7 times).*
   - **On Android TV / Google TV:** `Settings > Apps > Special app access > Install unknown apps > Downloader > Enable`.
     *(If needed, enable Developer Options via `Settings > System > About > Android TV OS build` by pressing **OK** 7 times).*

#### Step 3: Download & Install via Downloader
1. Open **Downloader** on your TV and grant storage permission if prompted.
2. Enter the direct latest APK URL:
   ```text
   https://github.com/credistkimi/Jio-TV-Android-Tv-App/releases/latest/download/app-release.apk
   ```
3. Select **Go**, then click **Install** when prompted, and **Open** to launch JioTV+.

---

### Method 2: Using "Send Files to TV" (SFTV) from Phone or PC

1. Install **Send Files to TV (SFTV)** on both your TV and your phone/PC, plus a TV file manager (e.g., **CX File Explorer** or **X-plore**).
2. Connect both devices to the same Wi-Fi network.
3. Download **`app-release.apk`** from [Releases](https://github.com/credistkimi/Jio-TV-Android-Tv-App/releases/latest), send it to your TV via SFTV, open it from your TV's `Download` folder, and install.

---

### Method 3: Using a USB Pen Drive

1. Download **`app-release.apk`** from [Releases](https://github.com/credistkimi/Jio-TV-Android-Tv-App/releases/latest) onto your computer.
2. Copy it to a FAT32-formatted USB drive and plug it into your TV.
3. Open a File Manager on your TV, select `app-release.apk`, and install.

---

### Method 4: Using ADB (For Power Users & Developers)

```bash
# 1. Connect to your TV via its local IP address (enable ADB Debugging in Developer Options)
adb connect 192.168.1.xxx:5555

# 2. Install (or update) the APK
adb install -r app-release.apk

# 3. Launch the app directly
adb shell monkey -p com.example.android.sampletvinput -c android.intent.category.LEANBACK_LAUNCHER 1
```

> [!NOTE]
> The default release build uses application ID `com.example.android.sampletvinput` because retail Amazon Fire TV devices pre-whitelist that ID for native Live TV (`ProviderRegistry`) integration. Custom builds compiled with `-PAPPLICATION_ID=com.jio.tvplus.jio_tv_plus_flutter` use that package name instead.

---

## 📡 Setup Amazon Fire TV Native Live TV Guide

```text
Fire TV Home Screen
  └── ⚙️ Settings
        └── 📺 Live TV
              └── 🔄 Sync Sources
                    └── JioTV+ (Click "Sync Channels")
```

1. Open **Settings** on your Amazon Fire TV.
2. Go to **Live TV** → **Sync Sources**.
3. Select **JioTV+** and choose **Sync Channels**.
4. Press the **Guide / Live** button on your Fire TV remote (or open the **Live** tab) to browse synced channels directly in Fire OS.

---

## 🎮 TV Remote Control Shortcuts

| Button | Action |
| :--- | :--- |
| **D-Pad Up / Down** | Navigate rows & sections; in Player (OSD visible): **Down** opens Similar Channels browser, **Up** opens Mini-Guide (or returns to OSD controls). |
| **D-Pad Left / Right** | Scroll channel rows, EPG timeline, or OSD controls; in Player (OSD hidden): **Left** tunes previous channel, **Right** tunes next channel. |
| **OK / Select / Enter** | Confirm selection; in Player: toggle OSD or activate focused control / tune selected similar channel. |
| **Back / Escape** | Dismiss Player OSD → close Player → clear Favorites filter → return to **For You**. |
| **Channel Up / Page Up** | Tune to the previous channel during playback. |
| **Channel Down / Page Down** | Tune to the next channel during playback. |
| **Rewind / Fast Forward** | Seek backward / forward 30 seconds during Catch-Up playback. |
| **0 – 9 (Number Keys)** | Direct digit entry on the TV Login / OTP screen. |
| **🔴 Red Key (F1)** | Instant shortcut to **For You (Live Guide)**. |
| **🟢 Green Key (F2)** | Instant shortcut to **Catch Up TV**. |
| **🟡 Yellow Key (F3)** | Instant toggle for **Favorites** filter. |
| **🔵 Blue Key (F4)** | Instant shortcut to **Digital TV (2D EPG Guide)**. |

---

## 🛠️ Build from Source (For Developers)

### Prerequisites
- **Flutter SDK**: `^3.8.1` or higher
- **Dart SDK**: `^3.8.1`
- **Android SDK**: `compileSdk 35`, `minSdk 21`
- **Java Development Kit (JDK)**: OpenJDK 11 or 17

### Build Steps

```bash
# 1. Clone the repository
git clone https://github.com/credistkimi/Jio-TV-Android-Tv-App.git
cd Jio-TV-Android-Tv-App

# 2. Fetch Flutter packages
flutter pub get

# 3. Run analyzer and unit/widget tests
flutter analyze
flutter test

# 4. Run on a connected Android TV / Fire TV device
flutter run -d <device_id>

# 5. Build universal release APK
flutter build apk --release
```

The compiled APK is output to:
```text
build/app/outputs/flutter-apk/app-release.apk
```

To release an update compatible with the in-app updater, follow the checklist in [TV_RELEASES.md](TV_RELEASES.md).

---

## ❓ Frequently Asked Questions (FAQ)

<details>
<summary><strong>Q: Does this app require a mouse or air-remote?</strong></summary>

> **No!** The UI is built for standard directional TV remotes (D-Pad: Up, Down, Left, Right, OK, Back). Air-mouse mode is not needed.
</details>

<details>
<summary><strong>Q: How do I sign in on my TV?</strong></summary>

> On first launch, enter your registered mobile number using your remote's `0–9` buttons or the on-screen 3×4 TV keypad, enter the 6-digit OTP received via SMS, and you're signed in. You can also test free channels using **Explore as Guest**.
</details>

<details>
<summary><strong>Q: Why does Fire TV or Android TV show "App Not Installed" or block in-app updates?</strong></summary>

> Ensure **Install unknown apps** is enabled for Downloader, your File Manager, or **JioTV+** (for OTA updates) in your TV's Settings. Also note that in-app OTA updates verify that the release APK uses the same package ID and signing certificate as the installed app.
</details>

<details>
<summary><strong>Q: How does the local stream proxy work?</strong></summary>

> JioTV HLS streams use AES-128 encryption and strict CDN token/header requirements. JioTV+ runs an embedded `StreamProxyIO` server on `127.0.0.1` alongside `LiveSession` token renewal so Media3 ExoPlayer can play streams, switch audio/quality tracks, and renew tokens seamlessly on-device.
</details>

<details>
<summary><strong>Q: Can I use this on Google TV / Chromecast with Google TV?</strong></summary>

> **Yes!** The app runs on Android TV 5.0+ (API 21+) devices, including Google TV, Chromecast with Google TV, Amazon Fire TV Stick, Mi Box / Mi TV Stick, Sony Bravia, OnePlus TV, and Nvidia Shield.
</details>

---

## ⚖️ Legal Disclaimer

> [!IMPORTANT]
> - This project is an independent, open-source third-party application developed solely for **educational, experimental, and personal interoperability purposes**.
> - **Jio**, **JioTV**, and all related brand names, logos, channel identities, and trademarks are the registered property of **Reliance Jio Infocomm Ltd.** or their respective broadcast copyright holders.
> - This application does **not** host, re-stream, store, or redistribute any media content or video streams on any servers. All content playback connects directly to authorized broadcast streams using the user's personal credentials.
> - Please support official content creators and broadcast networks.

---

<p align="center">
  Made with ❤️ for Android TV & Fire TV users. If you find this project helpful, please consider starring ⭐ <a href="https://github.com/credistkimi/Jio-TV-Android-Tv-App">the repository</a>!
</p>
