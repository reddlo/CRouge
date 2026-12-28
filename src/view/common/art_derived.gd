class_name ArtDerived
extends RefCounted
## 图上的几样东西打包前就算好（tools/art/derive_art.gd 生成 assets/art/derived.bin）：
## 不透明外框（used，UV）、立绘的整像素外框（p）、24×24 透明格（alpha）、外形轮廓（ring，UV）。
## 运行时不用再从显卡读回整张图（第一次进商店、战斗的卡顿就在这儿）。
## 文件是一小段索引（JSON：路径 -> [偏移, 长度]）加一整块二进制，整块留在内存里（约 2 MiB），用到哪条再解哪条。
## 开机在后台线程读进来；还没读完就照旧当场算。
##
## 每条的二进制：u16 标记（1 外框、2 整像素外框、4 透明格、8 轮廓），之后按标记依次：
## 外框 4×u16（UV×65535）；整像素外框 4×u32；透明格 72 字节（576 位）；轮廓 u16 块数，每块 u16 点数、点数×2×u16（UV×65535）。

const FILE := "res://assets/art/derived.bin"
static var _index: Dictionary = {}
static var _blob := PackedByteArray()
static var _ready := false

## 后台线程里调：读文件，最后一下整份换上（主线程只读）。
static func load_now() -> void:
	if _ready or not FileAccess.file_exists(FILE):
		return
	var bytes := FileAccess.get_file_as_bytes(FILE)
	if bytes.size() < 4:
		return
	var n := bytes.decode_u32(0)
	var index: Variant = JSON.parse_string(bytes.slice(4, 4 + n).get_string_from_utf8())
	if index is Dictionary:
		_blob = bytes.slice(4 + n)
		_index = index
	_ready = true

static func _entry(path: String) -> Dictionary:
	if not _ready or not _index.has(path):
		return {}
	var at: int = int(_index[path][0])
	var flags := _blob.decode_u16(at)
	at += 2
	var out := {}
	if flags & 1:
		out["u"] = Rect2(_blob.decode_u16(at) / 65535.0, _blob.decode_u16(at + 2) / 65535.0, _blob.decode_u16(at + 4) / 65535.0, _blob.decode_u16(at + 6) / 65535.0)
		at += 8
	if flags & 2:
		out["p"] = Rect2i(_blob.decode_u32(at), _blob.decode_u32(at + 4), _blob.decode_u32(at + 8), _blob.decode_u32(at + 12))
		at += 16
	if flags & 4:
		var bits := PackedByteArray()
		bits.resize(576)
		for i: int in 576:
			bits[i] = (_blob[at + (i >> 3)] >> (7 - (i & 7))) & 1
		out["a"] = bits
		at += 72
	if flags & 8:
		var polys: Array = []
		var count := _blob.decode_u16(at)
		at += 2
		for k: int in count:
			var m := _blob.decode_u16(at)
			at += 2
			var pts := PackedVector2Array()
			pts.resize(m)
			for i: int in m:
				pts[i] = Vector2(_blob.decode_u16(at) / 65535.0, _blob.decode_u16(at + 2) / 65535.0)
				at += 4
			polys.append(pts)
		out["r"] = polys
	return out

static func used(path: String) -> Variant:
	return _entry(path).get("u")

static func used_px(path: String) -> Variant:
	return _entry(path).get("p")

static func alpha(path: String) -> Variant:
	return _entry(path).get("a")

static func ring(path: String) -> Variant:
	return _entry(path).get("r")

## 生成用（tools/art/derive_art.gd）：一条的二进制。
static func pack(used_uv: Variant, used_px_rect: Variant, alpha_bits: Variant, rings: Variant) -> PackedByteArray:
	var b := PackedByteArray()
	var flags := (1 if used_uv != null else 0) | (2 if used_px_rect != null else 0) | (4 if alpha_bits != null else 0) | (8 if rings != null else 0)
	_u16(b, flags)
	if used_uv != null:
		var r: Rect2 = used_uv
		for v: float in [r.position.x, r.position.y, r.size.x, r.size.y]:
			_u16(b, roundi(clampf(v, 0, 1) * 65535.0))
	if used_px_rect != null:
		var p: Rect2i = used_px_rect
		for v: int in [p.position.x, p.position.y, p.size.x, p.size.y]:
			var at := b.size()
			b.resize(at + 4)
			b.encode_u32(at, v)
	if alpha_bits != null:
		var bits: PackedByteArray = alpha_bits
		for i: int in range(0, 576, 8):
			var byte := 0
			for k: int in 8:
				byte = (byte << 1) | (bits[i + k] & 1)
			b.append(byte)
	if rings != null:
		_u16(b, (rings as Array).size())
		for poly: PackedVector2Array in rings:
			_u16(b, poly.size())
			for pt: Vector2 in poly:
				_u16(b, roundi(clampf(pt.x, 0, 1) * 65535.0))
				_u16(b, roundi(clampf(pt.y, 0, 1) * 65535.0))
	return b

static func _u16(b: PackedByteArray, v: int) -> void:
	var at := b.size()
	b.resize(at + 2)
	b.encode_u16(at, v)
