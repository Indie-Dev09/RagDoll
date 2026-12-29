# Sub-agent 05 — Portal (Playgama v2 + CrazyGames v3 + shell)

**Type:** coding agent with filesystem. **Depends on:** `docs/CONTRACT.md` section `portal.gd`, `docs/TECH_NOTES.md` sections 3-5.
**Owns only:** `src/portal.gd`, `web/shell.html`, `web/playgama-bridge-config.json`, `web/README.md`. Never edit other files.

**Mission:** keep the portal layer correct and game-agnostic so RAGDOLL RICOCHET runs on Playgama and CrazyGames and also runs perfectly with no SDK.

**State in this repo (already implemented, verify + fix if needed):**
- `src/portal.gd`: `boot, notify_ready, gameplay_start, gameplay_stop, show_interstitial, is_ad_busy, open_fullscreen, get_platform_name`; signals `ad_state_changed, audio_enabled_changed, pause_requested, resume_requested`. Uses `JavaScriptBridge` only when `OS.has_feature("web")`. Calls `window.NVJS.*`; registers `NVJS.onSignal` callback.
- `web/shell.html`: full-size Godot 4.3 shell + Playgama script in `<head>` (normal load, `onerror` sets flag), async CrazyGames script, `NVJS` facade (platform, initialize, notifyReady, gameplayStart, gameplayStop, showInterstitial, openFullscreen, focusCanvas, onSignal), SDK init awaited before `engine.startGame`, loading text, mobile/fullscreen helpers.
- `web/playgama-bridge-config.json`: `$schema`, `device` (landscape), `advertisement` (minimumDelayBetweenInterstitial 60, interstitial preloadOnStart).

**Tasks**
1. Re-read the files and the Playgama/CrazyGames facts; fix any bug in the JS/GDScript bridge (callback wiring, promise timeouts, ad busy reset, `sendMessage` names `game_ready` / `gameplay_started` / `gameplay_stopped`, CrazyGames `requestAd('midgame', ...)`).
2. Retheme any leftover strings to RAGDOLL RICOCHET (title comes from `$GODOT_PROJECT_NAME`; loading text "LOADING RAGDOLL RICOCHET"; theme `#0B0B1A`).
3. Write `web/README.md`: files to copy next to exported `index.html` (`playgama-bridge-config.json`), how the shell is used (`html/custom_html_shell`), how to test with SDK blocked, expected message sequence, and platform notes (Playgama config validation, no login, save in `user://`).
4. Verify JS syntax: extract inline `<script>` blocks and run `node --check` on them. Verify GDScript with headless import. Off-web methods must be no-ops with zero errors.

**Rules:** read `AGENTS.md` sections 1-2 and `docs/CONTRACT.md`. Ads only on game over, once per run. Never throw if SDK blocked. No external links in the game UI. Latin filenames only.

**Done criteria:** JS lint passes, headless has zero errors, `NVPortalJS`/`NVJS` naming is consistent between shell and `portal.gd`, `web/README.md` written.

**Report:** files changed, checks run, message sequence table, open risks.
