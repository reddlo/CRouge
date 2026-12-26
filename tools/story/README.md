# 剧情数据检查

```
py -3 -X utf8 tools/story/check.py           全部查，零错误才算交
py -3 -X utf8 tools/story/check.py --draft   写到一半：数量不够只算提醒
```

| 文件 | 管什么 |
|---|---|
| `check.py` | 场面：格式、字数上限、动词、线索、段数 |
| `check_more.py` | 托付、招呼、引导、词条；写死的物品还在不在物品表里（物品线交新名单后重跑就行） |
| `gate.py` | 文字闸（06 第 10 节的词、句式、票数、破折号、省略号） |
| `schema.py` | 名单、地点、上限、配额、托付编号 |

数据格式见 `docs/design/06-world-and-story.md` 第 7.3 节；动词表在 `data/story/verbs.json`。

## 推之前要跑的

```
py -3 -X utf8 tools/story/check.py              零错误
py -3 -X utf8 tools/story/test_review2.py       全过
py -3 -X utf8 tools/story/test_gate.py          全过
```

改了 `data/foes` 的招（trick）以后，再真打一遍，看招和真打对不对得上（引擎线的 `src/cli/rules_trick.gd`，每套打 20 场，约十分钟）：

```
Godot_v4.8-stable_win64_console.exe --headless --path . --script res://src/cli/rules_trick.gd
Godot_v4.8-stable_win64_console.exe --headless --path . --script res://src/cli/rules_trick.gd -- --only=d4-14 --all
```

末行「对不上 0 套」才算过；野物按天写成 `yeyazi@3`。招要写这一档最常做的那件事，条件太少见的（二十场碰不上一次）不写。check_foes 只查字面（字数、点名、到★的「不碰你」），对不对得上靠这一步。

## 大白话总检查（各条线推之前都跑）

```
py -3 -X utf8 tools/story/plain.py --summary        扫 data 和 src，每个文件报条数
py -3 -X utf8 tools/story/plain.py data/items       只扫某个目录，逐条报：在哪、哪个词、换成什么
```

依据 docs/design/15-plain-text.md 第三节换词表：左边的词出现在任何给玩家看的字符串里就报错，零条才算过。
只查给玩家看的字（json 跳过编号、说明、flag 名；.gd 只看字符串，跳过注释、push_error、print 和 src/cli）。
居民名字先抠掉再查；单字的词只按术语写法查。表外的新怪词，加进 BANNED 并写信给统筹补进 15 的表。
