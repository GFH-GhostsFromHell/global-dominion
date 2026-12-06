# Global Dominion

Global Dominion is an offline strategy game made with Godot 4.4.1. The map covers the world, and selected settlements have a separate 3D view.

[Download the latest stable release](https://github.com/GFH-GhostsFromHell/global-dominion/releases/latest) for Windows or Android. [Build and release instructions](GITHUB_RELEASES.md) cover local exports, CI and updates.

## Campaign gameplay in 0.16 development

- **Campaigns.** Choose a playable nation. Each nation has a separate autosave. The existing Canadian campaign continues from its original save.
- **Turns.** The campaign advances every 24 hours. Use **End day** to resolve a turn immediately. Construction and research run on shorter timers. Offline catch-up is capped at 30 turns.
- **Economy.** Farms produce food, refineries produce fuel, and factories produce materials. Settlements and formations use food, and factories use fuel. Power shortfalls reduce output. Construction uses credits and materials. Open **Campaign → Economy** to check the next turn’s projected production and trade with a simulated partner.
- **Trade agreements.** Trade at least ten units with a partner to offer an agreement. It resolves on the next turn and reduces buy and sell price spreads with that partner.
- **Research.** Industry increases materials output. Infrastructure expands grid capacity and speeds construction. Economy increases daily revenue. Finish the current project to unlock the next in its branch.
- **Formations.** Select a formation from the map or the campaign panel, then choose a destination connected through owned sectors. The route is drawn on the map, and the formation crosses one sector per turn.
- **Chronicle.** Review the last 60 daily reports, including treasury, stockpiles, formation count and supply shortages.

The native game still has domestic movement only. AI expansion, territorial conflict, equipment production and the web version’s map replay remain unported.

## Development

Run `python tests/check_data.py`, import with Godot 4.4.1, and run `godot --headless --path . --script res://tests/test_development.gd`. The regression checks cover the campaign clock, development, trade and diplomacy, research, formation routing, and loading legacy saves. See [BUILD.md](BUILD.md) for local exports.
