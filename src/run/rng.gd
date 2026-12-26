class_name RunRng
## 确定的随机：同一个 seed、同一条流、同一个计数，永远出同一个数。
## 不碰全局随机。state.rng 里每条流一个计数器，取一次加一。

const STREAMS := ["shop", "event", "wild", "foe", "loot", "map"]


static func mix(a: int, b: int) -> int:
	# splitmix64 风格的整数混合，全在 int64 里转，结果取非负 31 位。
	var z: int = a * 0x5851F42D4C957F2D + b * 0x14057B7EF767814F + 0x2545F4914F6CDD1D
	z = (z ^ (z >> 30)) * 0x14057B7EF767814F
	z = (z ^ (z >> 27)) * 0x2545F4914F6CDD1D
	z = z ^ (z >> 31)
	return z & 0x7FFFFFFF


static func stream_id(name: String) -> int:
	var h := 7
	for c in name.to_utf8_buffer():
		h = (h * 131 + c) & 0x7FFFFFFF
	return h


## 取 [0, n) 的整数，并把计数器加一。state 必须是调用方自己的副本。
static func roll(state: Dictionary, stream: String, n: int) -> int:
	if n <= 0:
		return 0
	var rng: Dictionary = state["rng"]
	var k: int = int(rng.get(stream, 0))
	rng[stream] = k + 1
	return mix(mix(int(state["seed"]), stream_id(stream)), k) % n


static func chance(state: Dictionary, stream: String, pct: int) -> bool:
	return roll(state, stream, 100) < pct


static func pick(state: Dictionary, stream: String, arr: Array) -> Variant:
	if arr.is_empty():
		return null
	return arr[roll(state, stream, arr.size())]


## 按权重挑下标。weights 全是非负整数。
static func weighted(state: Dictionary, stream: String, weights: Array) -> int:
	var total := 0
	for w in weights:
		total += int(w)
	if total <= 0:
		return -1
	var r := roll(state, stream, total)
	for i in weights.size():
		r -= int(weights[i])
		if r < 0:
			return i
	return weights.size() - 1


static func shuffled(state: Dictionary, stream: String, arr: Array) -> Array:
	var out := arr.duplicate()
	for i in range(out.size() - 1, 0, -1):
		var j := roll(state, stream, i + 1)
		var t: Variant = out[i]
		out[i] = out[j]
		out[j] = t
	return out
