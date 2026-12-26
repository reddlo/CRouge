## 板子：两边各三段，每段四种形状各一堆（细则第 5、7、8 节）。
## 下标一律是 边 × 12 + 段 × 4 + 形状。气记在它顶着的那一段，不管是谁放的。
extends RefCounted

const RD := 1
const SF := 2
const GS := 3

var arms: PackedInt32Array            # 边 × 3 + 段
var w := PackedInt32Array()
var nail := PackedInt32Array()
var plus_n := PackedInt32Array()      # 临时的臂：至多算多少分量
var plus_until := PackedInt32Array()
var minus_n := PackedInt32Array()
var minus_until := PackedInt32Array()
var prot := PackedInt32Array()        # 对面动手时：这一边护着的分量（当钉住的看），段 × 4 + 形状
var prot_side := -1
var _dirty := true
var _p0 := 0
var _p1 := 0


func _init(arms_me: Array, arms_foe: Array) -> void:
	arms = PackedInt32Array(arms_me + arms_foe)
	w.resize(24)
	nail.resize(24)
	prot.resize(12)
	for arr in [plus_n, plus_until, minus_n, minus_until]:
		arr.resize(6)


func net(side: int, seg: int) -> int:
	var b := side * 12 + seg * 4
	var left := w[b] + w[b + 1] + w[b + 2] - w[b + 3]
	return left if left > 0 else 0


func pressure(side: int) -> int:
	if _dirty:
		_p0 = _pressure(0)
		_p1 = _pressure(1)
		_dirty = false
	return _p0 if side == 0 else _p1


func diff() -> int:
	if _dirty:
		pressure(0)
	return _p0 - _p1


func _pressure(side: int) -> int:
	var total := 0
	for seg in 3:
		var n := net(side, seg)
		if n == 0:
			continue
		var k := side * 3 + seg
		total += n * arms[k]
		var up := plus_n[k]
		var down := minus_n[k]
		if up:
			total += n if n < up else up
		if down:
			total -= n if n < down else down
	return total


func loose(p: int) -> int:
	var n := w[p] - nail[p]
	if p / 12 == prot_side:
		n -= prot[p % 12]
	return n if n > 0 else 0


## 这一段的圆块有多少滚得动：扣掉钉住的，再扣掉同段软块粘住的等量。
func can_roll(side: int, seg: int) -> int:
	var b := side * 12 + seg * 4
	var held := nail[b + RD] + w[b + SF]
	return w[b + RD] - held if w[b + RD] > held else 0


func add(p: int, n: int) -> void:
	w[p] += n
	_dirty = true


func take_loose(p: int, n: int) -> void:
	w[p] -= n
	_dirty = true


func add_nail(p: int, n: int) -> void:
	nail[p] += n


func set_lever(up: bool, side: int, seg: int, n: int, until: int) -> void:
	var k := side * 3 + seg
	if up:
		plus_n[k] = n
		plus_until[k] = until
	else:
		minus_n[k] = n
		minus_until[k] = until
	_dirty = true


## 拿走 n，先拿没钉的，不够才动钉住的。返回真正拿走的量。
func remove(p: int, n: int) -> int:
	var have := w[p]
	var got := n if n < have else have
	var left := have - got
	w[p] = left
	if nail[p] > left:
		nail[p] = left
	_dirty = true
	return got


## 在给定的段和形状里挑一堆。平手取靠外的段，再按方圆软的次序。返回块堆编号或 -1。
func heaviest(side: int, segs: PackedInt32Array, shapes: Array[int], light: bool, only_loose: bool) -> int:
	var best := -1
	var best_w := 0
	var order := segs.duplicate()
	order.sort()
	order.reverse()
	for seg in order:
		for shape in shapes:
			var p := side * 12 + seg * 4 + shape
			var have := loose(p) if only_loose else w[p]
			if have <= 0:
				continue
			if best < 0 or (have < best_w if light else have > best_w):
				best = p
				best_w = have
	return best
