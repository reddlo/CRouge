# 画面数据样例

每种 `phase` 至少一份，`<phase>.json` 是普通的那份，`<phase>-<说明>.json` 是变体（最长文字、最挤的架子、带回话、往局对手等）。字段按 `docs/contracts/4-run.md` 第 2 节。

两批：

- **真局导出**（`<phase>.json`、`event-reply.json`、`end-high.json`、`end-swallowed.json`）：`tests/run/export_views.gd` 跑自动玩家导出的，是 `RunFlow.view` 的原样输出，以它为准。重新导出：`godot --headless --path . -s tests/run/export_views.gd`。
- **手写压力样例**（重算：`godot --headless --path . -s tests/run/refresh_hand_fixtures.gd`，卡片名字、说法、★句照现在的引擎，格号、肚里、配件这些手写的不动；`make_view_fixtures.py` 是最早的生成脚本，句子是旧写法，别再用它整批重写）（`*-long`、`*-full`、`*-three`、`shop-dao`、`rack-past`、`result-win`、`result-rain`、`night-*`）：`tests/run/make_view_fixtures.py` 生成，名字句子取自真实 69 件，数字示意，专门放最长的字、最挤的架子、往局对手、倒倒的零件摊这些真局不一定碰得到的情况。

契约之外加的字段（只加不改）：卡片 `tier_name`；`top` 不变；`map.options[].loot/money`（小板先摆战利品）；`event.title`；`pick.kind`、`options[].ok/why`；`rack.foe.planks`、`rack.planks`；`battle.kind/foe_name`；`result.reason/ticks/kind/turns/high`、`shares[].idle/idlest`；`end.pick[]` 是 `{i,uid,name}`；`handle.ranks[]`。
