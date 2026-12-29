# QA.md — RAGDOLL RICOCHET pre-publish checklist

Fill this at M6. Copy into the portal forms. Do not publish with an unticked box.

## 1. Headless + build
- [ ] `godot --headless --path . --import` exits with zero script errors
- [ ] `godot --headless --path . --quit-after 120` log has no errors (Godot 4.3: use `--quit-after`)
- [ ] Web export succeeds with the custom shell (`tools/export_web.sh`)
- [ ] Zip build: `index.html` at root, `playgama-bridge-config.json` next to it, Latin filenames only
- [ ] Zip size: ______ MB (target < 15 MB, hard limit 50 MB)

## 2. Full loop (desktop mouse)
- [ ] Title loads, one click PLAY starts room 1
- [ ] Drag preview shows, release launches, doll bounces, settles, can flick again
- [ ] Coins collected within 3 s of first launch; style numbers within 5 s
- [ ] Room 1 cleared in <= 45 s, draft card picked by click
- [ ] Pause (button, Esc, P) freezes physics and timer; resume works
- [ ] Out of flicks -> WIPEOUT screen, stats correct, coins added to wallet
- [ ] PLAY AGAIN restarts in one click; TITLE returns to title
- [ ] Room 8 exit -> STUNT LEGEND win screen
- [ ] Stunt School buy works, coins deducted, upgrade active next run
- [ ] Skin unlock + equip works

## 3. Keyboard
- [ ] Enter/Space starts from title; Enter on game over = Play Again
- [ ] 1/2/3 (4) pick draft cards; 1/2/3 hit the right cards
- [ ] R restarts run during gameplay; P/Esc pause; M mute

## 4. Touch (landscape, phone viewport)
- [ ] Drag anywhere aims and launches (no scroll, no zoom, no text select)
- [ ] Cards and buttons tap correctly; tap targets >= 48 px
- [ ] Pause button reachable; HUD inside safe area (centre 4:3)
- [ ] Fullscreen request does not break layout

## 5. Save
- [ ] Reload page: best score, coins, upgrades, skins, achievements, daily best persist
- [ ] Corrupt save file -> defaults load, no crash
- [ ] Daily best keyed by UTC date; new day starts a new daily

## 6. Portal SDK
- [ ] Playgama loaded: `game_ready` once after title, `gameplay_started`/`gameplay_stopped` toggle on run start/pause/end
- [ ] CrazyGames fallback used only when Playgama is absent
- [ ] Interstitial only on game over, never mid-run, never on first click
- [ ] Ad busy blocks buttons; ad end unblocks
- [ ] Both SDK scripts blocked: game runs, no console errors, no ad

## 7. Performance
- [ ] 60 FPS steady in rooms 4 and 8 with all hazards active (4x CPU throttle)
- [ ] Particle cap holds, no unbounded arrays after 5 rooms
- [ ] Load to title < 10 s on a cold cache

## 8. Fun gates (human check, record names)
- [ ] First-time player drags without being told (n = ___ / 5)
- [ ] First-time player clears room 1 in <= 60 s (n = ___ / 5)
- [ ] Tester says "one more run" after wipeout (n = ___ / 5)

## 9. Publish safety
- [ ] Previous `build/web/` + `main.gd` backed up to `backups/<UTC date>/`
- [ ] Store text: title <= 30 chars, 2-line description, controls line, PEGI 12, English
- [ ] Covers: 1920x1080, 1080x1920, 1024x1024 prepared
- [ ] Tested live URL after upload (not only local)
