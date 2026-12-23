# CRouge

CRPG × Roguelike 小品，基于 Godot 4（2D，PC）。

当前默认启动的是 **「篝火约定」原型**：每晚在篝火边说服一名同伴，他亲口答应的那句话，就是明天战斗的规则。
设计文档见 `docs/design/campfire-pact.md`。当前是 v0.2（文档第 11 节）：三名固定同伴、两夜篝火、三场战斗，占位美术。

早先的**回合制网格战斗原型**仍完整保留（代码、场景、测试都没动），打开方法见下文「旧原型：网格战斗」。

## 篝火约定原型

### 怎么启动

- **双击** 仓库根目录的 `start_campfire.bat`。它调用 `F:\Tools\Godot\Godot_v4.8-stable_win64\Godot_v4.8-stable_win64.exe`；找不到时会提示怎么改路径。
- 命令行（仓库根目录）：`godot --path .`

整局只用鼠标：点对白下方的选项按钮。战斗中只有「暂停」和「1/2/4 倍速」。

### 一局的流程

驿站事件 → 泥沟 → 余波 → 告示 → 第一夜篝火（六种可谈的人或一对人，含拒绝、改口、说定）→ 清晨（买不买药）→ 石坡 → 余波 → 告示 → 第二夜篝火（只能立一句、撤一句或换一句）→ 清晨 → 渡口 → 余波 → 结尾清单。
重开时可以从第一天开始，也可以跳过第一天（只重选面包那一句，泥沟照规则重打）。
五个铜子只够一样：金疮药 4 个一贴，面包账 2 个。打输了不会卡住：一场里倒下两人就撤下来，流程继续；同一局第二次倒下的同伴永久离队。
右侧栏一直显示公开信息：同伴的职能与底线、已立下的约定卡、钱、账与欠命。

### 约定怎么执行

- 约定是数据（`data/campfire/pacts.json`）：谁、什么时候、对谁、做什么、几次、附言、原话。
- 战斗由一套通用规则执行（`scripts/pact/pact_battle.gd`），固定步长 0.1 秒、无随机：同样的选择必得同样的结果。不为任何一条路写死战斗结果。
- 约定触发时画面放慢，并在字幕里显示当晚的原话；战后清单与余波对白都从战斗里真实发生的事件生成。
- 所有对白在 `data/campfire/story.json`，同伴底线文字在 `party.json`，数值在 `party.json` 与 `battles.json`。可以直接改字，重开即可看到。
- 不开画面看三条路的结果：`godot --headless --path . -s res://tools/sim_paths.gd`

## 测试（一律 headless，不开窗口、不抢焦点）

规则测试（旧网格原型 37 个 + 篝火约定与文字入口 55 个）：

```sh
godot --headless --path . -s res://tests/run_tests.gd
```

全路径遍历（约 1 分钟）：走遍所有可达的选择组合，逐个画面检查空选项、模板残留、离队的人还说话、刚倒下的人在余波里说话、钱数与告示是否如实，并输出各条路的结果对照表：

```sh
godot --headless --path . -s res://tools/explore_all.gd -- 输出.md
```

画面层的流程测试：在进程内把界面挂进一个 1280×720 的子视口，按节点名注入鼠标点击，走完整局，每个画面检查文字是否撑出版面：

```sh
godot --headless --path . -s res://tools/ui_test.gd -- out path:vani
```

可用步骤：`path:<none|pay|vani|grudge|vani_monk>`、`click:<节点名>`（选项按钮叫 Option1、Option2……，倍速叫 Speed1/2/4，暂停叫 Pause）、`battle`、`state`、`wait:<帧数>`。
它拒绝在非 headless 下运行。headless 没有真实渲染，所以不能截图。

**不要用会弹窗口的方式测试。** 曾试过让测试窗口「不可聚焦并放到屏幕外」，用前台窗口记录实测，游戏窗口仍两次成为前台，已放弃。
试玩用的 agent 请只用上面的 headless 命令，以及下文的文字入口。

## 文字版入口（给试玩 agent 用）

和画面版共用同一套规则、流程与对白数据（`scripts/pact/game_flow.gd`），只是把画面渲染成文字。
每条命令执行完就退出，进度存在存档文件里；可以同时开多局，各用各的存档，互不影响。全程 headless，不开窗口。

Git Bash：

```sh
tools/play_text.sh new    my_run.json 42    # 新开一局（种子可省；存档已存在时拒绝）
tools/play_text.sh look   my_run.json       # 重看当前画面
tools/play_text.sh choose my_run.json 2     # 提交选项编号（从 1 开始），输出下一段
tools/play_text.sh export my_run.json run.md  # 导出整局记录：看到的内容、可选项、所做选择
```

PowerShell（参数相同）：

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File tools/play_text.ps1 new my_run.json 42
```

- 输出是 UTF-8 中文，不含引擎启动信息（引擎以 `--quiet` 运行，结果先写临时文件再原样打印）。
- 只输出玩家在画面上此刻能看到的内容：对白、告示、同伴公开的底线、约定卡、战斗中看得见的事件与约定原话、战后清单。战斗记录不含具体伤害与生命数值。
- 无效输入会给出提示，退出码为 1，进度不变。
- 原型里没有随机：种子只记在存档里，不影响结果；固定选择必得同样结果，并与画面版一致。
- 存档里只有种子和选项编号，不含剧情或数值；**试玩时请不要打开或修改存档**，用 `look` 看当前画面。
- Godot 路径默认 `F:/Tools/Godot/Godot_v4.8-stable_win64/Godot_v4.8-stable_win64_console.exe`，可用环境变量 `GODOT` 覆盖。

## 文字版原型：靠观察推断谁背哪一段（feat/text-prototype）

只验证一件事：**靠观察推断谁背着哪一段，好不好玩。**

- 三名同伴：瓦妮、修士、小柯。
- 八种处境（combat.md 第 8 节 A 到 H）：谁带伤、钱多少、石坡和渡口的敌情、口信由谁带来，都随处境变。敌情和几条规则为了「换处境就得换打法」调过，跟 combat.md 不同的地方见第四轮报告。
- 六种分法（瓦妮、修士、小柯各背债、留、别中的一段，互不相同），由种子决定。
- 原型里的试验规则：碰到契机时背的人只有一点反应，并不想通；你听到的那件事要自己说给对的人听。说对了他想通，说错了他照自己的误会听进去。详见 `scripts/tp/tp_clues.gd` 开头。
- 从驿站走到结尾，一整局。

设计依据是 `docs/design/` 下的 world、combat、characters、campfire-web。

### 给主人玩

双击仓库根目录的 `start_text_prototype.bat`，就在那个终端窗口里玩，不开游戏窗口。一次只出一段，回车往下；要选的时候输入编号。

随时可以输入：

| 键 | 作用 |
|---|---|
| `j` | 翻看已经见过的事和说过的原话 |
| `s` | 存档退出 |
| `r` | 同一个种子从头重开 |
| `n` | 换种子重开 |
| `k` | 略过这一段，直接到下一个要选的地方；略过的段落里人物的动作和神情照样印出来（全文记录里都有） |
| `h` | 看说明 |

跨局记忆还记着读过的场面：再遇到时自动换成一到三行的短写法（第三回起有的更短），第一次读一律是全文；口信、表现、谁挨了打、听岔和想通的反应、这一局才有的话照样全文。带着记忆往后玩，三名同伴、疤脸、老板娘、阿满会有以前听不到的话（`scripts/tp/tp_echo.gd`，一个场面一局最多一句）；驿站和泥沟各有三种走法，随种子换。

存档和跨局记忆在 `saves/`（不进 git）。开局菜单里可以清空记忆，也可以看「见过的结尾」（只列见过的）。旧版本留下的存档读不了，会给出提示，不影响记忆。菜单编号固定：这一屏没有的项不显示，其余项不移位。测试时可设环境变量 `TP_SAVES` 指到别的文件夹，免得碰到 `saves/` 里的存档。

### 给 agent 试玩

一次一条命令，进度存在存档文件里，可以同时开多局。全程 headless。

```sh
tools/tp.sh new     run.json [种子] [--memory 记忆.json]   # 记忆默认是存档同目录的 tp_memory.json
tools/tp.sh look    run.json
tools/tp.sh choose  run.json 2
tools/tp.sh skip    run.json            # 一路按继续，到下一个要选的地方
tools/tp.sh journal run.json                # 翻看记录
tools/tp.sh export  run.json run.md
tools/tp.sh forget  [--memory 记忆.json]      # 清空跨局记忆
```

- PowerShell 用 `tools/tp.ps1`，参数相同。
- 存档里只有打乱过的种子、开局时的记忆快照和选项编号，没有分法和剧情。
- 输出里不出现种子和分法，到结尾清单才揭晓。

### 改字

- 对白全在 `data/tp/lines.json`。
- 处境、分法、约定零件在 `data/tp/scenario.json`。
- 改完重开一局即可看到。

规则在 `scripts/tp/tp_rules.gd`，流程在 `scripts/tp/tp_game.gd`、`tp_talk.gd`、`tp_fight.gd`。以后接画面只换显示层。

### 给 agent 试玩的干净副本

```sh
tools/tp_export.sh <仓库外的空文件夹>
```

只导出运行所需的文件：不含 .git、设计文档、测试、报告和检查工具；对白和规则数据打乱成 `.pack`，脚本去掉注释。副本里用 `tools/tp.sh`，或双击 `start_text_prototype.bat`。

### 检查（headless）

```sh
tools/tp_check.sh     # 日常，约四十秒
tools/tp_big.sh       # 大取样，十几分钟
```

日常检查同时跑：规则与流程测试、旧原型测试；48 种组合（8 处境 × 6 分法）各取两种线索安排、有无记忆，随机走查台词残留、提前泄露、推断节奏；从每种处境最好的一套打法出发换着走，找少见的台词；自动玩家对照（会应变、只会一套、推断错、乱选、照抄上一局，`tools/tp_bots.gd`、`tools/tp_strat.gd`）。

大取样另跑：「只会一套」在 51520 套打法 × 48 种组合上的穷举（结果写进 `tools/tp_fixed_best.json`）、每组合多局的自动玩家（含带满记忆）、全部 672 个设定的取样。重复度曲线用 `tools/tp_repeat.gd`。

## 旧原型：网格战斗

用命令行指定场景打开：`godot --path . res://scenes/battle.tscn`（或在编辑器里打开 `scenes/battle.tscn` 后按 F6 运行当前场景）。
它的玩法说明如下。

- 每局 60~90 分钟，最多 3 名同伴
- 回合制网格战斗，角色永久死亡
- 战斗可全队手控，或只控主角、同伴交给 AI

旧原型当时的阶段：**最小战斗原型**。画面全部是纯色方块和文字占位，名字和数值都是临时的；
剧情、存档、地图生成、美术、世界观都还没做。

## 环境

- Godot **4.8 标准版**（非 .NET），项目使用 GDScript 和 Compatibility 渲染器。
- 本机便携版路径：`F:\Tools\Godot\Godot_v4.8-stable_win64\`
  - `Godot_v4.8-stable_win64.exe`：编辑器 / 游戏
  - `Godot_v4.8-stable_win64_console.exe`：带控制台输出，命令行跑测试用这个

下文命令里的 `godot` 指上面的 exe，可以写完整路径，或自己设个别名。

## 怎么打开 / 运行

- **编辑器**：启动 Godot → 项目管理器里「导入」→ 选仓库根目录的 `project.godot`。首次打开会生成 `.godot/` 缓存（已在 `.gitignore` 里）。按 F5 运行的是默认场景（篝火约定）；旧原型请打开 `scenes/battle.tscn` 按 F6。
- **命令行直接玩旧原型**（仓库根目录）：

  ```sh
  godot --path . res://scenes/battle.tscn
  ```

## 怎么玩

| 操作 | 说明 |
| --- | --- |
| 鼠标左键点蓝色格子 | 当前单位移动到该格（每回合一次） |
| 鼠标左键点红框敌人 | 攻击（每回合一次，移动前后都可以） |
| `Space` / `Enter` 或「结束回合」 | 结束当前单位的回合（移动和攻击都用完会自动结束） |
| `Tab` 或「切换控制模式」 | 在「全队手控」和「只控主角（其余同伴由 AI 控制；主角阵亡后改控接任者）」之间切换，战斗中随时可切 |
| `R` 或「重新开始」 | 重开本场战斗（保留当前控制模式） |

规则要点：

- 行动顺序按「先攻」从高到低，每轮所有存活单位各行动一次。
- 移动用 BFS 寻路，只走上下左右，不能穿过障碍和其他单位；攻击距离按曼哈顿距离算。
- 生命值归零即阵亡，阵亡单位不再占格、不再行动（永久死亡）。
- 敌人全灭为胜利（主角阵亡后由同伴打赢也算）；我方全灭为失败。
- **主角阵亡规则**（`scripts/combat/combat_config.gd` 里的 `LEADER_DEATH_RULE` 一行，两种都保留）：
  - 默认 `CONTINUE_WITH_COMPANIONS`：主角阵亡后同伴接着打，全队阵亡才判负。
    玩家的「主控」角色由下一名存活同伴接任，按队伍编成顺序（`battle_factory.gd` 里的单位顺序）选人；接任者再阵亡就继续往下顺延。
    - 全队手控模式：照常操作所有剩余同伴。
    - 只控主角模式：玩家改为操作接任者，其余同伴仍由 AI 控制。
    - 画面上接任者改用主角的蓝色方块，名单里标「[主控]」，状态栏显示「主角已阵亡，由 X 接任主控」，日志记一条「X 接任主控（接替 主角）」。
  - 备用 `END_RUN`：主角一死立即判负，不发生接任。
- 重新开始后主控恢复为原主角，同伴回到原来的控制方式。
- 敌人和 AI 同伴共用一套简单 AI：能打就打血最少的；打不到就找一个走得到、能出手的格子；还不行就沿真实路径向最近的敌人靠近。完全确定性，无随机。

## 运行测试

战斗规则与画面分离，规则部分无界面即可测试。在仓库根目录：

```sh
godot --headless --path . -s res://tests/run_tests.gd
```

全部通过时退出码为 0，否则为 1。测试过程中出现的脚本运行时错误也会让对应测试判为失败。
测试只用 `preload` 引用脚本，不依赖 `.godot/` 导入缓存，新克隆的仓库可以直接运行。
如需检查整个项目能否正常导入：`godot --headless --path . --import`。

开发辅助：`godot --path . -s res://tools/screenshot.gd -- <输出.png 绝对路径> [等待帧数]` 会启动主场景并截图（需要窗口，不能 headless）。**它会弹出窗口、抢焦点，不要在主人的电脑上用。**

## 目录结构

```
project.godot              项目设置（主场景、窗口尺寸、渲染器）
start_campfire.bat         双击启动篝火约定原型
scenes/
  campfire_main.tscn       默认场景：篝火约定原型（挂 scripts/pact_view/game_root.gd）
  battle.tscn              旧原型场景：一个挂了 battle_view.gd 的 Node2D
data/campfire/             篝火约定的数据：同伴与底线、战斗、约定、全部对白（JSON，可直接改字）
scripts/
  pact/                    篝火约定规则层（只继承 RefCounted，可无界面测试）
    pact_rules.gd          通用规则常量：步长、冷却、链深、阈值、零件名
    pact.gd / pact_unit.gd 约定与单位数据
    pact_battle.gd         一场自动战斗：触发、执行顺序、链深、冷却、没赶上
    bottom_lines.gd        同伴底线的判定
    battle_report.gd       从真实事件生成战后清单与战斗记录
    game_data.gd           读取并检查 data/campfire/
    game_flow.gd           一局流程与状态，画面版与文字版共用
    text_play.gd           文字版：分步命令、存档、渲染、导出
    flow_checks.gd         全路径遍历与逐画面检查
  pact_view/               篝火约定画面层（只读 GameFlow）
  combat/                  战斗规则层：只继承 RefCounted，不依赖任何节点，可无界面测试
    combat_config.gd       可调配置：主角阵亡规则、控制模式、同伴上限
    unit.gd                单位数据（生命、攻击、移动力、射程、先攻、位置）
    battle_grid.gd         网格、障碍、可达范围、距离场
    combat_state.gd        一场战斗的状态与规则：回合顺序、移动、攻击、死亡、胜负、控制模式
    combat_ai.gd           敌人 / AI 同伴的决策
    battle_factory.gd      原型用的默认关卡（4 名我方对 4 名敌人）
  view/                    画面层：只读 CombatState、把输入转成方法调用
    battle_view.gd         棋盘绘制、鼠标键盘输入、驱动 AI 回合
    battle_hud.gd          右侧信息面板与按钮
tests/
  run_tests.gd             headless 测试运行器（继承 SceneTree）
  test_case.gd             极简断言基类
  fixtures.gd              构造小型测试战斗的工具
  test_*.gd                各模块测试
tools/
  screenshot.gd            旧原型的开发辅助截图脚本（会弹窗口）
  sim_paths.gd             headless 打印各条路的战果
  ui_test.gd               headless 画面流程与版面检查入口
  explore_all.gd           headless 全路径遍历
  play_text.gd / .sh / .ps1  文字版入口（给试玩 agent 用）
```

## 对照 Unity 概念

| Godot | 大致对应 Unity | 说明 |
| --- | --- | --- |
| Node | GameObject + 一个 Component | Godot 每个节点只有一种类型，靠父子组合而不是挂多个组件 |
| Scene（`.tscn`） | Prefab / Scene | Godot 里场景就是可复用的节点树，场景可以嵌套实例化 |
| `extends Node2D` 的脚本 | MonoBehaviour | 挂在节点上，有生命周期回调 |
| `extends RefCounted` 的脚本 | 普通 C# 类（非 MonoBehaviour） | 本项目的规则层全是这种，引用计数自动释放 |
| `_ready()` / `_process(delta)` | `Start()` / `Update()` | |
| `_unhandled_input(event)` | Input System 的事件回调 | 先由 UI 处理，没被吃掉的输入才到这里 |
| `_draw()` + `queue_redraw()` | `OnGUI` / GL 立即模式绘制 | 本原型用它画方块，不用任何美术资源 |
| signal | C# event / UnityEvent | `changed.emit()` 通知，`changed.connect(func)` 订阅 |
| `preload("res://...")` | 直接引用脚本类 / `Resources.Load` | `res://` 相当于 `Assets/` 根目录 |
| `project.godot` | ProjectSettings | 文本格式，可以直接 diff |
| `.godot/` | `Library/` | 导入缓存，不进版本库 |
| `*.gd.uid` | `.meta` 文件里的 GUID | Godot 4.4+ 为脚本生成的稳定 ID，需要提交 |
| `--headless -s script.gd` | `-batchmode -executeMethod` | 无界面跑脚本，本项目用它跑测试 |
