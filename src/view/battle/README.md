# 压一晚与战后回看

两个入口都是 `Control`。放入全屏父节点即可，基准为 1920 × 1080，超宽屏以中心为准。先用同一套阵容、物品卡和选项生成完整日志，战后沿用这一份数据。视图不运行规则、不改存档、不结算收益。

```gdscript
const Live := preload("res://src/view/battle/battle_view.gd")
const Review := preload("res://src/view/battle/after_view.gd")

func start_night(body: Dictionary, logbook: Array, cards: Dictionary) -> void:
    var show := Live.new()
    add_child(show)
    if not show.setup(body.me, body.foe, logbook, cards, body.opts):
        show.queue_free()

func show_result(body: Dictionary, logbook: Array, cards: Dictionary, summary: Dictionary) -> void:
    var page := Review.new()
    add_child(page)
    if not page.setup(body.me, body.foe, logbook, cards, summary, body.opts):
        page.queue_free()
```

## 数据

- `body` 取契约四的 `battle.body`，日志取契约三的 `result.log`，开打时要设置 `opts.log = true`。日志检查会指出来源和出错的行号，`setup` 返回布尔值。
- `cards` 可按物品 id 存定义，再按 `"0:格号"`、`"1:格号"` 提供换件后的逐件卡片。也接受卡片数组，带 `cell` 的卡片用 `side` 分边，缺省为我。格号从 1 开始，取最里格。传说明卡的 `lines` 可显示实际数值、目标和限制。只传原始定义时，说明显示定义里的文字。无图会刻上名字。
- `opts` 沿用本场的 `line`、`nails`、`call_ticks`。若某边另有正的 `call_ticks`，用该边的时长。板材取 `开场` 的 `cells=0` 和 `seg`。可选 `source` 标明日志来源，`autoplay=false` 初始暂停，`speed` 选初速，`patterns=true` 增加形状刻纹。
- `summary` 传 `result.body`。优先用 `words`、`timeline`、`turns` 和 `shares`，缺项只从真实日志归纳。重压按 `can_retry` 开关，禁用提示可传 `retry_reason`。
- 字体、动效、物品与资源格式见 [共享控件](../common/README.md)。导出时要包含物品 `meta.json`、底图、刀痕、肚子遮罩和 `assets/art/blocks/press.png`。

## 播放

| 接口 | 用法 |
| --- | --- |
| `play()`、`pause()` | 收场后再次播放会从头开始 |
| `set_speed(value)` | 0.5、1、2、4 倍，改变演出时钟的推进速度 |
| `seek(tick)` | 定位规则拍，10 拍一秒。同拍的几件事依次展示 |
| `seek_seconds(time)` | 定位演出秒，可在两次动作之间取样 |
| `seek_event(i)` | 定位第 i 条日志的落定时刻。按条回看可区分同一拍的不同层 |
| `step(1)`、`step(-1)` | 暂停并前后移一个可见动作。开场、水位和压力是状态行 |
| `clock`、`replay.score.duration`、`frame.tick` | 当前演出秒、总演出秒、当前规则拍 |

同一时刻只有当前动作取橙。落地后的板震、泄水和没成的短字牌会自然收尾。每 24 行存一个状态快照，倒拖时从最近快照还原，按同一条时间轴重新取样。

点击物品、板子或斗可暂停细看，按住 Alt 看每堆分量，拖动底线回看。空格切换暂停，F 切速度，S 逐步，Shift + S 前一步。右键或 Esc 先关说明卡，再请求暂停菜单。收场按 Enter 或点「看战后」继续。

## 信号与外壳

| 信号 | 用途 |
| --- | --- |
| `event_started(event)`、`event_hit(event)` | 顺播跨过每一行的起点与落定点时分别发出。外壳可将 `event_hit` 直连 `HeavyAudio.battle_event`。前进一步只发该动作的落定信号，拖进度条或后退不会补播声音 |
| `impact_frame(event_index: int, kind: String)` | 上一行落定信号的子集。序号和类型即 `event.i` 和 `event.k`。落块碰板取「落」开始后 0.18 演出秒，斗沾水取「沾」，舀水取「声」「抢」，洒水取「离」「断」。已接 `event_hit` 时只用它校对时间，不再重复发声 |
| `rain_duck_changed(quiet)` | 舀水计数时收低雨声，暂停、隐藏、离水和收场时恢复 |
| `finished`、`continue_requested`、`pause_requested` | 到达收场、主动继续、请求暂停菜单 |
| `seek_requested(tick, event_index)` | 战后点击切层或曲线。默认打开内嵌暂停回放，外壳自行接管时设 `opts.external_seek=true` |
| `retry_requested`、`leave_requested` | 外壳负责仅改一处、重压不计分及正常离开 |

战后可在两边架子之间切换，悬停物品查看对应刻纹。窄层可先指向所在堆，再用滚轮逐层选择。点选后按「回战后」或 Esc 关闭回放。正式用法可参考 [首晚和固定题](../../../tests/view/battle/integration.gd)，复测命令见 [验收报告](../../../tests/view/battle/REPORT.md)。
