class_name WaterMotion
extends RefCounted
## 肚里的水怎么动（20 号文档第四节）。物品和计分水桶共用这一套：
## 水面 = 真水位 + 左右对称、平均为零的起伏 + 平均为零的倾斜。任何时刻按宽度平均，水面就在真水位上。
## 一切都是演出时钟的函数，不在帧里积分：暂停就停，拖动、跳着看直接到位，不用追。
##
## 每件物品一条「水账」（Track）：受了几下力（触发、被快进、被抽、跷跷板歪）、何时被减速、被封住、何时倒空、何时被灌。
## sample(track, sec, level, cap_bounce) 给出 shader 要的五个数：显示水位、起伏幅度、倾斜、相位、波数。

const Cut := preload("res://src/view/common/cut_theme.gd")

const IDLE := 0.006          # 平时轻轻起伏（按肚子高度算）
const IDLE_FULL := 0.012     # 九成以上：起伏变密、略大，看得出快满了
const FULL_AT := 0.9
const DECAY := 0.9           # 晃一下以后衰减的时间常数（秒）
const TILT_DECAY := 0.7
const TILT_HZ := 1.3
const WAVE_HZ := 0.85
const DRAIN := 0.25          # 触发倒空：水在这么久里落下去（只是画面，不动结算时刻）
const BOUNCE_DECAY := 0.18
const BOUNCE_HZ := 2.2
const REACH := 3.5           # 多久以前的力不再算（秒）

## 一件物品的水账。时刻都是演出秒（score 的 hits）。
class Track:
	var seed: float = 0.0
	var kicks: Array = []      # [秒, 起伏力, 倾斜力]
	var drains: Array = []     # [秒, 倒空前的水位]
	var fills: Array = []      # [秒, 回弹量]
	var slow: Array = []       # [起, 止]：被减速，晃得慢一半
	var stop: Array = []       # [起, 止]：被封住，静止

static func track(key: String) -> Track:
	var t := Track.new()
	t.seed = float(absi(hash(key)) % 6283) / 1000.0   # 满屏物品的相位错开
	return t

## 这件物品自己的钟：被减速时走一半，被封住时停。
static func clock(t: Track, sec: float) -> float:
	var lost := 0.0
	for span: Array in t.stop:
		lost += _overlap(span, sec)
	for span: Array in t.slow:
		var over := _overlap(span, sec)
		for hold: Array in t.stop:
			over -= _overlap([maxf(span[0],hold[0]), minf(span[1],hold[1])], sec)
		lost += 0.5 * maxf(0.0, over)
	return sec - lost

static func _overlap(span: Array, sec: float) -> float:
	return maxf(0.0, minf(float(span[1]), sec) - float(span[0]))

## level：真水位 0..1；bounce_cap：涨水回弹最多多高（物品 0.01，计分水桶一格刻度的十分之一）。
## 返回 {level, amp, tilt, phase, waves}。amp、tilt 都按肚子高度的比例。
static func sample(t: Track, sec: float, level: float, bounce_cap: float = 0.01) -> Dictionary:
	var strength: float = [0.0, 0.5, 1.0][clampi(Cut.motion, 0, 2)]
	var shown := clampf(level, 0.0, 1.0)
	var full := shown >= FULL_AT
	var out := {"level": shown, "amp": 0.0, "tilt": 0.0, "phase": 0.0, "waves": 3.0 if full else 2.0}
	if strength <= 0.0:
		return out   # 减少动态：只留水位
	# 倒空：从倒空前的水位落下去
	for d: Array in t.drains:
		var since := sec - float(d[0])
		if since >= 0.0 and since < DRAIN:
			var u := since / DRAIN
			shown = maxf(shown, float(d[1]) * (1.0 - u * u))
	var me := clock(t, sec)
	var amp := IDLE_FULL if full else IDLE
	var tilt := 0.0
	for k: Array in t.kicks:
		var at := float(k[0])
		if at > sec or sec - at > REACH:
			continue
		var age := me - clock(t, at)
		amp += float(k[1]) * exp(-age / DECAY)
		tilt += float(k[2]) * exp(-age / TILT_DECAY) * sin(TAU * TILT_HZ * age)
	# 涨水回弹：被灌一下水面先冲过头一点再回来，最多 bounce_cap
	for f: Array in t.fills:
		var since := sec - float(f[0])
		if since >= 0.0 and since < 1.0:
			shown += minf(float(f[1]), bounce_cap) * exp(-since / BOUNCE_DECAY) * sin(TAU * BOUNCE_HZ * since)
	shown = clampf(shown, 0.0, 1.0)
	amp *= strength
	tilt *= strength
	# 靠近空、满两头收到零：起伏和倾斜加起来不越过肚子的上下沿
	var room := minf(shown, 1.0 - shown) * 0.9
	var need := amp + absf(tilt) * 0.5
	if need > room:
		var k := room / maxf(need, 0.0001)
		amp *= k
		tilt *= k
	out.level = shown
	out.amp = amp
	out.tilt = tilt
	out.phase = TAU * WAVE_HZ * me + t.seed
	return out

## 水面在 u（0..1，肚子从左到右）处比平均水位高多少（按肚子高度）。和 belly.gdshader 同一个式子。
## 起伏是驻波 cos(2π·波数·(u−½))·cos(相位)，倾斜是 tilt·(u−½)：按 u 平均都为零。
static func offset(m: Dictionary, u: float) -> float:
	return float(m.amp) * cos(TAU * float(m.waves) * (u - 0.5)) * cos(float(m.phase)) + float(m.tilt) * (u - 0.5)

## 气泡：三到五个硬边小泡慢慢往上走。返回 [u, 离水底的比例, 半径比例]，只用在够大的肚子上。
static func bubbles(m: Dictionary, seed: float, count: int = 4) -> Array:
	var out: Array = []
	var level := float(m.level)
	if level <= 0.04:
		return out
	for i: int in count:
		var s := seed * 3.1 + float(i) * 1.7
		var speed := 0.07 + 0.03 * fposmod(s, 1.0)
		var rise := fposmod(float(m.phase) / (TAU * WAVE_HZ) * speed + fposmod(s * 0.37, 1.0), 1.0)
		var u := 0.2 + 0.6 * fposmod(s * 0.61, 1.0) + 0.04 * sin(rise * TAU)
		out.append([u, rise * level * 0.92, 0.018 + 0.008 * float(i % 2)])
	return out
