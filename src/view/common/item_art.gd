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
	"大肚缸":"dadugang", "大肚坛":"dadugang", "没底的缸":"dadugang"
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
	var _c := FrameCost.begin()
	var _r = _texture_raw(path)
	FrameCost.add("取物品图", _c)
	return _r

static func _texture_raw(path: String) -> Texture2D:
	if _textures.has(path):
		_touch(_textures, path)
		return _textures[path].tex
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
		_put(_textures, path, tex, ITEM_CAP_MB)
	return tex


# ---- 有上限的图缓存（内存，2026-12-26，量过才定，见 docs/release/perf.md）----
# 每个缓存按估算显存字节封顶，超了丢最久没用的（原来是先进先出、立绘不封顶）。条目：{"tex", "bytes", "used"}。
# 只管显存：实测纹理大小几乎不影响进程工作集（显存不算在里面），所以不缩图、不在后台线程载——
# 缩图要从显存取回整张，后台线程载图都会让工作集多出两三百 MiB，得不偿失。
const ITEM_CAP_MB := 48.0
const SCENE_LAYERS := 9      # 场景大图最多留九层（三个地点），和原来一样多，只是改成丢最久没用的
const PORTRAIT_CAP_MB := 64.0
static var _big: Dictionary = {}
static var _portraits: Dictionary = {}
static var _cache_used: Dictionary = {}
static var _tick: int = 0


## 估算显存字节（RGBA8，带 mipmap 乘 4/3）。
static func _bytes(t: Texture2D) -> float:
	return float(t.get_width() * t.get_height()) * 4.0 * (4.0 / 3.0 if t.has_mipmaps() else 1.0)


static func _touch(cache: Dictionary, path: String) -> void:
	_tick += 1
	cache[path].used = _tick


## 放进缓存，超了（按字节，或按条数 max_n）就丢最久没用的。
static func _put(cache: Dictionary, path: String, tex: Texture2D, cap_mb: float, max_n: int = 0) -> void:
	_tick += 1
	cache[path] = {"tex": tex, "bytes": _bytes(tex), "used": _tick}
	var total := 0.0
	for e: Dictionary in cache.values():
		total += e.bytes
	while cache.size() > 1 and (total > cap_mb * 1048576.0 or (max_n > 0 and cache.size() > max_n)):
		var oldest := ""
		for k: String in cache:
			if k != path and (oldest == "" or cache[k].used < cache[oldest].used):
				oldest = k
		if oldest == "":
			break
		total -= cache[oldest].bytes
		cache.erase(oldest)


static func _load_any(path: String) -> Texture2D:
	if PackedArt.has(path):   # 打包后的场景大图（.bc7z），见 packed_art.gd
		var packed := PackedArt.load_texture(path)
		if packed:
			return packed
	if Cut.can_load(path):
		return load(path) as Texture2D
	if FileAccess.file_exists(path):
		var image := Image.new()
		if image.load_png_from_buffer(FileAccess.get_file_as_bytes(path)) == OK:
			return ImageTexture.create_from_image(image)
	return null


## 立绘：有上限，丢最久没用的（原来看过的全留着，打到第五天就有十六张、一百多 MiB 显存）。
static func portrait(path: String) -> Texture2D:
	var _c := FrameCost.begin()
	var _r = _portrait_raw(path)
	FrameCost.add("取立绘", _c)
	return _r

static func _portrait_raw(path: String) -> Texture2D:
	if _portraits.has(path):
		_touch(_portraits, path)
		return _portraits[path].tex
	var tex := _load_any(path)
	if tex:
		_put(_portraits, path, tex, PORTRAIT_CAP_MB)
	return tex


## 场景大图的一层：最多留 SCENE_LAYERS 层，丢最久没用的。
static func scene(path: String) -> Texture2D:
	var _c := FrameCost.begin()
	var _r = _scene_raw(path)
	FrameCost.add("取场景层", _c)
	return _r

static func _scene_raw(path: String) -> Texture2D:
	if _big.has(path):
		_touch(_big, path)
		return _big[path].tex
	var tex := _load_any(path)
	if tex:
		_put(_big, path, tex, 1.0e9, SCENE_LAYERS)
	return tex


static func get_art(card: Dictionary) -> Dictionary:
	var id := str(card.get("id", ""))
	var tier := clampi(int(card.get("tier", 0)), 0, 3)
	var alias := str(PILOT_NAMES.get(card.get("name", ""), id))
	var key := "%s/%s/%d" % [id, alias, tier]
	if _cache.has(key):
		_tick += 1
		_cache_used[key] = _tick
	if not _cache.has(key):
		var art := _read(FINAL + id + "/", tier, false)
		if art.is_empty():
			art = _read(PILOT + alias + "/", tier, true)
		if _cache.size() >= KEEP:
			var oldest := ""
			for k: String in _cache:
				if oldest == "" or int(_cache_used.get(k, 0)) < int(_cache_used.get(oldest, 0)):
					oldest = k
			_cache.erase(oldest)
			_cache_used.erase(oldest)
		_tick += 1
		_cache_used[key] = _tick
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
