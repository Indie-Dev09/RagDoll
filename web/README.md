# web/ — portal shell and config (owner: portal agent)

## Files
- `shell.html` — custom Godot 4.3 HTML shell (based on `full-size.html`), used by `export_presets.cfg` via `html/custom_html_shell="res://web/shell.html"`. Godot bakes it into `build/web/index.html` at export.
- `playgama-bridge-config.json` — Playgama Bridge v2 config, validated against `https://bridge.playgama.com/v2/stable/schema.json`. **Must be copied next to `build/web/index.html`** (the export script does this).

## What the shell adds to the stock shell
1. **Playgama Bridge v2** — `<script src="https://bridge.playgama.com/v2/stable/playgama-bridge.js">` in `<head>`, normal load (not async) with `onerror` guard. Initialized by `NVJS.initialize()` before `engine.startGame` (max 3.5 s wait).
2. **CrazyGames SDK v3** — `<script async src="https://sdk.crazygames.com/crazygames-sdk-v3.js">` with `onerror` guard. Used only when Playgama is absent. Init max 2.5 s.
3. **`window.NVJS`** — guarded facade: `platform()`, `initialize()`, `notifyReady()`, `gameplayStart()`, `gameplayStop()`, `showInterstitial()`, `openFullscreen()`, `focusCanvas()`, `onSignal` (callback into GDScript). Every SDK call is in try/catch.
4. **Startup order** — `NVJS.initialize()` -> `engine.startGame` (loading progress also sent to `bridge.setGameLoadingProgress`) -> title screen -> GDScript calls `portal.notify_ready()` -> `game_ready`.
5. **Mobile** — `touch-action: none`, `overscroll-behavior: none`, full-viewport canvas, keyboard scroll prevention, fullscreen attempt on first touch, landscape lock attempt. No external links in the game UI.

## Message sequence (normal run)
| Moment | `portal.gd` call | Playgama | CrazyGames |
|---|---|---|---|
| Title visible | `notify_ready()` | `sendMessage('game_ready')` | `game.loadingStop()`, `sdkLoadingStop()` |
| Run starts / resumes | `gameplay_start()` | `sendMessage('gameplay_started')` | `game.gameplayStart()` |
| Pause / back to title | `gameplay_stop()` | `sendMessage('gameplay_stopped')` | `game.gameplayStop()` |
| Game over screen shown | `show_interstitial()` | `advertisement.showInterstitial()` | `ad.requestAd('midgame', cb)` |

Ads are shown **only** on the game over screen, once per run, never mid-run, never on first click. `ad_state_changed(true/false)` drives `ui.set_ad_busy()`.

## Testing without SDKs
Open `build/web/index.html` through a local static server with `bridge.playgama.com` and `sdk.crazygames.com` blocked (DevTools request blocking or offline). Expected: no console errors, `portal.get_platform_name()` returns `"local"` off web or `"web"` on web with no SDK, `show_interstitial()` is a no-op, game plays normally.

## Export
`tools/export_web.sh` runs import, export, copies `playgama-bridge-config.json` next to `index.html`, and zips `build/web` with `index.html` at the zip root.
