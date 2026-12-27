# 还剩的旧刀刻画风清单（12-27 清点）

物品 324 件、居民二十位 71 张、场景 12 张派工单都已换新或在画，下面是除此以外还在用旧刀刻画风、或由程序画但风格还是旧的。「多久碰到一次」按一局（八晚）估。

| 东西 | 文件 | 在哪个画面 | 张数 | 多久碰到一次 | 派工单 |
|---|---|---|---|---|---|
| 主角提手 | `assets/art/characters/tishou/*.png`（aloft、carry、ding、dou、gou、idle、jia、last、plain、tao），回退 `art/style/characters/handle-*.png` | 标题、结局五张、事件（提手开口说话时）、暂停页、选提手（handle 页六种弯法） | 10 | 每局开头、每次暂停、结局；事件里偶尔 | extra01 |
| 路边战斗的野物 | 没有自己的图：野地页画的是它的招牌物品（`wild.gd` 的 `standing(op.who…)` 退回物品图） | 野地选战、野地战斗的对手名牌 | 41 种（`data/foes/wild.json`） | 每天一两次 | extra02a、extra02b |
| 远处的跷跷板和封口坛 | 程序画：`press.gd` 的 `far_board`；场景旧图里也各画了一架 | 路口、事件、标题、结局 | 程序 1 处 + 场景内 | 每一步 | extra03（场景新图里画；程序那处改成贴图） |
| 天兜布边 | 程序画：`press.gd` 的 `sky`（一道紫带加水蓝），场景旧图 `-sky.png` | 路口顶上、暂停页、标题、结局 | 程序 1 处 + 场景 17 张旧天层 | 每一步 | extra03（场景新图 sky、sky_belly 两层；程序那处改成贴图） |
| 战斗画面：水桶、跷跷板、支架、横杆 | 程序画：`src/view/battle/battle_board.gd`、`battle_frame.gd` | 每场战斗 | 程序 | 每晚一场 | extra03（照新线宽重描参数，不出图） |
| 战斗里的块（方、圆、泥、气泡） | `assets/art/blocks/v2/{fang,yuan,ni,qi}-*.png` | 每场战斗 | 4 种 × 6 张 | 每晚 | extra03 |
| 旧物品图兜底 | `assets/art/fx/pilot/`（15 件老名字的刻版图） | 只在老展示卡没有编号时用；324 件都有新图以后实际碰不到 | 15 × 4 | 基本碰不到 | 不画，等界面线确认没引用后删 |
| 应用图标 | `tools/export/icon.png`、`icon.ico` | 桌面、任务栏 | 1 | 每次打开 | extra03 |
| 商店宣传图 | 还没有 | 商店页 | — | — | extra03（等定了平台尺寸） |
