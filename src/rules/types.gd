## 规则层用到的几个小类型：编好的物品、一个「口」、架上的物品、一件发生了的事。
## 只有数据，没有规则。规则在 b_*.gd 里。
extends RefCounted

const SQ := 0
const RD := 1
const SF := 2
const GS := 3
const SHAPE_NAMES: Array[String] = ["方", "圆", "软", "气"]
const SOLID: Array[int] = [0, 1, 2]
const TAG_CHARS := "方圆软气沿尖盖嘴招容滑"

const MODE_RING := 0
const MODE_HOLD := 1
const MODE_NONE := 2

const NEVER := -1000000

# 事件种类（别的物品可能响应的事）
enum { E_START, E_TICK2, E_FALL, E_WET, E_SPILL, E_WASTE, E_ROLL, E_CROSS, E_SINK, E_HIT,
	E_TURN, E_TILT, E_CALL, E_GOO, E_LID, E_UNLID, E_POP, E_RISE, E_BLOCK, E_DUMP, E_RING, E_STASH, E_BREAK, E_COUNT }

# 触发的「是不是说我」
enum { T_ALL, T_SELF, T_NB_IN, T_NB_OUT, T_NB_SIDE, T_FRONT, T_OWN, T_OPP, T_LOW, T_HIGH, T_FLAT, T_SEG }

## 触发名 → [事件种类, 判定]
const TRIGGERS := {
	"start": [E_START, T_ALL], "tick2": [E_TICK2, T_ALL],
	"in_fall": [E_FALL, T_NB_IN], "out_fall": [E_FALL, T_NB_OUT],
	"side_fall": [E_FALL, T_NB_SIDE], "front_fall": [E_FALL, T_FRONT],
	"wet": [E_WET, T_SELF], "spill": [E_SPILL, T_SELF], "spill_own": [E_SPILL, T_OWN],
	"waste_own": [E_WASTE, T_OWN], "roll_own": [E_ROLL, T_OWN], "roll_opp": [E_ROLL, T_OPP],
	"cross_in": [E_CROSS, T_OWN], "cross_out": [E_CROSS, T_OPP],
	"sink_own": [E_SINK, T_OWN], "sink_opp": [E_SINK, T_OPP], "sink_any": [E_SINK, T_ALL],
	"hit_own": [E_HIT, T_OWN], "turn_own": [E_TURN, T_OWN],
	"low": [E_TILT, T_LOW], "high": [E_TILT, T_HIGH], "flat": [E_TILT, T_FLAT],
	"call_me": [E_CALL, T_OWN], "call_opp": [E_CALL, T_OPP],
	"gooed": [E_GOO, T_SELF], "unlid": [E_UNLID, T_SELF],
	"unlid_out": [E_UNLID, T_NB_OUT], "unlid_side": [E_UNLID, T_NB_SIDE],
	"pop_own": [E_POP, T_OWN], "pop_opp": [E_POP, T_OPP],
	"rise": [E_RISE, T_ALL], "block": [E_BLOCK, T_SELF],
	"dump_own": [E_DUMP, T_OWN],
	"stash_side": [E_STASH, T_NB_SIDE], "in_ring": [E_RING, T_NB_IN],
	"break_me": [E_BREAK, T_OWN], "break_opp": [E_BREAK, T_OPP],
	"seg_fall": [E_FALL, T_SEG],
	"goo_any": [E_GOO, T_ALL], "unlid_own": [E_UNLID, T_OWN],
}

const CONDITIONS: Array[String] = ["low", "high", "flat", "not_low", "out_empty", "belly_empty",
	"has_stash", "dumped", "water_half", "before_rise", "ev_opp", "ev_own", "ev_round",
	"seg_tip", "opp_heavier", "front_stuck", "tall", "front_light", "counting_me", "counting_opp", "belly_item", "water_full", "front_empty"]

const ACTIONS: Array[String] = ["fall", "grow", "gas", "knock", "push", "turn", "nail", "crack",
	"gather", "swap", "prick", "rollall", "stash", "swallow", "dump", "again", "boost_next",
	"boost_all", "speed", "tag", "copy", "pour", "drain", "goo", "lid", "open", "wipe", "cut",
	"rush", "arm_up", "arm_down", "tide", "roll_out", "roll_clock", "stack_on", "mortar",
	"fish", "trait", "gas_drift", "hurry", "deepen", "prop", "seat", "pin", "fall_as", "weaken",
	"carry", "hand", "puff", "lend", "shake", "glue_fall"]

const ITEM_TARGETS: Array[String] = ["self", "out", "in", "sides", "outs", "outs3", "ins",
	"fullest", "slowest", "front", "opp_fast1", "opp_fast2", "opp_fast3", "opp_full", "opp_outer", "actor"]


static func tag_bits(text: String) -> int:
	var bits := 0
	for ch in text:
		var k := TAG_CHARS.find(ch)
		if k >= 0:
			bits |= 1 << k
	return bits


static func has_tag(bits: int, ch: String) -> bool:
	return bits & (1 << TAG_CHARS.find(ch)) != 0


## 块堆编号：边 × 12 + 段 × 4 + 形状
static func pile_id(side: int, seg: int, shape: int) -> int:
	return side * 12 + seg * 4 + shape


static func pile_ref(p: int) -> String:
	return "%d/%d/%s" % [p / 12, (p % 12) / 4 + 1, SHAPE_NAMES[p % 4]]


## 向下取整的整除（Python 的 //）。GDScript 的 / 是向零取整，负数会差一。
static func fdiv(a: int, b: int) -> int:
	var q := a / b
	if (a % b != 0) and ((a < 0) != (b < 0)):
		q -= 1
	return q


class Ability:
	var on: String
	var kind: int            # 听哪类事（接满的为 -1）
	var test: int
	var nth: int
	var cond: PackedInt32Array
	var acts: Array          # 每个是编好的 Dictionary，"_op" 是动作序号
	var max_uses: int
	var mod_a: int           # 每几次；0 表示每次
	var mod_b: int
	var has_copy: bool
	var water_full: bool     # 条件里有「肚里满着」：做完算响过一次


class Compiled:
	var id: String
	var name: String
	var tie: String                     # 重量一样时比先手用的名字（data/tie_names.json），不给玩家看
	var tier: int
	var cells: int
	var secs: int
	var base_ticks: int
	var cap: int
	var mode: int
	var tags: int
	var fam: String
	var main: String
	var abils: Array         # Array of Ability
	var key: String          # 重编时用：物品表里的编号，或现拼定义的内容
	var dry: int = 0         # 物品自己带的毛病开关，阵容里写了就盖过
	var fade: int = 0
	var src: Dictionary


class Unit:
	var side: int
	var c: Compiled
	var cell: int
	var last_cell: int
	var segs: PackedInt32Array
	var ref: String
	var is_plank: bool = false
	var pidx: int = 0         # 第几块板材（同格同边几块板材按阵容次序排）
	var tags: int
	## 水位按需算：wbase 是第 wsince 拍末的水，之后每拍涨 wrate，到肚量为止（和逐拍接雨一模一样，只是不用每拍去加）。
	var water: int:
		get:
			var dt := clock.rained - wsince
			if dt <= 0 or wrate == 0:
				return wbase
			var w := wbase + wrate * dt
			return w if w < c.cap else c.cap
		set(v):
			wbase = v
			wsince = maxi(clock.rained, starts)
			_reschedule()
	var wbase: int = 0
	var wsince: int = 0
	var wrate: int = 0
	var clock: Clock
	var due_tick: int = -1       # 哪一拍接满（-1 是不会）
	var full: bool = false       # 接满就响的、此刻满着
	var speed: int
	var goo_until: int = 0
	var lid_until: int = 0
	var open_until: int = 0
	var goo_w: int = 0
	var goo_src: String = ""
	var flat_next: int = 0
	var flat_all: int
	var pct: int
	var belly: int
	var plank: int
	var stash: int = 0
	var has_fall: bool = false
	var fall_shape: int = 0
	var fall_w: int = 0
	var last_ring: int
	var last_react: int = NEVER
	var rings: int = 0
	var used := {}
	var counts := {}
	var dumped: int = 0
	var done: bool = false
	var nailed: bool
	var split: bool
	var inner: Compiled = null
	var ctx: Dictionary
	var fresh: bool = true
	var nb_in: Unit = null
	var nb_out: Unit = null
	var front: Unit = null
	var out_empty: bool = false
	var warned: bool = false
	var starts: int
	var mark: int = 0         # 同链记号
	var tower: bool = false   # 被「往高处摞」记过：没写落点的落块都摞到己方最重那堆
	var goo_keeper: Unit = null   # 带 keep 的糊是谁糊的：到点那团软块落回它那儿
	var no_leak: bool = false     # 水从它这儿接着走的那一步不漏
	var backflow: bool = false    # 它装不下的水往里走
	var sieve: bool = false       # 流到它这儿的水全白流
	var pass_water: bool = false  # 一滴不装，原样往外走，这一步不漏
	var lid_rain: bool = false    # 盖着照样接雨（只是不响）
	var seat := PackedInt32Array()  # 借座：下一块从这几段落，用一次就没
	# 功能系统的开关（凹痕、托付、毛病由 Assemble 写进阵容）
	var dry: int = 0              # 头 n 次响是空响
	var owe: int = 0              # 头 n 次响的落块赊着
	var owe_out: bool = false     # 赊到外侧邻居下一次落块
	var owed: int = 0
	var owe_shape: int = 0
	var leak_in: int = 0          # 每次落块其中百分之几挪到往里一段
	var quiet: bool = false       # 对面挑最快、最满、最靠外的时跳过它
	var mute: bool = false        # 它的落块不惊动邻居和正对面
	var aloof: String = ""        # out 和外侧那件不算挨着；both 谁都不挨
	var bridge: bool = false      # 它两边那两件互相算挨着
	var free_call: int = 0        # 这边头一回计数从这么多拍起
	var guard_seg: bool = false   # 占座：对面送过来的块进不了它这段
	var guard: int = 0            # 它落下的块这么多拍内对面碰不到
	var fixed: bool = false       # 头一块多重，以后每块都这么重
	var fixed_w: int = 0
	var shape_heavy: bool = false # 落块形状跟落点那段最重的一堆
	var fade: int = 0             # 第 k 次落块百分比再减 fade × k，至多减到 −60
	var falls: int = 0
	var nb_in_x: Array = []       # 「两边算挨着」多出来的邻居
	var nb_out_x: Array = []
	var unlid_at: int = NEVER     # 上一次揭盖在第几拍
	var goo_from: int = 0         # 这一团糊从第几拍糊上的
	var ungoo_at: int = NEVER     # 上一次糊到点掉下来在第几拍
	var split_out: bool = false   # 每块分两半，一半往外一段
	var owe_bonus: int = 0        # 赊着的落下时多给几成
	var inner_pct: int = 0        # 套的力道直接给定
	var empty_belly_pct: int = 0  # 板材：那段肚子空着的落块多几成
	var quest: bool = false       # 肚里装着托付

	func is_in(x: Unit) -> bool:
		return x != null and (x == nb_in or x in nb_in_x)

	func is_out(x: Unit) -> bool:
		return x != null and (x == nb_out or x in nb_out_x)

	## 速率变了（糊盖敞、加快、用完了、盖着照接雨）：先把水算到此刻，再按新速率往后算。
	func rerate(cap_rate: int) -> void:
		var now := water
		wbase = now
		wsince = maxi(clock.rained, starts)
		wrate = 0 if done else c.cells * rate(cap_rate)
		_reschedule()

	func _reschedule() -> void:
		var is_full := c.mode == MODE_RING and wbase >= c.cap and c.cap > 0
		if is_full != full:
			full = is_full
			clock.n_full += 1 if is_full else -1
		due_tick = -1
		if c.mode == MODE_RING and not full and wrate > 0:
			due_tick = wsince + (c.cap - wbase + wrate - 1) / wrate
			var bucket: Array = clock.due.get(due_tick, [])
			bucket.append(self)
			clock.due[due_tick] = bucket

	func rate(cap_rate: int) -> int:
		if lid_until and not lid_rain:
			return 0
		var r := 100 + speed
		if open_until:
			r *= 2
		if goo_until:
			r /= 2
		return r if r < cap_rate else cap_rate


## 一场的雨钟：雨算到第几拍、哪一拍谁接满、此刻有几件满着。
class Clock:
	var rained: int = 0
	var due := {}
	var n_full: int = 0


class Ev:
	var kind: int
	var side: int
	var n: int
	var unit: Unit
	var pile: int
	var id: int
	var actor: int
	var segs: PackedInt32Array   # 落块：落到了哪几段

	func _init(k: int, s: int, nn: int = 0, u: Unit = null, p: int = -1, i: int = -1, a: int = -1) -> void:
		kind = k
		side = s
		n = nn
		unit = u
		pile = p
		id = i
		actor = a


class Listener:
	var u: Unit
	var ab: Ability
	var test: int

	func _init(uu: Unit, a: Ability, t: int) -> void:
		u = uu
		ab = a
		test = t
