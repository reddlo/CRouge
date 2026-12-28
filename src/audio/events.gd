## 声音只消费演出已经走到的那条日志。快进和逐步都由画面掌握时钟。
extends RefCounted

const SIMPLE: Dictionary = {
	"响": "ring", "钉": "pin", "挡": "block", "粘": "stick", "变": "carve",
	"灌": "pour", "溢": "overflow", "白流": "waste", "抽": "drain", "揭": "peel",
	"加": "notch", "攒": "store", "吞": "gulp", "倒": "tip", "臂": "lever",
	"潮": "tide", "涨": "rise", "沾": "dip", "离": "spill", "断": "cut", "抢": "steal",
	"崩": "snap", "没成": "miss", "到头": "limit",
}
const FALL: Dictionary = {"方": "square", "圆": "round", "软": "soft", "气": "gas"}
const MOVE: Dictionary = {"滚": "roll", "推": "push", "吹": "push", "裂": "split", "并": "join", "换": "cross"}
const REDUCE: Dictionary = {
	"滚": "sink", "推": "sink", "敲": "sink", "裂": "sink", "漏": "leak", "戳": "pop",
	"掉": "sink", # 分到板外那一半直接掉进水里（委托「多出来的一粒」挂在最外一段）
	"吞": "", # 下一条「吞」才是肚子响，不能一口响两回。
}
const MOUTH: Dictionary = {"糊": "smear", "盖": "lid", "敞": "open"}
const COUNT: Dictionary = {1: "one", 2: "two", 3: "three", 4: "four"}
const RESULT: Dictionary = {-1: "draw", 0: "win", 1: "lose"}
const UI: Dictionary = {
	"lift": "lift", "pick_up": "lift", "拿起": "lift", "take_out": "lift",
	"place": "place", "move": "place", "bag": "place", "放下": "place",
	"lay": "place", "arrange": "place", "retry": "page", "unflaw": "swap-part",
	"reject": "reject", "放不下": "reject",
	"buy": "buy", "买": "buy", "sell": "sell", "卖": "sell",
	"merge": "merge", "合并": "merge", "nest": "nest", "套进去": "nest",
	"swap_part": "swap-part", "换件": "swap-part", "scrap": "swap-part",
	"page": "page", "翻页": "page", "reroll": "page", "next": "page",
	"go": "page", "choose": "page", "pick": "place", "leave": "page", "fight": "page",
}
const SPEAKERS: Dictionary = {"薄的": "两片", "厚的": "两片", "小的": "隔代"}
const PITCH: Dictionary = {"薄的": 1.17, "厚的": 0.83, "小的": 1.23}


static func ui(action: Variant, ok: bool) -> String:
	if not ok:
		return "reject"
	if action is Dictionary:
		return UI.get(str(action.get("do", "")), "?")
	if action is String or action is StringName:
		return UI.get(str(action), "?")
	return "?"


static func speech_pitch(who: String, text: String) -> float:
	var t: float = clampf((float(text.length()) - 6.0) / 36.0, 0.0, 1.0)
	return lerpf(1.04, 0.82, t) * float(PITCH.get(who, 1.0))


static func cue(e: Dictionary, stepped: bool = false) -> String:
	var kind: String = str(e.get("k", ""))
	var x: Dictionary = e.get("x", {})
	var how: String = str(x.get("how", ""))
	var n: int = int(e.get("n", 0))
	match kind:
		"开场", "水", "压":
			return ""
		"姿态":
			# 连播靠板的持续声。逐步时持续声冻结，另敲一下正在吃力的那头。
			return "plank" if stepped else ""
		"应":
			return "plank" if ":板" in str(e.get("s", "")) else "answer"
		"落":
			return FALL.get(str(e.get("o", "")).get_slice("/", 2), "?")
		"移":
			return MOVE.get(how, "?")
		"减":
			if stepped and how == "吞":
				return "push" # 单步只听见块被挪走，下一步才听见吞。
			return REDUCE.get(how, "?")
		"口":
			return MOUTH.get(how, "?")
		"声":
			return COUNT.get(clampi(n, 1, 4), "?")  # 要装五桶以上的局：第五桶起用第四桶那一声，不能不响还报错
		"完":
			return RESULT.get(n, "?")
		_:
			return SIMPLE.get(kind, "?")


static func side(e: Dictionary) -> int:
	var x: Dictionary = e.get("x", {})
	var site: String = str(e.get("o", ""))
	if e.k == "移":
		site = str(x.get("to", site))
	if e.k == "完":
		return int(e.n)
	if e.k == "姿态":
		var tilt: int = int(e.n)
		return -1 if tilt == 0 else (0 if tilt > 0 else 1)
	if e.k == "崩":
		return 1
	if site not in ["0", "1"] and site.substr(1, 1) not in ["/", ":"]:
		site = str(e.get("s", ""))
	return int(site.left(1)) if site.left(1) in ["0", "1"] else -1


static func spill_gain(calls: int) -> float:
	# 没舀够一瓢就离水，只有斗壁上的水，不能听成洒掉了两瓢。
	return 0.38 if calls == 0 else minf(1.0, 0.58 + 0.17 * calls)


static func pitch(key: String, amount: int) -> float:
	if key == "spill":
		return 1.46 if amount == 0 else maxf(0.83, 1.25 - 0.15 * amount)
	if key not in ["square", "round", "soft", "gas"]:
		return 1.0
	# 分量从 1 至约 200 连续下降，轻重块跨约一个八度，极大块保留瞬态。
	var mass: float = maxf(1.0, float(amount))
	return 0.64 + 0.72 / (1.0 + pow(mass / 31.0, 0.88))
