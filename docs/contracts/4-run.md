# 契约四：一局的状态、画面数据、动作、存档

```gdscript
# src/run/run_flow.gd   class_name RunFlow     全是纯函数，状态进、新状态出，不改传进来的
static func new_run(seed: int, handle: String, rank: int, meta: Dictionary) -> Dictionary
static func view(state: Dictionary) -> Dictionary          # 这一刻画面上该有的一切
static func act(state: Dictionary, action: Dictionary) -> Dictionary   # {"ok","error","state","events"}
```

界面只认 `view` 和 `act`，不直接读状态；文字版入口、自动玩家、界面三家用同一对函数。`act` 不成立时 `ok=false`，`error` 是给玩家看的一句话，状态不变。

## 1. 状态

```json
{"v":1,"content":"内容版本号","seed":42,"rng":{"shop":0,"event":0,"wild":0,"foe":0,"loot":0},
 "handle":"plain","rank":0,"day":3,"step":1,"phase":"map",
 "money":9,"high":1,"fams":["滚","摞","溢","憋"],
 "shelf":[物品],"bag":[物品],"planks":[{"id":"caoban","seg":2}],
 "quests":[{"id":"changding","uid":7,"since":2,"due":5}],
 "people":{"浅浅":{"met":1,"flaw":0}},"flags":{},"seen":[],
 "tonight":{阵容，加 "name" "kind" "origin"},"now":{当前画面的货、选项、场面},"history":[每晚一条]}
```

一件手里的物品：

```json
{"uid":7,"id":"lengbandeng","tier":1,"cell":3,"mouth":null,"bottom":null,"lining":"",
 "inner":null,"quest":"","dents":[],"nights":0,"beside":{"12":2},"flaw_off":false}
```

`cell` 0 表示在背包里。`mouth` `bottom` 是外来配件（mouth 是触发配件、bottom 是效果配件）：`{"from":"物品编号","abil":0,"act":0}` 或 `{"part":"单个配件编号"}`。`inner` 是里面装着的物品（同样的结构）；`quest` 是肚里的托付；两者只能有一个。随机一律由 `seed` 加各自的计数器算出来，读档重来结果不变。

## 2. 画面数据

每种 `phase` 一份，公共部分 `top` 每张都有：

```json
{"phase":"shop",
 "top":{"day":3,"step":1,"steps":3,"money":9,"high":1,"high_max":3,"sky":0.4,"tonight":{"name":"晒两天","kind":"住户","hint":"滚"}},
 "shelf":{"cells":7,"items":[卡片]},"bag":{"cells":5,"items":[卡片]},
 "body":{…},"can":["buy","reroll","sell","move","leave"]}
```

`sky` 0 到 1，天坠到哪儿了。**卡片**是界面画一件物品要的全部：

```json
{"uid":7,"id":"lengbandeng","name":"冷板凳","cells":2,"cell":3,"tier":1,"tags":["方"],"secs":8,"fam":"晃",
 "lines":[{"on":"每 7 秒","do":"在下方放一个重 82 的方块","to":"","limit":""}],
 "star":{"tier":3,"text":"板子平着也算","on":false},"flavor":"越没人理，越有话说。",
 "belly":{"kind":"空","name":""},"dents":[{"id":"yan","name":"沿","text":"…"}],
 "patched":{"mouth":"","bottom":"半桶水"},"price":6,"sell":3,"twin":true}
```

| phase | body |
|---|---|
| `handle` | 选提法：`options[{id,name,text,locked,unlock}]`、`rank`、`rank_max` |
| `map` | `options[{i,kind,place,who,name,line,reward}]` 三个；`kind` 的取值是编号，不给玩家看，三种分别是商店、事件、路边战斗 |
| `shop` | `who`、`line`（一句话）、`goods[{card,price,sold,lock}]` 五件、`reroll`、`parts[{id,name,slot,text,price}]`、`service`（改装配件、修缺陷，没有是 null） |
| `event` | `who`、`stage`、`lines[{who,text}]`、`choices[{i,text,marks[],ok,why}]`、`reply` |
| `pick` | 挑一件或挑一处：`ask`、`options[…]`、`skip` |
| `plank` | 三选一铺木板：`options[{id,name,text,seg}]`、`laid[…]` |
| `wild` | 路边战斗三选一或单个：`options[{i,name,line,shelf,loot[卡片],money}]` |
| `rack` | 傍晚前整理：`foe{name,kind,origin,shelf,line}`、`warn[]` |
| `battle` | `me`、`foe`、`opts`（直接喂 `Battle.run`） |
| `result` | `winner`（胜利、失败）、`kind`、`gain{}`（拿到什么）、`lives`（还能输几次）。战后分析和重打一次都撤了（15 第五节），`retry` 不再出现在 `can` 里 |
| `night` | 当天小结：`gains[]`、`events[]`、`tomorrow` |
| `end` | `kind`（五个结局之一或高满三晚）、`stage`、`lines[]`、`pick[]`（吞哪件）、`stats{}` |

动作：`{"do":"buy","i":2}`、`{"do":"move","uid":7,"cell":4}`、`{"do":"bag","uid":7}`、`{"do":"sell","uid":7}`、`{"do":"merge","a":7,"b":9,"dents":[…]}`、`{"do":"nest","uid":7,"into":9}`、`{"do":"take_out","uid":9}`、`{"do":"swap_part","uid":7,"slot":"bottom","from":9}`、`{"do":"scrap","uid":9}`、`{"do":"reroll"}`、`{"do":"go","i":1}`、`{"do":"choose","i":0}`、`{"do":"pick","i":0}`、`{"do":"leave"}`、`{"do":"fight"}`、`{"do":"next"}`。同名同档放到一起自动问要不要合。

剧情后果的动词表在 `data/story/verbs.json`。另加两个通用动词：

- `{"away":{"item":"$x","days":2,"back":{…}}}`：这件物品离开架子 2 天，第 3 天清早回来，回来时做 `back` 里的事（扣金币、升一级、得到一个强化、肚里多一样东西）。典当、代存、借走都用它。回来时没有空位就进背囊，背囊也满就在小结里让玩家挑。局结束前没回来的不算输赢。
- `{"debt":{"money":6,"repay":8,"days":3}}`：先拿钱，到期清早扣。扣不起就在最外面那件物品里面放一张欠条（占着里面的空间，还清才没）。同时只能欠一笔。

状态里对应加 `away[]` 和 `debt`。

## 2.2 功能系统接进来的字段（只加）

- 物品加 `stuck`：委托过期了，不能升级也不能再装别的。
- 零件引用 `mouth` `bottom` `lining` 可以带 `"clean":true`：修好缺陷以后的触发配件。
- 状态加 `loose[]`：拆下来还没装的配件，最多放 6 个，在商店和整理架子时都能装；多出来的当场卖掉换金币。
- `merge` 的事件带 `star`（这一合到了 3 级）和 `quest_moved`（委托跟去了哪件）。
- 每晚之后依次调 `src/systems` 的 `after_night`、输了再调 `after_loss`，它们返回新的强化和要说的话。
- 一边的 `mods`：`foe_calls_need` 写到对手那边的 `calls_need`，`arms` 写到自己这边。

## 2.3 界面要的现成结果（骨架算好，界面不算规则）

界面不许从卡片还原阵容再调规则层。凡是「按当前架子算出来的数」都由骨架用 `PhraseLive` 算好放进 `view`，战斗画面除外（它拿整份日志）。

| 字段 | 样子 | 说明 |
|---|---|---|
| `shelf.live` | `[{cell,id,plank,lines,n}]` | `PhraseLive.side_cards` 原样，木板的 cell 是 -1、另带 `plank` 序号 |
| `rack` 的 `foe.live` | 同上 | 今晚那家的 |
| `rack` 的 `foe.trick` | 一句话，没有就空字符串 | 来自 `data/foes` 的 `trick`，是玩家要不要重摆架子的依据 |
| `top.money_pressure` | 整数 | 剩余金币开局增加多少重量，已含 20 金币封顶 |
| `top.arms` | `[1,2,3]` | 三段的倍数，有配件或起始能力改了就跟着变 |
| 物品卡片的 `flaw` | `{n,name,clause,off}` 或 null | 缺陷：编号（对图标）、名字、条款、修好以后会怎样（按这件的等级填好数）。已经修掉的、还没教到毛病的那几天，给 null |
| `quests` | `[{id,uid,name,from,want,gain,text,nights_left,ready}]` | 委托：谁托的、要什么、给什么、还剩几晚、现在能不能交；`text` 是「放在物品里面会怎样」，从托付表原文带出 |

预览是第三个纯函数，`act` 之前问一声，不改状态：

```gdscript
static func preview(state: Dictionary, action: Dictionary) -> Dictionary
# {"ok","error","cards":[{"cell","id","plank","now":{lines,n},"after":{lines,n}}],"drops":[被顶掉的木板或配件的名字],"money":花完剩多少}
```

`action` 和 `act` 收的是同一种。只列数字或字句变了的那几张卡，新上架的 `now` 是 null，下架的 `after` 是 null。`act` 不成立的动作 `preview` 也返回 `ok=false` 和同一句 `error`。鼠标停上去就会问，一次要在 10 毫秒内。

补充：物品卡片（架上、背包、商店里的货、战利品）都带 `partners`（能和它合的 uid 数组，没有就空数组），界面不自己判断同名同档。`preview` 的 `cards` 每行加 `where`：`shelf` 或 `bag`；只动背囊的合档也要给出合出来那件的 `after`（按它在背囊里的静态卡算）。

补充：物品卡片的 `patched.mouth`、`patched.lining`、`patched.bottom` 是 `{name,text}` 或 null，`belly` 是 `{name,text,kind}` 或 null（kind 是编号：套＝里面装着物品、托付＝委托、攒＝存着的东西），`text` 写它现在给这件带来什么，用引擎同一个出口的说法。没有上架的卡（摊上的货、背囊、战利品、对手缺格的）一律走 `Phrase.card_of`，说法和 `terms` 跟架上的实算卡一致，不许再用物品表里手写的 `text`。

补充：`top.news` 是 `[{who,text}]`，放这次动作以后要告诉玩家的话：第二天的回话、还债、卖掉换金币、东西回来、借的还回去、商店里多了一类物品。旁白的 `who` 是空串。只放给玩家看的话，不放命令行用语，不重复本页已经写着的。骨架存在状态里，直到收到动作 `{"do":"news_read"}` 才清，存读档不丢。界面切完画面以后逐条摆出来，看过一条点一下，全看完发 `news_read`。交托付那页的 `reply_more`（收的人其余的话）和 `gain`（拿到什么）是 `body` 里的字段，界面必须画。

补充（2026-12-26）：`top.news` 每条还带 `kind`：`now` 是这次动作当场的得失（得了、卖了、折了、合成了；借来的那件字里带「只借今晚」），界面写在本页回话下面，不弹；`later` 是隔了时间才发生的（第二天的回话、还债、东西回来、借的还回去、第五族开了），界面弹出来。`now` 的条目不等 `news_read`，下一次 act 就丢；`later` 的留到 `news_read`。

补充（第三轮试玩，设计 14）：

| 字段 / 动作 | 样子 | 说明 |
|---|---|---|
| `top.opens` | `{"merge":"第二天开","nest":"第三天开",…}` | 第一局还没放开的东西各写一句「第几天开」，已开的不列；第二局起是空字典。界面在卡上那一格、拖过去不成时都写这句（14 第三节） |
| 物品卡片的 `belly_lock` | 字符串或 null | 「放进去」还没开时写「第三天开」，开了是 null |
| `top.morning` | null 或 `{"title","items":[{what,name,line,try_uid,try_text}]}` | 清早那一屏（14 第 9 条）：这天新开了什么、一句话、对着哪件能马上试（`try_uid` 为 0 是没有现成能试的）。存在状态里，界面看完发 `{"do":"morning_read"}` 才清，存读档不丢 |
| `top.money_note` | 字符串 | 手里的金币超过开局能加重量的封顶时写「44 金币只算 20 金币」，没超是空串 |
| `map` 的 `options[].weight` | `"简单"`、`"普通"`、`"困难"` 或空串 | 路边战斗比当晚的对手容易还是难：读模拟台在 data/foes/wild.json 写的 `heft`（{天: 轻|差不多|沉}，和当晚住户同一把尺子），没有那天的取最近一天；没有 heft、别的去处是空串 |
| `rack` 的 `deliver` | `[{uid,quest,name,to}]` | 今晚的对手就是收件人时，能当面交的委托；没有是空数组。动作 `{"do":"deliver","uid":7}` 进交货那页，走完收的人的话回到傍晚前，战斗不变（14 第 17 条） |
| 路过的货郎 | `shop` 的 body 加 `peddler:true` | 这天一次商店都没进的，傍晚前先进一页：三件货，按当天的价格和等级，`reroll` 给 0、`reroll_ok` 给 false、`reroll_why` 写「货郎的货不能刷新」（不能刷新；不给 null，免得读数的地方报错），`leave` 以后才到傍晚前（14 第四节）。随机走单独的 `peddler` 流 |
| `quests[].gain` | 字符串 | 写实给的金币总数（底钱加剧情另给的），和交到时真拿到的一样（14 第 12 条） |

补充（每家店一条特色，统筹 12-27）：

| 字段 | 样子 | 说明 |
|---|---|---|
| `map` 商店选项的 `line` | 字符串 | 直接是这家店的特色那句（`data/run/stall_traits.json`，键是 who 原名），例如「只卖 1 格的小件。」「今天多卖滚球类的物品。」；还不到这家特色出现的那天时，照旧是招呼话。店主的招呼话还在 `shop` 的 `line` |
| `shop` 的 `trait` | 字符串 | 同一句特色；当普通店时是空串 |
| `shop` 的 `goods[].half` | bool | 漏网（渔网）那件半价的货，价已按半价（向上取整）算好 |
| 浅浅的店 | `reroll_ok` false、`reroll_why`「这家店不能刷新」 | 每件便宜 1 金币（最低 1），`can` 里没有 `reroll` |
| 当铺（先押着）出售 | — | 在这家店卖东西多得 1 金币，但最多卖到这件的正常价减 1，买了立刻卖不会赚 |
| 居民名字 | — | 骨架拼进给玩家看的句子时一律走 `RunWords.who_show(who)`（`data/story/roles.json`：有 role 写「role show」，没有只写 show）；`who`、`keeper`、`to` 这些字段仍是数据里的原名 |

补充（合成，统筹 12-27）：动作 `{"do":"merge","a":拿起来的,"b":放上去的}` 合出来的那件留在 b 原来的位置（b 在架上就是那一格，放不下才留原处或进背包；b 在背包就在背包），预览的 `cards` 跟着按这个位置给。合成的预览加 `lose`（bool）：任一件带配件、强化、里面装着物品，或两件缺陷修没修不一样时为 true，界面用它决定要不要弹确认；别的动作的预览没有这个字段。

补充（第四轮试玩，17 第二节 3、5）：

| 字段 | 样子 | 说明 |
|---|---|---|
| `top.tonight` | 和 `rack` 的 `body.foe` 同一份 | 今晚的对手从当天第 1 步就给全：`name`（原名）、`show`（显示名）、`kind`、`origin`、`hint`、`trick`、`shelf`（整排卡片）、`live`（实算卡）。白天「看今晚的对手」就画它，不再有「还看不清」 |
| `rack` 的 `need_diff`、`need_text` | 整数、字符串 | 今晚一开场要比对方重多少才能装水（当晚的离水线），和现成的话「今晚要比对方重 210 才能装水，水位上涨后会变少」 |
| `quests[].due_text`、`gain_text` | 字符串 | 期限写「今晚前送到」「明晚前送到」「第 6 天晚上前送到」「不赶日子」；报酬写「送到后得 9 金币，强化「尖刺」」。界面直接用，不再自己拼「还剩 N 晚」「交了留」 |
| 交货页「先不交」 | 选项 `marks` 为「（委托留在你这儿）」 | 原来的「再送几天（没有奖励）」 |

委托放在背包里的那件也能交：路口、事件、傍晚当面交都算。

第二批（17 第二节 4、6）：

| 字段 | 样子 | 说明 |
|---|---|---|
| `merge` 预览的 `lose`、`lose_text` | 布尔、字符串 | 只有真会丢的才写：两件同一个位置都有配件（丢后一件的）、强化合起来超过 3 个（要挑 3 个留下）。`lose_text` 如「合成以后会丢掉：触发配件「……」」；不丢时空串，界面不再写「会丢掉身上的配件」 |
| 路边战斗的 `weight` | 简单／普通／困难 | 先照模拟台 heft；对面那排平均等级比我方架上高时至少「普通」，高一整级写「困难」 |
| 事件选项 `marks` | 字符串数组 | 顶板写真效果（「你今晚亲自顶板，双方装水都慢一点」「……我方内侧、中间、外侧的重量分别算 2、3、4 倍」）；`later` 里会动东西的也写出来，带「明天起」「之后」；接委托写「接下委托「X」：送给某某，路上先装在你的一件大物品里」 |

木板卡上的数按当天算：等级读 `plank_tier_by_day`，大小读 `plank_cells_by_day`（data/systems/rules.json），已经铺下的每天跟着重算。

第四轮代码审查（docs/reports/2026-12-27-code-review-4.md）：

| 字段 | 样子 | 说明 |
|---|---|---|
| 事件 `choices[].ok`、`why` | 布尔、字符串 | 要自己挑一件但身上没有合适的：当场压暗，`why` 写缺什么（「身上没有 1 格的物品」「身上没有别的会放泥巴的物品」）；说到的那件已经卖掉、交掉：「那件已经不在了」，字照写原来的名字。不会再进空的挑选页 |
| `pick` 的 `skip`、`can` 里的 `leave` | 布尔 | 事件里挑一件的页总能「算了」，回到这个事件的选项接着选；候选为空的挑选页（旧存档）也一样能退 |
| `wild` 的 `options[].weight` | 简单／普通／困难／空串 | 和路口那一项同一份，界面不用自己记 |
| 选项 `marks` | 字符串数组 | 坏处（花钱、丢东西、欠债、第八晚钉子多、对方变强）一定写，放不下先省好处；送到以后给的钱已经算在委托报酬里，不再写 |

写秒数的木板（快进、倒退、减速、封住、加速）不跟物品大小涨，按 1 格算、等级照乘 1.15／1.3／1.5；减速写真到手的「5.0 秒（多出的变成一团 N 重的泥巴）」。

## 3. 存档

`user://heavyend/`：`run.json` 一局，`meta.json` 跨局（解锁、图鉴、五地点高低、见过的场面、战绩），`past/<编号>.json` 往局阵容，`settings.json`。先写临时文件再改名，留一份上一版。每个文件带 `v` 和 `content`；`v` 认不得就说清楚、另存备份、不删。每次 `act` 成功就存一次，退出再进来停在同一个画面。
