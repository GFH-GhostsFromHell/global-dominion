# Global Dominion — acceptance gates

Do not call the game complete until integrated play and platform release gates pass.

- [ ] Strategic simulation: interactive clock and save migration (CI passed in v0.19.0), pause, speed; unified construction/research/production/training timing passed CI; full sandbox and campaign balance outstanding.
- [ ] National and regional economy: industrial inputs, utilities, logistics, trade, population, shortages.
- [ ] Warfare: frontlines, unit readiness, supply, infrastructure damage, occupation and retreat.
- [ ] AI: independent national budgets, production, diplomacy and strategic goals.
- [ ] Cities: first road construction and output bonus implemented; capture damage and repair linked to city state, CI pending; utilities, individual buildings, upgrades, readable 3D presentation, campaign integration.
- [ ] Presentation: original assets, terrain, unit models, responsive interface, sound.
- [ ] Campaign acceptance: long gameplay, meaningful progression, missions, save migration and regression coverage.
- [ ] Release: tested Windows installer, persistent signed Android APK, matching gameplay, verified update manifests and upgrade path.

Engine decision: Godot 4 main, Windows-first; Unity candidate retained without further migration. Prioritize coherent playable loop and presentation, then Android parity.

Release blockers: Android signing credentials incomplete; do not replace signing identity. Do not publish untested previews as finished releases.
