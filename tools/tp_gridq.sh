#!/usr/bin/env bash
# 调规则用：只会一套的穷举，每种处境只取分法①（快）。 tools/tp_gridq.sh <输出目录>
GODOT="${GODOT:-F:/Tools/Godot/Godot_v4.8-stable_win64/Godot_v4.8-stable_win64_console.exe}"
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
D="$1"; mkdir -p "$D"; rm -f "$D"/q_*.json
for i in $(seq 0 23); do "$GODOT" --headless --no-header --path "$ROOT" -s res://tools/tp_grid.gd -- "$D/q_$i.json" $i 24 quick > /dev/null 2>&1 & done; wait
"$GODOT" --headless --no-header --path "$ROOT" -s res://tools/tp_grid_merge.gd -- "$D/q.json" "$D"/q_*.json 2>&1 | grep -v "^$"
