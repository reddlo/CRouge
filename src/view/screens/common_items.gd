extends RefCounted
## 独立分支可以没有 common。合并后直接复用同一套物品及说明卡，不在每次移鼠标时创建节点。
const VIEW := "res://src/view/common/item_view.gd"
const CARD := "res://src/view/common/item_card.gd"
const THEME := "res://src/view/common/cut_theme.gd"

var _scripts: Dictionary = {}
var _pool: Dictionary = {}
var _used: Dictionary = {}
var enabled: bool = true
var margin: Vector2
var host: Control

func setup(parent: Control) -> void:
	host = parent
	for path: String in [VIEW,CARD,THEME]:
		if ResourceLoader.exists(path):
			_scripts[path] = load(path)
			_pool[path] = []

func begin(origin: Vector2, large: bool, motion: int) -> void:
	margin = origin
	_used = {VIEW:0,CARD:0}
	if _scripts.has(THEME):
		_scripts[THEME].text_scale = 1.25 if large else 1.0
		_scripts[THEME].motion = motion

func available() -> bool:
	return enabled and _scripts.has(VIEW)

func finish() -> void:
	for path: String in [VIEW,CARD]:
		var nodes: Array = _pool.get(path,[])
		for i: int in range(_used[path],nodes.size()):
			nodes[i].hide()

func place(data: Dictionary, r: Rect2, detail: bool, layer: int, mode: String = "shelf") -> Control:
	var path: String = CARD if detail else VIEW
	if not enabled or not _scripts.has(path):
		return null
	var i: int = _used[path]
	var nodes: Array = _pool[path]
	if i == nodes.size():
		var node: Control = _scripts[path].new()
		host.add_child(node)
		nodes.append(node)
	var figure: Control = nodes[i]
	_used[path] += 1
	figure.mouse_filter = Control.MOUSE_FILTER_STOP if detail else Control.MOUSE_FILTER_IGNORE
	figure.z_index = layer*4 + (2 if detail else 1)
	figure.position = margin+r.position
	figure.size = r.size
	figure.modulate = Color.WHITE
	figure.rotation = 0
	if figure.get("card") != data or figure.get_meta("usage","") != mode:
		figure.call("setup",data,"" if detail else mode)
		figure.set_meta("usage",mode)
	figure.show()
	return figure
