class_name ItemArt
extends RefCounted
## 只在正式稿缺席时查母版。导出用导入资源，纯净 checkout 的 -s 可直接读 PNG。

const FINAL := "res://assets/art/items/"
const Cut := preload("res://src/view/common/cut_theme.gd")
const PILOT := "res://assets/art/fx/pilot/"
const PILOT_NAMES := {
	"滚蛋":"gundan", "冷板凳":"lengbandeng", "水涨船":"shuizhangchuan", "搁浅的船":"shuizhangchuan",
	"落井石":"luojingshi", "压箱底":"yaxiangdi", "拖油瓶":"tuoyouping", "软柿子":"ruanshizi",
	"墙头草":"qiangtoucao", "半桶水":"bantongshui", "铁公鸡":"tiegongji", "门挡":"mendang",
	"门槛":"mendang", "漏勺":"loushao", "关不严的龙头":"guanbuyandelongtou", "歪龙头":"guanbuyandelongtou",
	"烂摊子":"lantanzi", "大肚缸":"dadugang", "大肚坛":"dadugang", "没底的缸":"dadugang"
}
static var _cache: Dictionary = {}
static var _textures: Dictionary = {}
static var _marks: Dictionary = {}
const KEEP := 48

## 编号从印记清单取文件。旧的展示卡没有编号时，才查清单里的名字。
static func mark(group: String, id: String) -> Texture2D:
	if id.is_empty():
		return null
	var root := "res://assets/art/marks/"+group+"/"
	if not _marks.has(group):
		var source := root+"meta.json"
		var book := JSON.new()
		if book.parse(FileAccess.get_file_as_string(source)) != OK or not book.data is Dictionary:
			push_error("%s 第 %d 行，%s" % [source,book.get_error_line(),book.get_error_message()])
			return null
		_marks[group] = book.data
	var meta: Dictionary = _marks[group]
	var key := str(meta.names.get(id,id))
	if not meta.items.has(key):
		return null
	return texture(root+str(meta.items[key].file))

static func mark_name(group: String, id: String) -> String:
	if not _marks.has(group):
		mark(group,id)
	var meta: Dictionary = _marks.get(group,{})
	var key := str(meta.get("names",{}).get(id,id))
	return str(meta.get("items",{}).get(key,{}).get("name",""))

static func texture(path: String) -> Texture2D:
	if _textures.has(path):
		return _textures[path]
	var tex: Texture2D
	if Cut.can_load(path):
		tex = load(path) as Texture2D
		if tex and not tex.has_mipmaps():
			var raw := tex.get_image()
			if raw and not raw.is_empty():
				if raw.is_compressed():
					raw.decompress()
				if raw.generate_mipmaps() == OK:
					tex = ImageTexture.create_from_image(raw)
	elif OS.has_feature("editor") and FileAccess.file_exists(path):
		var image := Image.new()
		if image.load_png_from_buffer(FileAccess.get_file_as_bytes(path)) != OK:
			push_error("%s 不能读取 PNG" % path)
			return null
		image.generate_mipmaps()
		tex = ImageTexture.create_from_image(image)
	if tex:
		if _textures.size() >= KEEP*3+1:
			_textures.erase(_textures.keys()[0])
		_textures[path] = tex
	return tex

static func get_art(card: Dictionary) -> Dictionary:
	var id := str(card.get("id", ""))
	var tier := clampi(int(card.get("tier", 0)), 0, 3)
	var alias := str(PILOT_NAMES.get(card.get("name", ""), id))
	var key := "%s/%s/%d" % [id, alias, tier]
	if not _cache.has(key):
		var art := _read(FINAL + id + "/", tier, false)
		if art.is_empty():
			art = _read(PILOT + alias + "/", tier, true)
		if _cache.size() >= KEEP:
			_cache.erase(_cache.keys()[0])
		_cache[key] = art
	return _cache[key]

static func _read(folder: String, tier: int, preview: bool) -> Dictionary:
	var file := folder + "meta.json"
	if not FileAccess.file_exists(file):
		return {}
	var json := JSON.new()
	if json.parse(FileAccess.get_file_as_string(file)) != OK or not json.data is Dictionary:
		push_error("%s 第 %d 行，%s" % [file, json.get_error_line(), json.get_error_message()])
		return {}
	var meta: Dictionary = json.data
	var levels: Variant = meta.get("belly", {})
	var grade := str(tier)
	if preview and levels is Dictionary and not levels.has(grade) and not levels.is_empty():
		grade = str(levels.keys()[0])
	var prefix := folder + grade
	var base := texture(prefix + ".png")
	var mask := texture(prefix + "-belly.png")
	if not base or not mask:
		return {}
	var dims := base.get_size()
	var edges: Variant = levels.get(grade) if levels is Dictionary else null
	if levels is Array and levels.size() > tier:
		edges = levels[tier]
	if not edges is Array or edges.size() != 2 or dims != mask.get_size():
		push_error("%s 第 %s 档肚子上下沿或遮罩尺寸有误" % [file, grade])
		return {}
	var middle := [dims.x / 2.0, (float(edges[0])+float(edges[1])) / 2.0]
	var center: Array = meta.get("center", {}).get(grade, middle)
	return {"base":base, "mask":mask, "cuts":texture(prefix + "-cuts.png"), "size":dims,
		"hook":_point(meta, "hook", dims), "mouth":_point(meta, "mouth", dims),
		"open":_point(meta, "open", dims), "center":Vector2(center[0], center[1]) / dims,
		"bounds":Vector2(edges[0], edges[1]) / dims.y}

static func _point(meta: Dictionary, key: String, dims: Vector2) -> Vector2:
	var p: Array = meta.get(key, [dims.x * 0.5, dims.y if key == "open" else 0.0])
	return Vector2(p[0], p[1]) / dims
