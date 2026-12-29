extends SceneTree
## 英文版的闸（docs/design/22-english.md 第 6 节）：机器人从头打到尾两局（会摆的、随手的各一局），
## 交给界面的画面字典、动作回的报错和事件话、战斗日志念出来的话，全部走一遍。查——
##   甲 除了编号字段，一个中文字、中文标点都没有；
##   乙 没有漏出来的 {占位}、%d、%s；
##   丙 单复数没写错（1 coins、3 bucket）。
##   godot --headless --path . -s tests/run/no_cjk.gd [-- --seed 5]
## 有问题退出码 1，按「哪个字段 + 哪句话」去重列出来；中文的再按那几个字出在哪儿归类（数据、哪条线的代码）。

## 这些键的值是编号（拿中文当编号的照旧是中文，界面查表换）。只放过直接是字符串的值和字符串数组，里面的字典照查。
const ID_KEYS := ["who", "place", "fam", "fam5", "fams", "tags", "shape", "kind", "want", "to", "from", "id", "keeper",
	"cast", "handle", "phase", "do", "can", "ending", "foe", "foe_name", "terms", "key", "seg", "reason", "what", "type", "hint"]
## 战斗页里这两份是引擎吃的定义（触发、动作、落点都是编号），玩家看的字走 me_cards、foe_cards 和战斗日志。
const ENGINE_KEYS := ["me", "foe", "opts"]

var cjk := RegEx.create_from_string("[\\x{3000}-\\x{303f}\\x{3400}-\\x{9fff}\\x{ff00}-\\x{ffef}]")
var hole := RegEx.create_from_string("\\{[a-z_0-9.:]*\\}|\\$[a-z_]+\\b|%[0-9.]*[ds](?![a-z])|<null>")
const NOUNS := "coin|day|bucket|slot|nail|item|run|loss|plank|perk|part|night|second|time|reroll|stop|delivery|fight|block|ball|bubble"
var one_many := RegEx.create_from_string("(?<![\\w.+/-])1 (more |free |full )?(%s)(?:s|es)\\b" % NOUNS)
var many_one := RegEx.create_from_string("(?<!level )(?<!day )(?<!night )(?<!run )(?<!bucket )(?<!Difficulty )(?<![\\w.+/x-])(0|[2-9]|[1-9][0-9]+) (more |free |full )?(coin|day|bucket|slot|nail|item|loss|plank|perk|delivery)\\b(?!s)")

var found := {}   # "类别|路径|话" -> 第一次在哪
var checked := 0
var where := ""


func _init() -> void:
	var seed := 5
	var a := OS.get_cmdline_user_args()
	if a.has("--seed"):
		seed = int(a[a.find("--seed") + 1])
	var meta := RunSave.new_meta()
	var first := _play("spec", seed, meta)
	meta = RunSave.merge_meta(meta, first)
	_play("random", seed + 1, meta)
	var by := {}
	for k in found:
		var cut: PackedStringArray = str(k).split("|", true, 2)
		if not by.has(cut[0]):
			by[cut[0]] = []
		if cut[0] == "中文":
			var src := _source(cut[2])
			if not by.has("中文·" + src):
				by["中文·" + src] = []
			by["中文·" + src].append("%s  %s  （%s）" % [cut[1], cut[2], found[k]])
			continue
		by[cut[0]].append("%s  %s  （%s）" % [cut[1], cut[2], found[k]])
	for kind in by:
		if (by[kind] as Array).is_empty():
			continue
		print("== %s %d 处" % [kind, by[kind].size()])
		for line in (by[kind] as Array).slice(0, 40):
			print("  ", line)
	print("英文检查 %d 句，问题 %d 处" % [checked, found.size()])
	quit(1 if not found.is_empty() else 0)


## 这句里最长的那段汉字出在哪儿。
func _source(t: String) -> String:
	var best := ""
	for m in RegEx.create_from_string("[\\x{3400}-\\x{9fff}]{2,}").search_all(t):
		if m.get_string().length() > best.length():
			best = m.get_string()
	if best.length() < 2:
		best = t.left(6)
	for row in [["数据（剧情线、卡片线）", "res://data", ".json"], ["src/rules、src/systems（卡片线）", "res://src/rules", ".gd"],
			["src/rules、src/systems（卡片线）", "res://src/systems", ".gd"], ["src/run、src/shell（流程线）", "res://src/run", ".gd"],
			["src/run、src/shell（流程线）", "res://src/shell", ".gd"]]:
		if best != "" and _blob(row[1], row[2]).contains(best):
			return row[0]
	return "没找到出处"


var blobs := {}


func _blob(dir: String, ext: String) -> String:
	if not blobs.has(dir):
		var all := PackedStringArray()
		_read_all(dir, ext, all)
		blobs[dir] = "\n".join(all)
	return blobs[dir]


## 代码只看引号里的（注释里的中文不算出处）。
func _read_all(dir: String, ext: String, out: PackedStringArray) -> void:
	for d in DirAccess.get_directories_at(dir):
		_read_all(dir.path_join(d), ext, out)
	for f in DirAccess.get_files_at(dir):
		if not f.ends_with(ext):
			continue
		var text := FileAccess.get_file_as_string(dir.path_join(f))
		if ext == ".json":
			out.append(text)
			continue
		for line in text.split("\n"):
			if not line.strip_edges().begins_with("#"):
				for m in RegEx.create_from_string("\"[^\"]*\"").search_all(line):
					out.append(m.get_string())


func _play(bot: String, seed: int, meta: Dictionary) -> Dictionary:
	var s := RunFlow.new_run(seed, "", 0, meta)
	var rng := RandomNumberGenerator.new()
	rng.seed = seed
	var steps := 0
	while steps < 1200:
		steps += 1
		where = "%s 第%d天 %s" % [bot, int(s.get("day", 0)), s["phase"]]
		var v := RunFlow.view(s)
		_walk(v, "", str(v["phase"]))
		if str(s["phase"]) == "battle":
			_battle(s["now"])
		if str(s["phase"]) == "end" and bool(s["now"].get("done", false)):
			break
		var r := RunFlow.act(s, BotBrain.decide(bot, v, rng))
		if not r["ok"]:
			_text(str(r["error"]), "act.error", str(v["phase"]))
			r = RunFlow.act(s, BotBrain.fallback(v))
		if not r["ok"]:
			_text(str(r["error"]), "act.error", str(v["phase"]))
			found["卡住|%s|%s" % [v["phase"], r["error"]]] = where
			break
		for e in r.get("events", []):
			_text(str(e), "act.events", str(v["phase"]))
		s = r["state"]
	if str(s["phase"]) != "end":
		found["卡住|%s|%d 步没打完" % [bot, steps]] = where
	return s


func _battle(now: Dictionary) -> void:
	var res := RunBattle.run(now["me"], now["foe"], now["opts"])
	var log: Array = res.get("log", [])
	var names := LogRead.names_of(log)
	for i in log.size():
		_text(str(LogRead.say(log, i, names)), "battle.log", str(log[i].get("k", "")))


func _walk(v: Variant, path: String, phase: String) -> void:
	if v is Dictionary:
		for k in v:
			var key := str(k)
			var x: Variant = v[k]
			var p := key if path == "" else path + "." + key
			if phase == "battle" and path == "body" and ENGINE_KEYS.has(key) and x is Dictionary:
				continue
			if ID_KEYS.has(key) and (x is String or (x is Array and (x as Array).all(func(i): return i is String))):
				continue
			# 对手的 name 就是居民编号（给玩家看用 show）
			if key == "name" and x is String and _is_who(x) and (v.has("show") or v.has("kind") or v.has("who") or path.ends_with("tonight")):
				continue
			_walk(x, p, phase)
	elif v is Array:
		for x in v:
			_walk(x, path + "[]", phase)
	elif v is String:
		_text(v, path, phase)


func _is_who(name: String) -> bool:
	return not RunPeople.get_person(name).is_empty()


func _text(t: String, path: String, phase: String) -> void:
	if t == "":
		return
	checked += 1
	if cjk.search(t) != null:
		_hit("中文", path, phase, t)
	elif hole.search(t) != null:
		_hit("占位", path, phase, t)
	elif one_many.search(t) != null or many_one.search(t) != null:
		_hit("单复数", path, phase, t)


func _hit(kind: String, path: String, phase: String, t: String) -> void:
	var k := "%s|%s:%s|%s" % [kind, phase, path, t.left(90).replace("\n", " / ")]
	if not found.has(k):
		found[k] = where
