extends RefCounted
## 「没成」「到头」的原因换成没玩过的人一看就懂的话（第六轮试玩一 4、二 5）。
## 引擎（src/rules）里的 why 原样不动，只在画面上换：{me} 是动手那件的一方，{opp} 是另一方。
## 不在表里的照原句出。

const WORDS := {
	"没有能削的块": "{opp}: nothing to cut.",
	"没有能推的块": "{opp}: nothing to push.",
	"推到中心，推不动了": "Can't push it past the middle.",
	"块被固定，推不动": "Pinned. Can't push it.",
	"没有能吃的块": "Nothing to eat.",
	"没有能交换的块": "Nothing to swap.",
	"没有能变的块": "Nothing to change.",
	"没有能合并的块": "Nothing to pull together.",
	"没有能固定的块": "Nothing to pin.",
	"没有能拆的块": "Nothing to split.",
	"没有能搬的块": "Nothing to move.",
	"没有圆球": "No balls.",
	"没有气泡": "No bubbles.",
	"没有存的东西": "Nothing saved.",
	"装着物品，存不了": "Item inside. No room.",
	"已经吃饱了": "Already full.",
	"多装已到上限": "Already at the limit.",
	"不能复制复制效果": "Can't copy a copy.",
	"它不能被复制": "Can't copy that item.",
	"先记着，下次补上": "Saved for next time.",
	"第一次不生效": "First time doesn't count.",
	"刚恢复，减不了速": "Too soon to slow it again.",
	"刚解封，封不住": "Too soon to freeze it again.",
	"没有被减速": "It isn't slow.",
	"放的重量是零": "Dropped 0 weight.",
	"没有能做的事": "Nothing to do.",
	"对方计时是空的": "{opp}: timer empty.",
	"自己的计时是空的": "{me}: timer empty.",
}


## 「没成」是谁说的（第六轮试玩二 5、写作线 12-27）：里面装着东西、而外面那件自己的卡上根本没有这个动作时，
## 是里面那件触发落空了，写里面那件的名字。引擎日志里两者同一个 ref，只能按卡面的动作字判。
const VERB_OF := {"吃":"吃","削":"削","推":"推","封":"封","搬":"搬","交换":"交换","合并":"合并","固定":"固定","拆":"拆","变":"变","复制":"复制","圆球":"圆球","气泡":"气泡","存":"存","攒":"攒"}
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
		if str(row).contains(verb):
			return host_name
	return str(belly.name)

## 一条「没成」事件的说话人和整句：「冰屋：板上没有能封的」。
static func line_of(game: Object, e: Dictionary) -> String:
	var ref := str(e.s)
	var card: Dictionary = game.cards.get(ref,{}) if game.get("cards") is Dictionary else {}
	var rows: Array = preload("res://src/view/common/card_copy.gd").rows(card) if not card.is_empty() else []
	var why := str(e.get("x",{}).get("why",""))
	var who := speaker(why,str(game.label(ref)),rows,card.get("belly"))
	return "%s: %s" % [who,plain(why,int(game.actor_side(ref)))]

## side 是动手那件的一方（0 我方、1 对方，不知道给 -1）。
static func plain(why: String, side: int) -> String:
	var line: String = str(WORDS.get(why, why))
	var me := "You" if side != 1 else "Rival"
	var opp := "Rival" if side != 1 else "You"
	return line.replace("{me}", me).replace("{opp}", opp)
