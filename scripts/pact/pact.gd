extends RefCounted
## 一条约定：谁（speaker）+ 什么时候（when + subject）+ 对谁（target）+ 做什么（action）+ 几次（times）+ 附言（rider）。
## target 取值："subject" 即时机里的那个人；"attacker" 即打他的那个人；或某个单位 id。

const Rules := preload("res://scripts/pact/pact_rules.gd")

var id := ""
var speaker := ""
var when := ""
var subject := ""
var target := "subject"
var action := ""
var times := "each"
var rider := ""
var line := ""
var order := 0

# 运行时（每场战斗新建，互不影响）
var cooldown_until := 0.0
var used := false
var voided := false
var pending := false
## 冷却里错过的「持续状态」触发（挂彩、濒死），冷却结束时若仍成立就补上。
var deferred = null
var fired := 0


static func from_dict(pact_id: String, d: Dictionary):
	var p = load("res://scripts/pact/pact.gd").new()
	p.id = pact_id
	p.speaker = str(d.get("speaker", ""))
	p.when = str(d.get("when", ""))
	p.subject = str(d.get("subject", ""))
	p.target = str(d.get("target", "subject"))
	p.action = str(d.get("action", ""))
	p.times = str(d.get("times", "each"))
	p.rider = str(d.get("rider", ""))
	p.line = str(d.get("line", ""))
	return p


## 检查零件是否都合法，返回问题列表（空表示合法）。
static func validate_dict(pact_id: String, d: Dictionary, unit_ids: Array) -> Array[String]:
	var problems: Array[String] = []
	if not unit_ids.has(str(d.get("speaker", ""))):
		problems.append("%s：未知的说话人 %s" % [pact_id, d.get("speaker")])
	if not Rules.WHEN_NAMES.has(str(d.get("when", ""))):
		problems.append("%s：未知的时机 %s" % [pact_id, d.get("when")])
	if not unit_ids.has(str(d.get("subject", ""))):
		problems.append("%s：未知的时机对象 %s" % [pact_id, d.get("subject")])
	var t := str(d.get("target", "subject"))
	if t != "subject" and t != "attacker" and not unit_ids.has(t):
		problems.append("%s：未知的对谁 %s" % [pact_id, t])
	if not Rules.ACTIONS.has(str(d.get("action", ""))):
		problems.append("%s：未知的动作 %s" % [pact_id, d.get("action")])
	if not Rules.TIMES_NAMES.has(str(d.get("times", "each"))):
		problems.append("%s：未知的次数 %s" % [pact_id, d.get("times")])
	var r := str(d.get("rider", ""))
	if r != "" and not Rules.RIDER_NAMES.has(r):
		problems.append("%s：未知的附言 %s" % [pact_id, r])
	if str(d.get("line", "")) == "":
		problems.append("%s：缺少原话" % pact_id)
	return problems


func copy():
	var p = load("res://scripts/pact/pact.gd").new()
	p.id = id
	p.speaker = speaker
	p.when = when
	p.subject = subject
	p.target = target
	p.action = action
	p.times = times
	p.rider = rider
	p.line = line
	p.order = order
	return p


## 卡片：用人话复述这句话——谁、什么时候、做什么、多久一次。names 为 id → 显示名。
func card_text(names: Dictionary) -> String:
	var subj: String = names.get(subject, subject)
	var tgt := ""
	match target:
		"subject":
			tgt = subj
		"attacker":
			tgt = "打%s的那个人" % subj
		_:
			tgt = names.get(target, target)
	var who: String = names.get(speaker, speaker)
	if subject == speaker:
		subj = "自己"
	var text := "%s答应：%s，%s。%s" % [who, Rules.WHEN_TEXT[when].replace("{X}", subj),
		Rules.ACTION_TEXT[action].replace("{T}", tgt),
		Rules.TIMES_TEXT_PERSISTENT.get(times, Rules.TIMES_TEXT[times]) if Rules.PERSISTENT_WHEN.has(when) else Rules.TIMES_TEXT[times]]
	if rider == "debt_life":
		text += "附言：兑现第一次起，%s就欠%s一条命。" % [names.get(subject, subject), who]
	return text
