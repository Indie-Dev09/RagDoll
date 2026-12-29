# Sub-agent 07 — World (seeded rooms + hazards + pickups + exit)

**Type:** coding agent with filesystem. **Depends on:** `docs/CONTRACT.md` sections `room_gen.gd`, `hazard_layer.gd`, `PLAN.md` sections 5 and 12.
**Owns only:** `src/room_gen.gd`, `src/hazard_layer.gd`. Never edit other files.

**Mission:** deliver the 8 seeded rooms and the runtime hazard layer for RAGDOLL RICOCHET.

**Deliverables**
1. `src/room_gen.gd` -> `class_name NVRoomGen extends RefCounted` with `static func generate(seed_value: int, room_index: int) -> Dictionary` returning the exact room dict in the contract: bounds, slingshot, rest, exit, walls (Rect2 list), hazards (typed dicts), pickups, flicks, archetype, theme.
   - Archetypes by room: 1 ramp, 2 pinball, 3 shaft, 4 grinder (mid-boss), 5 zigzag, 6 cavern, 7 crossfire, 8 gauntlet.
   - Rooms 1-2: no pits, no lasers, 4 flicks, 1-2 hazards + coins along the flight arc. Room 3: 2-4 hazards. Room 4: 2 crushers + 3 saws + 1-2 cannons. Room 5: stepped platforms + 1-2 lasers. Room 6: pits + springs. Room 7: 2-3 cannons + 2 saws. Room 8: all types, tight.
   - Per-room caps: saws <= 4, cannons <= 4, crushers <= 3, lasers <= 3. Every room: exactly 1 exit, valid rest, >= 4 coins (coin value 1-5), a gem in a risky spot from room 2+, hazards at least 90 px from slingshot/rest and 70 px from exit.
   - Deterministic: one `RandomNumberGenerator` seeded with `seed_value * 7919 + room_index * 104729`; no engine RNG, no time.
   - Geometry playable: reachable exit (doll max launch 1050 px/s with gravity 1100 => max range roughly 900+ px; keep exit within ~750 px straight-line path with platforms/springs/fans to help).
2. `src/hazard_layer.gd` -> `class_name NVHazardLayer extends Node2D` with signals `hazard_contact(kind, pos, impulse, other)`, `near_miss(kind, pos)`, `coin_collected(kind, pos, value)`, `exit_reached` and methods `load_room(room)`, `clear_room()`, `update(delta)`, `get_hazards()`, `set_paused(paused)`, `time_scale(factor)`.
   - Collision layer 1, mask 2 for solids/pushers; sensors (coins, gem, exit, fan, laser, pit) layer 3, mask 2, with `body_entered` checks for ragdoll meta. Set meta `kind` on every collider ("wall","floor","spikes","saw","cannon","ball","fan","spring","crusher","laser","pit","exit").
   - Actions: ping-pong saws on rails (`speed`), cannons fire pooled balls every `period` (speed 240, max 4 per cannon, despawn outside bounds), crushers drop/telegraph/retract on period 2.6 s, lasers on/off per period 2.4 s with 0.25 s pre-blink, fans apply upward push in `_physics_process` (or constant force via area), springs emit contact with impulse, spikes emit contact, pits emit `hazard_contact("pit", ...)`, exit emits `exit_reached` once, coins/gem emit `coin_collected` once and hide.
   - Near-miss: in `update`/`_physics_process`, if the ragdoll torso is within `NVConfig.PHYSICS.near_miss_dist` of an active saw/crusher/laser without contact, emit `near_miss(kind, pos)` once per hazard per flick (reset on `reset_near_miss()` — add this method, lead calls it on each launch).
   - Drawing in `_draw()`: walls/floor slabs slate `#2A2F4A` with cyan top edge, spikes red teeth, saw red disc + violet rail, cannon red barrel + aim line + muzzle blink, balls red, fan cyan zone with rising streaks, spring gold coil, crusher violet block + shadow telegraph, laser violet beam with emitters, pit dark gap with violet rim glow, exit gold/cyan pulsing ring + arrow. Palette from `NVConfig.COLORS`. `queue_redraw()` from `update()`.
   - Determinism: room clock `t_sec` advanced only by `update(delta)`; `load_room` resets to 0. Cosmetic randomness only via a local RNG.

**Rules:** read `docs/CONTRACT.md`, `PLAN.md` sections 5, 12, 15, `AGENTS.md`. GDScript 4.3, tabs, no assets, no TODOs.
**Verify:** headless script generating all 8 rooms for 50 seeds and checking constraints (1 exit, >= 4 coins, caps, distances, inside bounds) + loading each in a headless tree, running `update(0.016)` for 600 frames, confirming zero errors and zero node leaks after `clear_room()`.

**Done criteria:** constraint test passes for 50 seeds; hazard cycles run clean; signals fire in a stub test; headless clean.

**Report:** files written, generator constraint results, hazard timings table, deviations lead must know.
