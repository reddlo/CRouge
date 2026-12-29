class_name PackedArt
extends RefCounted
## 场景大图的压缩包：导入好的数据（画面层是 BC7，遮罩是无损 RGBA）原样再用 zstd 压一道，存成 PNG 旁边的 .bc7z。
## 引擎导入的 BC7 贴图在包里是原样存的，一层 4K 就是 10.5 MiB；同一份数据 zstd 压完三四百 KiB，读出来一毫秒解开，
## 交给显卡的字节和原来导入的一个不差（tools/art/pack_art.gd 从导入结果原样取数据，不重新压）。
## 打包时生成（tools/export/release.py），源 PNG 不进包；开发态没生成就照旧读导入结果。

const MAGIC := "BC7Z"
const VERSION := 1
const EXT := ".bc7z"


## 三个打包目录各挑一张每局必用的：开机查一遍，缺了说明这个包漏了 tools/art/pack_art.gd 那一步。
## 12-28 试玩副本就漏过：按钮底、面板、场景全是空的，也没有一条报错，玩家照着玩了两局。
const MUST := ["res://assets/art/scenes/v3/title-plank.png", "res://assets/art/scenes/v3/fengkoujia.png", "res://assets/art/ui/v3/btn-next-normal.png"]


static func missing(list: Array = MUST) -> PackedStringArray:
	return PackedStringArray(list.filter(func(png: String) -> bool: return not exists(png)))


static func packed_path(png: String) -> String:
	return png.get_basename() + EXT


## 开发态（编辑器版引擎）图改过、重新导入过而 .bc7z 没重打，就当没有，照旧读导入结果。
static func has(png: String) -> bool:
	var file := packed_path(png)
	if not FileAccess.file_exists(file):
		return false
	if OS.has_feature("editor") and FileAccess.file_exists(png + ".import"):
		var since := maxi(FileAccess.get_modified_time(png + ".import"), FileAccess.get_modified_time(png))
		return FileAccess.get_modified_time(file) >= since
	return true


## PNG 导入结果在，或者打包生成的 .bc7z 在。
static func exists(png: String) -> bool:
	return ResourceLoader.exists(png) or has(png)


## 读 .bc7z；没有或坏了返回 null，调用方再走原路。贴图的 resource_path 记成 PNG 的路径，跟原来读到的一样。
static func load_texture(png: String) -> Texture2D:
	var image := read_image(packed_path(png))
	if image == null:
		return null
	var tex := ImageTexture.create_from_image(image)
	tex.set_path_cache(png)
	return tex


## 只在内存里读像素（遮罩取外沿这类）：有 .bc7z 直接解出来，不经显卡；没有就读导入结果。
static func image(png: String) -> Image:
	if has(png):
		var packed := read_image(packed_path(png))
		if packed:
			return packed
	if ResourceLoader.exists(png):
		var tex := load(png) as Texture2D
		return tex.get_image() if tex else null
	return Image.load_from_file(ProjectSettings.globalize_path(png)) if FileAccess.file_exists(png) else null


static func read_image(file: String) -> Image:
	var f := FileAccess.open(file, FileAccess.READ)
	if f == null:
		return null
	if f.get_buffer(4).get_string_from_ascii() != MAGIC or f.get_32() != VERSION:
		push_error("场景压缩包格式不对 " + file)
		return null
	var w := f.get_32()
	var h := f.get_32()
	var format := f.get_32()
	var mipmaps := f.get_8() == 1
	var raw_size := f.get_32()
	var data := f.get_buffer(f.get_length() - f.get_position()).decompress(raw_size, FileAccess.COMPRESSION_ZSTD)
	if data.size() != raw_size:
		push_error("场景压缩包解不开 " + file)
		return null
	return Image.create_from_data(w, h, mipmaps, format, data)


## 写 .bc7z（打包工具用）。image 是导入结果原样取出的压缩数据。
static func write_image(image: Image, file: String) -> int:
	var raw := image.get_data()
	var f := FileAccess.open(file, FileAccess.WRITE)
	if f == null:
		return FileAccess.get_open_error()
	f.store_buffer(MAGIC.to_ascii_buffer())
	f.store_32(VERSION)
	f.store_32(image.get_width())
	f.store_32(image.get_height())
	f.store_32(image.get_format())
	f.store_8(1 if image.has_mipmaps() else 0)
	f.store_32(raw.size())
	f.store_buffer(raw.compress(FileAccess.COMPRESSION_ZSTD))
	f.close()
	return OK
