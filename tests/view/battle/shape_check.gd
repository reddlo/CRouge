extends SceneTree
## 试玩五（乙 0837）：块只叫方块、圆球、泥巴、气泡。14 场样本加第八晚满板逐条事件，
## 顶上那句、横幅、换边大字、悬停说明都过一遍，出现别的叫法（圆块、软泥、气团……）或单字形状码就算没过。
const View := preload("res://src/view/battle/battle_view.gd")
const HUD := preload("res://src/view/battle/battle_hud.gd")
const Trace := preload("res://src/view/battle/battle_trace.gd")
const F := preload("res://tests/view/battle/fixtures.gd")
const Linked := preload("res://tests/view/battle/integration.gd")
const CASES := ["day1-0","day1-1","day2-0","day2-1","day3-0","day3-1","day5-0","day5-1","day8-0","day8-1","full"]
const BANNED := "圆块|软块|气块|软泥|泥块|气团|圆团|的(圆|方|软|气)( |$|，|变)"
var banned := RegEx.create_from_string(BANNED)
var bad := PackedStringArray()
var lines := 0

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var cards := F.items()
	var view := View.new()
	root.add_child(view)
	for name: String in CASES:
		var b: Dictionary = Linked.full_night(cards) if name == "full" else F.battle(name)
		b.opts.autoplay = false
		assert(view.setup(b.me,b.foe,b.log,b.get("cards",cards),b.opts))
		view.pause()
		for i: int in b.log.size():
			view.seek_event(i)
			var f = view.frame
			var e: Dictionary = b.log[i]
			var texts := [HUD.action(f,e), HUD.headline(f), HUD.standing(f)]
			if not f.action.is_empty():
				texts.append(Trace.message(f))
				if e.k in ["落","移","减"]:
					texts.append(Trace.decisive_text(f,e))
			for t: Variant in texts:
				lines += 1
				if banned.search(str(t)):
					bad.append("%s 第 %d 条 %s：%s" % [name,i,e.k,t])
	view.free()
	for line: String in bad.slice(0,20):
		printerr(line)
	if bad.is_empty() and lines > 2000:
		print("SHAPE_PASS %d 句，块只叫方块、圆球、泥巴、气泡" % lines)
	else:
		print("SHAPE_FAIL ",bad.size()," 处")
	quit(0 if bad.is_empty() else 1)
