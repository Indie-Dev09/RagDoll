# CONTRACT.md — RAGDOLL RICOCHET module contract (Godot 4.3)

Root scene: `main.tscn` -> `main.gd` (owner: lead). **Do not edit files you do not own.**
All code: GDScript for Godot **4.3**, tabs, typed where practical, no external assets, no plugins, no TODOs, no placeholders.
Viewport: 1280x720, stretch `canvas_items`, aspect `expand`. UI must use anchors / `size` and stay inside 24 px safe margins. Keep critical HUD inside the centre 4:3 area for phone letterboxing.
Title: **RAGDOLL RICOCHET**. Locked palette: bg `#0B0B1A`, panel `#141428`, cyan `#35E8FF`, gold `#FFD24A`, red `#FF3B5C`, violet `#9B5CFF`, text `#F2F5FF`, dim `#8A93B8`.
Physics and gameplay live in `main.gd` + `ragdoll.gd` + `hazard_layer.gd`; this contract fixes the API between modules so every file can be written in parallel.

---

## `src/config.gd` — owner: data agent
`class_name NVConfig` — pure static metadata, no nodes, no state.
- `const COLORS: Dictionary` keys: `bg, panel, cyan, gold, red, violet, text, dim, slate, white`.
- `const RARITY_COLORS: Dictionary` = `{"common": "#35E8FF", "rare": "#FFD24A", "epic": "#C9A6FF"}`.
- `const RARITY_WEIGHTS: Dictionary` = `{"common": 60, "rare": 30, "epic": 10}`.
- `const CARD_ORDER: Array[String]` and `const CARDS: Dictionary` for these exact ids (18):
  `power_flick, feather_weight, bouncy_bones, slick_suit, coin_magnet, payday, fan_club, sharp_elbows, second_wind, spring_boots, big_head, dense_bones, long_arms, encore, safety_helmet, glass_cannon, card_sharp, wrecking_ball`.
  Each value: `{ "id", "name", "rarity": "common"|"rare"|"epic", "color": "#RRGGBB", "icon": "power"|"feather"|"bounce"|"slide"|"magnet"|"coin"|"fan"|"elbow"|"wind"|"boot"|"head"|"weight"|"arm"|"encore"|"helmet"|"cannon"|"cards"|"ball", "max_stack": int, "tagline": String (<= 34 chars), "desc": String (<= 80 chars), "fx": Dictionary }`.
  `fx` holds machine-readable modifiers used by `main.gd`: keys may include `launch_mult`, `gravity_mult`, `bounce_mult`, `friction_mult`, `pickup_bonus`, `pickup_mult`, `coin_mult`, `fan_mult`, `style_mult`, `flicks_add`, `spring_mult`, `head_mult`, `head_size`, `mass_mult`, `impact_mult`, `refund_flick`, `pit_saves_add`, `choices_add`, `every_n_explode`. Every card must have at least one numeric fx key.
- `const HAZARD_ORDER: Array[String]` = `["spikes","saw","cannon","ball","fan","spring","crusher","laser","pit","wall","exit"]` and `const HAZARDS: Dictionary`. Each: `{ "name", "color": "#RRGGBB", "score": int, "danger": bool, "radius": float (for near-miss / draw size), "desc" }`. Colors: spikes/saw/cannon/ball/crusher red `#FF3B5C`; fan cyan `#35E8FF`; spring/exit gold `#FFD24A`; laser/pit violet `#9B5CFF`; wall slate.
- `const META_ORDER: Array[String]` = `["launch","flicks","magnet","payday","helmet","reroll","style"]` and `const META_UPGRADES: Dictionary`. Each: `{ "id","name","desc","icon","max_level": int, "costs": Array[int], "per_level_text" }` using the costs in PLAN.md section 8.
- `const SKIN_ORDER: Array[String]` = `["dusty","blaze","frost","bolt","noodle"]` and `const SKINS: Dictionary`. Each: `{ "id","name","cost": int (0 for dusty), "body": "#RRGGBB", "scarf": "#RRGGBB", "accent": "#RRGGBB", "desc" }`.
- `const ACHIEVEMENTS: Array` of 12 dicts `{ "id","title","desc","coins" }` for ids `first_clear, style_4, style_8, room_4, run_clear, one_flick, pinball, coin_100, daily_done, architect, wardrobe, no_helmet`.
- `const SCORE: Dictionary` = `{ "room_clear": 500, "flick_left": 150, "win": 5000, "gem": 250, "near_miss": 25, "consolation_coins": 25, "style_window": 1.2, "style_step": 4, "style_max": 8, "flicks_base": 3, "rooms": 8, "room_boss": 4, "room_final": 8, "coins_per_clear_point": 120 }`.
- `const PHYSICS: Dictionary` start values: `{ "gravity": 1100.0, "linear_damp": 0.12, "angular_damp": 0.6, "max_pull": 170.0, "min_pull": 28.0, "max_launch": 1050.0, "settle_speed": 28.0, "settle_time": 0.6, "max_flight": 6.0, "near_miss_dist": 22.0 }`.
- `static func hex(code: String) -> Color`
- `static func daily_seed_string() -> String` (UTC `YYYY-MM-DD`), `static func today_string() -> String`.
- `static func get_card(id: String) -> Dictionary`, `static func get_hazard(id: String) -> Dictionary`, `static func get_meta(id: String) -> Dictionary`, `static func get_skin(id: String) -> Dictionary`.

## `src/save_data.gd` — owner: data agent
`class_name NVSaveData extends RefCounted`. JSON at `user://ragdoll_ricochet_save.json`.
```gdscript
var best_score: int
var coins: int                 # wallet
var total_coins_earned: int
var total_runs: int
var total_clears: int          # wins (room 8 cleared)
var total_rooms_cleared: int
var total_kills: int           # impacts total (for stats/achievements)
var best_room: int             # 0..8 furthest room reached
var upgrades: Dictionary       # meta ids -> level 0..max
var skins: Array               # unlocked skin ids, always contains "dusty"
var equipped_skin: String      # "dusty"
var achievements: Dictionary   # id -> true
var daily_best: Dictionary     # "YYYY-MM-DD" -> int
var tutorial_seen: bool
var muted: bool
func load_data() -> void                 # tolerate missing/corrupt/partial JSON, never crash
func save_data() -> void                 # atomic write: user://...json.tmp then rename; direct write on web/failure
func add_coins(amount: int) -> void      # adds to wallet + total_coins_earned, saves
func get_upgrade_level(id: String) -> int
func upgrade_cost(id: String) -> int     # -1 when maxed or unknown
func can_buy(id: String) -> bool
func buy_upgrade(id: String) -> bool     # spends coins, level+1, saves
func can_unlock_skin(id: String) -> bool
func unlock_skin(id: String) -> bool     # spends cost, appends to skins, saves; "dusty" is free
func equip_skin(id: String) -> bool      # only if unlocked, saves
func record_run(score: int, rooms_cleared: int, impacts: int, coins_earned: int, daily_key: String, victory: bool) -> bool
        # returns true if new best; adds coins, best_score, totals, total_rooms_cleared, total_clears, best_room, daily_best, saves
func unlock_achievement(id: String) -> bool   # true if newly unlocked, adds reward coins, saves
func is_daily_done(daily_key: String) -> bool
func mark_daily_done(daily_key: String) -> void
```
All numbers from JSON come back as floats: coerce with `int(...)` / `clamp` everywhere. Godot 4.3 has no `FileAccess.rename`; use `DirAccess.rename_absolute(from, to)` after closing the file, fall back to a direct write.

## `src/sfx.gd` — owner: audio agent
`class_name NVGameAudio extends Node`. Synthesized, no assets. Build 16-bit mono `AudioStreamWAV` buffers at setup (22050 Hz), pooled `AudioStreamPlayer`s. Must not error in headless. No sound before first user interaction is handled by main (it only calls play after state leaves TITLE).
```gdscript
func play(sound: String, pitch: float = 1.0, volume_db: float = 0.0) -> void   # unknown names ignored; throttle identical sounds ~28 ms
func set_music_playing(playing: bool) -> void
func set_music_intensity(intensity: float) -> void      # 0..1, subtle pitch/tempo feel
func set_muted(muted: bool) -> void
func is_muted() -> bool
```
Sound names: `launch, pull, bounce_soft, bounce_hard, saw, spike, cannon, crusher, laser, fan, spring, coin, gem, portal, style_up, card_pick, card_hover, click, wipeout, win, new_best, achievement, pity, helmet`.
Keep peaks safe (no clipping, normalize synth buffers). Music: 8 s loop, low volume, generated in < 150 ms at startup.

## `src/fx_layer.gd` — owner: fx agent
`class_name NVFXLayer extends Node2D`. Additive material in `_ready()`; pooled and capped; draws nothing permanent. Coordinates are screen/world 1280x720. `z_index` set by parent.
```gdscript
func clear() -> void
func update(delta: float) -> void
func burst(pos: Vector2, color: Color, count: int = 12, speed: float = 180.0, life: float = 0.45, size: float = 3.0) -> void
func spark(pos: Vector2, color: Color, direction: Vector2, count: int = 6, speed: float = 240.0, life: float = 0.3) -> void
func damage_number(pos: Vector2, value, color: Color, crit: bool = false, label: String = "") -> void   # label overrides number (e.g. "BONK +120")
func afterimage(pos: Vector2, dir: Vector2, color: Color) -> void
func ring(pos: Vector2, radius: float, color: Color, life: float = 0.35, width: float = 4.0, fill: bool = false) -> void
func lightning(points: PackedVector2Array, color: Color, life: float = 0.18, width: float = 3.0) -> void   # keep for laser/zap arcs
func trail(pos: Vector2, color: Color, radius: float = 3.0, life: float = 0.3) -> void
func screen_flash(color: Color, alpha: float = 0.2, life: float = 0.2) -> void
```
Caps: particles 800, numbers 90, rings 48, bolts 24, afterimages 24, trails 240. No shaders, no textures. Built-in font only (`ThemeDB.fallback_font`).

## `src/ui_layer.gd` — owner: ui agent
`class_name NVUILayer extends Control` (full-rect, child of a CanvasLayer owned by main). Procedural vector UI, built-in font, big touch targets >= 48 px. HUD in the top corners only. Draws its own screens in `_draw()`; `_btns` rebuilt each frame; `_gui_input` handles mouse/touch (project maps touch to mouse); `_unhandled_key_input` handles 1-4 / Enter.
```gdscript
signal play_pressed()
signal daily_pressed()
signal shop_pressed()
signal shop_closed()
signal retry_pressed()
signal title_pressed()
signal card_chosen(index: int)
signal reroll_pressed()
signal shop_buy(meta_id: String)
signal shop_unlock_skin(skin_id: String)
signal shop_equip_skin(skin_id: String)
signal pause_pressed()
signal resume_pressed()
signal mute_pressed()
func show_title(data: Dictionary) -> void
    # { "best_score": int, "coins": int, "muted": bool, "daily_best": int, "daily_key": String, "equipped_skin": String }
func show_gameplay() -> void                      # HUD only
func set_hud(hud: Dictionary) -> void
func show_draft(choices: Array, room: int, payout_text: String, can_reroll: bool) -> void
func hide_draft() -> void
func show_game_over(data: Dictionary) -> void
    # { "victory": bool, "reason": String, "score": int, "rooms": int, "best_flick": int, "time": float,
    #   "coins": int, "best_score": int, "is_new_best": bool, "daily": bool }
func show_pause(data: Dictionary) -> void          # { "muted": bool, "room": int, "score": int }
func hide_pause() -> void
func show_shop(data: Dictionary) -> void
func update_shop(data: Dictionary) -> void
    # { "coins": int, "tab": "upgrades"|"skins", "items": [ { "id","name","desc","icon","level","max_level","cost","affordable","maxed" } ],
    #   "skins": [ { "id","name","desc","cost","owned","equipped","affordable" } ] }
func show_banner(text: String, color: Color, sub: String = "", duration: float = 2.4) -> void
func show_hint(text: String, duration: float = 3.0) -> void
func push_toast(title: String, desc: String, color: Color = Color("FFD24A"), icon: String = "trophy") -> void
func set_ad_busy(busy: bool) -> void               # blocks/ignores all input until false
func get_screen() -> String                        # "title","gameplay","draft","pause","gameover","shop"
```
HUD keys: `room (1..8), rooms_total, flicks (0..), flick_max, score, style_mult (1..8), style_t (0..1 chain bar), coins, best_score, time, touch_mode, muted, daily (bool), hint_active`.
- `flicks`: draw as pips (filled cyan = left). `style_mult`: chip `STYLE x4`, gold at x4+, violet at x8 with glow. `room`: `ROOM 3/8` with 8 pips, boss room 4 and final room 8 marked.
Draw rules: danger chips never gold/cyan. Title: logo "RAGDOLL RICOCHET", subtitle "FLICK  •  BOUNCE  •  BREAK  •  ESCAPE", best score, coins, PRIMARY PLAY, secondary DAILY GAUNTLET with today's best, STUNT SCHOOL shop, mute icon button, one-line hint "DRAG BACK TO LAUNCH  •  RELEASE TO FLY  •  1-3 PICK CARDS  •  R RESTART". Enter/Space -> play_pressed.
Draft: overlay, heading "ROOM n CLEARED" + payout line, "PICK A CARD", 3-4 cards side by side (>= 280 px wide at 1280x720) with rarity border/glow, icon, name, stack pips (next stack highlighted), tagline, desc, key number; REROLL button when `can_reroll`; hover lift; click/tap/key 1-4 -> `card_chosen(index)`.
Game over: `SIGNAL LOST`-style title: "WIPEOUT" (red/violet) or "STUNT LEGEND" (gold/cyan); reason line; stat grid SCORE/ROOMS/BEST FLICK/TIME/COINS/BEST; NEW BEST badge; PRIMARY "PLAY AGAIN" (Enter), SHOP, TITLE. Pause: "PAUSED", RESUME, RESTART RUN, QUIT TO TITLE, mute state; RESUME primary. Shop: heading "STUNT SCHOOL", coins, tabs UPGRADES | SKINS, upgrade cards row (7) or skin cards row (5) with cost/level pips/state, BUY / UNLOCK / EQUIP buttons, BACK.
Toasts: right edge, max 3, ~3.8 s, trophy icon, title + desc, slide/fade. Banner: large center-top text + sub, fade. Hint: pill near bottom center, one line, fades. Draw touch hint icons only when `touch_mode`.

## `src/ragdoll.gd` — owner: physics agent
`class_name NVRagdoll extends Node2D`. Builds and owns the physics bodies and the procedural drawing of one ragdoll. Parent is the world node (`main`). Handles its own `RigidBody2D`/`StaticBody2D`? No: only the ragdoll bodies. Joints are created as children of the ragdoll node.
```gdscript
signal body_impact(node: Node, speed: float, pos: Vector2, is_head: bool, other_kind: String)
        # emitted on significant contacts (speed >= 90) while live; other_kind from hazard layer meta or "wall"/"floor"
func build(skin: Dictionary) -> void          # create bodies + joints at rest, frozen
func set_physics(cfg: Dictionary) -> void     # apply gravity/bounce/friction/damp/mass modifiers from cards/meta
func place(pos: Vector2, facing: int = 1) -> void   # put the rest pose at pos (frozen, zero velocity)
func launch(velocity: Vector2) -> void        # unfreeze, apply velocity (and small spin) to all bodies
func freeze_at_rest() -> void                 # freeze all bodies where they are
func get_center() -> Vector2                  # torso global position
func get_velocity() -> Vector2                # torso linear velocity
func is_live() -> bool                        # true between launch and freeze
func add_pull_power(v: float) -> void         # optional visual: stretch doll toward pull vector while aiming
func clear_pull() -> void
func set_live_physics(live: bool) -> void
func flash(color: Color, time: float = 0.12) -> void
func set_skin(skin: Dictionary) -> void       # live re-skin
func _physics_process(delta: float) -> void   # update drawing transforms (limb positions come from body global positions); squash/stretch; scarf trail
func _draw() -> void                          # draw bodies as neon capsules/circles (cyan body, white core line, eyes, scarf)
```
Rules: 6 bodies (torso, head, 2 arms, 2 legs), convex shapes only, radius >= 12 px, `contact_monitor = true`, `max_contacts_reported = 4`. Collision layers: ragdoll layer 2, world/hazards layer 1 (mask 1). Do not set `continuous_cd`. Joints: `PinJoint2D` for shoulders/hips; neck via `PinJoint2D` with soft bias or `DampedSpringJoint2D` (tune). Keep node count steady (no per-frame allocations in `_physics_process`). All drawing uses `_draw()` with additive-free colors (the FX layer supplies the glow).

## `src/room_gen.gd` — owner: world agent
`class_name NVRoomGen extends RefCounted`. Pure data generation, no nodes, deterministic.
```gdscript
static func generate(seed_value: int, room_index: int) -> Dictionary
```
`room_index` 1..8. Returns:
```
{
  "index": int, "archetype": String, "theme": int (0..2 for slight bg variation),
  "bounds": Rect2(0, 0, 1280, 720),
  "slingshot": Vector2,                       # room 1 flick anchor; also the visual slingshot
  "rest": Vector2,                            # default rest pose for the doll
  "exit": Vector2,                            # portal center
  "walls": [ Rect2, ... ],                    # solid slabs: floor, ceiling, side walls, ramps as rotated rects? use axis-aligned Rect2 only
  "hazards": [ { "kind": String, "pos": Vector2, "size": Vector2, "a": Vector2, "b": Vector2, "period": float, "phase": float, "dir": Vector2, "angle": float, "speed": float, "state": Dictionary }, ... ],
  "pickups": [ { "kind": "coin"|"gem", "pos": Vector2, "value": int } ... ],
  "flicks": int,                              # base flicks for the room (3; 4 for rooms 1-2)
}
```
Hazard fields: `spikes` (pos = center of base, size = w x h, `dir` = up/down); `saw` (a, b = rail ends, speed px/s, phase 0..1, period); `cannon` (pos, dir = aim unit vector, period 2.0, phase); `fan` (pos = center, size = w x h, `speed` = upward force); `spring` (pos, size, dir = launch direction unit); `crusher` (pos = ceiling anchor, size = w x h, period, phase); `laser` (a, b = beam ends, period 2.4, phase 0..1, on_frac 0.5); `pit` (pos, size rect). `ball` is spawned at runtime by cannon, not listed. `wall`/`exit` are not listed in `hazards`.
Rules: every room has exactly one exit, valid rest position, at least 4 coins; rooms 1-2 have no pits, no lasers; room 4 is "grinder"; room 8 is "gauntlet". No hazard overlaps the slingshot/rest (min 90 px) or the exit (min 70 px). All randomness through `RandomNumberGenerator` seeded with `seed_value * 7919 + room_index * 104729`. Pure integer/float math, same result on every device. `walls` must leave a 24 px floor at the bottom and stay inside bounds.

## `src/hazard_layer.gd` — owner: world agent
`class_name NVHazardLayer extends Node2D`. Turns a room dict into nodes, animates them, draws them, and reports contacts. Parent: world node. `z_index` below FX, above background.
```gdscript
signal hazard_contact(kind: String, pos: Vector2, impulse: float, other: Node)
signal near_miss(kind: String, pos: Vector2)
signal coin_collected(kind: String, pos: Vector2, value: int)
signal exit_reached()
signal cannon_fired(pos: Vector2, dir: Vector2)   # point 79: cannon launches a ball; main.gd plays fuse sparks + recoil smoke
func load_room(room: Dictionary) -> void     # clear old, build StaticBody2D colliders + Area2D sensors, start cycles at t = 0
func clear_room() -> void
func update(delta: float) -> void            # advance cycles, move saws, drop crushers, fire cannons, spawn balls; call from main._process
func get_hazards() -> Array                  # live hazard instances (for near-miss distances and drawing by main if needed)
func set_paused(paused: bool) -> void
func add_flick_clear_bonus(v: int) -> void   # optional: prize bump
func time_scale(factor: float) -> void
```
Implementation notes:
- Hazards use `StaticBody2D` or `AnimatableBody2D` with collision layer 1, mask 2 (ragdoll layer 2, mask 1). `hazard_contact` fires from body contacts or from Area2D overlap for zones (fan, Lazer, exit, coins). For cannon balls and pushers, use `AnimatableBody2D` so they can push the ragdoll.
- Ragdoll bodies carry meta `kind = "ragdoll"`; walls `kind = "wall"`; floor `kind = "floor"`; hazards `kind = <hazard id>`; so `ragdoll.body_impact` can read `other.get_meta("kind", "wall")`.
- Coins and gem are `Area2D` sensors on layer 3 mask 2 (detect ragdoll), collected once then hidden. Exit is `Area2D` layer 3 mask 2 emitting `exit_reached`.
- Cannon: every `period` seconds spawns an `AnimatableBody2D` ball (r=14) at `pos` with velocity `dir * speed` (240 px/s); max 4 balls per cannon alive; despawn at bounds. `hazard_contact("ball", ...)` on hit and on wall hit. Firing also emits `cannon_fired(pos, dir)` so main.gd can spawn fuse sparks and recoil smoke (point 79).
- Saw: moves between `a` and `b` (ping-pong with `speed`). Crusher: `y(t)` drops in 0.12 s at phase, holds 0.15 s, retracts 0.5 s, period 2.6 s; a telegraph shadow ring is drawn in `_draw()` before the drop. Laser: on when `fposmod(t / period + phase, 1.0) < on_frac`; draw blink 0.25 s before on. Spikes/springs/fan/pit are static zones/visuals.
- **Determinism:** all cycles derive from an internal room clock `t_sec` advanced by `update(delta)`; no wall clock, no internal RNG except for cosmetic particles. `t_sec` resets to 0 on `load_room`.
- Draw all hazards in `_draw()` with the palette (red for spikes/saw/cannon/ball/crusher, violet for laser/pit, cyan for fan, gold for spring/exit, slate for walls/floor). Add glow halos. Use `queue_redraw()` from `update()`.
- Performance: no per-frame node creation except cannon balls from a small pool; caps: 16 balls, 4 saws, 4 cannons, 3 crushers, 3 lasers per room (generator must respect caps).

## `src/portal.gd` + `web/shell.html` + `web/playgama-bridge-config.json` — owner: portal agent
`src/portal.gd` (`extends RefCounted`) is already in the repo and is game-agnostic. Keep its API:
```gdscript
signal ad_state_changed(active: bool)
signal audio_enabled_changed(enabled: bool)
signal pause_requested()
signal resume_requested()
func boot() -> void
func notify_ready() -> void          # once the title is on screen -> Playgama 'game_ready' / CrazyGames loadingStop
func gameplay_start() -> void        # run starts or resumes -> 'gameplay_started' / gameplayStart
func gameplay_stop() -> void         # run ends, pauses, or returns to title -> 'gameplay_stopped' / gameplayStop
func show_interstitial() -> void     # ONLY on game over. No-op off web/if SDK unavailable. Emits ad_state_changed(true) then (false)
func is_ad_busy() -> bool
func open_fullscreen() -> void       # best effort, never errors off web
func get_platform_name() -> String   # "local", "playgama", "crazygames", "web"
```
Shell requirements (already implemented, verify on export): Playgama script in `<head>` (normal load, onerror guarded), CrazyGames async fallback, `window.NVJS.initialize()` completes before `engine.startGame`, `NVJS` functions `platform, notifyReady, gameplayStart, gameplayStop, showInterstitial, openFullscreen, focusCanvas`, `onSignal` callback for `ad_start/ad_end/pause/resume/audio_on/audio_off`, loading text "LOADING RAGDOLL RICOCHET", theme color `#0B0B1A`, `playgama-bridge-config.json` placed next to `index.html`. Ad rules: interstitial only on game over, once per run, never on first click, never mid-run. `set_ad_busy` blocks UI.
**Files to copy next to exported `index.html`:** `web/playgama-bridge-config.json` (already handled by `tools/export_web.sh`). The shell is baked into `index.html` at export.

## `main.gd` — owner: lead
States `TITLE, PLAYING, DRAFT, PAUSED, OVER`. Owns: input (drag launch mouse+touch), camera shake, hitstop, physics glue, scoring/style/coins, flicks, card drafting, meta shop, achievements, daily seed, save/portal/audio/fx/UI wiring, and the world drawing that is not owned by `hazard_layer.gd`/`ragdoll.gd` (background, pickups, trajectory preview, exit portal, title backdrop).
Uses the modules only through the APIs above. Physics world: `main` has a `Node2D` "World" child holding `NVRagdoll`, `NVHazardLayer`, then `NVFXLayer` (`z_index = 5`) and a `CanvasLayer` (`layer = 10`) holding `NVUILayer` full-rect.
Freeze rules: DRAFT, PAUSED and ad busy set the tree paused (UI processes `PROCESS_MODE_ALWAYS`; `hazard_layer.set_paused(true)`); ragdoll bodies keep `freeze = true` while not live.
Daily: `daily_seed_string()` hashed to an int seed for rooms and draft offers. Normal run: random seed. `record_run` gets `daily_key` = date for daily runs, `""` otherwise.
Scoring hooks: `_on_impact(node, speed, pos, is_head, kind)` -> style chain, score, coins, FX, SFX, shake, hitstop, achievements (`pinball`, `one_flick`, `style_4`, `style_8`), `wrecking_ball` every 3rd impact, `big_head` x2. `hazard_layer.hazard_contact` -> bonus points + FX; `near_miss` -> +25; `coin_collected` -> score/coins/pickup FX; `exit_reached` -> `_clear_room()`.
