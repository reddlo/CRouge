# 内容量巨大的肉鸽：系统与数值调研

标 † 的数字来自搜索摘要，原页打不开，引用前请复核。数量会随版本变。

## 一、量级

### 别人的事实

| 作品 | 总量 | 每局见到 | 池子怎么控制 |
|---|---|---|---|
| The Bazaar | [约 1386 件](https://thebazaar.pro/items/)；[单英雄 185–247 件物品、128–173 个技能](https://www.bazaardex.com/heroes) | 没查到 | 按英雄分池；银、金、钻最早第 2、6、9 天出现[†](https://bazaardb.gg/docs/mechanics) |
| Balatro | [150 张小丑，开局解锁 105](https://balatrowiki.org/w/Jokers) | 不重掷约 33 张（估算） | [稀有度 70/25/5，已持有的不再出](https://balatrowiki.org/w/The_Shop)† |
| Slay the Spire | 每角色约 75 张牌；[遗物 180 个](https://slaythespire.wiki.gg/wiki/Relics) | 约 117 张牌（按[旧帖](https://steamcommunity.com/app/646570/discussions/0/1694920442957034147/)推算） | 遗物一局只遇一次 |
| Isaac | [719 件](https://bindingofisaacrebirth.fandom.com/wiki/Items) | 每层至少一件† | [24 个普通池，宝箱房道具见过即移出](https://bindingofisaacrebirth.wiki.gg/wiki/Item_Pool) |
| Risk of Rain 2 | [211 件](https://www.gamebrief.net/blog/risk-of-rain-2-items-list-2026)† | 没查到 | [小箱子约 79/20/1](https://riskofrain2.fandom.com/wiki/Chests)† |
| Backpack Battles | [518 件，202 件靠合成](https://dood.gg/en/backpack-battles/) | 不重掷约 50–70 件（估算） | [稀有度按回合放开](https://backpackbattles.wiki.gg/wiki/Game_Mechanics) |
| Noita | [422 个法术、8 类](https://noita.wiki.gg/wiki/Spells)；[106 个天赋](https://dood.gg/en/noita/) | 没查到 | 按层级配概率 |
| Path of Exile | 2725 条装备词缀，只归 407 组（我从[数据包](https://repoe-fork.github.io/mods.min.json)统计） | 不适用 | 权重，加同组互斥 |

- Reynad 说，[池子越大越难强凑套路，强联动少见才特别](https://arkaden.dk/features/interview-med-reynad-om-the-bazaar/)。
- Mewgenics 原计划 400 件物品，[最后做了 950 件](https://paletteswap.site/true-colors/the-mewgenics-team-on-inspirations-feature-creep-and-whether-or-not-im-a-bad-person/)，靠按职业和区域分桶管住。

### 我的建议

- **总池 320，每局只开 120–140 件。** 设一局刷出 120 个货位、均匀抽取：
  - 320 件全开，某件物品出现两次以上的概率只有 5.5%，同名合成等于作废。
  - 只开 120 件，概率升到 26%。
- **每局开池 = 40 件常驻 + 从 8 个主题包里抽 3–4 个。** 剧情选择可以换掉一个包，开局就告诉玩家开了哪些。
- **PoE 的量大半是数值档位。** 我们的 320 件不能这样数。

## 二、效果系统

### 实际存在的零件

例子取自 [Bazaar 技能](https://thebazaar.wiki.gg/wiki/Skills)、[Bazaar 物品](https://thebazaar.wiki.gg/wiki/List_of_All_Items)、[Balatro](https://balatrowiki.org/w/Jokers)、[Backpack Battles](https://backpackbattles.wiki.gg/wiki/Legendary)、[Slay the Spire](https://slaythespire-archive.fandom.com/wiki/Relics)、[Risk of Rain 2](https://riskofrain2.wiki.gg/wiki/Item_Stacking)。

- **触发**：用非武器时、用相邻物品时、用最左物品时、敌人用物品时、开战时、首次跌破半血、敌人首次跌破半血、暴击时、冻结时、摧毁物品时、自己被摧毁时、卖出时、买入时、每天开始、升级时、进商店时、每花 50 金、跳过补充包、未命中前、体力耗尽、击杀时。
- **条件**：血量过半、血比对手少、恰好一件武器、场上不超过五件、只有一件中型、本回合打过同牌型、最后一手、首手只有一张牌、没有人头牌计分、有空位、分数够 25%、狂怒期间、疲劳期间、对手寒冷满 30、回合结束没有格挡。
- **目标**：最左武器、最左和最右武器、右邻、左邻、两侧、比自己小的全部、护盾最高的一件、随机一件低档、双方玩家、双方各一件、某个具名物、某标签全体、敌方全部、自己、首张计分牌、星位上的食物。
- **动作**：伤害、护盾、治疗、灼烧、中毒、冻结、减速、加速、推进冷却、装填、摧毁、变形、复制、代用另一件、给邻居加标签、多触发一次、升档、偷增益、驱散、概率翻倍、复活。
- **成长**：战斗内叠加、永久加生命、随金币、随售价、随标签数、随等级、每开一战自增、每逛五家店升档、每加一张牌、卖牌叠加但过首领清零、连续计数断了归零、每次重掷、吃掉右邻、逐回合衰减，以及线性、双曲、指数三种叠法。
- **限制**：每战首次、每战前 N 次、每 N 次一回、弹药、冷却、每战最多 5 层、只能带一个、耗蓝、用后即毁、要有空位、十手后作废、六分之一自毁、每回合交租、五回合后失效、每回合至多六张牌、[递归两层](https://noita.wiki.gg/wiki/Expert_Guide:_Calling_and_Recursion)。

### 有趣和凑数

- **有趣的例子**
  - Ceremonial Dagger 吃掉右邻，按售价变成倍率。位置、经济、牺牲压在一句话里。
  - Campfire 卖牌涨倍率，过首领清零，逼你选时机。
  - Piano 只给邻居加标签，自己不输出，却改了整盘的联动。
- **凑数的例子**
  - Bazaar 有五个 Improvised 技能，句子完全一样，只换了灼烧、治疗、中毒、护盾、伤害。
  - Riot 复盘 TFT 时也承认，[许多大羁绊只是加属性](https://teamfighttactics.leagueoflegends.com/en-gb/news/dev/dev-teamfight-tactics-reckoning-learnings)。

### 我的建议：防填充四道闸

1. **指纹查重。** 指纹 = 触发 + 条件 + 目标 + 动作 + 成长 + 限制，不含数字。同一指纹最多两件，且尺寸和标签都要不同。由脚本拦截。
2. **去数字测试。** 遮住数字还说得出它该放哪、配谁，才算一件。
3. **关系测试。** 每件至少有三个想要它的搭档，和一个与它冲突的构筑。
4. **复杂度配额。** 40% 是一句话的基石件，40% 是两零件件，15% 改规则，5% 是怪东西。

零件先做约 20 触发、15 条件、18 目标、22 动作、12 成长、12 限制。新增零件要评审，新增物品只填表。

## 三、功能系统

### 别人的事实

- **附魔看宿主。** Bazaar [每件只能带一个附魔，新的顶掉旧的](https://thebazaar.wiki.gg/wiki/Enchantment)。同是 Obsidian，有的物品加固定伤害，有的按自身中毒量折算伤害†。
- **一物三用。** Backpack Battles 的[宝石](https://backpackbattles.wiki.gg/wiki/Ruby)放武器、护甲、背包里，效果各不相同。
- **有门槛的合璧。** Hades 双神祝福要求[两边各先有一个指定祝福](https://gamerofpassion.com/hades-best-builds/)†，玩家会提前布局。
- **坏例子。** TFT 的暗影装备叠在本就难懂的装备上，Riot 说[核心机制值得玩家绕开，不是好兆头](https://teamfighttactics.leagueoflegends.com/en-gb/news/dev/dev-teamfight-tactics-reckoning-learnings)。
- **坏例子。** LocalThunk 加过一种重掷货币来补经济漏洞，后来说它[很糟，删掉反而更好](https://sozai.app/transcript/balatro-creator-localthunk-inspirations-jokers/)。

### 我的建议：每套系统只动一类零件

| 系统 | 动什么 | 新决定 | 怎么咬合 |
|---|---|---|---|
| 升档 | 放宽限制，或加一个动作 | 凑同名，还是现在就用 | 升档后才装得下第二个改造 |
| 并合 | 甲的触发接乙的动作 | 两件变一件，省格子但少一个触发源 | 改造只能留一个 |
| 改造（60 种） | 换目标或换动作类型 | 给主力，还是给触发快的小件 | 效果由宿主决定 |
| 传递 | 物品离场时把一个零件交给邻居 | 什么时候舍得拆 | 让早期物品有后路 |
| 剧情印记 | 改条件，或加代价 | 答应谁、得罪谁 | 印记可以并合和传递 |

剧情印记最可能长成我们的独有机制：角色的请求直接改写物品的条件，对白选择就是构筑选择。五套系统共用零件表和预算，不另设货币。

80 个以上的特性只改全局规则，不做“某标签加 10%”。

## 四、数值

### 别人的事实

- **定价。** 有人把 134 张炉石卡当线性方程求解，得到[每点攻击 0.57 费、生命 0.40、圣盾 1.40、抽牌 1.84、弃牌 −1.25](https://elie.net/blog/hearthstone/how-to-find-automatically-hearthstone-undervalued-cards)。作者承认处理不好属性之间的依赖。
- **加法与乘法。** PoE 的 increased 相加、more 相乘，[两个 20% 分别得 1.40 和 1.44 倍](https://maxroll.gg/poe/getting-started/damage-for-beginners)。Balatro 同两张牌，加法在前得 [640 分，乘法在前只有 480](https://balatrowiki.org/w/Guide:_Activation_Sequence)。
- **曲线。** Balatro 前八关要求是 [300 到 50000](https://balatrowiki.org/w/Blinds_and_Antes)，每关涨幅从 2.67 倍降到 1.43 倍。之后转成超指数，专门用来终结无尽模式。
- **经济。** Balatro [每 5 元生 1 元利息、上限 5 元，重掷从 5 元起每次加 1](https://balatro.wiki.fextralife.com/Balatro_Shop)†。
- **保底。** 尖塔稀有牌[从 −5% 起步，每见一张普通牌加 1%，出稀有后重置](https://slay-the-spire.fandom.com/wiki/Card_Rewards)†。Brotato 的武器位有 [20% 出同名、15% 出同类](https://brotato.wiki.spellsandguns.com/Shop)。
- **循环。**
  - Risk of Rain 2 给每个效果配[触发系数，持续伤害为 0，不再引发别的效果](https://riskofrain2.wiki.gg/wiki/Proc_Coefficient)。
  - Bazaar 单个效果[每秒至多触发四次](https://bazaardb.gg/docs/mechanics)†，早期就把[压制瞬发无限循环](https://thebazaar.wiki.gg/wiki/Version_0.1.3)写进了补丁目标。
  - 它后来把一批推进技能从“前 N 次”[改成“每 N 次”](https://gamehandbooks.com/the-bazaar/guides/haste-slow-freeze-charge/)，理由是[后期战斗太快](https://senseos.gg/guides/the-bazaar/haste-charge-slow-freeze/)。
- **自动模拟。**
  - [MAP-Elites 论文](https://arxiv.org/pdf/1904.10656)每组评估 1 万副牌、每副打 200 场，再挖反复出现的牌。削弱后，另一张牌占满了某类卡组的 100%。
  - [另一篇](https://arxiv.org/pdf/1907.01623)里，同一套改动首测失衡值 0.006，重测 0.063，可见样本少会骗人。
- **幸存者偏差。** 尖塔的 Madness 看着很强，其实是因为[它多在后期才拿到](https://teemo.dev/game-design/slay-the-spire/systems/telemetry-analytics-and-balance-method/)。团队[容忍稀有的超强组合，主要收拾常见的强卡](https://podwise.ai/episodes/1459444)。

### 我的建议（起步值，靠模拟校准）

**1. 预算**

1 点 = 1 点直接伤害。

> 单次动作预算 = 10 × 尺寸 × 品质 × 冷却 × κ × C − 3

- **尺寸**：1 格 1.0，2 格 2.1，3 格 3.3。大件少了邻位，要补偿。
- **品质**：1、1.5、2.25、3.4。改变打法的那一档，先扣 20%–30% 预算买新零件。
- **κ（慢件补偿）**：2 秒 1.05，4 秒 1.10，5 秒 1.13，6 秒 1.17，8 秒 1.21，10 秒 1.35。按战斗 15–30 秒、首发要等满冷却算出。
- **C（条件系数）** = 1.3 ÷ 专门构筑时的兑现率，上限 2.5。同时要求 C × 随手摆放的兑现率 ≤ 0.7。
- **减 3** 是触发税：快件更会带动别人，应该多交。
- **单价**：
  - 护盾 1，治疗 0.9。
  - 每秒掉 1 血直到战斗结束，约 9 点。
  - 加速或推进 1 秒，按目标物品每秒的产出计价，所以要限制目标尺寸。
- **例子**：小件、铜档、5 秒、无条件，得 53 点，可以写成 35 伤害加 2 层中毒。

**2. 分层**

> 输出 =（基础 + 固定加值）×（1 + 加成之和）× 独立倍率

- 八个 25% 相加是 3 倍，相乘是 5.96 倍。
- 独立倍率只开三个来源：改造、邻位、特性，同来源内部相加。
- 总倍率 M 超过 3 后，按 3 × √(M÷3) 折算。

**3. 天数曲线（按 10 天）**

- 对手强度每天乘 1.55、1.45、1.40、1.35、1.30、1.25、1.22、1.20、1.18，第 10 天约 11.9 倍。
- 拆开看：格子 4 到 10 是 2.5 倍，品质约 2.44 倍，剩下 1.95 倍必须来自联动。只堆高档货的人后期会输，这正是构筑的价值。
- 生命 = 当天标准秒伤 × 22 秒。

**4. 经济**

- 每天收入约够 2.5 个动作，买、重掷、改造互相抢钱。
- 升一档价格翻倍、强度只涨 1.5 倍，后期花钱买的是格子密度。
- 利息不超过日收入的 20%。
- 连续两家店没有相关标签，第三家必出一件，并且明说。

**5. 循环**

- 回路增益 ρ = 一圈返还的冷却 ÷ 一圈所需的冷却，速度是 1÷(1−ρ)：0.5 是 2 倍，0.8 是 5 倍，0.9 是 10 倍。
- 两件组合静态检查 ρ ≤ 0.6，运行时封在 0.7。
- 连锁最多三层，力度依次为 1、0.5、0.25。同一条连锁里，每件物品只响应一次。
- 冷却下限取 1 秒与原值 40% 中较大者。
- 30 秒起双方持续掉血，不许拖平。

**6. 自动对局指标**

| 指标 | 算法 | 警戒线 |
|---|---|---|
| 边际胜率 | 换成同尺寸同品质的无特效标准件，同种子对打 | 偏离超过 8 个百分点 |
| 超额联动 | 两件同在的增益 − 各自增益之和 | 超过 15 个百分点 |
| 精英出现率 | 按平均冷却 × 触发密度 × 伤害形式分格，看各格最强阵容 | 超过 25% 太万能；连续三轮为 0 是废件 |
| 有效构筑数 | exp(−Σ p·ln p)，p 为各流派占比 | 低于 12 |
| 战斗时长 | 第 5 到第 95 百分位 | 超出 12–32 秒 |

- **样本**：95% 置信下，误差 ±5 个百分点要 385 场，±3 要 1068 场。
- **别穷举**：320 件两两组合有 51040 对，各打 385 场要近两千万场。只测精英阵容里出现过的对。
- **比较口径**：一律同天数比较，避开 Madness 陷阱。
- **选购机器人**：至少三种，贪心、专精标签、随机。

## 五、让玩家看懂

### 别人的事实

- McMillen 说，不写道具说明是 100 件时定的，[到 700 多件“根本行不通”](https://store.steampowered.com/news/posts/?feed=steam_community_announcements&enddate=1692653343)†。
- Mewgenics 的 Glaiel 说，字一缩小，[玩家读完前三个词就走了](https://www.gamesradar.com/games/strategy/mewgenics-creator-says-his-hit-roguelikes-greatest-strength-was-also-its-toughest-sell/)†。
- LocalThunk 不愿写长说明，认为[复杂度该从多个简单件之间长出来](https://sozai.app/transcript/balatro-creator-localthunk-inspirations-jokers/)。
- 万智牌把复杂度分成[读懂、场面、策略三种](https://magic.wizards.com/en/news/making-magic/new-world-order-2011-12-05)，普通卡主要压前两种。

### 我的建议

- **固定句式**：〔触发〕若〔条件〕：〔动作 + 数字〕→〔目标〕（限制）。顺序永远不变，最多两行，每行不超过 18 字，字号不许缩。例：“相邻物品触发时：推进 1 秒 → 自己（每 3 次）”。
- **图标只给触发和动作**，约 40 个。目标画成小格子图，限制画成圆点，条件用文字。
- **三秒分层**：第一秒看剪影、尺寸、冷却圈；第二秒看主动作图标和一个大数字；第三秒读句子。
- **悬停连线**：指向物品，它会影响谁、谁会带动它，直接亮出来。
- **验收**：给没玩过的人看三秒，问“何时、对谁、做什么”，八成答对才能进池。

## 六、对老板三条批评的回答

1. **图**：320 件共用一套造型语法和 40 个手工图标。先定 8 个主题包的形状母题，再画单件。
2. **看懂**：战斗是确定性的，打完可以拿掉某件重算一遍，直接告诉玩家“没有它，你会在第 19 秒输”。同屏只突出主连锁，余波合并显示。
3. **构筑**：约 2 倍的联动缺口、五套动零件的系统、每局换池，三者一起保证每局要重新想。

**最先做三件事**：零件表与指纹查重、无画面战斗模拟器、40 件基石物品。这三样跑通再铺量。
