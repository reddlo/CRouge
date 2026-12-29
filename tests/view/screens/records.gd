extends RefCounted
## 主场景验收存档。起局后只用 RunFlow.act 走到需要的地方，绝不直接改钱、档、格子或托付。
const Real := preload("res://tests/view/screens/real.gd")
const NAMES := ["buy","full","move","nest","swap","lay","star","parcel","lining","trick","full-poor","flaw","jia","first","ding","learner","merge-shelf","merge-reverse","jia-shelf","merge-bag"]
static var history: Array = []

static func example(id: String) -> Dictionary:
	history = []
	var s: Dictionary
	match id:
		"merge-shelf","merge-reverse","merge-bag","jia-shelf":
			return bag_pair(id)
		"buy","move","star","nest":
			s = Real.stall("")
			if id == "buy":
				return scenario(s,["good0"],"buy",{"do":"buy","i":0})   # 17：点一件才选中，停上去不算
			if id == "move":
				return scenario(s,["own1","@cell5"],"cell5",{"do":"move","uid":1,"cell":5})
			return buy_second(s,id)
		"swap","lining":
			Real.steps = []
			s = Real.service("real-"+id)
			return scenario(s,Real.steps,"accept",{})
		"first","ding","learner":
			return first_evening(id)
		"trick":
			s = Real.evening("")
			return scenario(s,[],"",{})
		"jia":
			return jia_pair()
		"flaw":
			return strip()
		"full","full-poor","lay","parcel":
			return travel(id)
	push_error("没有验收场景 "+id)
	return {}

static func scenario(s: Dictionary, steps: Array, commit: String, action: Dictionary) -> Dictionary:
	return {"state":s,"steps":steps,"commit":commit,"action":action,"history":history.duplicate(true)}

static func buy_second(s: Dictionary, id: String) -> Dictionary:
	var verb: String = "merge" if id == "star" else "nest"
	for i: int in s.now.goods.size():
		var r: Dictionary = RunFlow.act(s,{"do":"buy","i":i})
		if not r.ok or r.state.shelf.size() < 2:
			continue
		var other: Dictionary = r.state.shelf[1]
		var action: Dictionary
		if verb == "merge":
			if other.id != s.shelf[0].id or other.tier != s.shelf[0].tier:
				continue
			action = {"do":"merge","a":1,"b":int(other.uid),"dents":[]}
		else:
			action = {"do":"nest","uid":1,"into":int(other.uid)}
		var result: Dictionary = RunFlow.act(r.state,action)
		if result.ok:
			history.append({"do":"buy","i":i})
			if verb == "merge":   # 主人 12-27：一样的两件拿起来放上去就合（不丢东西时不问）；先悬停看右侧预览
				return scenario(r.state,["own1","@own%d" % other.uid],"own%d" % other.uid,action)
			return scenario(r.state,["own1","own%d" % other.uid],verb,action)
	push_error("种子 1 的货换了，没找到 "+id)
	return {}

static func bag_pair(id: String) -> Dictionary:
	var sample: Dictionary = example("jia" if id == "jia-shelf" else "star")
	var both: bool = id == "merge-bag"
	var s: Dictionary = sample.state
	var first: int = 2 if id == "merge-reverse" else 1
	for uid: int in ([1,2] if both else [first]):
		var act := {"do":"bag","uid":uid}
		s = Real.advance(s,act)
		history.append(act)
	return scenario(s,["own1","@own2"],"own2",{"do":"merge","a":1,"b":2,"dents":[]})

static func first_evening(id: String) -> Dictionary:
	var handle: String = "ding" if id == "ding" else "plain"
	var meta := {"runs":0} if id == "learner" else {"runs":5,"unlocked":["plain","ding"]}
	for seed_value: int in range(1,221):
		var s: Dictionary = RunFlow.new_run(seed_value,handle,0,meta)
		if id == "first" and s.tonight.name != "漏网":
			continue
		history = []
		for step: int in 18:
			if s.phase == "rack":
				return scenario(s,[],"",{})
			var a: Dictionary = stock(s) if s.phase == "shop" and s.shelf.size() < 3 else walk(s,id)
			var r: Dictionary = RunFlow.act(s,a)
			if not r.ok:
				break
			history.append(a)
			s = r.state
	push_error("没找到第一天的对手 "+id)
	return {}

static func strip() -> Dictionary:
	for seed_value: int in range(1,151):
		var s: Dictionary = RunFlow.new_run(seed_value,"plain",0,{"runs":5})
		for op: Dictionary in s.now.options:
			if op.kind != "摊子" or op.who != "倒倒":
				continue
			var go := {"do":"go","i":op.i}
			var stall: Dictionary = RunFlow.act(s,go).state
			for i: int in stall.now.goods.size():
				var buy := {"do":"buy","i":i}
				var r: Dictionary = RunFlow.act(stall,buy)
				if not r.ok:
					continue
				var view: Dictionary = RunFlow.view(r.state)
				for c: Dictionary in view.shelf.items:
					if c.flaw == null:
						continue
					var action := {"do":"unflaw","uid":int(c.uid)}
					if RunFlow.preview(r.state,action).ok:
						history = [go,buy]
						return scenario(r.state,["service","unflaw"],"accept",action)
					break
	push_error("没找到有毛病可卸的物品")
	return {}

static func travel(id: String) -> Dictionary:
	var seeds: Array = range(1,51)
	var first: int = {"full":3,"full-poor":3,"lay":1,"parcel":11}[id]
	seeds.erase(first)
	seeds.push_front(first)
	for seed_value: int in seeds:
		history = []
		var s: Dictionary = RunFlow.new_run(seed_value,"plain",0,{"runs":5})
		for step: int in 110:
			var stop: Dictionary = reached(s,id)
			if not stop.is_empty():
				return stop
			var a: Dictionary = walk(s,id)
			if a.is_empty():
				break
			var next: Dictionary = RunFlow.act(s,a)
			if not next.ok:
				break
			history.append(a)
			s = next.state
	push_error("给定种子没有走到 "+id)
	return {}

static func reached(s: Dictionary, id: String) -> Dictionary:
	if id.begins_with("full") and s.phase == "shop" and RunShelf.free_cells_total(s) == 0:
		for i: int in s.now.goods.size():
			var g: Dictionary = s.now.goods[i]
			if g.sold or (int(g.price) > int(s.money)) != (id == "full-poor"):
				continue
			var action := {"do":"buy","i":i}
			var test: Dictionary = RunFlow.act(s,action)
			if not test.ok and test.error.contains("No free slot"):
				return scenario(s,["good%d" % i],"buy",action)
	if id == "lay" and s.phase == "plank":
		for i: int in s.now.options.size():
			for seg: int in [2,1,3]:
				var action := {"do":"lay","i":i,"seg":seg}
				if RunFlow.act(s,action).ok:
					return scenario(s,["plank%d" % i,"@seg%d" % seg],"seg%d" % seg,action)
	if id == "parcel" and s.phase == "pick":
		for i: int in s.now.options.size():
			var action := {"do":"pick","i":i}
			var r: Dictionary = RunFlow.act(s,action)
			if r.ok and not r.state.quests.is_empty():
				return scenario(s,["@pick%d" % i],"pick%d" % i,action)
	return {}

static func walk(s: Dictionary, id: String) -> Dictionary:
	match s.phase:
		"map":
			if id.begins_with("full") and (s.money <= 3 or (s.step == 3 and s.day > 1)):
				for option: Dictionary in s.now.options:
					if option.kind == "小板":
						return {"do":"go","i":option.i}
			if id == "parcel":
				for op: Dictionary in s.now.options:
					if op.pay.has("offer") or op.pay.get("scene","") == "tutorial_menkan":
						return {"do":"go","i":op.i}
			return {"do":"go","i":0}
		"shop":
			if id.begins_with("full"):
				return stock(s)
			return {"do":"leave"}
		"wild":
			return {"do":"fight" if id.begins_with("full") else "leave"}
		"plank":
			return {"do":"leave"}
		"rack":
			return {"do":"fight"}
		"event":
			if not s.now.get("chosen",false):
				return {"do":"choose","i":0}
		"battle","result","night":
			pass
		_:
			return {}
	return {"do":"next"}

static func stock(s: Dictionary) -> Dictionary:
	var budget: int = RunDay.spendable(s)
	var cost: float = INF
	var chosen := {"do":"leave"}
	for i: int in s.now.goods.size():
		var g: Dictionary = s.now.goods[i]
		if g.sold or int(g.price) > budget:
			continue
		var n: int = int(RunData.item(g.id).cells)
		var value: float = float(g.price)/(n if RunShelf.free_cell(s,n) > 0 else 1)
		if value >= cost:
			continue
		var a := {"do":"buy","i":i}
		if RunFlow.act(s,a).ok:
			cost = value
			chosen = a
	return chosen

## 合成开局：同类型、同大小、同等级的异名两件能合。物品表会改，按种子找一家摊上有这样一件的，买下来再合。
static func jia_pair() -> Dictionary:
	for seed: int in range(3,60):
		var jia := RunFlow.new_run(seed,"jia",0,{"runs":5,"unlocked":["plain","jia"]})
		var opened: Dictionary = RunFlow.act(jia,{"do":"go","i":0})
		if not opened.ok or opened.state.get("now",{}).get("goods") == null:
			continue
		for i: int in opened.state.now.goods.size():
			var bought: Dictionary = RunFlow.act(opened.state,{"do":"buy","i":i})
			if not bought.ok or bought.state.shelf.size() < 2:
				continue
			var a: Dictionary = bought.state.shelf[0]
			var b: Dictionary = bought.state.shelf[1]
			if a.id == b.id:
				continue
			var action := {"do":"merge","a":int(a.uid),"b":int(b.uid),"dents":[]}
			if RunFlow.act(bought.state,action).ok:
				history = [{"do":"go","i":0},{"do":"buy","i":i}]
				return scenario(bought.state,["own%d" % int(a.uid),"@own%d" % int(b.uid)],"own%d" % int(b.uid),action)
	push_error("合成开局找不到能合的异名两件")
	return {}
