# Global Dominion

Cross-platform grand strategy and nation-building game. Native Godot 4 project, targeting Windows and Android, with 24-hour campaign turns and continuous development.

## Development status

Version 0.15 is a native prototype. The complete source and geographic assets are prepared separately and have not yet been imported into this repository. No Windows executable, Android APK, or multiplayer service is published yet.

## Source import

Extract `Global_Dominion_GitHub_Ready_015.zip` and upload its contents at the repository root, preserving `assets/`, `scripts/`, `tests/`, and `.github/workflows/`. The Godot `project.godot` file must be at the root.

The included GitHub Actions build workflow produces preview binaries and a Windows installer. Stable Android releases require a persistent signing key; do not commit signing keys or credentials. Preview APKs are not guaranteed to support upgrades.
