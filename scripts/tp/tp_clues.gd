extends RefCounted
## 线索与「听来的事」（原型试验，不同于 combat.md 7.2、world.md 4.2 的「自己想通」）。
##
## 线索：每一处表现都和两种分法说得通（它本来的意思，或者另一种分法里一个说得通的理由），
## 所以单看一处最多缩到两种，要两处对照才分得开。cons 就是这两种。
##
## 听来的事：碰到契机时，背的人只有一点含蓄的反应，并不想通；那件事成了你能说出口的一句话。
## 每件事一局只能对一个人说一次，不占当晚的名额。说对了人，他想通；说错了人，他照自己的误会听进去，误会加深。

const T := preload("res://scripts/tp/tp_text.gd")

## 六种分法里，「某人背某段」恰好在两种分法里成立，所以每处表现照字面就只和两种分法说得通，
## 两个不同的人各露一处，就分得开。id → [台词键, 谁, 背哪段, 露在哪一步]
## 露在哪一步：bread 面包那场、road 路上、ditch_after 泥沟打完（这三处在第一夜之前），n1_open、n1_bed、slope。
const CATALOG := {
	"monk_again": ["tell.monk_again", "monk", "债", "bread"],
	"monk_knot": ["tell.monk_knot", "monk", "债", "n1_bed"],
	"monk_watch": ["tell.monk_watch", "monk", "别", "bread"],
	"monk_near": ["tell.monk_near", "monk", "别", "n1_bed"],
	"monk_teach": ["tell.monk_teach", "monk", "留", "road"],
	"monk_sigh": ["tell.monk_sigh", "monk", "留", "n1_open"],
	"vani_cold": ["tell.vani_cold", "vani", "债", "n1_open"],
	"vani_far": ["tell.vani_far", "vani", "债", "n1_bed"],
	"vani_road": ["tell.vani_road", "vani", "留", "road"],
	"vani_sleep": ["tell.vani_sleep", "vani", "留", "n1_bed"],
	"vani_watch": ["tell.vani_watch", "vani", "别", "n1_open"],
	"vani_count": ["tell.vani_count", "vani", "别", "ditch_after"],
	"kid_bread": ["tell.kid_bread", "kid", "债", "bread"],
	"kid_sitmonk": ["tell.kid_sitmonk", "kid", "债", "n1_open"],
	"kid_wait": ["tell.kid_wait", "kid", "留", "road"],
	"kid_far": ["tell.kid_far", "kid", "留", "n1_open"],
	"kid_cross": ["tell.kid_cross", "kid", "别", "road"],
	"kid_near": ["tell.kid_near", "kid", "别", "n1_open"],
}
const PRE := ["bread", "road", "ditch_after"]
const N1 := ["n1_open", "n1_bed"]
const SPLITS := {1: {"monk": "债", "vani": "留", "kid": "别"}, 2: {"monk": "债", "vani": "别", "kid": "留"},
	3: {"monk": "留", "vani": "债", "kid": "别"}, 4: {"monk": "别", "vani": "债", "kid": "留"},
	5: {"monk": "留", "vani": "别", "kid": "债"}, 6: {"monk": "别", "vani": "留", "kid": "债"}}


## 这处表现照字面对得上的两种分法。
static func cons(id: String) -> Array:
	var c: Array = CATALOG[id]
	return [1, 2, 3, 4, 5, 6].filter(func(s): return SPLITS[s][c[1]] == c[2])


static func available(split: int) -> Array:
	return CATALOG.keys().filter(func(id): return SPLITS[split][CATALOG[id][1]] == CATALOG[id][2])


## 契机时，背那段的人有一点反应（照字面也对得上两种分法）。欠条墙在第一夜之前，那里的反应不带信息。
const REACT := {"slope": "react.slope.", "soup": "react.soup."}
const ITEM_SEG := {"wall": "债", "slope": "留", "soup": "别"}


## 种子定下：第一夜之前露一处，第一夜露另一个人的一处，合起来正好剩下这一局的分法；再加一处。
static func schedule(split: int, rng: RandomNumberGenerator) -> Dictionary:
	var all := all_schedules(split)
	return all[rng.randi_range(0, all.size() - 1)]


static func all_schedules(split: int) -> Array:
	var out: Array = []
	var avail := available(split)
	for first in avail.filter(func(id): return CATALOG[id][3] in PRE):
		for second in avail.filter(func(id): return CATALOG[id][3] in N1 and CATALOG[id][1] != CATALOG[first][1]):
			# 第三处不能在第一夜之前替你分开（除非和第一处是同一个人）。
			for third in avail.filter(func(id): return id != first and id != second and CATALOG[id][3] != "bread"):
				if CATALOG[third][3] in PRE and CATALOG[third][1] != CATALOG[first][1]:
					continue
				out.append({"first": first, "second": second, "third": third})
	return out


## 在这一步该露的表现。
static func show_at(g, when: String) -> void:
	var sch: Dictionary = g.st["profile"]["clues"]
	for key in ["first", "second", "third"]:
		var id: String = sch[key]
		if id == "" or g.st["shown"].has(id) or CATALOG[id][3] != when:
			continue
		if not g.present(CATALOG[id][1]):
			continue
		g.tell(id, CATALOG[id][0], cons(id))


## 契机：背那段的人有反应（照字面对上两种分法）；欠条墙前人人都看，不带信息。再把那件事记成你手里的一句话。
static func meet(g, item: String, heard := false) -> void:
	if item == "wall":
		g.say("react.wall.all" + (".heard" if heard else ""))
	else:
		var seg: String = ITEM_SEG[item]
		for who in ["monk", "vani", "kid"]:
			if SPLITS[g.split()][who] == seg and g.present(who):
				var c2: Array = [1, 2, 3, 4, 5, 6].filter(func(s): return SPLITS[s][who] == seg)
				g.tell("react_%s_%s" % [item, who], REACT[item] + who + (".heard" if heard else ""), c2, true)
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
