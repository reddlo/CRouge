# 画面数据样例

每种 `phase` 至少一份，`<phase>.json` 是普通的那份，`<phase>-<说明>.json` 是变体（最长文字、最挤的架子、带回话、往局对手等）。字段按 `docs/contracts/4-run.md` 第 2 节。

现在这批由 `tests/run/make_view_fixtures.py` 生成：名字、格数、标签、句子取自真实 69 件，**数字是示意的**。`RunFlow.view` 写好以后，改由文字版入口跑真局导出，字段只加不删。

契约之外加的字段（只加不改）：卡片 `tier_name`；`top` 不变；`map.options[].loot/money`（小板先摆战利品）；`event.title`；`pick.kind`、`options[].ok/why`；`rack.foe.planks`、`rack.planks`；`battle.kind/foe_name`；`result.reason/ticks/kind/turns/high`、`shares[].idle/idlest`；`end.pick[]` 是 `{i,uid,name}`；`handle.ranks[]`。
