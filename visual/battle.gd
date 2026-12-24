extends Control
## 只渲染当前台词的事件。推进与状态更新由对白页统一驱动。
const NAMES = {"you":"你","vani":"瓦妮","monk":"修士","kid":"小柯"}
const ACTIONS = {"block":"挡下","pull":"拉开","stab":"刺向","heal":"包扎"}
const RED = Color("e05d42")
const GOLD = Color("e8a33d")
var ui
var cards := {}
var filter
var caption
var quote
var speaker
var glow
var arrow := Line2D.new()
var original_positions := {}
var hit_faces := {}
var active := {}
var elapsed := 0.0
var slope := false

func setup(root):
	ui = root
	slope = ui.game.st.step=="slope"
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
	vec2 border=min(UV,1.-UV)*vec2(780.,720.);
	float edge=1.-smoothstep(0.,90.,min(border.x,border.y));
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
		var x: int = [42,204,366,663][i] if slope else 74+i*180
		i += 1
		var slot = ui.rect(self,x,562,92,114,Color("14131691"))
		cards[id] = slot
		original_positions[id] = slot.position
		var face = ui.put(slot,ui.Land.new(),14,4,64,80)
		face.portrait = id
		face.change_face(ui.party_faces[id].current,false)
		ui.label(slot,NAMES[id],0,84,92,17,ui.PAPER).horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		hit_faces[id] = face

	var plaque = ui.rect(self,316 if slope else 132,103,438 if slope else 516,54,Color("141316ed"))
	if ui.art.scene_id=="scene_ferry":
		plaque.position.x = 24
		plaque.size.x = 360
	caption = ui.label(plaque,"",0,9,plaque.size.x,22,GOLD)
	caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	quote = ui.rect(self,304 if slope else 44,412,454 if slope else 692,124,Color("141316dd"))
	speaker = ui.put(quote,ui.Land.new(),10,8,64,80)
	glow = ui.label(quote,"",84,12,quote.size.x-100,21 if slope else 24,GOLD)
	glow.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER

func balanced(text: String) -> String:
	var font = ui.theme.default_font
	var pt = glow.get_theme_font_size("font_size")
	var width = glow.size.x-8
	if font.get_string_size(text,HORIZONTAL_ALIGNMENT_LEFT,-1,pt).x <= width:
		return text
	var split := 0
	var best := INF
	for i in range(3,text.length()-2):
		if text[i] in "。，、！？：；」…）" or text[i-1] in "（「":
			continue
		var left = font.get_string_size(text.left(i),HORIZONTAL_ALIGNMENT_LEFT,-1,pt).x
		var right = font.get_string_size(text.substr(i),HORIZONTAL_ALIGNMENT_LEFT,-1,pt).x
		var cost = absf(left-right)+(0 if text[i-1] in "。，！？" else 90)
		if maxf(left,right) <= width and cost < best:
			split = i
			best = cost
	return text.insert(split,"\n") if split else text

func begin(event: Dictionary, audible: bool):
	active = event
	var sound := ""
	var enemy = event.enemy
	match event.type:
		"target":
			caption.text = enemy+"  →  "+NAMES[event.who]
		"act","replay":
			var target = enemy if event.act=="stab" else NAMES[event["for"]]
			caption.text = NAMES[event.who]+"  ·  "+ACTIONS[event.act]+"  ·  "+target
			if event.type=="replay":
				sound = "sfx_pact_trigger"
				glow.text = balanced(event.text.trim_prefix("——"))
				speaker.portrait = event.who
				speaker.change_face(ui.portraits.resolve(NAMES[event.who],ui.reading.lines[event.line].after,"hard"),false)
				glow.size.y = glow.get_minimum_size().y
				quote.size.y = maxf(96,glow.size.y+24)
				glow.position.y = (quote.size.y-glow.size.y)/2
				speaker.position.y = (quote.size.y-speaker.size.y)/2
				quote.position.y = 166 if slope else 468-quote.size.y/2
			else:
				sound = {"block":"sfx_block","pull":"sfx_pull","heal":"sfx_heal","stab":"sfx_stab"}[event.act]
		"land":
			sound = "sfx_strike"
			caption.text = enemy+"  →  "+NAMES[event.who]+("  ·  倒下" if event.fall else "  ·  负伤")
			if audible and event.fall:
				ui.media.cue("sfx_fall")
		"cancel":
			caption.text = "落空"
		"stopped":
			caption.text = "疤脸停手"
			sound = "sfx_scar_stop"
	if audible and sound!="":
		ui.media.cue(sound)

func draw_beat(t: float):
	elapsed = t
	var b = active
	var slow: bool = b.type=="replay"
	var amount := smoothstep(0,.3,t)*(1-smoothstep(1.9,2.4,t)) if slow else 0.0
	quote.modulate.a = amount
	filter.material.set_shader_parameter("slow",amount)
	var hit: bool = b.type=="land"
	filter.material.set_shader_parameter("red",1-smoothstep(.03,.12,t) if hit else 0.0)
	for id in cards:
		cards[id].get_child(1).add_theme_color_override("font_color",Color(ui.COLORS[NAMES[id]]))
		cards[id].position = original_positions[id]
		cards[id].color = Color("14131691")
		var status = ui.party_status[id].text
		var down := 1.0 if status=="倒下" else 0.0
		if b.get("fall",false) and b.who==id:
			down = pow(clampf(t/.4,0,1),2)
			ui.party_faces[id].set_condition(.8*down,1-.4*down)
		hit_faces[id].set_condition(.8*down,lerpf(.85 if status=="带伤" else 1.0,.6,down),status=="带伤")
		var impact := .30*(1-smoothstep(0,.22,t)) if hit and b.who==id else 0.0
		hit_faces[id].material.set_shader_parameter("impact",impact)
		cards[id].position.y += down*24
		cards[id].rotation = down*.09
	arrow.clear_points()
	if b.type not in ["stopped","cancel"] and b.has("who") and cards.has(b.who):
		var slot = cards[b.who]
		var acting: bool = b.type in ["act","replay"]
		var color := GOLD if acting else RED
		var phase := clampf(t*(.25 if slow else 1.0)/.6,0,1)
		slot.position.y -= sin(phase*PI)*32
		slot.color = Color("14131691").lerp(color,.24)
		slot.get_child(1).add_theme_color_override("font_color",ui.PAPER)
		# 从人物面部下方起笔，避免多目标箭线穿过五官。
		var enemy := Vector2(128,218) if slope else Vector2(331,452)
		if ui.art.scene_id=="scene_ferry":
			enemy = Vector2(485,361)
		var start := enemy
		var end: Vector2 = slot.position+Vector2(46,0)
		if acting:
			start = end
			end = enemy if b.act=="stab" else cards.get(b["for"],slot).position+Vector2(46,0)
		arrow.default_color = color
		var tip := start.lerp(end,.6+.4*smoothstep(0,.4,phase) if acting else 1.0)
		var dir := (start-tip).normalized()*16
		arrow.points = PackedVector2Array([start,tip,tip+dir.rotated(.5),tip,tip+dir.rotated(-.5)])
