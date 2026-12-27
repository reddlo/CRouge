## 换件以后怎样重算数字。
## 物品的数字不写死：每个动作写的是 share（分到一次响预算的百分之几），引擎按总纲第 8 节的公式现算。
## 所以换件只需要改 share：换口按「新口的 k ÷ 旧口的 k」缩放；换底把新底的 share 归一到旧底的总额。
extends RefCounted

const MOUTH_KEYS := ["on", "nth", "if", "max", "mod"]


## 一张口一次响值多少预算（百分数，接满 = 100）。
static func mouth_k(mouth: Dictionary, secs: int, data: Dictionary) -> int:
	var price: Dictionary = data.get("price", {})
	var trig: Dictionary = price.get("trig", {}).get(str(mouth.get("on", "full")), {})
	var k: int = int(trig.get("k", 100))
	if trig.has("per_secs"):
		# 等一件事的口：k = 专门搭起来时大约几秒响一次 × 100 ÷ 宿主秒数（接满就是秒数本身，所以 100）
		k = maxi(1, int(trig["per_secs"]) / maxi(secs, 1))
	if int(mouth.get("nth", 0)) > 0 and trig.has("nth_k"):
		k = int(trig["nth_k"])
	for c in conds_of(mouth):
		k = k * int(price.get("cond", {}).get(c, 100)) / 100
	k = k * _limit_k(mouth, price) / 100
	return k


static func _limit_k(mouth: Dictionary, price: Dictionary) -> int:
	var lim: Dictionary = price.get("limit", {})
	var k := 100
	var mx := int(mouth.get("max", 0))
	if mx > 0:
		k = int(lim.get("max_%d" % mini(mx, 3), 100))
	var mod: Array = mouth.get("mod", [])
	if mod.size() == 2:
		k = k * int(mod[0])
	return k


static func conds_of(mouth: Dictionary) -> Array:
	var c: Variant = mouth.get("if", null)
	if c == null:
		return []
	if c is Array:
		return c.duplicate()
	return [str(c)]


## 把一张口的触发部分单独拿出来。
static func mouth_of(abil: Dictionary) -> Dictionary:
	var m := {}
	for key in MOUTH_KEYS:
		if abil.has(key):
			m[key] = abil[key]
	return m


## 动作单里所有 share 的和（k_share 不算，它跟着同一比例缩放）。
static func share_sum(acts: Array) -> int:
	var s := 0
	for a in acts:
		s += int(a.get("share", 0))
	return s


## 每个 share 和 k_share 乘 num ÷ den，至少 1。v 写死的数不动。
## share 是整数，小的 share 乘完取整会差好几个点（23 × 85% = 19.55 → 19，少了 2.6 个点）：
## 取整丢掉的那点补进 odds（算数时整份乘上去的百分数），乘出来的数和 num ÷ den 对得上（第五轮试玩：配件说明和实际差超过 2 个点算错）。
## with_v：写死的秒数、百分比（GROW_V 那几样的 v）也一起缩放。配件、强化、换口、修缺陷都要（第五轮试玩：卡上不许有假数，
## 说明写「效果少 15%」，封住秒数、复制百分比也得少 15%）；木板、换底时的份额归一不缩 v。
## 只缩写死的数（计时变短的勤快垫：份额那部分随预算自己变少，写死的秒数、百分比按同一比例缩）。
static func scale_v(acts: Array, num: int, den: int) -> Array:
	var d := maxi(den, 1)
	var out: Array = []
	for a in acts:
		var b: Dictionary = a.duplicate(true)
		if b.has("v") and str(b.get("a", "")) != "hand":
			b["v"] = b["v"].map(func(x): return maxi(1, (int(x) * num + d / 2) / d)) if b["v"] is Array else maxi(1, (int(b["v"]) * num + d / 2) / d)
		out.append(b)
	return out


static func scale(acts: Array, num: int, den: int, with_v: bool = false) -> Array:
	var out: Array = []
	var d := maxi(den, 1)
	for a in acts:
		var b: Dictionary = a.duplicate(true)
		if with_v and b.has("v") and str(b.get("a", "")) != "hand":   # 「全部收过来」（9999）不缩
			if b["v"] is Array:
				b["v"] = b["v"].map(func(x): return maxi(1, (int(x) * num + d / 2) / d))
			else:
				b["v"] = maxi(1, (int(b["v"]) * num + d / 2) / d)
		if b.has("share"):
			var want := int(b["share"]) * num                 # 真想要的 share × den
			var got := maxi(1, want / d)
			b["share"] = got
			var odds := int(b.get("odds", 100))
			var fixed := maxi(1, (odds * want + got * d / 2) / (got * d))   # 四舍五入
			if fixed != odds:
				b["odds"] = fixed
			for key in ["k_share", "top_share"]:            # odds 整个动作一起乘：这两样按 odds 的变化折回去
				if b.has(key):
					b[key] = maxi(1, (int(b[key]) * num * odds + d * fixed / 2) / (d * fixed))
		else:
			for key in ["k_share", "top_share"]:
				if b.has(key):
					b[key] = maxi(1, int(b[key]) * num / d)
		out.append(b)
	return out


## 换口：新口的价比旧口高，每次响给得多；夹在 [min, max] 之间。
## 带「每场一次」的口（和只在开场的口）上限单独放宽到 share_k_max_once。
static func mouth_ratio(old_m: Dictionary, new_m: Dictionary, secs: int, data: Dictionary) -> Array:
	var old_k := maxi(1, mouth_k(old_m, secs, data))
	var new_k := mouth_k(new_m, secs, data)
	return [clamp_pct(new_k * 100 / old_k, new_m, data), 100]


static func clamp_pct(pct: int, m: Dictionary, data: Dictionary) -> int:
	var r: Dictionary = data.get("rules", {})
	var lo: int = int(r.get("share_k_min", 8))
	var hi: int = int(r.get("share_k_max", 240))
	if once(m):
		hi = int(r.get("share_k_max_once", 450))
	return clampi(pct, lo, hi)


static func once(m: Dictionary) -> bool:
	return int(m.get("max", 0)) == 1 or str(m.get("on", "")) == "start"
