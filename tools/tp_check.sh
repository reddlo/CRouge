#!/usr/bin/env bash
# 文字版原型的日常检查（约一分钟），互不依赖的同时跑，全程 headless，不开窗口。
#   tools/tp_check.sh [每个设定取样局数，默认 40]
# 同时跑：规则与流程测试、旧原型测试；
#   取样：48 种组合（8 处境 × 6 分法）各取 2 种线索安排，随机走 N 局，查台词残留、提前泄露、推断节奏、台词覆盖；
#   无记忆、带满记忆两种，各分 12 段；
#   找少见台词：从每种处境最好的一套出发，换着走驿站、旧事、认路、说错再改口，共 12000 局（tp_reach.gd）；
#   自动玩家：48 种组合各一局（会应变、只会一套、推断错、乱选、照抄上一局），每个组合一段；
#   带满记忆的自动玩家在 tools/tp_big.sh 里跑（会应变不提旧事，记忆改不了它的走法）。
# 更大的取样另有 tools/tp_big.sh。
GODOT="${GODOT:-F:/Tools/Godot/Godot_v4.8-stable_win64/Godot_v4.8-stable_win64_console.exe}"
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
N="${1:-40}"
OUT="$ROOT/.godot/tp_check"
mkdir -p "$OUT"
rm -f "$OUT"/*.json
run() { "$GODOT" --headless --no-header --path "$ROOT" "$@"; }
start=$(date +%s)
run -s res://tests/tp/run_tp_tests.gd > "$OUT/tp_tests.txt" 2>&1 & p1=$!
run -s res://tests/run_tests.gd > "$OUT/old_tests.txt" 2>&1 & p2=$!
pids=()
for m in none memory; do
  for i in $(seq 0 11); do
    lo=$((i * 8)); hi=$((lo + 8))
    run -s res://tools/tp_explore.gd -- "$OUT/s_${m}_$i.json" $lo $hi $m $N > /dev/null 2>&1 & pids+=($!)
  done
done
for i in $(seq 0 47); do
  run -s res://tools/tp_bots.gd -- "$OUT/b_none_$i.json" $i $((i + 1)) 1 > /dev/null 2>&1 & pids+=($!)
done
for i in $(seq 0 7); do
  run -s res://tools/tp_reach.gd -- 1500 "$OUT/r_$i.json" $i > /dev/null 2>&1 & pids+=($!)
done
wait $p1; t1=$?; wait $p2; t2=$?
for p in "${pids[@]}"; do wait $p; done
echo "== 规则与流程测试 =="; tail -1 "$OUT/tp_tests.txt"; grep FAIL "$OUT/tp_tests.txt"
echo "== 旧原型测试 =="; tail -1 "$OUT/old_tests.txt"
echo "== 取样（96 个设定 × 有无记忆，每个 $N 局）+ 每个组合自动玩家走的局 =="
run -s res://tools/tp_merge.gd -- "$OUT"/s_*.json "$OUT"/b_*.json "$OUT"/r_*.json; t3=$?
echo "== 自动玩家对照（48 种组合各一局，无记忆） =="
run -s res://tools/tp_bots_print.gd -- "$OUT"/b_none_*.json
echo "用时 $(( $(date +%s) - start )) 秒"
[ $t1 -eq 0 ] && [ $t2 -eq 0 ] && [ $t3 -eq 0 ]
