#!/usr/bin/env bash
# 文字版原型的大取样（十来分钟），不在日常检查里跑。全程 headless。
#   tools/tp_big.sh [每组合局数，默认 5]
# 1. 自动玩家：48 种组合 × 每组合若干局（线索安排随种子变），无记忆、带满记忆各一遍；
# 2. 取样：全部 672 个设定各随机走 40 局；
# 3. 「只会一套」穷举：51520 套打法 × 48 种组合，选出最好的一套，写进 tools/tp_fixed_best.json，
#    并印出每种处境最好的一套和交叉表（结果在 .godot/tp_big/grid.json）。
GODOT="${GODOT:-F:/Tools/Godot/Godot_v4.8-stable_win64/Godot_v4.8-stable_win64_console.exe}"
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
R="${1:-5}"
OUT="$ROOT/.godot/tp_big"
mkdir -p "$OUT"
rm -f "$OUT"/*.json
run() { "$GODOT" --headless --no-header --path "$ROOT" "$@"; }
start=$(date +%s)
for i in $(seq 0 23); do
  run -s res://tools/tp_grid.gd -- "$OUT/g_$i.json" $i 24 > /dev/null 2>&1 &
done
wait
run -s res://tools/tp_grid_merge.gd -- "$OUT/grid.json" "$OUT"/g_*.json
"$GODOT" --headless --no-header --path "$ROOT" -s res://tools/tp_grid_best.gd -- "$OUT/grid.json" > /dev/null 2>&1
pids=()
for m in none memory; do
  for i in $(seq 0 23); do
    lo=$((i * 2))
    run -s res://tools/tp_bots.gd -- "$OUT/b_${m}_$i.json" $lo $((lo + 2)) $R $m > /dev/null 2>&1 & pids+=($!)
  done
done
for p in "${pids[@]}"; do wait $p; done
pids=()
for i in $(seq 0 23); do
  lo=$((i * 28)); hi=$((lo + 28))
  TP_PROFILES=all run -s res://tools/tp_explore.gd -- "$OUT/s_$i.json" $lo $hi none 40 > /dev/null 2>&1 & pids+=($!)
done
for p in "${pids[@]}"; do wait $p; done
echo "== 自动玩家（无记忆） =="; run -s res://tools/tp_bots_print.gd -- "$OUT"/b_none_*.json
echo "== 自动玩家（带满记忆） =="; run -s res://tools/tp_bots_print.gd -- "$OUT"/b_memory_*.json
echo "== 取样（672 个设定，每个 40 局） =="; run -s res://tools/tp_merge.gd -- "$OUT"/s_*.json "$OUT"/b_none_*.json
echo "用时 $(( $(date +%s) - start )) 秒"
