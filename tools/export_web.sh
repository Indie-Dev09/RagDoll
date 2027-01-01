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

# Point 259: build size regression gate — print .pck/.wasm sizes plus delta
# vs last build; warn (never fail the export) if the total grows >5%.
BASELINE_FILE="$ROOT/build/.last_export_sizes"
total_size_kb=0
for artifact in "$OUT/index.pck" "$OUT/index.wasm"; do
	[ -f "$artifact" ] || continue
	size_kb="$(du -k "$artifact" | cut -f1)"
	echo "$(basename "$artifact") size: ${size_kb} KB"
	total_size_kb=$(( total_size_kb + size_kb ))
done
echo "Total export size: ${total_size_kb} KB ($(( total_size_kb / 1024 )) MB)"
if [ -f "$BASELINE_FILE" ]; then
	prev_total="$(cat "$BASELINE_FILE")"
	if [ -n "$prev_total" ] && [ "$total_size_kb" -gt "$prev_total" ]; then
		growth=$(( (total_size_kb - prev_total) * 100 / prev_total ))
		echo "Total change: +${growth}% (${prev_total} KB -> ${total_size_kb} KB)."
		if [ "$growth" -gt 5 ]; then
			echo "WARNING: total export size grew ${growth}% — exceeds 5% regression budget." >&2
		fi
	elif [ -n "$prev_total" ] && [ "$total_size_kb" -lt "$prev_total" ]; then
		shrink=$(( (prev_total - total_size_kb) * 100 / prev_total ))
		echo "Total change: -${shrink}% (${prev_total} KB -> ${total_size_kb} KB)."
	fi
fi
echo "$total_size_kb" > "$BASELINE_FILE"

SIZE_KB="$(du -k "$ZIP" | cut -f1)"
echo "Done: $ZIP (${SIZE_KB} KB, $(( SIZE_KB / 1024 )) MB)"
echo "Portal zip must have index.html at the root. This zip does."
