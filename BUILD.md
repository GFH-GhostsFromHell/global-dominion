# Native release build and update checklist

For compiled downloads, see [GitHub releases](GITHUB_RELEASES.md). Godot 4.4.1 stable is pinned to preserve compatibility. Download tooling only from the official Godot release repository. The scripts use a process-only PowerShell policy override; inspect them before running.

## Windows
1. From the repository root, run `Build-Windows.cmd` (Internet required on the first build). It obtains Godot and the matching Windows export template, imports resources, checks the log and exports `dist/GlobalDominion.exe`.
2. Run the executable and verify launch, map input, settlement view and update notices. The portable preview is unsigned. For an installable EXE, install Inno Setup 6 from https://jrsoftware.org/isinfo.php and compile `GlobalDominion.iss` after the export; output is `dist/GlobalDominion-Setup.exe`. Test upgrade and uninstall. For public signed releases, switch to separate PCK export and sign the executable and installer; embedded PCK signing is not supported reliably in Godot 4.4.

## Android
Install OpenJDK 17, Android Studio/SDK tools and required SDK components per https://docs.godotengine.org/en/4.4/tutorials/export/exporting_for_android.html. Open the project in Godot 4.4.1 and configure Java SDK Path and Android SDK Path under Editor Settings > Export > Android. The build script fetches the matching APK export templates if missing.

Generate a release signing key once, outside the project, e.g. `keytool -genkeypair -v -keystore C:\YourPrivateKeys\globaldominion.jks -alias globaldominion -keyalg RSA -keysize 2048 -validity 10000`. Protect and back up this key; store CI credentials only in the repository's encrypted Actions secrets and keep them out of Git history and chat. Set the Godot release keystore path, alias and password using the Godot export preset locally, or the process environment variables `GODOT_ANDROID_KEYSTORE_RELEASE_PATH`, `GODOT_ANDROID_KEYSTORE_RELEASE_USER`, `GODOT_ANDROID_KEYSTORE_RELEASE_PASSWORD`. The CLI script requires those environment variables. Run `Build-Android.cmd` from the same environment. Alternatively export the Android preset from the Godot editor using the same release signing key. Result: `dist/GlobalDominion.apk` (ARM64). Test installing, verify with Android SDK `apksigner verify --print-certs`, and verify upgrading with the same package ID and signing certificate. Do not change package ID `com.globaldominion.game` or lose the release signing key. For Play distribution, produce a signed AAB and use Play's own update flow.

## Updates

GitHub Actions builds the release assets and generates the manifest and SHA-256 checksums. The app checks for updates at startup, every 15 minutes, and when it regains focus or resumes. On Windows the app downloads and verifies the installer, saves the campaign, and starts the installation wizard when the player selects Install. Android opens the APK download and lets the system installer handle the upgrade. The existing app data directory is reused when the release keeps the same application identity.

For release checks and versioning, see [GITHUB_RELEASES.md](GITHUB_RELEASES.md).
