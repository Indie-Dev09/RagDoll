# AGENTS.md — RAGDOLL RICOCHET (project rules + universal web game rules)

> **Current project:** **RAGDOLL RICOCHET** — slingshot ragdoll roguelite for web portals.
> **Supersedes:** the old NEON VOID SURVIVOR plan. All files in this repo now refer to RAGDOLL RICOCHET only.
> **Read next:** `PLAN.md` (full build plan), `docs/CONTRACT.md` (module APIs), `docs/RESEARCH.md` (why this game), `docs/agents/` (sub-agent briefs), `docs/TECH_NOTES.md` (verified Godot/portal facts).

## 0. Mission
Build a free browser game people play 6+ minutes, return to, and that passes Playgama Qualification (100 plays / 6:00 avg / 0.50 ads per play in 30 days) and CrazyGames QA. Fun first, features second. No AI slop: intuitive in 5 seconds, attractive screenshot, fast.

## 1. Tech — what to use
- DEFAULT: Godot 4.3, GDScript, ONE project, main.gd + main.tscn, 1280x720, stretch canvas_items, gl_compatibility, Web export SINGLE-THREAD (disable_threads=true), PWA off. Export = index.html + .wasm/.pck/.js. Zip <=50MB initial (target <15MB), index.html at zip root, Latin filenames only.
- HTML5 single-file (canvas/JS) is acceptable for tiny games; same rules below.
- Unity: DO NOT use here — Personal license cannot activate in our VM (offline activation removed, online auth blocked). Only if Kaddu provides licensed build himself.
- No external assets/plugins/CDN/fonts/analytics/login/links. All art procedural or generated images bundled in project. Synthesized SFX/music only (no copyrighted audio).
- English, PEGI 12, landscape 16:9, works Chrome/Edge + mobile Safari/Chrome, 4GB Chromebook smooth, 60 FPS, object pooling, cap particles.

## 2. Portal SDKs (mandatory)
- Playgama: Bridge SDK v2 ONLY: https://bridge.playgama.com/v2/stable/playgama-bridge.js — initialize, platform.sendMessage('game_ready'), gameplay start/stop, advertisement.showInterstitial ONLY on game over / between runs, never mid-run, never on first click.
- CrazyGames: SDK v3, gameplayStart/Stop, midgame ad only between runs, mute audio when SDK says, no custom fullscreen button.
- Guard every SDK call (typeof check + try/catch): game must run perfectly if SDK blocked/absent.
- Save progress: user:// / localStorage (best score, coins, upgrades, settings). Declare save correctly in portal forms.

## 3. Game design rules (any genre)
- Hook in first 30 seconds: action starts immediately, first reward/level-up <45s, no menus before fun (title -> PLAY -> playing in 1 click).
- Teach by playing: max 1-line prompts ("Move!", "Dash!"), NEVER instruction walls. Controls: WASD/arrows + mouse, Space dash/action, touch joystick + tap buttons >=48px. Clickable cards/buttons (mouse AND touch AND keys).
- Session loop 5-10 min: escalating difficulty, events every ~60s, boss/peak at 5 min, clear win/lose, Play Again in 1 click.
- Retention: meta progression (coins -> permanent upgrades), daily seed/challenge, achievements toasts, best score, unlocks. Reason to return tomorrow.
- Juice everywhere: screen shake, hitstop, damage numbers, particle bursts, glow, trails, squash/stretch, telegraphs before enemy attacks, low-HP vignette, combo multiplier.
- Fair + readable: player/enemies/pickups instantly distinguishable by color+shape, danger = red/violet, rewards = gold/cyan, never amber enemies. No clutter HUD: HP/XP/timer/score corners only.
- Balance: easy first minute, hard by minute 5, death feels fair. Near-miss/streak bonuses reward skill.

## 4. Visual rules
- One locked palette (dark bg + 1 hero accent + danger + reward), 70/20/10. Screenshot must read in 1 second: one hero, clear threat, clear goal.
- Parallax/background depth, vignette, glow (additive), contact shadows. Generated art allowed (Gemini) — consistent style, transparent cutouts, flip by facing.
- UI: big readable font, panels semi-transparent dark, accent buttons, rarity colors on choices, <=5 menu items.

## 5. Audio
- Synthesized SFX: shoot/hit/pickup/level-up/death/UI click. Ambient loop low volume. Mute button (M) + portal mute. No audio before first user interaction.

## 6. Covers / store page
- Covers: 1920x1080 landscape, 1080x1920 portrait, 1024x1024 square. Hero + threat + title text, no tiny text, no logos.
- Title <=30 chars, no #/@. Description: 2 lines what + controls. Category honest. Preview video 15-20s gameplay later.

## 7. Build / QA checklist (before ANY publish)
- [ ] Headless check + run clean, zero errors
- [ ] Web export loads from file/zip, menu -> play -> death -> Play Again all work mouse+touch+keys
- [ ] Level-up/choice cards clickable, pause (P/Esc), mute (M)
- [ ] Save persists after reload
- [ ] Ads only between runs, SDK blocked = still plays
- [ ] FPS smooth, load <10s, zip size noted
- [ ] Backup previous main.gd/build before replacing live version; never break live build

## 8. Project specifics — RAGDOLL RICOCHET
- **Genre:** slingshot ragdoll roguelite. 8 seeded rooms, 3 flicks per room, reach the exit, draft 1 of 3 cards, one `R`/1-tap retry. Slapstick, non-gory (PEGI 12).
- **One input:** press, drag back, release. Everything else is optional (keys 1-4 pick cards, R restart, P/Esc pause, M mute).
- **Tech split:** physics ragdoll = `RigidBody2D` + `PinJoint2D`/`DampedSpringJoint2D` (max 6 bodies, fixed 60 Hz, CCD off). Room data = seeded `NVRoomGen`. Hazards = `NVHazardLayer`. See `docs/CONTRACT.md`.
- **Palette (locked):** bg `#0B0B1A`, panel `#141428`, hero cyan `#35E8FF`, reward gold `#FFD24A`, danger red `#FF3B5C`, danger violet `#9B5CFF`, text `#F2F5FF`, dim `#8A93B8`. Danger is only red/violet. Rewards are only gold/cyan.
- **No external assets. No generated raster art needed.** All visuals are drawn with `_draw()` primitives. All sound is synthesized at boot.
- **File ownership:** lead owns `main.gd`, `main.tscn`, `project.godot`, `export_presets.cfg`, `AGENTS.md`, `PLAN.md`. Sub-agents own the files in `docs/CONTRACT.md` only. Do not edit another owner's file.
- **Build environment:** Godot 4.3-stable Linux binary and web templates are installed at `/tmp/godot/Godot_v4.3-stable_linux.x86_64` and `~/.local/share/godot/export_templates/4.3.stable/` (re-download if the VM resets; see `docs/TECH_NOTES.md`).
- **Build commands:** import `--headless --path . --import`; export `--headless --path . --export-release "Web" build/web/index.html`; then copy `web/playgama-bridge-config.json` next to `build/web/index.html` (the custom shell already loads both SDKs).
