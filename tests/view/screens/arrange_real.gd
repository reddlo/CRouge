extends SceneTree
## 14 第 6 条真局验：自动玩家走到各天，把架上、背囊里每一件拖到每一格，界面算出的动作
## （空格 move、占着 arrange）骨架都要收，预览和真做结果一致，拖到的那件真落在那一格（整排挤不开时除外）。
## 要全局类表，只在 check.py --live 的副本里跑。
const Shelf := preload("res://src/view/screens/shelf.gd")
var bad := 0
var tried := 0
var landed := 0
var kinds := {}

func _initialize() -> void:
	for seed_value: int in [3,7,11]:
		_play(seed_value)
	print("ARRANGE 拖了 %d 次，落在目标格 %d 次，带的件：%s" % [tried,landed,kinds.keys()])
	print("ARRANGE_PASS" if bad == 0 and tried > 200 else "ARRANGE_FAIL %d" % bad)
	quit(1 if bad else 0)

func _play(seed_value: int) -> void:
	var state: Dictionary = RunFlow.new_run(seed_value,"plain",0,{})
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	for step: int in 160:
		var v: Dictionary = RunFlow.view(state)
		# 第二天起把架上最外那件当成借来的（只借今晚），一起拖。
		if int(v.top.get("day",0)) >= 2 and not state.shelf.is_empty() and not state.shelf.any(func(h: Dictionary) -> bool: return h.get("tonight_only",false)):
			state.shelf[-1]["tonight_only"] = true
			v = RunFlow.view(state)
		if v.phase in ["map","shop","rack"] and v.get("can",[]).has("move"):
			_drag_all(state,v)
		if v.phase == "end":
			return
		var a: Dictionary = {"do":"news_read"} if not v.top.get("news",[]).is_empty() else _choose(v,rng)
		var r: Dictionary = RunFlow.act(state,a)
		if not r.ok:
			r = RunFlow.act(state,{"do":"next"} if v.phase != "shop" else {"do":"leave"})
			if not r.ok:
				return
		state = r.state

## 不靠命令行那套自动玩家：能买就买（让架子满起来），其余照最先能做的走。
func _choose(v: Dictionary, rng: RandomNumberGenerator) -> Dictionary:
	var can: Array = v.get("can",[])
	match str(v.phase):
		"map":
			return {"do":"go","i":int(v.body.options[rng.randi()%v.body.options.size()].i)}
		"shop":
			for i: int in v.body.goods.size():
				if v.body.goods[i].get("ok",false):
					return {"do":"buy","i":i}
			return {"do":"leave"}
		"event":
			for c: Dictionary in v.body.get("choices",[]):
				if c.ok:
					return {"do":"choose","i":int(c.i)}
		"pick","end":
			if can.has("pick") and not v.body.get("options",v.body.get("pick",[])).is_empty():
				return {"do":"pick","i":int(v.body.get("options",v.body.get("pick",[]))[0].get("i",0))}
		"plank":
			if can.has("lay"):
				return {"do":"lay","i":0,"seg":1}
		"wild","rack":
			if can.has("fight"):
				return {"do":"fight"}
		"handle":
			return {"do":"pick","i":0}
	return {"do":"next"}

func _drag_all(state: Dictionary, v: Dictionary) -> void:
	var rack := Shelf.new()
	rack.setup(v)
	for card: Dictionary in rack.owners:
		if card.get("tonight_only",false):
			kinds["只借今晚"] = true
		if card.get("belly") is Dictionary and str(card.belly.get("kind","")) == "托付":
			kinds["托付"] = true
		kinds["%d 格" % int(card.cells)] = true
		for at: int in range(1,rack.count+1):
			var spot: Dictionary = rack.place(card,at)
			if spot.why != "":
				continue
			tried += 1
			var p: Dictionary = RunFlow.preview(state,spot.action)
			var r: Dictionary = RunFlow.act(state,spot.action)
			if not p.ok or not r.ok or p.error != r.error:
				bad += 1
				if bad <= 8:
					printerr("骨架不收 ",spot.action," 预览 ",p.error," 真做 ",r.error)
				continue
			var after: Dictionary = RunShelf.get_item(r.state,int(card.uid))
			if int(after.get("cell",0)) == at:
				landed += 1
