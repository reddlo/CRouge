# 物品改名 21 件（12-27，编号、规则、数值都不动）

按 `origin/reddlo/v2-engine` 的 `docs/design/items/art/batches/renames.md`（3956141f）改。改动的是 `data/items` 里的 name、thing、flavor：
- 装球袋改「鱼竿」，不叫表里原写的漏勺，因为漏勺和 `loushao` 重名；
- 斗边板改「栅栏」。

thing 照表抄，斗里的水照规矩写成「多装一桶」，不写「舀一瓢」。

| 编号 | 旧名 | 新名 | 新闲话（旧闲话） |
|---|---|---|---|
| `shiziweng` | 卵石瓮 | 沙漏 | 碰一下，我记一粒。（我记着呢。） |
| `kongtanzi` | 空坛子 | 肥皂碗 | 一吹就飘过去了。（空的才浮得起来。） |
| `tuoyouping` | 油瓶 | 行李卷 | 替人背的，越背越沉。（不是它的，它也抱着。） |
| `jianghu` | 浆糊碗 | 喷筒 | 对准了，一推。（贴上就别想走。） |
| `xuanhu` | 悬壶 | 鸟笼 | 笼子一晃，它就蹦。（歪一下，响一下。） |
| `yulou` | 鱼篓 | 鱼罩 | 扣住了，别想跑。（只收，不退。） |
| `doudi` | 装球袋 | 鱼竿 | 掉下去的，我先钓着。（掉下去的，先算它的。） |
| `zhulandashui` | 漏篮 | 漏斗 | 接得住，留不住。（打上来过水，没留住。） |
| `kualan` | 挎篮 | 饭盒 | 三层都装满，提梁就歪。（买多了，就往下坠。） |
| `nidou` | 泥兜 | 铁锹 | 铲一锹，掉一路。（抬一路，掉一路。） |
| `maoxiantuan` | 毛线团 | 纺锤 | 转一圈，粗一圈。（绕着绕着就大了。） |
| `huojie` | 绳结 | 船锚 | 你一沉，我就坠。（一扯就开。） |
| `tiaoshuitong` | 挑水桶 | 翻斗 | 一歪就倒，倒给隔壁。（晃一路洒一路。） |
| `qiangxianlou` | 抢险篓 | 石笼 | 先堵上再说。（先搬再说。） |
| `fushuipiao` | 浮勺 | 荷叶 | 水涨一寸，我高一寸。（水到哪，它到哪。） |
| `biandan` | 扁担 | 竹筏 | 这头放，那头也放。（两头都得顾着。） |
| `tiaozi` | 挑子 | 雪橇 | 前头自家的，后头捎的。（两头都不能歪。） |
| `taigang` | 抬杆 | 跳板 | 你一压，我就挑。（你说东它说西。） |
| `douyanban` | 斗边板 | 栅栏 | 围高一截，谁都别想快。（慢慢来。） |
| `poluozi` | 笸箩 | 针线筐 | 线头一扯，我就翻。（翻一翻，总有用得上的。） |
| `chuanlu` | 船橹 | 船桨 | 船没了，我接着划。（摇一下，水就动了。） |

## 别处的旧名

- **已改**：
  - `data/foes` 6 个文件里对手的「搭手」说明和两句台词。漏网那句「空坛子在底下接着呢」改成「肥皂碗冒着泡呢。你那头，轻着点吧。」押东西那句改成「拔河绳和栅栏」。
  - 测试样例：`tests/fixtures/views/end*.json`、`tests/view/battle/all_impacts.json`、`tests/systems/test_day.gd`。
  - 源码注释：竹筏的托付挂钩、船锚的主语合并。
  - `tools/story/plain.py` 的注释。
- **data/story（剧情线在改，只列不动）**：只剩 4 处，都是普通字眼，不指物品，不用改。
  - `quests/dini.json` 的「泥兜在网底」：「兜」是动词。
  - `quests/youyudi.json`、`scenes/liangpian_pair_sale.json`、`scenes/meichai_wrapped.json` 的「绳结」：包货的绳结。
- **没动**：
  - docs、art 下的旧文档和画图脚本，是历史记录，归画图线。
  - `tests/rules/text_mismatch.md`，是旧报告。
  - `tests/rules/frozen`，嵌的是初版定义，按规定不随物品表变。
  - quiz 自造的「扁担块」。

## 查重名

新名字和 324 件物品、居民、木板、配件、强化、缺陷都没有重名。全表物品名也没有重名。

## 老存档、图鉴、往局架子

- 存档和跨局记录（见过的、往局阵容）只存编号，名字每次按物品表现取。
- `tests/shell/t_save.gd` 新加了 `renamed_items_show_new_names`：存一局再读回来，卡上是新名字；跨局记录里的往局阵容、图鉴见过的，读回来也是新名字。
- `tests/shell/old_saves` 这些真存档里只有编号，没有存名字。

## 两份实现和 renamed.json

- **两份实现**：规则代码不用改，名字只用于显示。`cross_cases.json`、`tests/fixtures/battles` 已按新数据重出，两份实现逐行比 0 差错。
- **renamed.json**：内容不用动，因为编号没变。
- **tools/export/renamed.py 必须改**：它按「编号相同、名字也相同」认同一件，名字一改，就把这 21 件当成删掉了，读旧包存档会拒收。已把 21 件登记进 `SAME`（原地改名）。
- **还有一个坑**：旧包里删掉的 `shalou` 也叫沙漏，会被按名字认成新沙漏 `shiziweng`。已加 `GONE` 让它照旧记成删掉。`renamed.py --check` 通过。
