## 按 1 级卡面把全部物品分「简单、一般、复杂」，写进 data/items_level.json（编号 → 档位），给系统线排头几天的货。
## 卡面变了就重跑：Godot_console --headless --path . --script res://src/cli/rules_items_level.gd [-- --dry]
##   简单：一句或两句，没有「……才生效」这类条件括号，不出现要先学的概念（LEARN）。
##   复杂：三句以上，或有一句超过 28 字（括号不算），或一句里做三件事，或条件括号里还带别的限制。
##   一般：其余。
extends SceneTree

const CatalogT := preload("res://src/rules/catalog.gd")
const PhraseT := preload("res://src/rules/phrase.gd")

## 头几天还没教、念读里第一次见会卡住的概念（统筹 12-27 的乙类）
const LEARN := ["水位", "倍数", "存", "复制", "里面", "快进", "倒退", "委托", "计时", "桶水", "金币", "流掉的水", "流进来的水", "每输"]
const OUT := "res://data/items_level.json"


func _init() -> void:
	var dry := "--dry" in OS.get_cmdline_user_args()
	var cat: RefCounted = CatalogT.default_catalog()
	var ids: Array = cat.items.keys()
	ids.sort()
	var level := {}
	var by_fam := {}
	var total := {"简单": 0, "一般": 0, "复杂": 0}
	for id in ids:
		var texts: Array = PhraseT.item_card(id, 0)["says"].map(func(s): return str(s["text"]))
		var lv := grade(texts)
		level[id] = lv
		total[lv] += 1
		var fam := str(cat.items[id].get("fam", ""))
		if not by_fam.has(fam):
			by_fam[fam] = {"简单": 0, "一般": 0, "复杂": 0}
		by_fam[fam][lv] += 1
	print("全部 %d 件：简单 %d、一般 %d、复杂 %d" % [ids.size(), total["简单"], total["一般"], total["复杂"]])
	var fams: Array = by_fam.keys()
	fams.sort()
	for fam in fams:
		print("  %s：简单 %d、一般 %d、复杂 %d" % [fam if fam != "" else "（无族）", by_fam[fam]["简单"], by_fam[fam]["一般"], by_fam[fam]["复杂"]])
	if not dry:
		var f := FileAccess.open(OUT, FileAccess.WRITE)
		f.store_string(JSON.stringify({"_说明": "1 级卡面的难易（src/cli/rules_items_level.gd 生成，卡面变了重跑）：简单、一般、复杂。", "level": level}, " ", true) + "\n")
		print("写了 " + OUT)
	quit(0)


static func grade(texts: Array) -> String:
	var sentences: Array = []
	for t in texts:
		for part in str(t).split("。", false):
			sentences.append(part + "。")
	var cond := false
	var learn := false
	var hard := sentences.size() >= 3
	for s in sentences:
		var text: String = s
		if text.contains("才生效"):
			cond = true
			for m in RegEx.create_from_string("（([^）]*)）").search_all(text):
				if m.get_string(1).contains("才生效") and m.get_string(1).contains("，"):
					hard = true
		for w in LEARN:
			if text.contains(w):
				learn = true
		if PhraseT.core_len(text) > PhraseT.MAX_CHARS or text.count("，") + text.count("；") >= 3:
			hard = true
	if hard:
		return "复杂"
	if sentences.size() <= 2 and not cond and not learn:
		return "简单"
	return "一般"
