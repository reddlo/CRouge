extends RefCounted
## 「篝火约定」通用规则常量与文字。所有数值暂定，改这里即可。
## 对应设计文档 docs/design/campfire-pact.md 第 3 节。

## 固定步长（秒）。战斗逻辑只按这个步长推进，同样输入必得同样结果。
const DT := 0.1
## 战斗最长时间，超时按「撤退」结束。
const MAX_BATTLE_TIME := 90.0

## 「每次」类约定的冷却：同一条约定 3 秒内最多响一次。
const EACH_COOLDOWN := 3.0
## 「挡」的持续时间：站到对象身前后，这段时间内打向对象的攻击都由挡的人挨。
const GUARD_WINDOW := 3.0
## 「引」的持续时间。
const DRAW_WINDOW := 3.0
## 兑现一条约定后，这个人在这段时间内忙着，不能再兑现别的约定。
const REACT_BUSY := 0.5
## 人忙着时，后到的约定最多等这么久；等不到记为「没赶上」。
const REACT_WAIT := 1.0
## 链深上限：约定引发的事件最多再引发一层约定。
const MAX_CHAIN_DEPTH := 2

## 一场里倒下这么多人，队伍就撤下来（这一场算没打下来）。
const RETREAT_WHEN_DOWN := 2

## 挂彩：生命跌破这个比例。濒死：跌破这个比例。
const HURT_RATIO := 0.5
const NEAR_DEATH_RATIO := 0.2
## 治疗者只给生命低于这个比例的人治伤。
const HEAL_THRESHOLD := 0.7
## 「不管」省下的一手，让下一个动作乘以这个倍数。
const IGNORE_BOOST := 1.5
## 每名同伴最多记住几句话。
const MAX_PACTS_PER_COMPANION := 2
## 每名同伴每局最多自发立约几次。
const MAX_SPONTANEOUS_PER_COMPANION := 1

## 可以触发约定的时机。
const WHEN_NAMES := {
	"start": "开场",
	"targeted": "被瞄准",
	"hit": "挨打",
	"hurt": "挂彩",
	"near_death": "濒死",
	"down": "倒下",
	"kill": "得手",
}

## 动作：卡片上的说法与执行阶段（阶段小的先执行；挡在伤害结算前）。
const ACTIONS := {
	"guard": {"card": "挡在他身前，替他挨", "phase": 0},
	"bandage": {"card": "包，排在别人前面", "phase": 2},
	"stab": {"card": "捅（开场先藏起来，趁乱出手不暴露）", "phase": 3},
	"draw": {"card": "引（把对方的注意力拉到自己身上）", "phase": 3},
	"ignore": {"card": "不管（省下的一手加强下一个动作）", "phase": 3},
}

## 持续状态类时机：冷却里错过的，冷却结束时若状态还在就补上兑现。「挨打」这类瞬间的事不补。
const PERSISTENT_WHEN := ["hurt", "near_death"]

const TIMES_NAMES := {"once": "一次", "per_battle": "每场一次", "each": "每次"}

## 卡片的人话写法。{X} 是时机里的那个人，{T} 是动作的对象。
const WHEN_TEXT := {
	"start": "一开打",
	"targeted": "{X}一被人瞄上",
	"hit": "{X}一挨打",
	"hurt": "{X}一挂彩（血掉到一半以下）",
	"near_death": "{X}一快不行（血不到两成）",
	"down": "{X}一倒下",
	"kill": "{X}一放倒人",
}
const ACTION_TEXT := {
	"guard": "就挡到{T}身前，接下来 3 秒里打向{T}的都由自己挨",
	"bandage": "就先给{T}包扎，排在别人前面",
	"stab": "就从背后捅{T}一刀（开打先藏好，趁乱出手不露形）",
	"draw": "就大喊一声，让{T}接下来 3 秒只盯着自己",
	"ignore": "也不回头，把这一手省下来，下一次出手加重一半",
}
const TIMES_TEXT := {
	"once": "只兑现一次，之后作废。",
	"per_battle": "每场最多兑现一次。",
	"each": "每次都算，但同一句话 3 秒内最多兑现一次。",
}
## 持续状态（挂彩、濒死）的「每次」多一句：冷却里错过的，到时状态还在就补上。
const TIMES_TEXT_PERSISTENT := {
	"each": "每次都算，但同一句话 3 秒内最多兑现一次；这 3 秒里又出事的，3 秒一过若人还没缓过来，就补上一次。",
}
const RIDER_NAMES := {"debt_life": "欠命"}


static func phase_of(action: String) -> int:
	return int(ACTIONS[action]["phase"])
