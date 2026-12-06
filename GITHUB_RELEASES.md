# Global Dominion downloads

Use the same links after each release.

- [Windows installation wizard](https://github.com/GFH-GhostsFromHell/global-dominion/releases/latest/download/GlobalDominion-Setup.exe)
- [Windows standalone executable](https://github.com/GFH-GhostsFromHell/global-dominion/releases/latest/download/GlobalDominion.exe)
- [Android APK](https://github.com/GFH-GhostsFromHell/global-dominion/releases/latest/download/GlobalDominion.apk)
- [Release notes and checksums](https://github.com/GFH-GhostsFromHell/global-dominion/releases/latest)

The game checks for updates on startup, every 15 minutes, and when it regains focus or resumes. On Windows, use the installation wizard for in-place upgrades. The standalone executable can also be replaced directly. On Android, open the new APK with the system package installer and install it over the existing app. Match the package ID and signing certificate and keep the installed app in place to retain its data. Campaign saves live in Godot's application data directory.

## Release procedure

Update the version in the Godot project, export preset, installer, and update service. Increment the Android version code and the updater build number together. Push a version-bumped release commit to `main` with `[publish]` in the head commit message, or run **Native Windows and Android builds** on `main` with `publish=true`. Ordinary pushes remain preview builds. The release job requires the persistent Android signing key in Actions secrets `ANDROID_KEYSTORE_BASE64`, `ANDROID_KEY_ALIAS`, and `ANDROID_KEYSTORE_PASSWORD`. Keep stable asset names for the download links and preserve the installer AppId and Android package ID. Windows binaries are unsigned.
