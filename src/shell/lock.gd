extends RefCounted
## 同一份存档只许开一个（审查外壳 8，统筹定）。存档目录里放 instance.lock，写自己的进程号，
## 每 10 秒刷新一次时间。别的进程号还活着、而且 30 秒内刷新过，就是另一个窗口开着。

const STALE_SEC := 30

var path: String
var _timer: SceneTreeTimer
var _mine: bool = false


func _init(dir: String) -> void:
	path = dir.path_join("instance.lock")


func take() -> bool:
	DirAccess.make_dir_recursive_absolute(path.get_base_dir())
	if FileAccess.file_exists(path):
		var other := int(FileAccess.get_file_as_string(path).strip_edges())
		var fresh := Time.get_unix_time_from_system() - FileAccess.get_modified_time(path) < STALE_SEC
		if other > 0 and other != OS.get_process_id() and fresh and OS.is_process_running(other):
			return false
	_mine = true
	_touch()
	return true


func _touch() -> void:
	if not _mine:
		return
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f != null:
		f.store_string(str(OS.get_process_id()))
		f.close()
	var tree := Engine.get_main_loop() as SceneTree
	if tree != null:
		tree.create_timer(10.0, true).timeout.connect(_touch)


func release() -> void:
	if _mine and FileAccess.file_exists(path):
		DirAccess.remove_absolute(path)
	_mine = false
