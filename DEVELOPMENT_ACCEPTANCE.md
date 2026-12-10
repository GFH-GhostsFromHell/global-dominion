# Global Dominion — acceptance gates

Do not call the game complete until integrated play and platform release gates pass.

- [ ] Strategic simulation: interactive clock and save migration (CI passed in v0.19.0), pause, speed; unified construction/research/production/training timing passed CI; eight optional progression objectives and one-time rewards added; regression CI passed; full sandbox and campaign balance outstanding.
- [ ] National and regional economy: industrial inputs, utilities, logistics, trade, population, shortages.
- [ ] Warfare: frontlines, unit readiness, supply, infrastructure damage, occupation and retreat.
- [ ] AI: frontier selection now prioritizes attainable valuable regions (regression CI passed); independent capped credit/material budgets and needs-driven regional investment implemented (CI passed); budgeted military reinforcements and wartime construction reserves added (CI pending); production chains, diplomacy and strategic goals outstanding.
- [ ] Cities: first road construction and output bonus implemented; capture damage and repair linked to city state, CI passed; utilities, individual buildings, upgrades, readable 3D presentation, campaign integration.
- [ ] Presentation: industry/military map modes, stacked formation counters, resource HUD, region dashboard and detailed procedural city assets implemented; headless startup and installer upgrade from 0.20.0 to 0.21.0 passed; visual playtest, polished original art, terrain, responsive interface and sound outstanding.
- [ ] Campaign acceptance: long gameplay, meaningful progression, missions, save migration and regression coverage.
- [ ] Release: tested Windows installer, persistent signed Android APK, matching gameplay, verified update manifests and upgrade path.

Engine decision: Godot 4 main, Windows-first; Unity candidate retained without further migration. Prioritize coherent playable loop and presentation, then Android parity.

Release blockers: Android signing credentials incomplete; do not replace signing identity. Do not publish untested previews as finished releases.
