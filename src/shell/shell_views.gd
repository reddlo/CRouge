extends RefCounted
## 外壳自己的几张画面（标题、暂停、设置、见过的）的画面数据，和这几张发来的动作。
## 格式跟 4-run 的画面数据一样：{"phase","body","can"}，界面线照同样的办法画。

const Store := preload("res://src/shell/store.gd")
const Prefs := preload("res://src/shell/prefs.gd")
const SHELL_ACTS := ["new", "continue", "seen", "settings", "quit", "pause", "resume", "title",
	"back", "setting", "clear_save", "tutorial", "skip_guide", "guide_seen", "lesson_done", "lesson_skip"]


static func title(m: Node) -> Dictionary:
	var has_save: bool = m.store.has_run()
	return {"phase": "title", "top": {}, "can": ["new", "continue", "seen", "settings", "quit"],
		"body": {"has_save": has_save, "first": wants_lesson(m)}}


## 点 New run 先上开场小课吗：只看小课自己有没有上完或跳过（有旧存档、打过几局都不管）。
## 自动玩和测试（--no-first、--autoplay）默认不上。
static func wants_lesson(m: Node) -> bool:
	return not bool(m.prefs.get("lesson_done", false)) and not m.args.has("no-first") and not m.args.has("autoplay")


## 开场小课那一页。then：上完去哪儿（run 开新的一局，title 回标题）。n 每上一次加一，那一页据此从头来。
static func lesson(m: Node) -> Dictionary:
	return {"phase": "lesson", "top": {}, "can": ["lesson_done", "lesson_skip"],
		"body": {"then": str(m.lesson.get("then", "run")), "n": int(m.lesson.get("n", 0))}}


static func overlay(name: String, m: Node) -> Dictionary:
	match name:
		"pause":
			return {"phase": "pause", "top": {}, "can": ["resume", "settings", "seen", "title", "quit"], "body": {"overlay": true}}
		"settings":
			return {"phase": "settings", "top": {}, "can": ["setting", "back", "clear_save", "tutorial"], "body": m.prefs.duplicate()}
		"seen":
			return {"phase": "seen", "top": {}, "can": ["back"], "body": seen(m)}
	return {"phase": name, "top": {}, "body": {}, "can": ["back"]}


## 见过的：按族排的物品卡片。没见过的不给（界面画黑影要的是 seen=false 的卡，这里先只给见过的）。
static func seen(m: Node) -> Dictionary:
	var ids: Array = preload("res://src/shell/seen_marks.gd").seen_items(m.meta)  # meta.seen、state.seen 记的是场面，不是物品
	var items: Array = []
	var table: Dictionary = RunData.items()
	for id: Variant in ids:
		if table.has(str(id)):
			var card: Dictionary = RunCards.card(holder(str(id)))
			card["seen"] = true
			card["won"] = (m.meta.get("won_with", []) as Array).has(str(id))   # 重玩 4：带它赢过第八晚
			items.append(card)
	var ended: Array = []
	for e: Variant in m.meta.get("endings", []):
		if not ended.has(str(e)):
			ended.append(str(e))
	return {"items": items, "people": [], "past": [], "marks": preload("res://src/shell/seen_marks.gd").book(m.meta),
		"endings": {"seen": ended.size(), "all": RunEnd.SCENE_OF.size(), "hints": RunEnd.hints(ended)}}


static func holder(id: String) -> Dictionary:
	return {"uid": 0, "id": id, "tier": 0, "cell": 0, "mouth": null, "bottom": null, "lining": "",
		"inner": null, "quest": "", "dents": [], "nights": 0, "beside": {}, "flaw_off": false}


static func handles(what: String, m: Node) -> bool:
	if not what in SHELL_ACTS:
		return false
	# 一局里的 choose/pick 之类不归外壳；"back" 只在外壳自己的画面上归外壳
	if what == "back":
		return not m.overlays.is_empty()
	return true


static func shell_act(what: String, a: Dictionary, m: Node) -> void:
	match what:
		"new":
			m.ask_new()
		"continue":
			m.continue_run()
		"seen", "settings":
			m.overlays.append(what)
			m.refresh()
		"pause":
			if m.overlays.is_empty() and not m.state.is_empty():
				m.overlays.append("pause")
				m.refresh()
		"resume", "back":
			m.overlays.pop_back()
			m.refresh()
		"title":
			m.to_title()
		"quit":
			m.quit_game()
		"setting":
			_setting(a, m)
		"clear_save":
			m.store.clear_all()
			m.meta = m.store.load_meta()
			m.state = {}
			m.overlays.clear()
			m.refresh()
		"tutorial":
			# 重看开场小课：在标题上点的当场重看，看完回标题；一局打到一半点的，下回开新局时再上。
			m.prefs["lesson_done"] = false
			m.store.save_settings(m.prefs)
			if m.state.is_empty():
				m.start_lesson("title")
			else:
				m.refresh()
				m.stage.show_error("The lesson plays when you start a new run.")
		"lesson_done", "lesson_skip":
			m.end_lesson()
		"skip_guide":
			# 提示牌上的 Skip：整套提示关掉，以后也不出。战斗打到一半点的不重画（重画会把这一场从头放）。
			m.prefs["tips"] = false
			m.store.save_settings(m.prefs)
			if not str(m.shown.get("phase", "")) in ["battle", "result"]:
				m.refresh()
		"guide_seen":
			m.guide_seen(str(a.get("id", "")), bool(a.get("refresh", false)), str(a.get("saw", "")))


static func _setting(a: Dictionary, m: Node) -> void:
	var key := str(a.get("key", ""))
	if not Store.DEFAULTS.has(key) or key == "guide_done":
		m.stage.show_error("No such setting")
		return
	m.prefs[key] = m.store._typed(key, a.get("value", Store.DEFAULTS[key]))
	if key == "tips":
		m.prefs["guide_done"] = false   # 旧设置里点过 Skip 的：在这里重新打开就是打开
		m.tips_changed()
	Prefs.apply(m.prefs, m.args.has("windowed"), key)
	m.sound.volumes(m.prefs)
	m.store.save_settings(m.prefs)
	m.refresh()
