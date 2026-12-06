# Global Dominion — Unity migration candidate

Unity 6000.0.35f1. Open UnityProject with Windows and Android support. Use Global Dominion > Create playable scene, then Play. The runtime creates the world and interface. Build scripts generate separately identified Windows and Android previews; the Windows installer bundles the executable, UnityPlayer and all game data.

## Build and release
GitHub Actions on development/unity runs a license preflight, edit-mode tests, both platform builds, Windows installer packaging and installed-app startup smoke test. A commit explicitly marked [publish-unity-preview] can publish a prerelease only after these checks pass. It cannot replace the latest Godot release. Preview Android uses the separate com.globaldominion.unitypreview debug identity; production signing must retain the original key and package. No production publication is enabled.

GameCI requires Unity activation credentials in repository Actions secrets (UNITY_EMAIL, UNITY_PASSWORD and UNITY_LICENSE or UNITY_SERIAL depending on licensing). Never commit credentials. See https://game.ci/docs/github/activation/. Builds remain unverified until CI succeeds. The current build bootstrap deliberately uses built-in rendering with a retained material; URP configuration and graphical quality verification remain outstanding.

## Source functionality
Original 1,276 territories and 176 nations, polygon meshes, territory selection, pan/zoom, 3D plots, construction and upgrades, connected campaign economy, trade, research, movement, basic capture and damage, AI development, JSON persistence and edit-mode tests. Godot main remains untouched. Unity saves are separate; migration is outstanding.

## Acceptance gates
- [ ] Unity license activation, edit-mode tests, Windows and Android build.
- [ ] Windows install/startup and Android on-device smoke test.
- [ ] URP, professional UI, detailed original assets, Android performance.
- [ ] Full economic, diplomatic and military simulation; cities, roads and utilities; missions and sound.
- [ ] Save migration and stable signed APK, updater, verified in-place upgrade.
- [ ] Cohesive long campaign playtest and release.
