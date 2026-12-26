## 手写的 text 和自动生成的卡面对不对得上：手写里没提到的动作、手写提到而效果里没有的动作，列成清单。
## 以自动的为准（试玩二第 17 条）。写到 tests/rules/text_mismatch.md。
##   Godot_console --headless --path . --script res://src/cli/rules_text_diff.gd
extends SceneTree

const CatalogT := preload("res://src/rules/catalog.gd")
const PhraseT := preload("res://src/rules/phrase.gd")

const WORDS := {
	"fall": "落", "glue_fall": "落", "fall_as": "落", "grow": "裹|落|加", "gas": "气|顶", "dump": "倒|吐",
	"stash": "攒|存|收", "swallow": "吞", "knock": "敲|砸|掉", "push": "推|扫|滑|撞|挪", "turn": "变|磨|压实|碾|成",
	"nail": "钉", "crack": "劈|裂", "gather": "归|并", "swap": "换", "prick": "戳|破", "rollall": "震|滚",
	"again": "再落|一遍", "boost_next": "加重|重|下一块", "boost_all": "加重|重|每块", "speed": "快",
	"tag": "算有|沿|尖|长|招|容|滑", "copy": "照|学", "pour": "灌|浇|倒给|分", "drain": "抽|吸", "goo": "糊",
	"lid": "盖", "open": "敞|撬|开", "wipe": "抹|擦", "cut": "断|洒", "rush": "抢|多舀", "arm_up": "臂|算|远|垫",
	"arm_down": "臂|算|近|垫", "tide": "水面|涨|压", "roll_out": "挪|滚|外", "roll_clock": "滚", "stack_on": "摞|高",
	"mortar": "钉|灰", "fish": "捞", "gas_drift": "吹", "hurry": "催", "deepen": "舀|格|深", "prop": "沾水|多压|撑",
	"seat": "座|落", "pin": "按", "weaken": "轻", "carry": "捎|搬|背|运", "hand": "递|收|给", "puff": "气|吐",
	"lend": "借|债", "shake": "抖|晃|摇"}


## 手写里出现就该有这个动作的说法（取严一点，少误报）
const EXTRA := {"goo": "糊住", "lid": "盖住", "open": "敞开", "pour": "灌", "swallow": "吞", "crack": "劈|裂开",
	"nail": "钉住", "copy": "照着|照做", "fish": "捞", "hurry": "催", "carry": "捎到", "pin": "按住"}


func _init() -> void:
	var cat: RefCounted = CatalogT.default_catalog()
	var ids: Array = cat.items.keys()
	ids.sort()
	var rows := PackedStringArray()
	var n := 0
	for id in ids:
		var it: Dictionary = cat.items[id]
		if it.get("main", "") == "白板":
			continue
		var text: String = str(it.get("text", ""))
		var kinds := {}
		for ab in it["abil"]:
			for act in ab["do"]:
				kinds[act["a"]] = true
		var missing := PackedStringArray()
		for k in kinds:
			if WORDS.has(k) and not _has(text, WORDS[k]):
				missing.append(k)
		var extra := PackedStringArray()
		for k in EXTRA:
			if not kinds.has(k) and _has(text, EXTRA[k]) and not _covered(text, kinds, k):
				extra.append(k)
		if missing.is_empty() and extra.is_empty():
			continue
		n += 1
		var auto := PackedStringArray()
		for l in PhraseT.item_lines(id, 0):
			auto.append("%s：%s%s%s" % [l["on"], l["do"], "（%s）" % l["to"] if l["to"] != "" else "", "　" + l["limit"] if l["limit"] != "" else ""])
		rows.append("| %s `%s` | %s | %s | %s | %s |" % [it["name"], id, text.replace("|", "／"), " ".join(missing), " ".join(extra), "；".join(auto)])
	var out := "# 手写 text 和自动卡面对不上的清单\n\n以自动生成的卡面为准（试玩二第 17 条）。「没提到」是效果里有、手写里找不到说法的动作；「多出来」是手写提到、效果里没有的动作。按关键字比，会有误报，逐条看。生成：`src/cli/rules_text_diff.gd`。\n\n共 %d 件。\n\n| 物品 | 手写 | 没提到 | 多出来 | 自动卡面（薄档） |\n|---|---|---|---|---|\n" % n
	out += "\n".join(rows) + "\n"
	var f := FileAccess.open("res://tests/rules/text_mismatch.md", FileAccess.WRITE)
	f.store_string(out)
	print("对不上 %d 件，写到 tests/rules/text_mismatch.md" % n)
	quit()


static func _has(text: String, words: String) -> bool:
	for w in words.split("|"):
		if text.contains(w):
			return true
	return false


## 多出来的关键字可能是别的动作的说法（比如「倒给」是灌），已经有覆盖它的动作就不报。
static func _covered(text: String, kinds: Dictionary, k: String) -> bool:
	for other in kinds:
		if WORDS.has(other) and other != k:
			for w in WORDS[k].split("|"):
				if w in WORDS[other].split("|"):
					return true
	return false
