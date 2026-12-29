extends RefCounted
## 读写存档的胶水：run.json、meta.json 走一局骨架的 RunSave（先写临时文件再改名、留上一版、认不得版本另存不删）；
## settings.json 由外壳自己管。所有函数出错都回一句人话，不吞。

const Migrate := preload("res://src/shell/migrate.gd")
const SETTINGS_V := 1
const DEFAULTS := {
	"master": 80, "music": 80, "sfx": 80, "ambient": 80,
	"large": false, "motion": 2, "window": 0, "vsync": true, "patterns": false, "dialogue": 1,
	"guide_done": false,    # 旧设置：点过提示牌上的 Skip。现在看 tips；这一项只为认旧设置留着
	"tips": true,           # 第一局的逐步提示开不开（牌子上的 Hide tips 关它，设置里能再打开）
	"lesson_done": false,   # 开场小课：上完了，或者点过 Skip
	"auto_fast": true,
	"battle_speed": 1.0,   # 战斗倍速记住上次选的（第七轮试玩）；0.5、1、2、4，暂停和逐步不记
}

var dir: String = RunSave.home()
var errors: Array[String] = []


func _init(folder: String = "") -> void:
	dir = folder if folder != "" else RunSave.home()


func settings_path() -> String:
	return dir.path_join("settings.json")


func load_settings() -> Dictionary:
	var out: Dictionary = DEFAULTS.duplicate(true)
	var r: Dictionary = _read(settings_path())
	if not r.ok:
		_note(r.error)
		return out
	var data: Dictionary = r.data
	for k: String in DEFAULTS:
		if data.has(k) and typeof(data[k]) in [TYPE_BOOL, TYPE_INT, TYPE_FLOAT]:
			out[k] = _typed(k, data[k])
	return out


func save_settings(prefs: Dictionary) -> void:
	var data: Dictionary = prefs.duplicate(true)
	data["v"] = SETTINGS_V
	data["content"] = ProjectSettings.get_setting("application/config/version", "")
	_note(RunSave.write_json(settings_path(), data))


func load_meta() -> Dictionary:
	var r: Dictionary = RunSave.load_meta(dir)
	if not r.ok:
		_note(r.error)
	if str(r.get("note", "")) != "":
		_note(r.note)
	var m: Dictionary = r.data
	Migrate.meta(m, RunData.items())
	return m


## 存跨局记录。回真是存成了；没存成时话已经记下（take_errors 取）。
func save_meta(meta: Dictionary) -> bool:
	var _c := FrameCost.begin()
	var _r = _save_meta_raw(meta)
	FrameCost.add("存档", _c)
	return _r

func _save_meta_raw(meta: Dictionary) -> bool:
	var err := RunSave.write_json(RunSave.meta_path(dir), meta)
	_note(err)
	return err == ""


## 有没有能接着打的一局：正式档、.tmp、.bak 任一份读得出来就算。
func has_run() -> bool:
	return not (RunSave.read_json(RunSave.run_path(dir)).data as Dictionary).is_empty()


## 读一局（审查外壳 2、3、4、5）：坏了先退回上一版；更早的包存的局、缺东西的局、
## 架上有已删物品的局都不接——原文件另存一份、说一句、正式档挪走，跨局记录不动。
func load_run() -> Dictionary:
	var path := RunSave.run_path(dir)
	var r: Dictionary = RunSave.read_json(path)
	if not r.ok:
		_note(r.error)
		return {}
	if str(r.get("note", "")) != "":
		_note(r.note)
	var state: Dictionary = r.data
	if state.is_empty():
		return {}
	var why := Migrate.run(state, RunData.items())
	if why != "":
		var keep := path + (".old-build.keep" if why == Migrate.OLD_BUILD else ".unusable.keep")
		var src := path if FileAccess.file_exists(path) else path + ".bak"
		DirAccess.copy_absolute(src, keep)
		RunSave.remove_all(path)
		_note(why)
		return {}
	return state


static func renamed() -> Dictionary:
	return Migrate.renamed()


## 存一局。回真是存成了。
func save_run(state: Dictionary) -> bool:
	var _c := FrameCost.begin()
	var _r = _save_run_raw(state)
	FrameCost.add("存档", _c)
	return _r

func _save_run_raw(state: Dictionary) -> bool:
	if state.is_empty():
		return true
	var t0 := Time.get_ticks_msec()
	var err := RunSave.save_run(dir, state)
	var took := Time.get_ticks_msec() - t0
	if took > 200:
		# 存一次档平时几毫秒；慢到这样多半是盘忙或杀毒软件在扫，日志里留一笔（找那次 11.7 秒的卡顿）
		print("SAVE_SLOW %d ms %s" % [took, RunSave.run_path(dir)])
	_note(err)
	return err == ""


## 点「新的一局」收起正在打的那局：另存成 abandoned-<时间>.json，再清掉。
func archive_run() -> void:
	var r: Dictionary = RunSave.read_json(RunSave.run_path(dir))
	if not (r.data as Dictionary).is_empty():
		RunSave.write_json(dir.path_join("abandoned-%s.json" % Time.get_datetime_string_from_system().replace(":", "-")), r.data)
	RunSave.remove_all(RunSave.run_path(dir))


func clear_run() -> void:
	RunSave.clear_run(dir)


## 清掉存档：一局、跨局都删，设置留着。删之前各留一份 .cleared 备份，防手滑。
func clear_all() -> void:
	for path: String in [RunSave.run_path(dir), RunSave.meta_path(dir)]:
		if FileAccess.file_exists(path):
			DirAccess.copy_absolute(path, path + ".cleared")
		RunSave.remove_all(path)


func take_errors() -> Array[String]:
	var out: Array[String] = errors.duplicate()
	errors.clear()
	return out


func _typed(k: String, v: Variant) -> Variant:
	match typeof(DEFAULTS[k]):
		TYPE_BOOL:
			return bool(v)
		TYPE_INT:
			return int(v)
	return v


func _read(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		return {"ok": true, "data": {}, "error": ""}
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	if not parsed is Dictionary:
		var keep := path + ".broken"
		DirAccess.copy_absolute(path, keep)
		return {"ok": false, "data": {}, "error": "The settings file was broken, so settings are back to default. A copy was kept as %s." % keep.get_file()}
	return {"ok": true, "data": parsed, "error": ""}


func _note(err: String) -> void:
	if err != "":
		errors.append(err)
		push_warning("存档：" + err)
