extends RefCounted
## 线索与「听来的事」（原型试验，不同于 combat.md 7.2、world.md 4.2 的「自己想通」）。
##
## 线索：每一处表现都和两种分法说得通（它本来的意思，或者另一种分法里一个说得通的理由），
## 所以单看一处最多缩到两种，要两处对照才分得开。cons 就是这两种。
##
## 听来的事：碰到契机时，背的人只有一点含蓄的反应，并不想通；那件事成了你能说出口的一句话。
## 每件事一局只能对一个人说一次，不占当晚的名额。说对了人，他想通；说错了人，他照自己的误会听进去，误会加深。

const T := preload("res://scripts/tp/tp_text.gd")

## id → [台词键, 和哪两种分法对得上, 露在哪一步]
const CATALOG := {
	"monk_again": ["tell.monk_again", [1, 2], "bread"],
	"monk_watch": ["tell.monk_watch", [2, 4], "bread"],
	"monk_knot": ["tell.monk_knot", [1, 2], "n1_bed"],
	"vani_sleep": ["tell.vani_sleep", [1, 2], "n1_bed"],
	"vani_road": ["tell.vani_road", [1, 2], "n1_open"],
	"vani_watch": ["tell.vani_watch", [2, 4], "n1_open"],
	"vani_count": ["tell.vani_count", [2, 4], "slope"],
	"vani_cold": ["tell.vani_cold", [1, 4], "n1_open"],
	"vani_far": ["tell.vani_far", [1, 4], "n1_bed"],
	"kid_wait": ["tell.kid_wait", [2, 4], "n1_open"],
	"kid_far": ["tell.kid_far", [2, 4], "n1_open"],
	"kid_cross": ["tell.kid_cross", [1, 4], "n1_open"],
}

## 每种分法里会露的表现（真的，或者另有理由的那一种）。
const AVAILABLE := {
	1: ["monk_again", "monk_knot", "vani_sleep", "vani_road", "vani_cold", "vani_far", "kid_cross"],
	2: ["monk_again", "monk_watch", "monk_knot", "vani_sleep", "vani_road", "vani_watch", "vani_count", "kid_wait", "kid_far"],
	4: ["monk_watch", "vani_watch", "vani_count", "vani_cold", "vani_far", "kid_wait", "kid_far", "kid_cross"],
}

## 照字面看：这处表现说的是谁背哪段（只按单条表现猜的玩家用）。
const LITERAL := {
	"monk_again": ["monk", "债"], "monk_knot": ["monk", "债"], "monk_watch": ["monk", "别"],
	"vani_sleep": ["vani", "留"], "vani_road": ["vani", "留"], "vani_watch": ["vani", "别"],
	"vani_count": ["vani", "别"], "vani_cold": ["vani", "债"], "vani_far": ["vani", "债"],
	"kid_wait": ["kid", "留"], "kid_far": ["kid", "留"], "kid_cross": ["kid", "别"],
}

## 契机时谁有一点反应：[台词键, 对得上的分法, 在哪几种分法里露]
## 欠条墙在第一夜之前，它的反应不能让人在第一夜前就分出分法，所以瓦妮在 ② 里那一眼（她想着季三的安家钱）
## 只在面包那一处是「你看着」时才露，这时两处对得上的都是 ②④。
const REACT := {
	"wall": [["react.wall.monk", [1, 2, 4], [1, 2, 4]], ["react.wall.vani", [2, 4], [4, "2:monk_watch"]]],
	"slope": [["react.slope.vani", [1, 2], [1, 2]], ["react.slope.kid", [2, 4], [2, 4]]],
	"soup": [["react.soup.kid", [1, 4], [1, 4]], ["react.soup.vani", [1, 2], [1, 2]], ["react.soup.monk", [2, 4], [2, 4]]],
}

const ITEM_SEG := {"wall": "债", "slope": "留", "soup": "别"}


## 种子定下：面包那一处露哪个、第一夜露哪个。两处的 cons 不同，合起来正好剩下这一局的分法。
static func schedule(split: int, rng: RandomNumberGenerator) -> Dictionary:
	var avail: Array = AVAILABLE[split]
	var breads: Array = avail.filter(func(id): return CATALOG[id][2] == "bread")
	var first: String = breads[rng.randi_range(0, breads.size() - 1)]
	var fc: Array = CATALOG[first][1]
	var seconds: Array = avail.filter(func(id): return CATALOG[id][2] in ["n1_open", "n1_bed"] and CATALOG[id][1] != fc)
	var second: String = seconds[rng.randi_range(0, seconds.size() - 1)]
	var rest: Array = avail.filter(func(id): return id != first and id != second and CATALOG[id][2] != "bread")
	var third: String = rest[rng.randi_range(0, rest.size() - 1)] if not rest.is_empty() else ""
	return {"first": first, "second": second, "third": third}


## 遍历用：列出某种分法所有的安排。
static func all_schedules(split: int) -> Array:
	var out: Array = []
	var avail: Array = AVAILABLE[split]
	for first in avail.filter(func(id): return CATALOG[id][2] == "bread"):
		var fc: Array = CATALOG[first][1]
		for second in avail.filter(func(id): return CATALOG[id][2] in ["n1_open", "n1_bed"] and CATALOG[id][1] != fc):
			for third in avail.filter(func(id): return id != first and id != second and CATALOG[id][2] != "bread"):
				out.append({"first": first, "second": second, "third": third})
	return out


## 在这一步该露的表现。
static func show_at(g, when: String) -> void:
	var sch: Dictionary = g.st["profile"]["clues"]
	for key in ["first", "second", "third"]:
		var id: String = sch[key]
		if id == "" or g.st["shown"].has(id) or CATALOG[id][2] != when:
			continue
		var who: String = LITERAL[id][0]
		if not g.present(who):
			continue
		g.tell(id, CATALOG[id][0], CATALOG[id][1])


## 契机：反应（线索），再把那件事记成你手里的一句话。
static func meet(g, item: String, heard := false) -> void:
	for r in REACT[item]:
		var on := false
		for s in r[2]:
			if str(s) == str(g.split()) or str(s) == "%d:%s" % [g.split(), g.st["profile"]["clues"]["first"]]:
				on = true
		if not on:
			continue
		var who := str(r[0]).split(".")[2]
		if not g.present(who):
			continue
		# 从货郎嘴里听到的，大家不在墙前：反应换成听着时的样子。
		var key: String = str(r[0]) + (".heard" if heard else "")
		g.tell("react_%s_%s" % [item, who], key, r[1], true)
	if not item in g.st["items"] and not item in g.st["items_used"]:
		g.st["items"].append(item)


static func can_tell(g) -> bool:
	return not g.st["items"].is_empty() and not targets(g).is_empty()


static func targets(g) -> Array:
	return ["vani", "monk", "kid"].filter(func(p): return g.present(p) and not bool(g.st["resolved"][p]) \
		and not bool(g.st["silent"].get(p, false)))


## 把一件事说给 who 听。
static func tell_item(g, item: String, who: String) -> void:
	var st: Dictionary = g.st
	st["items"].erase(item)
	st["items_used"].append(item)
	g.say("item.say." + item)
	var seg: String = g.seg_of(who)
	if ITEM_SEG[item] == seg:
		g.say("item.ok.%s.%s" % [who, seg])
		g.resolve(who, "item")
	else:
		g.say("item.wrong.%s.%s" % [who, seg])
		st["deepened"][who] = true
		st["wrong_told"][who] = item
		# 清晨说错的，记下来：当场还有一次改口的机会（要付代价）。
		if str(st["step"]) in ["tell"] and str(st["tell_ctx"].get("from", "")) in ["m1", "m2_res", "m_menu"]:
			st["morning_wrong"] = {"who": who, "item": item}


## 清晨说错了人，可以当着他改口一次（整局一次）：那件事回到你手里，可以再说给别人；
## 代价：说出口的话收回去，修士算你欠账，到了渡口不为你出手；听岔的那个人起疑一次，误会也不会回去。
static func recant_target(g) -> String:
	var st: Dictionary = g.st
	if bool(st.get("recanted", false)):
		return ""
	var mw: Dictionary = st.get("morning_wrong", {})
	if mw.is_empty() or not g.present(str(mw["who"])):
		return ""
	return str(mw["who"])


static func recant(g) -> void:
	const Talk := preload("res://scripts/tp/tp_talk.gd")
	var st: Dictionary = g.st
	var mw: Dictionary = st["morning_wrong"]
	var who: String = mw["who"]
	var item: String = mw["item"]
	st["recanted"] = true
	st["morning_wrong"] = {}
	g.say("recant.say")
	if not Talk.suspect(g, who):
		g.add("recant.react." + who)
	if g.present("monk"):
		g.say("recant.knot")
	st["items_used"].erase(item)
	st["wrong_told"].erase(who)
	if not item in st["items"]:
		st["items"].append(item)
