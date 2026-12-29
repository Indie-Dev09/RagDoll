#!/usr/bin/env bash
# RAGDOLL RICOCHET — import, export Web (single-thread), copy portal config, zip.
# Usage: GODOT=/path/to/godot ./tools/export_web.sh
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
GODOT="${GODOT:-/tmp/godot/Godot_v4.3-stable_linux.x86_64}"
OUT="$ROOT/build/web"

if [ ! -x "$GODOT" ]; then
	echo "Godot binary not found at $GODOT. Set GODOT=... or install it (docs/TECH_NOTES.md)." >&2
	exit 1
fi

cd "$ROOT"
rm -rf "$OUT"
mkdir -p "$OUT"

echo "[1/4] import"
"$GODOT" --headless --path "$ROOT" --import >/dev/null 2>&1 || true

echo "[2/4] export web (release, single-thread)"
"$GODOT" --headless --path "$ROOT" --export-release "Web" "$OUT/index.html"

if [ ! -f "$OUT/index.html" ]; then
	echo "Export failed: $OUT/index.html missing." >&2
	exit 1
fi

echo "[3/4] copy portal files next to index.html"
cp "$ROOT/web/playgama-bridge-config.json" "$OUT/playgama-bridge-config.json"

echo "[4/4] zip"
ZIP="$ROOT/build/ragdoll-ricochet-web.zip"
rm -f "$ZIP"
( cd "$OUT" && zip -q -r -9 "$ZIP" . )

SIZE_KB="$(du -k "$ZIP" | cut -f1)"
echo "Done: $ZIP (${SIZE_KB} KB, $(( SIZE_KB / 1024 )) MB)"
echo "Portal zip must have index.html at the root. This zip does."
