extends RefCounted
## 「没成」是谁说的（第六轮试玩二 5、写作线 12-27）：里面装着东西、而外面那件自己的卡上根本没有这个动作时，
## 是里面那件触发落空了，写里面那件的名字。引擎日志里两者同一个 ref，只能按卡面的动作字判。
const VERB_OF := {
	"吃":"eat", "削":"cut", "推":"push", "封":"freeze", "搬":"move", "交换":"swap",
	"合并":"merge", "固定":"pin", "拆":"split", "变":"turn", "复制":"copy", "圆球":"ball",
	"气泡":"bubble", "存":"save", "攒":"save",
}

static func speaker(why: String, host_name: String, host_rows: Array, belly: Variant) -> String:
	if not belly is Dictionary or str(belly.get("name","")) == "":
		return host_name
	var verb := ""
	for k: String in VERB_OF:
		if why.contains(k):
			verb = VERB_OF[k]
			break
	if verb == "":
		return host_name
	for row: Variant in host_rows:
		if str(row).to_lower().contains(verb):
			return host_name
	return str(belly.name)

## 一条「没成」事件的说话人和整句：「冰屋：板上没有能封的」。
static func line_of(game: Object, e: Dictionary) -> String:
	var ref := str(e.s)
	var card: Dictionary = game.cards.get(ref,{}) if game.get("cards") is Dictionary else {}
	var rows: Array = preload("res://src/view/common/card_copy.gd").rows(card) if not card.is_empty() else []
	var why := str(e.get("x",{}).get("why",""))
	var who := speaker(why,str(game.label(ref)),rows,card.get("belly"))
	var reason := LogRead.why_text(why)
	return "%s: %s." % [who, reason if reason != "" else "nothing happened"]
