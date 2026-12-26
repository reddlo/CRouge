# 契约七：剧情数据能用的键

剧情数据（data/story）写什么、代码认什么，以这份为准。不认识的键一律当不满足，并 `push_error`；测试里出现一次就算没过。不许静默跳过，更不许把提示印给玩家。

归属：**系统**＝功能系统线（scenes_data.gd、map.gd、foes.gd、words.gd、run_end.gd、meta 相关）；**骨架**＝骨架线（verbs.gd、away.gd、events.gd、later.gd、cards.gd）；**剧情**＝data/story、tools/story。

## 一、场面条件（系统）

- `when`：原有的照旧；补实现 `debt`（"grown" 欠条已长出、"any" 有欠）、`away_at`（"<谁>" 有东西存在他那儿）、`pick_lines`（白名单）。
- `when.open`：`"merge"`、`"nest"`、`"quest"`、`"plank"`、`"lining"`，按 `RunRules.unlocked` 判断，没开的不出；场面和招呼（barks.json）都认（第三轮试玩，14 第三节）。
- `history.last_ending`：`["is","<结局 id>"]`，比上一局的结局，id 用 settle、moved、household、tonight、flat。
- 物品筛选（`when.shelf` 的 count、`bind` 的 filter）：`nights_min`（上过至少 n 晚架）、`expired`（1，肚里有过托付过期）。不再用「长死」。
- `bind`：`"optional": true` 挑不到绑成 0，用到它的选项压暗，写「手里没有」；`pick:"away_item"` 加 `from:"away"` 加 `filter:{"to":"<谁>"}`。

## 二、选项（骨架）

- `need`：`no_debt`、`debt_payable`、`has_away`、`quest_left:{"who":"$q","min":2}`。
- `now`：`repay`（true 用钱还清，"$x" 整件抵账）、`recall`（"$x" 取回）；`gain_item.from` 加 `"last_shelf"`（上一局结局一散在晒场的那几件，局末存最沉三件进 meta，没有就压暗；存的那半由系统在 run_end 做）。
- `later.after`：加 `due_eve:$q`（托付到期前一天清早）。

## 三、托付收件人

- `to_else:[{to,deliver}]`：收件人这局不在，按顺序取第一位在场的，用他那份话。选人在 map.gd（系统），念话在 events.gd（骨架）。
- `to:"任选"`：交的时候让玩家挑一位在场的（骨架）。
- `to:"$old.quest_to"`、`dent:"$old.quest_dent"`：从存档那一局填（系统在 words.gd 给取值函数，骨架调）。
- 场面里收件人不在的，只压暗那一项，写「某某这一局没来」，整段照出（系统）。

## 四、占位符（系统，words.gd）

除 `bind` 的变量外只有这些：dianzi_n、dianzi_gap（封口和垫子两个数的真差）、fengkou_n、report、report_item、knots、handle_nights、flaw_nick、foe、next_foe、next_trick、vote:N、old.run、old.ate、old.lost_night、old.lost_to、old.quest_to。缺数据的那一句整句不出，不许拿「那件」顶。`choose` 的变量选完再填。

## 五、又见面了

- 场面字段 `again:[{"last":[0],"stage","lines"}…]`：meta 记每段上回选的第几项（0 起），再出时按上回那项换掉 `stage` 和 `lines`，选项照旧；没记录的老存档走 `seen_again`。
- 骨架在选完时把序号交给系统给的函数记进 meta，挑哪一版由系统在 scenes_data.gd 做。`fengkou_bundle` 的 `repeat.from_4th` 保留。

## 六、名单 data/run/story_keys.json

由系统线写一个生成脚本导出，`when`、`history`、`filter`、`bind`、`fill` 取自己文件里的常量；`need`、`do`、`after`、`until` 取骨架线在 verbs.gd、later.gd 里写成的常量表。格式：
`{"v":1,"when":{键:取值},"history":{…},"filter":{…},"bind":{"pick":[],"from":[]},"need":{动词:取值},"do":{动词:取值},"after":["next_morning","meet:",…],"until":[],"fill":[]}`
取值：null 不查；数组是允许值；"int" "bool" "str" 查类型；对象按子键再查一层；`after` 里冒号结尾的是前缀。
测试：重新生成一遍和库里的一致；tools/story/check.py 按它查全部剧情数据。

## 七、打听明晚的对手（系统，foes.gd）

花钱问到的必须是真的。第一次有人问起时就把明晚的对手抽定，存进状态，第二天直接用它，之后再问也是同一位；剧情里换对手的开关盖过它。`{next_foe}` 是名字，`{next_trick}` 是他战前那句招，没有招就整句不出。没问过的照旧当天抽，随机流的次序不变，旧存档照样能接着打。最后一晚的封口不走这里。
