# 零件表

`actions.json` 动作、`triggers.json` 触发、`conditions.json` 条件、`targets.json` 目标、落点、按什么算。
每条的 `cn` 是正式说法，`card` 是卡片短说法（见 `actions.json` 开头的 `_说明`）。规则写在 `docs/design/02-combat.md` 第 12、19 节。
两份实现：GDScript `src/rules/`，Python `tools/proto/heavy/`。收新零件的规矩：两份一起补、补规则题（`tests/rules/quiz_parts.json`）、随机核对覆盖到每个零件（`py -3 -m heavy.crosscheck` 会报每个零件出场几场）、零差错。

## 收编记录

### 物品一（2026-12-26 收，12 个）

| 原编号 | 收成 | 说明 |
|---|---|---|
| tower | 落点 `seg: tower` | |
| ends | 落点 `seg: ends` | |
| per_flips | `per: flips` | |
| per_rings | `per: rings` | 和物品三的 `rings` 同一个，合并 |
| per_tower | `per: tower` | |
| roll_out | 动作 `roll_out` | |
| roll_clock | 动作 `roll_clock` | |
| stack_on | 动作 `stack_on` | 只改没写落点的落块；「再落一遍」照原来的开口落 |
| mortar | 动作 `mortar` | |
| goo_actor | 物品目标 `actor`（糊、盖、敞都认） | 原来只给糊用，盖、敞一起认得，别的动作挑不到 |
| goo_keep | 糊、盖、敞的写法 `keep: 1`（只对糊有意义） | |
| front_stuck | 条件 `front_stuck` | |
| tall | 条件 `tall` | 比的是当天离水值，不随水面变 |

### 物品二（2026-12-26 收，13 个）

| 原编号 | 收成 | 说明 |
|---|---|---|
| fish | 动作 `fish` | 单价 90 |
| trait | 动作 `trait` | 其中 no_leak、backflow 和功能系统的同名开关是同一回事，引擎里是同一个标记 |
| gas_drift | 动作 `gas_drift` | 单价 35 |
| hurry | 动作 `hurry` | 和物品三的 hurry 同义，合并；不是接满就响的写「催不动」 |
| deepen | 动作 `deepen` | **加了上限**：数满最多加到 5 声（细则「凡是加数都要有上限」），超了写「到头：加到头」 |
| prop | 动作 `prop` | |
| seat | 动作 `seat` | 和物品三的 seat 同义，合并；「再落一遍」也认借座 |
| pin | 动作 `pin` | 按住也拦换形（说明里写了，原 Python 没拦）；没按住时记 −1，第 0 拍不会被当成按着 |
| fall_as | 动作 `fall_as` | 单价按方 |
| weaken | 动作 `weaken` | |
| dump_own | 触发 `dump_own` | 和物品三的同义，合并；事件带落在哪一堆 |
| front_light | 条件 `front_light` | |
| counting_me | 条件 `counting_me` | |

照做、抖、催互相引出来时一律不做（「到头：套娃」），是物品三提的限制，三样一起管。

### 物品三（2026-12-26 收，17 个）

| 原编号 | 收成 | 说明 |
|---|---|---|
| stash_side | 触发 `stash_side` | |
| in_ring | 触发 `in_ring` | 原 experiments/ext.py 那份借用，收成正式的 |
| dump_own | 触发 `dump_own` | 并进物品二的同名 |
| break_me / break_opp | 触发 `break_me` `break_opp` | 没人听就不开链，免得改了别的对局的链号 |
| belly_item | 条件 `belly_item` | |
| carry | 动作 `carry` | 单价 70 |
| hand | 动作 `hand` | 单价 40 |
| puff | 动作 `puff` | seg 也认 here |
| lend | 动作 `lend` | 单价 80 |
| shake | 动作 `shake` | 力道上限跟第 17 节的套娃力道走 |
| hurry | 并进物品二的 `hurry` | |
| seat | 并进物品二的 `seat` | |
| rush_opp | `rush` 的写法 `side: opp` | |
| gaps | `per: gaps` | |
| rings | 并进物品一的 `per: rings` | |
| inners | `per: inners` | |
| 「套娃」限制 | 照做、抖、催三样一起管 | |

物品二后补：条件 `counting_opp`；`deepen` 的写法 `side: opp`。

### 功能系统（2026-12-26 收，17 个）

全部是阵容里物品身上的开关，名字照原编号，规则见细则第 19 节的表：`dry` `owe`（含 `owe_until`）`leak_in` `quiet` `mute` `aloof` `bridge` `backflow` `free_call` `pass_water` `no_leak` `guard_seg` `guard` `fixed_weight` `shape_heavy` `fade`；新落点 `seg: inward`；新触发 `seg_fall`。

| 原编号 | 说明 |
|---|---|
| backflow、no_leak | 和物品二 `trait` 的同名性子是同一个标记 |
| pass_water | 漏法和 no_leak 一样从它接着走的那一步不漏，另外一滴不装 |
| guard | 被护着的敲不动时写「没成：护着」（细则「拦住了要出声」）；护着的数按堆记，挪走以后按堆里剩的封顶 |
| guard_seg | 拦「对面动手送来的」和「滚过垫子来的」，对面动手的写「没成：占座」，滚的写「挡」 |
| owe | 只管接满时自己的主效果（照做、套着、催出来的不算） |
| seg_fall | 落块事件带上实际落到的几段（劈两半、带小的都算） |

套的力道（第 17 节）同时改了：封顶 150（`rules.json` 的 `nested_max`），带「容」的按 `nested_room_pct` 75 算，内件档次高过宿主按宿主的档次。

### 功能系统第二轮（收 6 个）

开关 `split_out` `owe_bonus` `inner_pct` `quest`，板材开关 `empty_belly_pct`（包袱皮），条件 `water_full` `front_empty`。`goo_any` `unlid_own` 和 `opp_heavier` 改义第二轮已收。规则题 106。

### 物品一第二轮

动作 `glue_fall`：和 fall 一样落块，分量先算 n + k10 × m ÷ 10（m 是对面此刻口上糊着或盖着的件数），按形状单价计价。卡面写「落软 N，对面每堵一件 +K」，K 按倍率折好。

### 第三轮

- `out_empty` 改口径：摆在架子最外一格也算外侧没人。说法改成「外侧没人时」。小灶★（唯一用它的）重量：第 3、5、7 天各 40 架换白板，边际从 −1.0 个点变成 +0.6 个点，在 ±8 里，不重新定价。
- 物品数据里直接写 `dry`、`fade`：编译时读进来，阵容里的写法盖过；预算乘 flaws.json 里 `strip.op` 为 `eng_off` 那条的 k ÷ 100（dry 115、fade 125）。
