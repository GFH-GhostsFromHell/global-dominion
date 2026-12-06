# Global Dominion

Global Dominion is an offline world strategy game made with Godot 4.4.1. The world map and 3D settlements use fictional campaign rules.

[Download the latest public release](https://github.com/GFH-GhostsFromHell/global-dominion/releases/latest) for Windows or Android.

## Campaign gameplay

- Choose a nation. Each nation has a separate autosave. **New campaign** archives the current save before restarting.
- Construct farms, factories, power stations and other facilities. Manage food, fuel, materials, electricity demand, and research. Trade with neutral partners and negotiate lower prices.
- Use **Campaign → Production** to make kits, vehicles and support gear. Save reusable formation templates and train formations at selected controlled sectors. Factory levels determine parallel production capacity.
- Select a rival sector on the frontier and use **Open conflict**. Draw formation orders into connected sectors. Rivals reinforce borders, develop their territory, and counterattack in active conflicts. Hold a captured sector with a garrison for five turns to integrate it. Occupied sectors pause civilian production. Ceasefires become available once neither side is occupying the other's sectors.
- The campaign advances every 24 hours or when you press **End day**. The objective is to reach Industry II and either integrate four additional sectors or produce 12 materials per turn with food and fuel reserves. A campaign ends on victory, defeat, or after 30 turns. Continue in sandbox mode from the chronicle.
- Open **Map replay** to scrub or play the last 61 map snapshots. **Show changes** highlights territory and control changes between turns. The chronicle records faction standings, campaign events and daily supply reports.

The native campaign uses a local simulation. Multiplayer, full city plot placement, and the web build's detailed resource chains and special missions are outside this release.

## Development

Run `python tests/check_data.py`, import with Godot 4.4.1, and run `godot --headless --path . --script res://tests/test_development.gd`. Regression checks cover campaign progression, production, training, territory, replay, and legacy saves. See [build instructions](BUILD.md) and [GitHub releases](GITHUB_RELEASES.md) for packaging.
