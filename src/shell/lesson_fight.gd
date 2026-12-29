extends RefCounted
## 开场小课要播的那一场（23-tutorial 第一节）：按玩家当下把那件东西挂在第几格，用规则引擎真算一场。
## 不碰正在打的那一局：自己起一份用完就扔的状态，只拿它拼双方的阵容；随机数、存档都不经过这里。

## 小课用的物品：一摞碗（第 1 天摞类真会买到，1 格，卡面只有一句「Every 4s: drop a 7 block.」，掉的是方块、不滚）。
const ITEM := "yiluowan"
## 架子给满 9 格，三段都在（x1、x2、x3）。按规则表第 5 天起就是 9 格。
const DAY := 5
## 要比对方重这么多桶才沾水。取小一点：一块 7 的方块挂在最里面，板子就看得出歪；
## 两边同一件、我方在最外面，第二块落下来就沾水。
const LINE := 24

static var _base: Dictionary = {}


static func cells() -> int:
	return int(RunData.rules()["cells_by_day"][DAY - 1])


## 一格在第几段（0 里、1 中、2 外）和它的倍数。
static func zone_of(cell: int) -> int:
	return clampi((cell - 1) / int(RunData.rules()["cells_per_seg"]), 0, 2)


static func factor_of(cell: int) -> int:
	return int(RunData.rules()["arms"][zone_of(cell)])


## my_cell、foe_cell 为 0 表示那一边还没挂。回 {me, foe, opts, run, me_cards, foe_cards}，run 带完整日志。
static func fight(my_cell: int, foe_cell: int) -> Dictionary:
	if _base.is_empty():
		_base = RunFlow.new_run(0, "plain", 0, {})
	var s: Dictionary = _base.duplicate(true)
	s["day"] = DAY
	s["money"] = 0   # 没花的金币会变成开场的重量，小课里两边都不带
	s["shelf"] = []
	s["bag"] = []
	s["planks"] = []
	s["switches"] = []
	if my_cell > 0:
		var h := RunShelf.new_item(s, ITEM, 0)
		h["cell"] = clampi(my_cell, 1, cells())
		s["shelf"].append(h)
	var foe_items: Array = []
	if foe_cell > 0:
		foe_items.append({"id": ITEM, "tier": 0, "cell": clampi(foe_cell, 1, cells())})
	var me := RunFoes.my_side(s)
	var foe := RunFoes.foe_side(s, {"name": "垫子", "items": foe_items})
	foe["money"] = 0
	var opts := {"line": LINE, "nails": 0, "log": true}
	var run := RunBattle.run(me, foe, opts)
	return {"me": me, "foe": foe, "opts": opts, "run": run,
		"me_cards": s["shelf"].map(func(h: Dictionary) -> Dictionary: return RunCards.card(h, {"side": RunCards.side_of(s)})),
		"foe_cards": RunView._foe_cards(foe_items)}


## 日志里某一边第一次落块是第几拍（没有回 -1）。
static func first_drop(log: Array, side: int) -> int:
	for e: Variant in log:
		if e is Dictionary and str(e.get("k", "")) == "落" and str(e.get("s", "")).begins_with("%d:" % side):
			return int(e.get("t", 0))
	return -1


## 到第 tick 拍为止，两边压在板上的分量 [我方, 对方]（读日志里的「压」）。
static func weights_at(log: Array, tick: int) -> Array:
	var out := [0, 0]
	for e: Variant in log:
		if not e is Dictionary or int(e.get("t", 0)) > tick:
			break
		if str(e.get("k", "")) == "压" and e.get("x") is Dictionary:
			out = [int(e.x.get("me", 0)), int(e.x.get("foe", 0))]
	return out


## 第一次沾水、第 n 声（装满第 n 桶）在第几拍，没有回 -1。
static func tick_of(log: Array, kind: String, n: int = 0) -> int:
	for e: Variant in log:
		if e is Dictionary and str(e.get("k", "")) == kind and (n <= 0 or int(e.get("n", 0)) == n):
			return int(e.get("t", 0))
	return -1
