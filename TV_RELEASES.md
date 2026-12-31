# Android TV releases

The app checks the latest stable GitHub Release from [credistkimi/Jio-TV-Android-Tv-App](https://github.com/credistkimi/Jio-TV-Android-Tv-App/releases) at startup. You can repeat the check in **Settings → System & Diagnostics → Check for updates**. A new commit or Git tag alone does not trigger an update.

1. Increase both numbers in the pubspec version. For example, the next patch after `1.1.0+110` could be `1.1.1+111`.
2. Build a universal APK with `flutter build apk --release`. Keep the application ID and signing certificate identical to those of the installed app. This checkout currently uses the developer machine's Android debug key. A different machine's default debug key will not work. Use a dedicated release key before public distribution and never commit signing credentials.
3. Create a stable release tagged `v1.1.1` for that example. Attach the universal APK as `app-release.apk` and mark the release as latest. Publish only after testing a signed upgrade on a device.
4. Check that the installed app downloads the update and that Android displays the install confirmation. Android may ask you to allow installation from this app first. If so, grant permission only if you trust the build, return to the app and choose **Try again**.

The downloader checks the GitHub asset digest when supplied, package name, signing certificate, version name and increasing Android version code. The system installer makes the final decision. The startup check skips the prompt while the player is open.

## Remote smoke test

- In For You, move right several times, move down to another row, then return up. Verify the previous position is retained. Navigate up to the billboard and again to the pill bar.
- During playback, select Down to browse similar channels, Left or Right to move, and OK to tune. Up from the controls opens the guide. Back dismisses controls before leaving playback.
- Try a channel with alternate audio, captions and multiple video resolutions. Verify changes apply without restarting the stream. Let live playback run across a URL expiry and check that the programme continues when the service issues a replacement.
