# Export size audit — RAGDOLL RICOCHET (point 119)

**Status:** documented only — no binary change in this commit. The Godot 4.3-stable
Linux export binary is not present locally (`/tmp/godot/...` VM image), so no web
export was built and no real byte size was measured. Sizes below are the
target/budget, not measurements. Measure on the VM after the next headless export
and update the "Measured" line.

## Build setup (unchanged)

- Exporter: Godot 4.3-stable headless on Linux VM,
  `/tmp/godot/Godot_v4.3-stable_linux.x86_64`, web templates
  `~/.local/share/godot/export_templates/4.3.stable/`.
- Commands: `import --headless --path . --import`; then
  `export --headless --path . --export-release "Web" build/web/index.html`; then
  copy `web/playgama-bridge-config.json` next to `build/web/index.html`.
- Output layout: `index.html` at zip root (Playgama/CrazyGames requirement),
  `.pck` + `.wasm` + `.js` alongside. Zip target: **< 15 MB** initial.
- Playgama startup budget: under 2 GiB memory — trivially met: single-thread
  web export, no imported assets, synthesized audio only.

## Preset (`export_presets.cfg`, preset "Web")

- `variant/thread_support=false` — single-thread web export (wasm size +
  startup time).
- `variant/extensions_support=false`, `encrypt_pck=false`.
- `exclude_filter="docs/*, web/*, tools/*, backups/*, AGENTS.md, PLAN.md, README.md"` — docs,
  tools, backups and repo markdown are never exported.
- `html/custom_html_shell="res://web/shell.html"` — loads Playgama Bridge v2
  (primary) with CrazyGames SDK v3 fallback; both fully guarded.

## Asset audit (unused assets / imports)

- All visuals are procedural `_draw()` primitives (rects, circles, lines,
  polygons) — zero imported images/atlases.
- All SFX/music are synthesized at boot via `NVGameAudio` — zero imported
  audio. No audio before first user interaction.
- `main.tscn` is a single empty Node2H? (161 bytes) — the world is built in
  code; no packed scene bloat.
- `src/`, `web/`, `tools/` contain only code/shell/config — no orphaned import
  `.remap` entries or unused `.import` files found.
- Nothing to strip in this commit; re-run this check when assets are added.

## Template size recommendation (no binary change now)

The game is 2D-only. To shrink the wasm engine, rebuild the release web
template with the 3D module disabled:

    scons platform=javascript target=template_release disable_3d=yes

Then point `custom_template/release` in `export_presets.cfg` at the resulting
template. This is a build-template change, not a game binary change; it is
recommended before the first public release. (3D symbols are unused by a
2D-only project, so `disable_3d` drops them without touching game code.)

## Measured size

| Artifact | Target | Measured |
|---|---|---|
| build/web zip | < 15 MB | not yet measured (no local Godot binary) |
| index.html (shell) | tiny | not yet measured |

## Playgama qualification note

Ads only between runs (game over screen), never mid-run, never on first click —
ad SDK weight does not affect cold-start size since the bridge script is loaded
from the portal CDN, not the export.
