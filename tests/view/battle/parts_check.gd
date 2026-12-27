extends SceneTree
const Detail := preload("res://src/view/common/item_card.gd")
const Replay := preload("res://src/view/battle/battle_replay.gd")
const F := preload("res://tests/view/battle/fixtures.gd")
var errors := PackedStringArray()

func _initialize() -> void:
	_run.call_deferred()

func check(ok: bool, label: String) -> void:
	if not ok:
		errors.append(label)

func _run() -> void:
	var example := {"id":"gundan","name":"滚蛋","cell":8,"tier":1,"terms":["圆球","减速","固定"],
		"lines":[{"on":"每 5 秒","do":"落圆块 8（出七成力）","to":"梢段 ×3"}],
		"belly":null,"patched":{"mouth":null,"lining":null,"bottom":null},"dents":[]}
	var screen := Detail.new()
	root.add_child(screen)
	screen.setup(example)
	await process_frame
	for i: int in 5:
		check(not screen.slot_rect(i).has_area(),"空改件还在画 "+str(i))
	check(screen.get("_notes") is Array and screen.get("_notes").size()==2,"卡底没给两条正经释义")
	check(Detail.Copy.effect({"do":"落圆块 8"},{"do":"落圆块 11"})=="落圆块 8","还在用原数")
	check("出七成力" in screen._lines[0],"没保留引擎给的原因")
	example.patched.mouth = {"name":"铜口","text":"每 2 秒"}
	example.patched.bottom = {"name":"石头底","text":"落方块 9"}
	example.belly = {"kind":"套","name":"滚蛋","text":"会跟着落圆块 7","id":"gundan"}
	example.dents = [{"id":"yan","name":"沿","text":"圆块滚不出去"}]
	screen.setup(example)
	await process_frame
	check(not screen.slot_rect(1).has_area() and screen.slot_rect(0).has_area(),"有口无壁")
	check("每 2 秒" in screen.slot_text(0) and "落方块 9" in screen.slot_text(3),"换口或底没写作用")
	check("落圆块 7" in screen.slot_text(2) and "滚不出去" in screen.slot_text(4),"肚痕没写作用")
	_replay(example)
	if errors:
		print("PARTS_FAIL ",errors)
	else:
		print("PARTS_PASS 空口壁肚底痕不占位，换件带字，实算保留原因，套件与空肚可复用")
	quit(int(not errors.is_empty()))

func _replay(card: Dictionary) -> void:
	var b := F.extra()
	b.opts.me_cards = [card]
	b.me.items[0].inner = {"id":"gundan","tier":0}
	var game := Replay.new()
	assert(game.setup(b.me,b.foe,b.log,F.items(),b.opts))
	check(game.cards["0:8"].belly.get("text")=="会跟着落圆块 7","重放丢了套件作用")
	card.belly = null
	b.me.items[0].erase("inner")
	assert(game.setup(b.me,b.foe,b.log,F.items(),b.opts))
	check(game.cards["0:8"].belly==null,"复用遗留套件")
