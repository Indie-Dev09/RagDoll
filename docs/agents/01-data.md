# Sub-agent 01 — Data (config + save)

**Type:** coding agent with filesystem. **Depends on:** `docs/CONTRACT.md` sections `config.gd`, `save_data.gd`.
**Owns only:** `src/config.gd`, `src/save_data.gd`. Never edit other files.

**Mission:** write the static game data and the persistent save for RAGDOLL RICOCHET exactly as `docs/CONTRACT.md` defines.

**Deliverables**
1. `src/config.gd` -> `class_name NVConfig`: COLORS, RARITY_COLORS, RARITY_WEIGHTS, CARD_ORDER + CARDS (18 ids, each with name, rarity, color, icon, max_stack, tagline <= 34 chars, desc <= 80 chars, numeric `fx` dict), HAZARD_ORDER + HAZARDS (spikes, saw, cannon, ball, fan, spring, crusher, laser, pit, wall, exit), META_ORDER + META_UPGRADES (7, costs from PLAN.md section 8), SKIN_ORDER + SKINS (5), ACHIEVEMENTS (12 with coin rewards), SCORE, PHYSICS, `hex`, `daily_seed_string`, `today_string`, `get_card`, `get_hazard`, `get_meta`, `get_skin`.
2. `src/save_data.gd` -> `class_name NVSaveData extends RefCounted` at `user://ragdoll_ricochet_save.json` with every field and method in the contract (atomic write via tmp + `DirAccess.rename_absolute`, direct-write fallback, float-as-int coercion, corrupt JSON tolerance, daily keys `YYYY-MM-DD` UTC, skins list always contains `dusty`).

**Rules**
- Read `AGENTS.md`, `PLAN.md` sections 6-8, and `docs/CONTRACT.md` first.
- Palette exact: cyan `#35E8FF`, gold `#FFD24A`, red `#FF3B5C`, violet `#9B5CFF`. Cards colors come from rarity; danger hazards only red/violet; fan cyan, spring/exit gold.
- GDScript 4.3, tabs, typed, no nodes in config, no external assets, no TODOs, no print spam.
- Card `fx` keys must match the list in the contract because `main.gd` reads them directly.
- Verify: `/tmp/godot/Godot_v4.3-stable_linux.x86_64 --headless --path . --check-only --script res://src/config.gd` (or full import) and a tiny headless script that loads, saves, reloads and buys in `NVSaveData`.

**Done criteria:** both files parse with zero errors; a headless test proves save->load round-trip, corrupt file -> defaults, upgrade purchase math, skin unlock/equip, record_run totals, daily best; all 18/7/5/12 ids present.

**Report:** files written, check commands + results, any contract deviation (should be none), open questions for lead.
