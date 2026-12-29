# PLAN.md — RAGDOLL RICOCHET build plan

Version 1.0 (Dec 2026). Owner: lead agent. Status: planning complete, build starts at M1.
Companion docs: `AGENTS.md` (rules), `docs/CONTRACT.md` (module APIs), `docs/RESEARCH.md` (why this game), `docs/agents/*.md` (sub-agent briefs), `docs/TECH_NOTES.md` (verified Godot + portal facts).

---

## 1. One-screen summary

| Item | Value |
|---|---|
| Title | **RAGDOLL RICOCHET** (16 chars) |
| Pitch | Flick a floppy stuntman across 8 seeded hazard rooms. He bounces, breaks and pays out. |
| Genre | Slingshot ragdoll roguelite (physics arcade + draft cards) |
| Platform | Web (Playgama Bridge v2 first, CrazyGames SDK v3 fallback), Godot 4.3 single-thread, 1280x720 landscape |
| Input | ONE: press, drag back, release. Keys 1-4 cards, R restart, P/Esc pause, M mute |
| Session | 1 run = 8 rooms, ~40-60 s per room, ~6-8 min full clear; fail-and-retry loop ~2-4 min |
| Win / lose | Reach the exit in room 8 = win. Run out of flicks or fall in a pit = wipeout |
| Why now | Ragdoll is the current Roblox wave (7K -> 119K CCU in 21 days); web portals are still nearly empty |
| Tech risk | Medium. Physics feel is the product. Budget: 2 weeks on ragdoll feel. Escape hatch: Deep Clean Colossus |
| Build target | Zip < 15 MB, load < 10 s, 60 FPS on a 4 GB Chromebook, zero errors in headless check |

---

## 2. Design pillars

1. **Pull. Let go. Laugh.** The first second of play must be the drag gesture, not a menu.
2. **Bounce is currency.** Every impact gives coins and style. More chaos = more score.
3. **Fair chaos.** Hazards are readable at a glance (red/violet) and always telegraph. Physics is silly, deaths feel deserved.
4. **One more flick.** Short rooms, one-tap Play Again, a new card each room, a daily seed to come back for.
5. **Readable in one screenshot.** One cyan ragdoll, red/violet hazards, one gold exit, coins everywhere, HUD in two corners.

---

## 3. Core loop (30-second and per-room)

**30-second hook**
- Title screen -> one click PLAY -> room 1 loads instantly.
- One line: "DRAG BACK TO LAUNCH". A dotted arc previews the shot while you drag.
- Release: ragdoll flies, hits coins within ~3 s, bounces off a bumper, style numbers pop within ~5 s.
- Clear room 1 in 20-40 s -> 1 of 3 cards. First real reward < 45 s from launch.

**Per-room loop (repeat x8)**
1. Room loads (seeded): slingshot, ragdoll resting, hazards cycling, gold exit portal, coins, banners.
2. Press -> drag back -> release. The doll launches with velocity = pull vector. Preview shows 14 ballistic dots.
3. Doll flops through the room: each hazard contact gives a "BONK +points" number and extends the style chain (1.2 s window, x1..x8).
4. Doll settles (speed < 25 for 0.6 s), reaches the exit, or falls in a pit.
5. Exit reached -> ROOM CLEARED banner -> payout (leftover flicks, room bonus, coins) -> draft 1 of 3 cards (keys 1-3 / click / tap).
6. Still have flicks left? Press and drag from where the doll rests to flick again. Flicks = 3 per room (+ cards/meta).
7. Out of flicks and not at exit -> WIPEOUT (run over, coins kept, Play Again).
8. After room 8 exit -> STUNT LEGEND (win screen).

**Run rules**
- Run length: 8 rooms. Room 4 = **The Grinder** (mid-boss room, dense hazards + big coin payout). Room 8 = **The Gauntlet** (final room, hardest layout, all hazard types cycling).
- Three flicks per room by default. A flick that ends in a pit returns the doll to its last resting spot and costs that flick. A flick that ends at the exit clears the room.
- The exit is always active. Reaching it early with flicks left gives bonus score.
- No HP bar. The fail states are only: out of flicks, or fall in a void pit in rooms 6-8 (pit costs the flick, doll resets to rest spot). One "Safety Helmet" card/meta item lets a pit return you without losing the flick, once per room.

---

## 4. Physics and feel (the core risk)

- **Bodies:** root `RigidBody2D` (torso capsule, mass 1.0, friction 0.2, bounce 0.35), head `RigidBody2D` (circle r=15), 2 arm capsules, 2 leg capsules = 6 bodies max. One ragdoll exists at any time.
- **Joints:** `PinJoint2D` shoulders/hips, `DampedSpringJoint2D` (or weak `PinJoint2D` offsets) for neck. Joint softness tuned so limbs flop without exploding.
- **Tuning constants (start values, tune in M2):** gravity 1100 px/s^2, linear damp 0.12, angular damp 0.6, restitution on limbs 0.25, max launch speed 1050 px/s, max pull length 170 px, min pull 28 px (below = cancel).
- **Stability:** fixed 60 Hz physics, CCD off, wall thickness >= 24 px, all colliders convex and >= 12 px radius. Solver iterations 8. No physics interpolation (the look is 60 FPS stepping).
- **"Launchable" state:** after settle, the torso is frozen (`freeze = true`) at the rest point. Dragging from anywhere starts a new flick anchored at the doll (flick 2+) or at the slingshot (flick 1). Unfreeze on release.
- **Settle test:** torso `linear_velocity.length() < 28` and angular speed < 0.6 for 0.6 s, OR total flight time > 6 s (hard stop).
- **Squash/stretch and trail:** purely visual (scaled drawing + FX trail), never change physics.
- **When to stop tuning:** if pull-preview, bounce feel and settle are not fun after 3 weeks, switch to the escape hatch (Deep Clean Colossus).

---

## 5. Hazards, pickups and layout

All hazards are seeded and deterministic. Actors: static `StaticBody2D` shapes handled by `NVHazardLayer`. Signal `hazard_contact(body, kind, pos, impulse)` so `main.gd` can score and fire FX.

| Hazard | Color | Behavior | Readability cue |
|---|---|---|---|
| Spikes | red | Static triangular teeth on a slab. Big knockback + bonus points. | Red teeth, dark base |
| Buzzsaw | red + violet | Slides back and forth on a rail (80-160 px/s). Big bonk + launch. | Spinning disc, rail line |
| Cannon | red | Fires a heavy ball every 2.0 s along an aim line. Ball knocks the doll. | Blinking muzzle + aim line |
| Fan | cyan | Updraft zone (not danger): pushes the doll up. Boosts style when used. | Rising cyan streaks |
| Spring | gold/cyan | Bounce pad, 1.45x launch on contact. | Gold coil, pulses |
| Crusher | violet | Drops from ceiling, telegraph shadow 0.5 s, then slam and retract. | Shadow + warning ring |
| Laser gate | violet | Vertical beam, 1.2 s on / 1.2 s off, telegraphed blink before on. | Thin beam with emitters |
| Void pit | dark + violet rim | Gap in the floor. Falling in costs the flick and resets the doll. | Violet glow, no floor |
| Exit portal | gold + cyan | Ring. Touch = room cleared. | Bright ring, gold arrow |

Pickups: coins (gold circles, 1-5 coins each, seeded scatter), **gem star** (cyan, +250 score, one per room, hard spot), **heart balloon** (not needed, no HP system). Coins are dropped at rest spot when room clears only if uncollected? No: uncollected coins are lost. Pickup radius 26 px on the torso/limbs; magnet cards extend it.

Room archetypes (room generator picks and fills with seeded variations):
- `ramp` (room 1): slingshot lower-left, exit upper-right, one spring, coins along the arc, 1 saw.
- `pinball` (room 2): bumpers and walls, two saws, exit top.
- `shaft` (room 3): vertical drop, fans, spikes on walls, exit at bottom-right.
- `grinder` (room 4, mid-boss): two crushers + three saws + cannons, exit behind the machine.
- `zigzag` (room 5): stepped platforms, laser gate, exit far side.
- `cavern` (room 6): pits appear, springs over gaps.
- `crossfire` (room 7): cannons left and right, saw rails, exit top-center.
- `gauntlet` (room 8, final): all of the above, tightened, exit top-right.

---

## 6. Scoring, style and coins

- **Impact score:** base by hazard kind (spikes 60, saw 80, cannon ball 70, crusher 90, spring 40, fan boost 30, wall bounce 20). Multiplied by style multiplier.
- **Style chain:** each scoring impact within 1.2 s adds 1 to the chain. Multiplier = clamp(1 + chain / 4, 1, 8). Chain timer shown as a thin bar. Cap x8.
- **Near-miss:** passing within 22 px of an active saw/crusher/laser without contact = +25 base, once per hazard per flick.
- **Room clear:** 500 * room index + 150 per unused flick. Win: +5000.
- **Coin payout:** coins picked up in room + room clear coins = floor((clear bonus) / 120), plus gem star 25 coins. All coins are kept on wipeout.
- **Score** = all impact points + clear bonuses + gem stars. Best score saved. Daily best saved per date.
- **Score readability:** score (top-right) ticks up, style multiplier chip next to it, coins under it.

---

## 7. Cards (draft 1 of 3 after every cleared room)

Rarity colors: common cyan `#35E8FF`, rare gold `#FFD24A`, epic violet-white `#C9A6FF` with gold border. Pools are seeded (daily seed = same offers for everyone). Max stack per card shown on the card. Card effects are read by `main.gd` from a `stacks` dictionary.

| id | Name | Rarity | Stack | Effect |
|---|---|---|---|---|
| `power_flick` | Power Flick | common | 4 | +12% launch power per stack |
| `feather_weight` | Feather Weight | common | 3 | -9% gravity on the doll per stack |
| `bouncy_bones` | Bouncy Bones | common | 3 | +14% limb restitution per stack |
| `slick_suit` | Slick Suit | common | 2 | -20% friction, slides farther |
| `coin_magnet` | Coin Magnet | common | 3 | +60% pickup radius per stack |
| `payday` | Payday | common | 4 | +25% coins per stack |
| `fan_club` | Fan Club | common | 2 | Fans 50% stronger; fan bonus x2 |
| `sharp_elbows` | Sharp Elbows | rare | 3 | +15% impact score per stack |
| `second_wind` | Second Wind | rare | 2 | +1 flick per room |
| `spring_boots` | Spring Boots | rare | 2 | Springs 40% stronger and give +1 style chain |
| `big_head` | Big Head | rare | 2 | Head impacts score x2; head is 15% larger |
| `dense_bones` | Dense Bones | rare | 2 | +25% mass, +20% impact on hazards (harder to stop) |
| `long_arms` | Long Arms | rare | 2 | Pickup radius +70 px |
| `encore` | Encore | epic | 1 | Clearing a room refunds 1 flick (adds +1 flick next room) |
| `safety_helmet` | Safety Helmet | epic | 2 | First pit fall each room is free (no flick lost) |
| `glass_cannon` | Glass Cannon | epic | 1 | +25% launch power, -15% bounce |
| `card_sharp` | Card Sharp | epic | 1 | Drafts show 4 cards instead of 3 |
| `wrecking_ball` | Wrecking Ball | epic | 2 | Every 3rd impact in a flick explodes a coin burst and scores double |

Card count: 18. Every draft filters to cards that are not maxed; if fewer than 3 remain, fill with `+25 coins` consolation cards. "Reroll" from meta unlocks gives one swap per draft.

---

## 8. Meta progression — Stunt School (permanent, coins)

| id | Name | Max | Cost per level | Effect per level |
|---|---|---|---|---|
| `launch` | Launcher | 5 | 50, 100, 180, 300, 480 | +5% launch power |
| `flicks` | Extra Flick | 2 | 150, 400 | +1 flick per room |
| `magnet` | Magnet Glove | 5 | 40, 90, 160, 260, 400 | +15% pickup radius |
| `payday` | Payday | 5 | 50, 100, 180, 300, 480 | +8% coins earned |
| `helmet` | Safety Helmet | 2 | 200, 500 | Start each run with 1 free pit save |
| `reroll` | Card Scouter | 2 | 120, 320 | 1 reroll per draft |
| `style` | Showman | 3 | 140, 300, 560 | Start each room with +1 base style chain |

Skins (cosmetic, one active): `dusty` (default, cyan), `blaze` (red-orange scarf, 120), `frost` (ice-block head, 200), `bolt` (robot antenna, 300), `noodle` (long limbs, 450). Skins change colors and tiny shape tweaks only. Saved in `equipped_skin` and `skins[]`.

Daily Gauntlet: seed = UTC date `YYYY-MM-DD`. Same rooms, same hazard phases, same card offers for every player that day. Title shows today's daily best. One daily run can be replayed, best score counts. Normal runs use a random seed each run.

Achievements (12, coins reward 10-100): `first_clear` (clear any room), `style_4`, `style_8`, `room_4` (clear The Grinder), `run_clear` (clear room 8), `one_flick` (clear a room with one flick), `pinball` (6 impacts in one flick), `coin_100` (collect 100 coins in one run), `daily_done` (finish a Daily Gauntlet run), `architect` (buy any Stunt School upgrade), `wardrobe` (unlock a skin), `no_helmet` (clear room 6+ without a helmet save).

---

## 9. Screens and HUD

- **Title:** neon logo "RAGDOLL RICOCHET", subtitle "FLICK • BOUNCE • BREAK • ESCAPE", best score, coins, PLAY (primary), DAILY GAUNTLET (secondary, shows today's best), STUNT SCHOOL (shop), small mute button, one-line control hint, daily seed date. Enter/Space = play.
- **Gameplay HUD (corners only):** top-left room pips `ROOM 3/8` + flick dots; top-right score, style chip `STYLE x4` with chain bar, coins, tiny pause + mute buttons. Touch: whole screen is the drag surface. Bottom-center hint pill (one line, fades): "DRAG BACK TO LAUNCH", "FLICK AGAIN", "TOUCH THE GOLD PORTAL".
- **Draft:** dark overlay, "ROOM CLEARED" + payout line, "PICK A CARD", 3 (or 4) cards with rarity border, icon, name, stack pips, effect, 1-4 key hints, reroll button if available.
- **Pause:** RESUME, RESTART RUN, QUIT TO TITLE, mute. Esc/P toggles.
- **Wipeout / Stunt Legend:** big title, reason line ("OUT OF FLICKS", "LOST IN THE VOID", or "ALL 8 ROOMS CLEARED"), stat grid (score, rooms, best flick, time, coins, best), NEW BEST badge, PLAY AGAIN (primary, Enter), SHOP, TITLE. Interstitial may show here only, never mid-run.
- **Shop (Stunt School):** coins, 7 upgrade cards with level pips and BUY buttons, skin strip with UNLOCK/EQUIP, BACK.
- **Toasts:** achievements + unlocks, right edge, max 3, 3.8 s. **Banner:** room cleared, style x8, new best, daily.

---

## 10. Art direction (locked palette, procedural only)

- Background `#0B0B1A` with slow dust parallax (2 layers) and a faint grid; panels `#141428` at 92% alpha.
- Hero cyan `#35E8FF`: ragdoll body, slingshot band, trajectory dots, trail, UI accents.
- Reward gold `#FFD24A`: coins, gem star, exit portal, primary buttons, common-rare card borders.
- Danger red `#FF3B5C` (spikes, saws, cannons, balls, crusher) and violet `#9B5CFF` (laser, crusher, pit rim, epic cards). Danger is never gold or cyan.
- Text `#F2F5FF`, dim `#8A93B8`.
- Each room has a floor slab, wall slabs (slate `#2A2F4A` with cyan edge line), hazard glow halos via additive FX layer, exit portal pulsing ring.
- Ragdoll drawing: cyan capsule limbs with white core line, round head with two dot eyes and a scarf line that trails opposite velocity. Squash on launch, stretch while fast.
- Vignette + scanline overlay subtle. All shapes via `_draw()`. No textures, no shaders, no fonts beyond the Godot fallback font.
- Readability test: a 1280x720 screenshot must show hero, exit, 3+ hazards, coins, and two-corner HUD within 1 second.

---

## 11. Audio plan (synthesized, 22050 Hz 16-bit mono, generated at boot)

SFX names: `launch`, `pull` (drag tick), `bounce_soft`, `bounce_hard`, `saw`, `spike`, `cannon`, `crusher`, `laser`, `fan`, `spring`, `coin`, `gem`, `portal`, `style_up`, `card_pick`, `card_hover`, `click`, `wipeout`, `win`, `new_best`, `achievement`, `pity` (no flicks), `helmet`.
Music: 8 s dark synth loop (bass drone + arp), volume low, pitch/intensity rises per room, stops on title? plays on title and gameplay. Mute (M) and portal audio events. No sound before first interaction (browser policy).

---

## 12. Architecture and file ownership

| File | Owner | Purpose |
|---|---|---|
| `AGENTS.md`, `PLAN.md`, `docs/*` | lead | Rules, plan, contract, briefs |
| `project.godot`, `main.tscn`, `export_presets.cfg`, `main.gd` | lead | Project config, state machine, simulation glue, input, scoring, drafting, save/portal calls, world drawing |
| `src/portal.gd` | portal agent | Playgama Bridge v2 + CrazyGames SDK v3 facade |
| `web/shell.html`, `web/playgama-bridge-config.json` | portal agent | Custom HTML shell with guarded SDK loaders + config |
| `src/config.gd` | data agent | Palette, cards, hazards meta, meta shop, skins, achievements, scoring constants, seeds |
| `src/save_data.gd` | data agent | JSON save at `user://ragdoll_ricochet_save.json` |
| `src/sfx.gd` | audio agent | Synthesized SFX pool + music loop |
| `src/fx_layer.gd` | fx agent | Additive particles, numbers, rings, trails, lightning-style bolts, screen flash |
| `src/ui_layer.gd` | ui agent | All screens, HUD, cards, shop, toasts, banners, hints |
| `src/ragdoll.gd` | physics agent | Ragdoll body/joint builder, launch, settle, rest, skin visuals |
| `src/room_gen.gd` | world agent | Seeded room generator (layouts, hazards, pickups) as pure data |
| `src/hazard_layer.gd` | world agent | Runtime hazard nodes, cycling, contact signals, hazard drawing helpers |

Full APIs: `docs/CONTRACT.md`. Each owner writes only its files and reports completion against the "Done" list in its brief.

`main.gd` states: `TITLE, PLAYING, DRAFT, PAUSED, OVER`. Pause/Draft freeze physics (`get_tree().paused` or manual). Ads only on entering OVER and only once per run.

---

## 13. Sub-agents and how work is delegated

`spawn_agents` in this environment only exposes `researcher-web` (web research only, no filesystem). Plan:
1. **Research agent** (done): produced `docs/RESEARCH.md` and the concept choice.
2. **Coding sub-agents**: if a coding agent type becomes available, spawn each with its brief from `docs/agents/` and only its owned files. If only `researcher-web` is available (as now), the lead implements each module in the same order and against the same contract, and logs it in the migration notes. Do not block the build waiting for agent types that do not exist.
3. Order of work: contract -> data + audio + fx + ui + portal (parallel, no dependency on physics) -> physics ragdoll (hardest, start early) -> world (rooms + hazards) -> lead integrates in `main.gd` -> QA -> export.

Briefs: `docs/agents/00-research.md`, `01-data.md`, `02-audio.md`, `03-fx.md`, `04-ui.md`, `05-portal.md`, `06-physics-ragdoll.md`, `07-world-rooms-hazards.md`, `08-qa.md`.

---

## 14. Milestones (exit criteria)

| M | Name | Work | Exit criteria | Est. |
|---|---|---|---|---|
| M0 | Research + plan | Research agent, docs, contract, scaffold | All docs written, zip packed, links verified | Done |
| M1 | Core shell + launch | `main.gd` skeleton, `ragdoll.gd` v1, room 1 static, drag/aim/release, preview dots, settle, rest, reset | Room 1 is playable: drag, launch, bounce, settle, flick again. 60 FPS | 4-6 days |
| M2 | Ragdoll feel pass | Joint softness, damping, restitution, squash/stretch, trail, sounds, hitstop, shake, squash | 5 testers say "fun" without prompts; no jitter/tunneling in 100 launches | 1-2 weeks |
| M3 | Rooms + hazards | `room_gen.gd` 8 archetypes, `hazard_layer.gd` 8 hazards, exit, coins, gem, pits | All 8 rooms load from seed; every hazard works; daily seed reproducible | 5-7 days |
| M4 | Meta layer | `config.gd`, `save_data.gd`, cards, draft UI, Stunt School shop, skins, achievements, daily best | Save persists after reload; cards change runs; shop purchases stick | 4-6 days |
| M5 | Polish + portal | `sfx.gd`, `fx_layer.gd`, `ui_layer.gd` final, `portal.gd`, shell, title/over screens | Full loop title->play->draft->wipeout/win->Play Again on mouse, touch, keys; SDK blocked still works | 4-6 days |
| M6 | QA + export | `docs/QA.md` filled, web export, zip size, browser run on desktop + mobile viewport, backup | All QA boxes pass, zip < 15 MB, zero console errors, 60 FPS, backup saved | 2-3 days |

Total estimate: 5-7 weeks solo. Ship decision gate: end of M2 (ragdoll fun or pivot).

---

## 15. Risks and mitigations

| Risk | Impact | Mitigation |
|---|---|---|
| Ragdoll feel is not fun | Kills the game | Time-boxed M2, tuning constants in `config.gd`, escape hatch to Deep Clean Colossus at week 3 |
| Physics jitter / tunneling on low-end phones | Unplayable | 6 bodies max, fixed 60 Hz, CCD off, thick walls, no tiny colliders, test on throttled CPU |
| Determinism drift between devices | Daily seed unfair | No physics in room generation or card offers; integer math, seeded `RandomNumberGenerator` per room; hazard phases from room time |
| Difficulty too high -> low retention | Fails 6-min avg | Rooms 1-2 give 4 flicks and no pits; pits only from room 6; helmet safety; analytics-free telemetry via local counters |
| 15 MB zip | Portal reject | No textures/audio files; Godot web release template + Brotli; check size every export |
| SDK blocks / ad errors | Crash or stuck | All SDK calls guarded in shell + `portal.gd`; ad busy flag blocks UI; timeout resolves ad state |
| Over-scope | Never ships | Cut order: skins -> reroll -> cards above 14 -> room 8 special layout (reuse gauntlet generator) |
| Mobile drag conflict with browser gestures | Unplayable on phones | `touch-action: none`, `overscroll-behavior: none`, full-screen canvas, no page scroll |

---

## 16. QA matrix (fills `docs/QA.md` at M6)

1. Headless run: `godot --headless --path . --import` then `--quit-after 120` (no errors in log).
2. Desktop mouse: title -> PLAY -> drag launch -> draft card by click -> pause/resume -> wipeout -> Play Again -> win path (debug seed) -> shop buy -> reload page -> save kept.
3. Keyboard: Enter on title, 1-3 on draft, R restart, P/Esc pause, M mute, Enter on game over.
4. Touch: 390x844 landscape emulation, drag launch, tap cards, buttons >= 48 px, no page scroll.
5. SDK blocked: block bridge.playgama.com + sdk.crazygames.com, game runs, no errors, ad skipped.
6. Save: corrupt JSON -> loads defaults, no crash.
7. Performance: FPS meter >= 58 on throttle 4x, particle caps hold.
8. Size/load: zip bytes, time to first frame.
9. Backup: copy previous `build/web` and `main.gd` into `backups/<date>/` before publishing.

---

## 17. Migration package contents (this zip)

- `AGENTS.md`, `PLAN.md`, `README.md`
- `docs/CONTRACT.md`, `docs/RESEARCH.md`, `docs/TECH_NOTES.md`, `docs/QA.md` (template)
- `docs/agents/00..08-*.md`
- `project.godot`, `export_presets.cfg`, `main.tscn`, `main.gd` (foundation build: title card only)
- `src/portal.gd` (verified reusable infrastructure)
- `web/shell.html`, `web/playgama-bridge-config.json`
- `tools/export_web.sh` (import + export + copy config)

Not included: `.git/`, old NEON VOID SURVIVOR code (removed), `/tmp` tools, `build/`.
On the new machine: install Godot 4.3-stable + web templates (see `docs/TECH_NOTES.md`), unzip, open the folder, run `tools/export_web.sh`.
