extends RefCounted

## 一页一个时钟。记录每行出现前后的队伍快照，回翻时不重算规则。
var ui
var lines := {}
var opening := {}
var events := {}
var rows := []
var cursor := -1
var clock := 0.0
var done := true
var balance_line := -1
var final_view := {}
var plan := {}

func _init(root):
	ui = root
	var game = ui.game
	final_view = game.view_state()
	opening = game.opening_view.duplicate(true) if game.opening_view else final_view.duplicate(true)
	if game.st.step in ["pro","inn"]:
		opening.money = -1
	balance_line = game.balance_line
	var enemy := ""
	for source in game.battle_events:
		var e = source.duplicate()
		if e.type=="target":
			enemy = "弓手" if game.st.step=="slope" else {"scar":"疤脸","maqi":"麻七"}.get(e.hand,"刀手")
		e.enemy = enemy
		e.fall = e.type=="land" and int(e.wound)>=ui.Game.R.DOWN
		events[e.line] = e
	plan = opening.duplicate(true)

func register(i: int, text: String, heading: bool):
	var before = plan.duplicate(true)
	var key = ui.game.line_keys.get(i,"")
	var event = events.get(i,{})
	if i==balance_line or key in ["peddler.say","say.pay","med.buy","m2.soup.talk"]:
		plan.money = final_view.money
		plan.debt = final_view.debt
	if key=="slope.heal" or key.begins_with("ditch.after") or key=="med.buy":
		plan.wound = final_view.wound.duplicate()
		plan.gone = final_view.gone.duplicate()
	if ui.game.line_keys.get(i-1)=="say.pay":
		plan.wound = final_view.wound.duplicate()
	if key.begins_with("end.gone."):
		plan.gone.append(key.get_slice(".",2))
	if event:
		event.text = text
		if event.type=="land":
			plan.wound[event.who] = event.wound
		if event.get("act")=="heal":
			plan.wound[event["for"]] = 0
	var duration := .14
	if event:
		duration = 2.4 if event.type=="replay" else .75
	elif heading:
		duration = 1.95
	elif ui.game.st.over:
		duration = .30
	lines[i] = {"before":before,"after":plan.duplicate(true),"event":event,"text":text,
		"duration":duration,"heading":heading,"nodes":[],"number":i}

func start(sheet):
	rows = sheet.get_meta("lines")
	cursor = -1
	clock = 0
	done = rows.is_empty()
	if is_instance_valid(ui.battle):
		ui.battle.hide()
		ui.battle.queue_free()
		ui.battle = null
	ui.apply_view(opening if done else rows[0].before,false)
	ui.weight.hide()
	if is_instance_valid(ui.hint_box):
		ui.hint_box.hide()
	if done:
		return
	for row in rows:
		for node in row.nodes:
			node.modulate.a = 0
	if ui.settings.motion:
		advance(0)
	else:
		finish(true)

func enter(row, audible: bool):
	var motion = audible and ui.settings.motion
	ui.apply_view(row.after,motion)
	if row.has("face"):
		row.face.change_face(row.image,motion and not row.first)
	if "秤砣" in row.text:
		var st = ui.game.st
		ui.weight_hint = "还不知道秤砣在谁手里。"
		if ui.game.knows("K3") or st.ferry.get("weight",false):
			ui.weight_hint = "现在在小柯手里。"
		elif "K3" in st.memory.facts:
			ui.weight_hint = "上一局记得，在小柯手里。"
		ui.weight.show()
	if audible:
		ui.media.cue("sfx_line")
		if "结" in row.text and ("绳" in row.text or "解开" in row.text or "打了" in row.text):
			ui.media.cue("sfx_knot")
		if "敷" in row.text or "包扎" in row.text or "糊在" in row.text or "包了伤" in row.text:
			ui.media.cue("sfx_heal")
		var coins = row.before.money-row.after.money
		if "数出四个铜子" in row.text:
			coins = 4
		for i in maxi(coins,0):
			ui.media.delayed_cue(ui.pages[ui.page],"sfx_coin",.12*i)
	if row.event:
		if not is_instance_valid(ui.battle):
			ui.battle = ui.put(ui.layer,preload("battle.gd").new(),0,0,780,720)
			ui.battle.setup(ui)
		ui.battle.begin(row.event,audible)

func paint(row, time: float):
	for node in row.nodes:
		var progress := clampf(time/(1.5 if row.heading else .22),0,1)
		if row.event:
			progress = 1.0
		node.modulate.a = 1-pow(1-progress,3)
		node.position.y = node.get_meta("home") + (1-node.modulate.a)*8
	if row.event:
		ui.battle.draw_beat(time)

func advance(delta: float):
	if done:
		return
	clock += delta
	if cursor<0 or clock>=rows[cursor].duration:
		if cursor>=0:
			paint(rows[cursor],rows[cursor].duration)
		cursor += 1
		clock = 0
		if cursor==rows.size():
			done = true
			return
		enter(rows[cursor],true)
	paint(rows[cursor],clock)

func finish(audible := false):
	# 快进也结束独立于逐行时钟的换图淡入。
	for face in ui.party_faces.values():
		face.change_face(face.current,false)
	if is_instance_valid(ui.battle):
		for face in ui.battle.hit_faces.values():
			face.change_face(face.current,false)
	for row in rows:
		if row.has("face"):
			row.face.change_face(row.face.current,false)
	if done:
		return
	for i in range(maxi(0,cursor),rows.size()):
		if i!=cursor:
			enter(rows[i],audible)
		paint(rows[i],rows[i].duration)
	done = true
