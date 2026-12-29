# TECH_NOTES.md — verified environment and portal facts

These facts were checked live in the Freebuff Linux VM (Ubuntu 24.04 x86_64, Dec 2026). Re-check if the VM resets.

## 1. Godot 4.3 setup (no system Godot)
```bash
mkdir -p /tmp/godot && cd /tmp/godot
curl -sL -o godot.zip https://github.com/godotengine/godot/releases/download/4.3-stable/Godot_v4.3-stable_linux.x86_64.zip
unzip -o -q godot.zip && chmod +x Godot_v4.3-stable_linux.x86_64
curl -sL -o templates.tpz https://github.com/godotengine/godot/releases/download/4.3-stable/Godot_v4.3-stable_export_templates.tpz
mkdir -p tpz && cd tpz && unzip -o -q ../templates.tpz 'templates/web*' 'templates/version.txt'
mkdir -p ~/.local/share/godot/export_templates/4.3.stable
cp templates/web* templates/version.txt ~/.local/share/godot/export_templates/4.3.stable/
/tmp/godot/Godot_v4.3-stable_linux.x86_64 --version   # 4.3.stable.official.77dcf97d8
```
- `libfontconfig.so.1` warning on the Linux binary is harmless; `--version` and headless runs still work.
- Templates used for single-thread web: `web_nothreads_release.zip` (release) and `web_nothreads_debug.zip` (debug). `variant/thread_support=false` in `export_presets.cfg`.
- Download sizes: binary zip ~50 MB, templates ~1.07 GB. Keep the tpz out of the project folder; the VM `/tmp` resets.

## 2. Export
```bash
/tmp/godot/Godot_v4.3-stable_linux.x86_64 --headless --path . --import
/tmp/godot/Godot_v4.3-stable_linux.x86_64 --headless --path . --export-release "Web" build/web/index.html
cp web/playgama-bridge-config.json build/web/
```
`tools/export_web.sh` does all three and prints the zip size of `build/web`.
- Godot 4.3 has no `FileAccess.rename`. Use `DirAccess.rename_absolute(from, to)` and close both file handles first. On web, fall back to direct write.
- `JSON.parse_string` returns `null` on bad JSON. JSON numbers come back as floats; coerce with `int()` and clamp.
- `draw_string(font, pos, text, alignment, width, font_size, color)`; outline via `draw_string_outline(...)`. Default font: `ThemeDB.fallback_font`.
- `AudioStreamWAV`: `format = FORMAT_16_BITS`, `mix_rate`, `stereo = false`, `data = PackedByteArray` with little-endian `encode_s16`.
- Headless: run `--headless --path . --quit-after 120` (frames) to smoke-test without a display.

## 3. Playgama Bridge v2 (checked Dec 2026)
- Script: `https://bridge.playgama.com/v2/stable/playgama-bridge.js` (global `bridge`). In plain JS the startup order is: load and initialize the bridge first, then load the game, then `bridge.platform.sendMessage('game_ready')` after the first playable frame.
- `bridge.initialize()` returns a Promise. Never call the API before it resolves.
- Platform messages: `game_ready`, `gameplay_started`, `gameplay_stopped`, `player_got_achievement`, `level_started`, `level_completed`, `level_failed`, `level_paused`, `level_resumed`, `in_game_loading_started`, `in_game_loading_stopped`.
- Interstitial: `bridge.advertisement.showInterstitial(placement?)`. Minimum delay setting: `advertisement.minimumDelayBetweenInterstitial` (seconds). Preload flag: `advertisement.interstitial.preloadOnStart`.
- `playgama-bridge-config.json` sits next to `index.html` and is validated against `https://bridge.playgama.com/v2/stable/schema.json` (`additionalProperties: false` at top level). Valid keys used here: `$schema`, `device`, `advertisement`, `platforms`. In unsupported environments Bridge uses a mock platform and returns safe defaults.
- `bridge.setGameLoadingProgress(percent)` accepts 0-100.

## 4. CrazyGames SDK v3
- Script: `https://sdk.crazygames.com/crazygames-sdk-v3.js` -> `window.CrazyGames.SDK`.
- `SDK.init()`; `SDK.game.loadingStop()`, `SDK.game.gameplayStart()`, `SDK.game.gameplayStop()`; ads: `SDK.ad.requestAd('midgame', { adStarted, adFinished, adError })`.
- Loaded async in the shell; used only when Playgama is not present. Every call is inside try/catch.

## 5. Custom HTML shell
- Template source: `https://raw.githubusercontent.com/godotengine/godot/4.3-stable/misc/dist/html/full-size.html` (placeholders `$GODOT_PROJECT_NAME`, `$GODOT_HEAD_INCLUDE`, `$GODOT_SPLASH`, `$GODOT_URL`, `$GODOT_CONFIG`, `$GODOT_THREADS_ENABLED`).
- `web/shell.html` in this repo is the full-size shell plus: guarded Playgama `<script>` in `<head>`, async CrazyGames script, `NVJS` facade, SDK init awaited before `engine.startGame`, fullscreen-on-first-touch helper, keyboard scroll prevention, `touch-action: none`, `overscroll-behavior: none`.
- The GDScript side (`src/portal.gd`) finds `window.NVJS`, registers `onSignal` via `JavaScriptBridge.create_callback`, and calls `NVJS.*` via `JavaScriptBridge.eval`.
- On export, Godot bakes the shell into `build/web/index.html`; `web/playgama-bridge-config.json` must be copied next to it.

## 6. VM notes
- No chromium/chrome/xvfb/ffmpeg installed. Browser E2E can be attempted with the Freebuff preview panel tools; otherwise headless checks + static checks only, and report that honestly.
- Terminal commands are synchronous and limited to 5 minutes. Download and export in short steps or background with a log.
- Workspace is a git repo; do not push unless asked. Never commit `build/` or `/tmp`.
