extends RefCounted
## 战斗零件贴图（art/src/battle/v3，README 写着分层和坐标），由 art/src/battle/v3/pack.py 拼成
## assets/art/battle/v3/<名>.png：按 4K 原尺寸（逻辑坐标 2 倍）出，四周各留 PAD 逻辑单位。
## 摆放：图的 viewBox 原点放在 at（当前画笔坐标），贴图从 at-PAD 开始画，逻辑尺寸 = 像素/2。

const DIR := "res://assets/art/battle/v3/"
const PAD := 4.0
const SCALE := 2.0
static var _cache: Dictionary = {}

static func tex(name: String) -> Texture2D:
	if not _cache.has(name):
		_cache[name] = load(DIR + name + ".png")
	return _cache[name]

## 把 name 的 viewBox 原点放在 origin（当前画笔坐标系里）。
static func put(c: CanvasItem, name: String, origin: Vector2) -> void:
	var t := tex(name)
	c.draw_texture_rect(t, Rect2(origin - Vector2(PAD, PAD), t.get_size() / SCALE), false)

## 板：1500×104，上沿中心 (750,0) 是板轴。
const PLANK_AXIS := Vector2(750, 0)
## 支架：左上角放在 (596,756)，在板后。
const SUPPORT_AT := Vector2(596, 756)
## 桶：288×300，(144,102) 是挂点，(144,190) 是翻转销。
const BUCKET_HANG := Vector2(144, 102)

static func bucket_name(side: int, layer: String) -> String:
	return "bucket-%s-%s" % ["me" if side == 0 else "foe", layer]
