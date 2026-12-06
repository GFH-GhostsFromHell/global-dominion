# Global Dominion
Godot 4.4.1 project. Includes the previous native domestic-transfer tutorial, world data, simple recruitment and construction, plus a procedural 3D settlement preview and passive update checks. Select a territory, use 3D settlement, build a farm/factory/power station, and rotate or zoom the preview. The preview depicts completed facilities and local formation markers, not a fully interactive city editor or animated combat simulation. Test builds use the manual Resolve day control.

Play the native prototype with the [latest Windows installer](https://github.com/GFH-GhostsFromHell/global-dominion/releases/latest/download/GlobalDominion-Setup.exe) or [standalone Windows EXE](https://github.com/GFH-GhostsFromHell/global-dominion/releases/latest/download/GlobalDominion.exe). See [GitHub releases](GITHUB_RELEASES.md) for Android availability, checksums, and release instructions. Campaigns autosave to your local application data directory.

## Version 0.15 — Regional development
The strategic map stays 2D; the separate settlement viewer is lightweight 3D. Capitals start with level-2 settlements. Build/upgrade settlements, gold mines and oil refineries alongside existing facilities. Levels 1–5 change the settlement display; regional resource markers appear when zoomed in. This preview uses fictional resource locations and credits, not a full resource-chain model.

To test site condition: select an owned territory and an existing facility in the dropdown, then press **Test damage**. Each press lowers condition by 50 points, to a minimum of zero. Damaged facilities have reduced credit output where applicable; ruined sites remain on the map and appear as rubble in the settlement viewer. **Repair** costs 8 credits and completes in 30 seconds; construction costs 15 credits and takes 60 seconds. This is a local scripted disruption demonstration, not a live battle system. Native capture, AI, and network multiplayer remain outside this prototype. The 3D viewer displays at most 16 plots.

## Development

See [BUILD.md](BUILD.md) for local exports. Run `python tests/check_data.py`, import the project with Godot 4.4.1, and run `godot --headless --path . --script res://tests/test_development.gd` for gameplay and save/restore checks.
