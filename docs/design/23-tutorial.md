# 开局引导（主人 12-30）

> 「还有一开始的引导也要做一下」

## 现状：写了，没接上

`data/story/guide.json` 有 19 条逐步提示，界面会画（`guide_plate.gd`），样例截图和点击测试也都过。但 `src/run`、`src/shell` 里没有一处把 `guide` 放进画面数据，**真实的一局里一条都没出现过**。测试喂的是假数据，所以一直是绿的。玩家实际见到的只有开局一页「How to win」的字，和第 2–5、7 天清早的说明页。

这次的验收因此只认真实的一局：从外壳开新档，一步步走，每条提示真的出现、真的消失。

## 目标

没玩过的人，三分钟内靠动手弄懂四件事，不靠读：

1. 物品自己会动，不用我操作。我只管买什么、挂哪儿。
2. 哪边重哪边沉，沉的那边水桶装水，先装满三桶赢。
3. 越靠外越算数：x1、x2、x3。
4. 今晚的对手现在就能看，可以照着它改。

## 一、开场小课（新做，替掉「How to win」那页字）

第一次点 New Game，直接进真的跷跷板，约 60–90 秒，动手三次。说话的是垫在板子正下方的 Mat，它压在这儿数了两千多晚，累、平、什么都数。话从板子底下冒出来。

| 拍 | 玩家做什么 | 看到什么 | Mat 说（样子，可改得更好） |
|---|---|---|---|
| 1 | 把一件物品从地上拖到自己的架子上 | 物品自己走完计时，掉下一块，板子往自己这边歪 | Hang that up for me. / See? It works by itself. |
| 2 | 对面挂上同样一件，两边一样重，板子平了。把自己那件拖到最外面 | 同样一块，这回板子明显沉过去，x3 亮一下 | Same block. It just counts more out there. |
| 3 | 看自己的桶沾水、装满第一桶（放慢），后面两桶正常速度 | 三格依次亮 | You're heavier, so your bucket fills. Fill three and you win. |
| 4 | 点一下进第 1 天 | 跷跷板留在画面里，转到选去处 | That's all I know. Go buy something. I'll be here. |

- 演的必须是真的规则引擎：按玩家当下的摆法算一场，用战斗画面播。不写假动画。
- 用第 1 天真会买到的物品，掉的是方块（不滚），一眼看得出「掉下来就压着」。
- 只有该动的东西能动，走错不了；拖错格子就让它挂上，Mat 说一句再让他挪。任何一拍都不会卡死。
- 右上角一直有 Skip，点一次就整段跳过。
- 不影响这一局的随机数、存档和数值：上不上课，同一个种子后面一模一样。
- 标题页或设置里能重看（现有的「重看教学」按钮改成重看这段）。

## 二、第一局的逐步提示（把 guide.json 真的接上）

- 同时最多一条，做到就消失，不再出现；指着要点的地方，别的照样能点。
- 玩家没照做也不挡路：买不起、卖掉了、跳过了、换了页，这条自己收掉或换成下一条。
- 每条是一个动作，不是一句知识。10 个英文词以内，写法照 `22-english.md`。
- 引导做到哪一步存进这一局。旧存档没有这项的，从当天开始算，前几天的当作学过，不许在第 4 天冒出第 1 天的提示。
- 现有 19 条逐条过一遍：和开场小课重复的删；对不上现在画面的改（g07、g08 说的战后页已经没了）；写死捕鼠夹、木蛋的，货架上没有就不出。

| 天 | 教什么 | 在哪儿、做什么 |
|---|---|---|
| 1 | 去商店，买一件，挂上 | 选去处 → 商品 → 空格 |
| 1 | 看今晚的对手 | 傍晚前整理页，点对手 |
| 1 | 第一场真的战斗 | 头一次出现时停一下，各说一句，点一下继续：自己的物品第一次触发；哪边的桶先开始装；对面第一次减速或封住你 |
| 2 | 合成 | 真有两件一样的时候，指着其中一件 |
| 3 | 大的装小的、捎东西 | 有能放的一对时 |
| 4 | 木板 | 选木板那一页 |
| 5 | 配件 | 头一次能装的时候 |
| 7、8 | 钉子 | 照旧 |

清早的说明页留一页一图一句，只说「今天多了什么」。怎么做交给逐步提示，两处不说同一句话。规则页里的 margin（要重够多桶才沾水）和 help 挪到真碰上的时候说，不在清早连着弹。

## 三、验收

- 一条走真外壳、真存档的测试：新档开局，按提示做，每条都出现过、都消失了；全程不理提示也能玩完；中途退出重进接得上；Skip 之后再也不出；第二局不出。
- 换提示数据或界面热区以后，指向的地方不在画面上就报错。
- 1280×720 到 4K、大字号不出框，提示不盖住它指的东西。
- 对战结果、同种子的货和事件与接引导前逐条一样。
- 两位没看过设计的新玩家试第 1、2 天，由统筹安排，答上面四件事和「看完马上知道该点哪儿吗」。

---

## 四、做成了什么样（reddlo/v2-guide，12-30）

上面三节是方向和底线，这一节记实际做出来的样子，和代码对不上的地方以这一节为准。

### 先玩了一遍，新玩家卡在哪儿

用 `tools/guide/walk.py`（独立桌面里开真外壳，种子 6）从新档玩第 1、2 天记下的：

1. 标题后一页字，然后直接到三张去处卡。不知道商店是干嘛的，10 个金币该花在哪儿。
2. 商店里点一件、点 Buy，东西自己上了架。没有任何地方说「挂哪一格有区别」，架子底下的 Inner x1、Middle x2 很小。
3. 傍晚前那页写着「Be 180 heavier to fill tonight」，没人解释。对手的架子就摆在这页上，但没人说可以点开读。
4. 战斗全自动，只有顶上一句话。自己的东西什么时候动了、对面对我做了什么，第一场看不出来。

### 开场小课

- 进法：点 New run 时只看小课自己上没上完或跳过（设置里的 `lesson_done`）。有旧存档、打过几局都照样上。`--no-first`、`--autoplay` 不上。标题那页「How to win」撤了。
- 那一页是 `src/view/screens/lesson.gd`，里面嵌一块真的战斗画面。玩家每挂一次、挪一次，`src/shell/lesson_fight.gd` 就按当下的摆法调规则引擎算一场，战斗画面播这份日志。另起一份用完就扔的状态，不碰这一局的随机数和存档。
- 物品：Bowl Stack（一摞碗）。第 1 天摞类真会买到，1 格，卡面只有一句 `Every 4s: drop a 7 block.`，掉方块。
- 架子给满 9 格，三段都在。真的第 1 天只有 5 格，所以第 1 天第一屏补一条提示说今天几个钩子（见下表 g00）。
- 走错不了：全看引擎算出来两边各压了多少。没放到格子上，东西回原处；只挪到同一段，Mat 说还是一样重；一上来就挂在外面，对面挂上以后直接更重，不用再挪；挪到中间那段说 x2。
- 三秒没动手，那件东西的虚影自己从话框走到第一个钩子，一遍一遍演；关了动效是一条虚线加箭头。
- 桶上方那句「Fill 3 buckets first to win.」到装桶那一拍才挂出来；每装满一桶，桶旁边蹦一个大数字。
- 设置里的按钮改成「Replay the lesson」：标题上点当场重看、看完回标题；一局打到一半点的不打断这一局，下回开新局再上。

| 拍 | 玩家做什么 | Mat 说 |
|---|---|---|
| 1 | 把话框里那件拖到自己架子任意一格 | I'm stuck under here. Drag that up to a hook for me. / Now don't touch it. Watch it fill up. / See? It works by itself. All you do is pick the hook. |
| 2 | 对面最里面挂上同一件，两边各掉一块，板子平。把自己那件往外拖 | I had one more. It's on the other side now. / Same weight on both sides, so the board stays flat. Now drag yours to the far end. / Same block. Out there it counts x3. |
| 3 | 看沾水、装满第一桶（放慢），后两桶原速 | You're heavier, so your bucket fills. / That's one. Fill three and you win. |
| 4 | 点 Start day 1 | That's all I know. Go buy something. I'll be here. |

歪路上的几句：Still even. Go farther out. / Same block as theirs. Yours is farther out, so it counts x{n}. / Okay. Watch.

### 第一局的逐步提示

- 谁来挑：外壳的 `src/shell/guide.gd`。骨架（RunFlow）不认识引导，只是原样带着 `state["guide"]`；画面数据里的 `guide` 由外壳在骨架算完以后另加。所以带不带引导，同一个种子的每一步状态逐项一样（测试里逐步比过）。
- 收掉的规矩：做到（步骤 `done` 里的动作，或界面报来「看过了」）记 done / seen；没做就离开这一页记 left。收掉的不再出现。真做到的还记进跨局记录，这一局没打完又重开，做到过的不再教。
- 只在第一局出（还没打完过一局）。牌子上的 Skip 点一次整套关掉，这一局、重进、再开一局都不出。
- 旧存档没有引导状态：从当天算起，哪天开始教的算哪天的，前几天的当作学过。
- 指的东西这一屏没有（被卖了、弹层盖着），这条先不画，不乱指。牌子不盖它指的东西：货架和去处的牌子放在旁边，主按钮的牌子放在它下面。
- 说明类的一条（g00）牌子上多一个 OK。

| 编号 | 哪天、哪页 | 什么时候出 | 字 | 怎么收 |
|---|---|---|---|---|
| g00 | 1，路口第 1 步 | 头一回看到自己的架子 | {n} hooks today. You get one more each day. | 点 OK，或走了 |
| g01 | 1，路口 | 有商店可去 | Pick a place. Try a shop first. | 选了去处 |
| g02 | 1，商店 | 有买得起的货 | Tap an item to read it. Then buy it.（点了一件以后改指 Buy） | 买了一件 |
| g03 | 1，商店 | 刚买的那件还能往倍数更高的一段挪 | Drag it farther out. It counts more there. | 挪了 |
| g05 | 1，傍晚前 | 对手有物品 | Tonight's rival. Tap its item to read it. | 点了或停在它的物品上，或开打 |
| g06 | 1，战斗 | 晚上那一场 | 停三下，见下 | 打完 |
| g20 | 2，路口第 1 步 | 总出 | Tap Rival to check tonight's rival early. | 打开看了，或走了 |
| g09 | 2 起，商店、路口、傍晚前 | 真有两件一样、能合成 | Drag one onto its twin to merge them. | 合了 |
| g11 | 2 起，事 | 有两个以上选项，底下真有小字 | Small text shows what each choice gives you. | 选了 |
| g21 | 2，傍晚前 | 总出，指「Be N heavier」那句 | Be this much heavier, or no bucket fills. | 开打 |
| g16 | 3 起，商店、路口、傍晚前 | 有空着的大件和放得进去的小件（问过骨架） | Drag a small item into this big one. | 放进去了 |
| g12 | 3 起，挑一件 | 是给委托挑容器 | Pick an item to carry the delivery. | 挑了 |
| g13 | 3 起，路口 | 手上有委托 | Tap Deliveries to see where it goes. | 打开看了，或走了 |
| g14 | 4 起，选木板 | 有木板可选 | Pick a plank, then pick a zone for it. | 铺了 |
| g18 | 5 起，商店 | 有配件卖，或手上有散件 | Parts change what an item does. Try one. | 装了，或走了 |
| g19 | 8，战斗 | 有钉子 | 开场停一下，见下 | 打完 |

战斗里停一下说的话（头一次出现时停，点一下继续，牌子上也有 Skip）：

- 自己的物品第一次触发：Your {item} just triggered.
- 谁的桶先沾水：Your bucket is in the water. Stay heavier. / Their bucket is filling. Get heavier to stop it.
- 对面第一次减速或封住你：{foe} slowed your {item}. / {foe} froze your {item}.
- 第 8 晚开场：Nails hold the board. Get heavier to pop them.

### 旧 19 条逐条的去留

| 旧编号 | 旧的字 | 现在 |
|---|---|---|
| g01 | Pick a place. Try a shop first | 留，加句号 |
| g02 | Tap an item to buy it | 改：点一下是看说明，买要再点 Buy，所以改成「Tap an item to read it. Then buy it.」 |
| g03 | Drag it to a free slot | 改：买下的东西自己会上架，不用拖。换成往外拖一格（把小课里学的 x2 用一次） |
| g04 | Put the Mouse Trap right of the Wooden Egg | 删：写死两件物品，货架上不一定有 |
| g05 | Tap here to see tonight's rival | 改：傍晚前那页对手的架子本来就摆着，改成点它的物品读说明。白天随时能看这件事挪到第 2 天第一屏（g20） |
| g06 | Fill 3 buckets first to win | 删这句（小课说过了），换成战斗里停三下 |
| g07、g08 | 战后页的两条 | 删：战后页已经没了 |
| g09 | Drag two of the same together | 留，字改得更像一个动作 |
| g10 | Merged! It's a level higher | 删：是一句知识，清早那页说过 |
| g11 | Small text shows what you get | 留，从第 2 天起；原来清早的「帮忙」那页并到这里 |
| g12 | Put the delivery inside an item | 留，字照现在的页面改 |
| g13 | Deliver it on time | 改成指委托单那颗按钮 |
| g14、g15 | 木板两条 | 并成一条 |
| g16 | Small items fit inside big ones | 改成一个动作，指那件大的 |
| g17 | The small one triggers too | 删：是一句知识，清早那页说过 |
| g18 | Parts change what it does | 留，加「Try one.」 |
| g19 | Pop the nails first | 留，改成第 8 晚开场停一下 |

### 清早的说明页

一天一页、一图一句，只说今天多了什么：第 2 天合成，第 3 天放进去，第 4 天木板，第 5 天配件，第 7 天钉子（照旧，带一句怎么准备）。「现在就能试」那行和 Try it 按钮拿掉，怎么做归逐步提示。原来第 2 天连着弹的「装水要重够多」「帮邻居」两页不在清早出：前一条在第 2 天傍晚前指着那句数字说（g21），后一条并到选项的小字那条（g11）。新的一类物品开了那天，清早那页会多一块说它，这是照旧的。

### 怎么验

- `py -3 tools/test_all.py 外壳 开场`：外壳测试两组。`tests/shell/t_lesson.gd` 真开 main.tscn 点 New run 把小课走完（含歪路、Skip、有旧档、设置里重看、机器人不上）；`tests/shell/t_guide.gd` 新档第 1 天照提示一步步做、中途退出重进、Skip 后不再出、第二局不出、旧存档停在第 4 天、带不带引导同种子逐步一样、每条提示的牌子在画面里且不盖它指的东西。
- `py -3 tools/guide/check.py`：真外壳、真按钮、headless 两整局并行（一分半上下）。照提示做的那一局要 16 条全亮过、全收掉、战斗里的几句都停过；不理提示的那一局要照常打完。自动玩每换一屏查一次：提示指的地方不在画面上、牌子盖住它指的东西、出了画面，都记成没过。换了提示数据或界面热区以后跑它。
- `py -3 tools/guide/walk.py 计划.json --res 1280x720,3840x2160`：独立桌面里开真外壳照计划点、拖、截图（不抢焦点、不出声、存档只写临时目录），看画面用。计划里的 `files` 可以先摆一份设置或拷来的旧存档。
- 自动玩多了两个开关：`--guide` 硬开提示，`--follow` 照提示做；报告里的 `guide`、`coach` 记每条哪一屏亮、怎么收的。

---

## 五、试玩 r46 之后改的（12-31）

两位没看过设计的 AI 玩家从新档玩了两天多（截图在 playtest/heavyend-r46/players/laoke、xiaolin）。都学会了怎么赢、为什么往外挂，没人卡住。下面是两人都碰到、照着改了的。第四节里和这一节对不上的，以这一节为准。

### 提示牌

- 规矩从「不盖它指的东西」改成「不盖任何字、任何物品、任何能点的东西」。牌子不再贴着它指的东西：指的东西用橙框圈出来，牌子自己落脚。
- 落脚的地方：各页先试右边说明栏里那张图的位置（那里只有画）。那里有字或被占了，就在全页找离它最近的空处。同一条提示只要原来的位置还空着就不挪。黑条提示亮着时也算占着，牌子让开。
- 只圈不写的两种时候：点了一件货以后（圈 Buy，不挡他正在读的说明）；拖上去以后右边在问「合成／放进去」的时候。
- 牌子变窄变高，字折两三行；最后一行不许只剩一个词（剩了就把行收窄重排）。战斗里那句、输了那一行、Mat 的话框用的是同一个排法。
- 牌子上的 Skip 改成 Hide tips。设置里多一个 Tips 开关，关了能再打开；这一局要是关着的时候开的，打开时从当天补上。
- 战斗里的牌子固定在板子正下方支架那一块；第 8 晚说钉子那句放在两排架子底下正中（支架上那时挂着「还差多少」）。

### 教什么、什么时候教

| 改动 | 现在 |
|---|---|
| 要重够多桶才沾水（g21） | 从第 2 天傍晚挪到第 1 天傍晚，先于看对手那条。字：Buckets only fill if you're this much heavier. 橙框圈住写着那个数的那一句，牌子上有 OK |
| 看今晚的对手（g20） | 从第 2 天挪到第 1 天第二步的路口。字：Tap Rival to see who you fight tonight. |
| 傍晚再教看对手（g05） | 只在白天没打开看过时才出 |
| 战斗里停的几下 | 去掉「触发了」「桶沾水了」。只留：我方的球第一次滚走（Balls roll to the low side. Blocks stay put.）、被减速或封住、第 8 晚钉子 |
| 做过的还在教 | 这一局里做成过那个动作，不管那条当时亮没亮着，都算学会：买、往倍数更高的一段挪、合成、放进大件、铺木板、装配件；打开看过对手、打开过委托单也算。步骤里的 learn 写的就是这个 |
| g02 的字 | Tap an item to read it, then buy it. |

### 小课

- 话跟着桶数走：That's one. Fill three and you win. / That's two. One more. / That's three. You win.，停两秒多再说告别那句。
- 拖到空地：东西弹回，Mat 说 Drop it on a hook.
- 点了 Next 进装桶那一拍：话换成 Now watch your bucket.，不再挂着上一句。
- 桶旁边蹦的大数字不再压对话框（对话框右头收短了）；支架上那块报数的牌子在小课里不画（它会从对话框顶上露半截）。

### 输了看得出为什么

失败框还是那一行，但说这一场真正的原因。骨架在开打那一刻照日志算好存进结算（`RunLossTip.why`），只是一句字，不改胜负、不碰随机数。按下面的先后挑头一条成立的：

| 原因 | 什么时候算 | 那一行怎么写 |
|---|---|---|
| rolled | 我掉的比对面多，但四成以上滚下板或滚到对面去了 | You dropped 606 weight, more than their 371, but 524 of it rolled to their side. |
| held | 我方一件真出力的（掉的占三成以上）被对面减速、封住，折合少触发两次以上 | Their Letter held up your Mud Bucket for 13s, so it triggered 2 fewer times. |
| late | 对面先沾水，两秒以后我才重过它 | They started filling at 24s. You only got heavier at 30s, 6s too late. |
| lighter | 都不是 | 照原来写对面最出力的那件 |

「Try this」跟着原因走：rolled、held 把那一件挪到别的格子真打一遍，更重才说「move X to slot N」，第二行写 Tried it: you end up heavier with it there.；rolled 找不到更好的格子就说加掉方块或泥的物品；late 而且架子没什么可挪可合的，说 get heavy sooner。其余照原来的挑法。合成那条改成「you have Flat Stone twice. Merge them.」，不拿物品名凑复数。

### 怎么验（新增的）

- `tests/shell/t_guide.gd`：做过就不再教（买、合成、放进去、铺板、装配件、往外挪、看对手）；第 1 天第二步教看对手；第 1 天傍晚一定先讲到那个数、橙框圈着它；白天没看过对手傍晚才再教；每条牌子不盖任何字、物品、热区；Hide tips 以后设置里能再打开；战斗里不再停「触发了」「桶沾水了」，停下时牌子不盖物品、画面上的字、控制条。
- `tests/run/t_loss_why.gd`：四种输法各一场固定对局，断言判对了原因，句子里的数和测试自己从日志里数出来的一样，二十个词以内。
- `py -3 tools/guide/check.py`：现在是三整局（照提示做、不理提示、大字号照提示做）。自动玩每换一屏查牌子有没有盖住任何字、物品、热区、说明卡，字有没有折出孤词；战斗里停下时查牌子有没有盖住画面上的字。
- 三种分辨率各跑过一整局真画面（独立桌面）：1280×720、2560×1080 大字号、3840×2160 大字号。

