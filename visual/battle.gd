extends Control
## 一条只读的表现时间轴。每项均来自本屏已结算的事件，可定位到任意一帧。
const NAMES = {"you":"你","vani":"瓦妮","monk":"修士","kid":"小柯"}
const ACTIONS = {"block":"挡下","pull":"拉开","stab":"刺向","heal":"包扎"}
const RED = Color("e05d42")
const GOLD = Color("e8a33d")
var ui
var beats := []
var cards := {}
var duration := 0.0
var elapsed := 0.0
var index := -1
var filter
var caption
var quote
var glow
var arrow := Line2D.new()
var moments := {}
var original_positions := {}
var hit_faces := {}
var initial_status := {}

func setup(root):
	ui = root
	var enemy := ""
	for e in ui.game.battle_events:
		var beat = e.duplicate()
		var length := .75
		var sound := ""
		match e.type:
			"target":
				enemy = "弓手" if ui.game.st.step=="slope" else {"scar":"疤脸","maqi":"麻七"}.get(e.hand,"刀手")
				beat.text = enemy+"  →  "+NAMES[e.who]
			"act":
				sound = {"block":"sfx_block","pull":"sfx_pull","heal":"sfx_heal","stab":"sfx_stab"}[e.act]
				var target = enemy if e.act=="stab" else NAMES.get(e["for"],"")
				beat.text = NAMES[e.who]+"  ·  "+ACTIONS[e.act]+"  ·  "+target
				var raw = ui.game.st.pact_text.get(e.pact,"")
				beat.quote = raw.substr(raw.find("：")+1)
				if beat.quote != "":
					length = 2.4
					if not moments.has("pact_trigger"):
						moments.pact_trigger = duration+1.25
			"land":
				sound = "sfx_strike"
				beat.fall = int(e.wound)>=ui.Game.R.DOWN
				beat.text = enemy+"  →  "+NAMES[e.who]+("  ·  倒下" if beat.fall else "  ·  负伤")
				if not moments.has("strike"):
					moments.strike = duration+.04
				if beat.fall:
					moments.fall = duration+.52
			"stopped":
				beat.text = "疤脸停手"
				sound = "sfx_scar_stop"
			"cancel":
				beat.text = "落空"
			_:
				continue
		beat.start = duration
		beat.length = length
		beat.sound = sound
		beats.append(beat)
		duration += length
	if beats.is_empty():
		queue_free()
		return
	filter = ui.rect(self,0,0,780,720,Color.WHITE)
	var shader := Shader.new()
	shader.code = """
shader_type canvas_item;
uniform sampler2D screen : hint_screen_texture, filter_nearest;
uniform float slow;
uniform float red;
void fragment(){
	vec3 c=texture(screen,SCREEN_UV).rgb;
	float l=dot(c,vec3(.299,.587,.114));
	c=mix(c,vec3(l),slow*.7)*(1.-slow*.2);
	float edge=smoothstep(.20,.65,length(UV-.5));
	COLOR=vec4(mix(c,vec3(.784,.271,.176),edge*red*.3),1.);
}"""
	filter.material = ShaderMaterial.new()
	filter.material.shader = shader
	add_child(arrow)
	arrow.width = 4
	arrow.antialiased = true
	var i := 0
	for id in NAMES:
		if id in ui.game.st.gone:
			continue
		var x := 64+i*174
		i += 1
		var slot = ui.rect(self,x,500,130,162,Color("141316ee"))
		cards[id] = slot
		original_positions[id] = slot.position
		var face = ui.put(slot,ui.Land.new(),21,9,88,110)
		face.portrait = id
		face.picture = ui.media.image("portraits",ui.PORTRAIT[id])
		face.accent = Color(ui.COLORS[NAMES[id]])
		ui.label(slot,NAMES[id],0,123,130,20,face.accent).horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		hit_faces[id] = face
		initial_status[id] = ui.party_status[id].text
	var plaque = ui.rect(self,132,136,516,58,Color("141316ed"))
	caption = ui.label(plaque,"",0,11,516,23,GOLD)
	caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	quote = ui.rect(self,44,266,692,124,Color("141316dd"))
	glow = ui.label(quote,"",20,18,652,26,GOLD)
	glow.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	if ui.settings.motion:
		seek(0,true)
	else:
		var played := {}
		for event in beats:
			for sound in ["sfx_pact_trigger" if event.get("quote","")!="" else "",event.sound,"sfx_fall" if event.get("fall",false) else ""]:
				if sound != "" and not played.has(sound):
					ui.media.delayed_cue(self,sound,.14*played.size())
					played[sound] = true
		finish()

func _process(delta):
	seek(elapsed+delta,true)

func finish():
	set_process(false)
	if beats.is_empty():
		return
	seek(duration,false)

func seek(time: float,audible := false):
	elapsed = minf(time,duration)
	var n := beats.size()-1
	while n>0 and elapsed<beats[n].start:
		n -= 1
	var b = beats[n]
	var t: float = elapsed-b.start
	var slow: bool = b.get("quote","")!=""
	if n!=index:
		index = n
		caption.text = b.text
		if audible:
			if slow:
				ui.media.cue("sfx_pact_trigger")
			if b.sound!="":
				ui.media.cue(b.sound)
			if b.get("fall",false):
				ui.media.cue("sfx_fall")
		if slow:
			glow.text = "「"+b.quote+"」"
			quote.size.y = glow.get_minimum_size().y+36
			quote.position.y = 340-quote.size.y/2
	var amount := smoothstep(0,.3,t)*(1-smoothstep(1.9,2.4,t)) if slow else 0.0
	quote.modulate.a = amount
	filter.material.set_shader_parameter("slow",amount)
	var hit: bool = b.type=="land"
	filter.material.set_shader_parameter("red",1-smoothstep(.03,.12,t) if hit else 0.0)
	ui.art.get_parent().position.x = 4*cos(t*96)*maxf(0,1-t/.16) if hit else 0.0
	for id in cards:
		cards[id].get_child(1).add_theme_color_override("font_color",Color(ui.COLORS[NAMES[id]]))
		cards[id].position = original_positions[id]
		cards[id].color = Color("141316ee")
		var down := 0.0
		var status = initial_status[id]
		for event in beats:
			if event.start>elapsed:
				break
			if event.type=="land" and event.who==id:
				status = "倒下" if event.fall else "带伤"
			if event.get("act","")=="heal" and event["for"]==id:
				status = ""
			if event.get("fall",false) and event.who==id:
				down = pow(clampf((elapsed-event.start)/.4,0,1),2)
		ui.party_status[id].text = status
		hit_faces[id].modulate = Color.WHITE
		for face in [ui.party_faces[id],hit_faces[id]]:
			face.set_condition(.8*down,lerpf(.85 if status=="带伤" else 1.0,.6,down),status=="带伤")
		cards[id].position.y += down*34
		cards[id].rotation = down*.09
	arrow.clear_points()
	if b.has("who") and cards.has(b.who):
		var slot = cards[b.who]
		var acting: bool = b.type=="act"
		var color := GOLD if acting else RED
		var phase := clampf(t*(.25 if slow else 1.0)/.6,0,1)
		slot.position.y -= sin(phase*PI)*48
		slot.color = Color("141316ee").lerp(color,.24)
		slot.get_child(1).add_theme_color_override("font_color",ui.PAPER)
		if hit:
			hit_faces[b.who].modulate += Color(1,.2,.1,0)*(1-smoothstep(0,.22,t))
		var start := Vector2(390,195)
		var end: Vector2 = slot.position+Vector2(65,0)
		if acting:
			start = end
			end = Vector2(390,195) if b.act=="stab" else cards.get(b["for"],slot).position+Vector2(65,0)
		arrow.default_color = color
		var tip := start.lerp(end,.6+.4*smoothstep(0,.4,phase) if acting else 1.0)
		var dir := (start-tip).normalized()*16
		arrow.points = PackedVector2Array([start,tip,tip+dir.rotated(.5),tip,tip+dir.rotated(-.5)])
	if elapsed>=duration:
		set_process(false)
