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
