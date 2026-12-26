# 契约

2026-12-26 定死。多条线同时开工，全靠这几份对得上。**只许加，不许改。** 要改先找主策划（统筹对话），由他改完通知各线。

| 契约 | 在哪 |
|---|---|
| 一、物品数据 | `1-items.md`，数据在 `data/items/<族>.json` |
| 二、零件编号表 | `data/parts/*.json`（触发、条件、目标、动作），加新零件的办法见 `1-items.md` 第 4 节 |
| 三、战斗：输入、结果、日志 | `docs/design/02-combat.md` 第 18、19 节，加 `3-battle.md` |
| 四、一局的状态、画面数据、动作、存档 | `4-run.md`，画面数据样例在 `tests/fixtures/views/` |
| 五、美术和声音文件 | `5-assets.md` |

规则、数值、剧情的依据是 `docs/design/`，先读 `01-overview.md`。

## 谁能动哪里

一条线一个 worktree、一条分支，**只许写自己那几行的目录**。要别人改东西，写进完成报告的「交接」，或者用 `ask` 问统筹。

| 线 | 可以写 |
|---|---|
| 规则引擎 | `src/rules/`、`tests/rules/`、`src/cli/rules_*.gd`、`tools/proto/heavy/`（补新零件时两份一起补）、`data/parts/*.json`（收新零件） |
| 功能系统 | `src/systems/`、`tests/systems/`、`data/systems/`、`docs/design/03-*.md` |
| 物品一、二、三 | `data/items/` 里分给自己的族、`data/items/bridge-<线>.json`、`data/parts/req-<线>.json`、`docs/design/items/` 里自己的族 |
| 一局的骨架 | `src/run/`、`src/cli/play_*.gd`、`tests/run/`、`data/run/`、`docs/design/05-*.md`、`tests/fixtures/views/` |
| 剧情 | `data/story/`、`docs/design/06-*.md`、`tools/story/` |
| 模拟台 | `tools/sim/`、`data/tune.json`、`data/foes/`、`docs/reports/` |
| 战斗界面 | `src/view/battle/`、`src/view/common/`、`tests/view/battle/`、`assets/art/blocks/`、`assets/art/fx/` |
| 其余界面 | `src/view/screens/`、`tests/view/screens/`、`assets/art/ui/` |
| 居民和场景 | `assets/art/characters/`、`assets/art/scenes/`、`assets/art/planks/`、`art/src/world/` |
| 物品图 | `assets/art/items/`、`art/src/items/` |
| 声音 | `assets/audio/`、`src/audio/`、`tools/audio/`、`docs/design/09-*.md` |
| 上线外壳 | `src/shell/`、`tools/export/`、`tools/capture/`、`export_presets.cfg`、`LICENSES/`、`tests/shell/` |
| 统筹 | 其余一切：`project.godot`、`docs/contracts/`、`data/rules.json`、`data/prices.json`、总纲 |

## 共同的规矩

- 引擎 Godot 4.8：`F:/Tools/Godot/Godot_v4.8-stable_win64/`（`_console.exe` 用来跑 headless）。GDScript 全带类型。
- `src/rules`、`src/systems`、`src/run` 不许引用节点、场景、输入、`Time`、全局随机。全整数，全确定。
- 数据进来先校验，错了当场报清楚是哪个文件哪一条，不许吞掉。
- 文件不超过 800 行，函数不超过 50 行。每条线自带测试，headless 能跑，一条命令出结果。
- **不许在用户桌面上弹窗口，不模拟鼠标键盘。** 逻辑用 `--headless`；要看画面用 `tools/capture/isolated_desktop.py` 那种独立 Windows 桌面的办法。
- 单条命令控制在一分钟左右，长活拆开并行。每条线模拟最多占 6 个进程（模拟台 12 个）。
- 只提交自己的目录，勤提交，推自己的分支；不碰 `main` 和 `feat/v2`，不强推。提交身份用仓库设置。
- 不看 `main` 和旧历史。公司（Partopia、GameWright）的代码、文档、素材不得进来。
- 下载的字体、音源、库必须许可明确，写进 `LICENSES/` 或在报告里交代。
- 完成报告写四样：做成了什么（附命令和结果）、没做或没验证的、要别的线配合的、建议改契约的。
