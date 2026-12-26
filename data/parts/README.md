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
