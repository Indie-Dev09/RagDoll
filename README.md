# RAGDOLL RICOCHET

Slingshot ragdoll roguelite for web portals (Playgama Bridge v2 + CrazyGames SDK v3).
Flick a floppy stuntman across 8 seeded hazard rooms. He bounces, breaks and pays out.

> Status: **M0 — migration package**. The old NEON VOID SURVIVOR code is removed. The project opens to a foundation title screen; the full game is built from M1 onward.

## Read in this order
1. `AGENTS.md` — universal web game rules + project specifics.
2. `PLAN.md` — full design, scope, milestones, risks, QA matrix.
3. `docs/RESEARCH.md` — why RAGDOLL RICOCHET (trend data, links, alternatives).
4. `docs/CONTRACT.md` — exact APIs for every module and file ownership.
5. `docs/TECH_NOTES.md` — Godot 4.3 install, export command, Playgama/CrazyGames facts.
6. `docs/agents/` — one brief per sub-agent (research, data, audio, fx, ui, portal, physics, world, qa).
7. `docs/QA.md` — pre-publish checklist.

## Folder map
```
AGENTS.md  PLAN.md  README.md
docs/      CONTRACT.md RESEARCH.md TECH_NOTES.md QA.md agents/00..08-*.md
main.gd    main.tscn  project.godot  export_presets.cfg   (foundation build; lead owns)
src/       portal.gd (reusable) + modules to build per contract
web/       shell.html  playgama-bridge-config.json  README.md
tools/     export_web.sh
```

## Quick start on a new machine
```bash
# 1. Godot 4.3-stable + web export templates (see docs/TECH_NOTES.md section 1)
# 2. From the project root:
GODOT=/tmp/godot/Godot_v4.3-stable_linux.x86_64 ./tools/export_web.sh
# Output: build/web/ (index.html, .wasm, .pck, .js, playgama-bridge-config.json) + build/ragdoll-ricochet-web.zip
```

## Controls (final game)
- Desktop: hold left mouse button and drag back, release to launch. 1-4 pick cards, R restart, P/Esc pause, M mute, Enter confirm.
- Touch: drag anywhere with one thumb, release to launch, tap cards and buttons.

## Save
`user://ragdoll_ricochet_save.json` (best score, coins, Stunt School upgrades, skins, achievements, daily best, settings).
