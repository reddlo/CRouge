class_name FrameCost
extends RefCounted
## 一帧里各段花了多少（微秒）：取图、读回像素、剪纸边、轮廓、场景层、排版、换页……
## 量换页头一帧卡在哪用（长跑脚本 probe 每帧取走一次）。不开（enabled=false）时只多一次判断。

static var enabled := false
static var parts: Dictionary = {}

static func begin() -> int:
	return Time.get_ticks_usec() if enabled else 0

static func add(name: String, since: int) -> void:
	if enabled and since > 0:
		parts[name] = int(parts.get(name, 0)) + (Time.get_ticks_usec() - since)

## 取走这一帧攒下的（毫秒），清零。
static func take() -> Dictionary:
	var out := {}
	for k: String in parts:
		out[k] = snappedf(parts[k] / 1000.0, 0.1)
	parts.clear()
	return out
