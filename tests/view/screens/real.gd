extends RefCounted
## 只在 --live 导入副本内使用。截图和输入验证都调实局的 view、preview。
## 商品、买卖、散装衬、换口和傍晚前从种子开局。其他场景用本局物品定向安排前置条件。
const PAGES := ["real-shop","real-buy","real-shift","real-sale","real-merge","real-nest","real-swap",
	"real-lining","real-rack","real-foe","real-quest","real-bag","real-deliver","real-quest-card"]
static var steps: Array = []

# 专项排版。用阵容表原样摆上架，再让 RunFlow 出卡，不给界面补算数字。
static func challenge(team: Dictionary) -> Dictionary:
	var s := RunFlow.new_run(1,"plain",0,{"runs":5})
	s.day = int(team.day)
	s.phase = "rack"
	s.now = {"kind":"rack"}
	s.tonight = {"name":team.who,"kind":"住户","origin":"住户。最低处那一家。" if team.day == 8 else "住户",
		"line":team.line,"trick":team.trick,"items":RunFoes.lay(team.items),"hint":team.get("hint","")}
	return RunFlow.view(s)

static func preview(action: Dictionary, state: Dictionary) -> Dictionary:
	var copy: Dictionary = state.duplicate(true)
	var result: Dictionary = RunFlow.preview(state,action)
	if copy != state:
		push_error("预览改变了局面 "+str(action))
	print(action," 预览 ",result)
	return result

static func page(id: String) -> Dictionary:
	steps = []
	var s: Dictionary
	match id:
		"real-shop","real-buy","real-shift","real-sale":
			s = stall(id)
		"real-merge","real-nest":
			s = pair(id)
		"real-swap","real-lining":
			s = service(id)
		"real-rack","real-foe":
			s = evening(id)
		_:
			s = delivery(id)
	var v: Dictionary = RunFlow.view(s)
	v.preview = preview.bind(s)
	print(id," 种子 ",s.seed," 顶栏 ",v.top," 托付 ",v.quests," 实数 ",v.shelf.live)
	return v

static func advance(s: Dictionary, action: Dictionary) -> Dictionary:
	var result: Dictionary = RunFlow.act(s,action)
	if not result.ok:
		push_error("实局样本 "+str(action)+" 被拒绝 "+result.error)
	return result.state

static func stall(id: String) -> Dictionary:
	var s: Dictionary = RunFlow.new_run(1,"plain",0,{"runs":5})
	s = advance(s,{"do":"go","i":0})
	var c: Dictionary = s.shelf[0]
	match id:
		"real-buy":
			steps = ["@good0"]
		"real-sale":
			steps = ["own%d" % c.uid,"@sell"]
		"real-shift":
			steps = ["own%d" % c.uid,"@cell%d" % RunRules.shelf_cells(s)]
	return s

static func pair(id: String) -> Dictionary:
	var s: Dictionary = stall("")
	var c: Dictionary = s.shelf[0]
	var other: Dictionary = RunShelf.new_item(s,c.id if id == "real-merge" else "niwanzi",0)
	if RunShelf.place_new(s,other) != "":
		push_error("第二件没挂上")
	steps = ["own%d" % c.uid,"own%d" % other.uid]
	return s

static func service(id: String) -> Dictionary:
	for seed_value: int in range(1,241):
		var s: Dictionary = RunFlow.new_run(seed_value,"plain",0,{"runs":5})
		for op: Dictionary in s.now.options:
			if op.kind != "摊子" or op.who != "倒倒":
				continue
			s = advance(s,{"do":"go","i":op.i})
			var v: Dictionary = RunFlow.view(s)
			if id == "real-swap":
				for i: int in v.body.goods.size():
					var buy: Dictionary = RunFlow.act(s,{"do":"buy","i":i})
					if not buy.ok or buy.state.shelf.size() < 2:
						continue
					var a := {"do":"swap_part","uid":buy.state.shelf[1].uid,"slot":"mouth","from":buy.state.shelf[0].uid}
					if RunFlow.preview(buy.state,a).ok:
						steps = ["service","swap","mouth","install"]
						return buy.state
			else:
				for part: Dictionary in v.body.parts:
					if part.slot != "lining":
						continue
					var buy: Dictionary = RunFlow.act(s,{"do":"buy","part":part.i})
					if not buy.ok:
						continue
					var a := {"do":"swap_part","uid":s.shelf[0].uid,"slot":"lining","loose":0}
					var answer: Dictionary = RunFlow.preview(buy.state,a)
					if answer.ok and not answer.cards.is_empty():
						steps = ["spares"]
						return buy.state
			break
	push_error("没有遇见可装件的倒倒")
	return stall("")

static func evening(id: String) -> Dictionary:
	var s: Dictionary = stall("")
	s = advance(s,{"do":"buy","i":0})
	for i: int in 46:
		match s.phase:
			"rack":
				if s.day >= 3:
					break
				s = advance(s,{"do":"fight"})
			"map":
				s = advance(s,{"do":"go","i":0})
			"plank","shop","wild":
				s = advance(s,{"do":"leave"})
			"battle","result","night":
				s = advance(s,{"do":"next"})
			_:
				push_error("去傍晚前途中走到 "+s.phase)
				break
	if s.phase != "rack" or s.tonight.get("trick","") == "":
		push_error("实局没有对手招法")
	if id == "real-foe":
		steps = ["@foe0"]
	return s

static func delivery(id: String) -> Dictionary:
	var s: Dictionary = RunFlow.new_run(1,"plain",0,{"runs":5})
	var uid: int = int(s.shelf[0].uid)
	var reason: String = RunSys.accept(s,uid,"menkan")
	if not reason.is_empty():
		push_error("收下半块旧门槛失败 "+reason)
		return s
	if id == "real-bag":
		s = advance(s,{"do":"bag","uid":uid})
	elif id == "real-quest-card":
		steps = ["quests"]
	elif id == "real-deliver":
		s.day = int(s.quests[0].due)
		RunFlow.enter_map(s)
		if not s.now.options.any(func(op: Dictionary) -> bool: return op.pay.has("deliver")):
			push_error("最后一天没找到送托付的去处")
	return s
