extends Control

const Game = preload("res://scripts/tp/tp_game.gd")
const Save = preload("res://scripts/tp/tp_save.gd")
const Memory = preload("res://scripts/tp/tp_memory.gd")
const Render = preload("res://scripts/tp/tp_render.gd")
const Land = preload("land.gd")
const Media = preload("media.gd")
const GOLD = Color("e8a33d")
const PAPER = Color("e6d9c4")
const MUTED = Color("b9ad98")
const COLORS = {"瓦妮":"c77e5b","小柯":"dbb562","修士":"91b8ae","你":"acadc1"}
const PLACES = {"老秤死的那一晚":"scene_backroom","驿站":"scene_inn","路上":"scene_road","泥沟":"scene_ditch",
	"第一夜":"scene_campfire","第二夜":"scene_campfire_rock","清晨":"scene_morning","石坡":"scene_slope","渡口":"scene_ferry",
	"渡口，清晨":"scene_soup","对岸":"scene_end_shore","这一局":"scene_end_shore"}

var media = Media.new()
var portraits = preload("portraits.gd").new(media)
var game
var record := {}
var settings := {"flow":2,"volume":75,"mute":false,"motion":true,"full":false}
var directory := "user://visual_dev/"
var storage = preload("storage.gd").new()
var choice_delay := 0.0
var held_keys := {}
var layer: Control
var shortcuts := {}
var option_keys := []
var hint_box
var hint_text
var weight_hint := ""
var animation: Tween
var modal: Control
var art
var battle
var party_faces := {}
var party_status := {}
var checking_input := false
var previous_art
var selecting := false
var reading
var weight
var wallet_text
var debt_box
var read_next
var party_marks := {}
var story: Control
var pages := []
var page := 0
var earlier
var more
var page_number
var menu_divider
var transition: Tween
var menu: ScrollContainer
var formed := false
var tour_driver
var testing := false
var last_scene := ""
var font := FontFile.new()

var closing := false

func close_game():
	if closing:
		return
	closing = true
	skip()
	hide()
	media.closing = true
	for player in media.get_children():
		player.stop()
		player.queue_free()
	await get_tree().process_frame
	if testing:
		OS.delay_msec(250)
	else:
		await get_tree().create_timer(.15).timeout
	get_tree().quit()

func _ready():
	get_tree().auto_accept_quit = false
	get_window().close_requested.connect(close_game)
	get_window().content_scale_size = Vector2i(1280,720)
	get_window().content_scale_mode = Window.CONTENT_SCALE_MODE_CANVAS_ITEMS
	get_window().content_scale_aspect = Window.CONTENT_SCALE_ASPECT_KEEP
	size = Vector2(1280,720)
	add_child(media)
	media.warm_art()
	font.load_dynamic_font("res://visual/fonts/book.ttf")
	theme = Theme.new()
	var face := FontVariation.new()
	face.base_font = font
	face.variation_opentype = {TextServerManager.get_primary_interface().name_to_tag("weight"): 450}
	theme.default_font = face
	theme.default_font_size = 18
	testing = "--tour" in OS.get_cmdline_user_args()
	if testing:
		directory = "user://visual_test/%d-%d/" % [OS.get_process_id(),Time.get_ticks_usec()]
		settings.motion = false
	else:
		if ProjectSettings.get_setting("visual/release_copy",false):
			directory = "user://visual/"
		storage.load_settings(directory+"settings.json",settings)
		storage.load_memory(directory+"memory.json")
	apply_settings(false)
	render()
	if "--verify-first" in OS.get_cmdline_user_args():
		await RenderingServer.frame_post_draw
		var mem = storage.load_memory(directory+"memory.json")
		var opening = Game.create(777,mem)
		if directory=="user://visual/" and not game and option_keys==[1,3] and mem==Memory.load_from("") and opening.st.echoed.is_empty():
			print("FIRST_PASS title fresh ",ProjectSettings.globalize_path(directory))
		close_game()
	elif testing:
		tour_driver = load("res://tools/visual/tour.gd").new()
		tour_driver.run.call_deferred(self)

func apply_settings(save := true):
	AudioServer.set_bus_mute(0,settings.mute)
	AudioServer.set_bus_volume_db(0,linear_to_db(maxf(settings.volume/100.0,.0001)))
	if is_instance_valid(art) and art.material:
		art.set_flow(settings.motion,settings.flow)
	if not testing or "--input-check" in OS.get_cmdline_user_args():
		get_window().mode = Window.MODE_FULLSCREEN if settings.full else Window.MODE_WINDOWED
	if save and not testing:
		Save.write(directory+"settings.json",settings)

func put(parent, node, x, y, w, h):
	parent.add_child(node)
	node.position = Vector2(x,y)
	node.size = Vector2(w,h)
	return node

func rect(parent,x,y,w,h,color):
	var node := ColorRect.new()
	node.color = color
	return put(parent,node,x,y,w,h)

func label(parent,value,x,y,w,pt=18,color=PAPER):
	var node := Label.new()
	node.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	# 按钮尚未挂入场景时也按实际字体量字。先定栏宽，避免在零宽下重复排版。
	node.add_theme_font_override("font",theme.default_font)
	node.add_theme_font_size_override("font_size",pt)
	node.add_theme_color_override("font_color",color)
	node.add_theme_constant_override("line_spacing",4)
	put(parent,node,x,y,w,0)
	node.text = value
	node.size.y = node.get_minimum_size().y
	return node

func button(parent,value,x,y,w,h,action):
	var b := Button.new()
	b.focus_mode = Control.FOCUS_NONE
	for state in ["normal","hover","pressed"]:
		var style := StyleBoxFlat.new()
		style.bg_color = Color({"normal":"2a2622","hover":"3a2f25","pressed":"4e3a28"}[state])
		style.border_color = GOLD if state != "normal" else Color("65523e")
		style.set_border_width_all(1)
		b.add_theme_stylebox_override(state,style)
	var caption = label(b,value,12,0,w-24,17,PAPER)
	h = maxf(h,caption.size.y+12)
	caption.position.y = (h-caption.size.y)/2
	b.pressed.connect(action)
	b.mouse_entered.connect(media.cue.bind("sfx_option_hover"))
	if parent != layer and not modal:
		var mark = ornament(b,"ui_option_mark",0,0,4,h,Color("e8a33d"))
		mark.mouse_filter = Control.MOUSE_FILTER_IGNORE
		mark.modulate.a = 0
		b.mouse_entered.connect(hover.bind(mark,1.0))
		b.mouse_exited.connect(hover.bind(mark,0.0))
	return put(parent,b,x,y,w,h)

func hover(mark,alpha):
	if settings.motion:
		mark.create_tween().set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT).tween_property(mark,"modulate:a",alpha,.09)
	else:
		mark.modulate.a = alpha

func scroll_box(y,h):
	var box := ScrollContainer.new()
	box.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	put(layer,box,809,y,458,h)
	var body := Control.new()
	body.custom_minimum_size.x = 434
	box.add_child(body)
	return box

func new_game(number):
	var mem := storage.load_memory(directory+"memory.json")
	record = Save.new_save(number,mem,"memory.json")
	game = Game.create(number,mem)
	persist()
	render()

func resume_game():
	record = Save.read(directory+"run.json")
	if Save.problem(record)!="":
		title()
		return
	game = Save.replay(record)
	render()

func persist():
	var mem := Memory.merge(storage.load_memory(directory+"memory.json"),game.memory_out())
	if game.st.over:
		mem.runs += 1
		Memory.clear(directory+"run.json")
	else:
		Save.write(directory+"run.json",record)
	if not storage.store_memory(directory+"memory.json",mem):
		storage.notice = "跨局记忆保存失败，请检查磁盘空间。"

func choose(num):
	var count = game.st.pact_order
	if game.choose(num) != "":
		return
	formed = game.st.pact_order > count
	record.choices.append(num)
	persist()
	render()

func title():
	game = null
	render()

func skip():
	if reading:
		reading.finish()
	if animation and animation.is_running():
		animation.pause()
		animation.custom_step(100)
		animation.kill()

func activate(action):
	if selecting:
		return
	skip()
	media.cue("sfx_option_select")
	if settings.motion and (not testing or checking_input):
		selecting = true
		transition = create_tween().set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		transition.tween_property(menu,"modulate",Color(.7,.7,.7,1),.06)
		transition.tween_property(menu,"modulate:a",0.0,.20)
		transition.tween_callback(commit_choice.bind(action))
	else:
		action.call()

func commit_choice(action):
	selecting = false
	action.call()

func _input(event):
	if event is InputEventKey:
		if not event.pressed:
			held_keys.erase(event.keycode)
			return
		if event.echo or held_keys.has(event.keycode):
			get_viewport().set_input_as_handled()
			return
		held_keys[event.keycode] = true
	if not modal and event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		if menu.visible and menu.get_global_rect().has_point(event.position) and (choice_delay > 0 or event.double_click):
			get_viewport().set_input_as_handled()
			return
	if game and not modal and (event is InputEventMouseMotion or event is InputEventMouseButton):
		update_hint(event.position)
	if selecting:
		if (event is InputEventMouseButton or event is InputEventKey) and event.pressed:
			transition.custom_step(1)
			get_viewport().set_input_as_handled()
		return
	if game and not modal and event is InputEventMouseButton and event.pressed and story.get_global_rect().has_point(event.position):
		if event.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN]:
			turn_page(1 if event.button_index == MOUSE_BUTTON_WHEEL_DOWN else -1)
			get_viewport().set_input_as_handled()
			return
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		skip()
	if not event is InputEventKey or not event.pressed or event.echo:
		return
	skip()
	if event.keycode == KEY_ESCAPE:
		toggle_settings()
	elif not modal:
		var n = event.keycode - KEY_0
		if event.keycode >= KEY_KP_0 and event.keycode <= KEY_KP_9:
			n = event.keycode - KEY_KP_0
		if game and more.visible and (n==1 or event.keycode in [KEY_ENTER,KEY_SPACE]):
			turn_page(1)
		elif game and more.visible and n>=0 and n<=9:
			return
		elif choice_delay > 0 and (n in shortcuts or event.keycode in [KEY_ENTER,KEY_SPACE]):
			return
		elif shortcuts.has(n):
			activate(shortcuts[n])
		elif event.keycode in [KEY_ENTER,KEY_SPACE] and shortcuts.size() == 1:
			activate(shortcuts.values()[0])
		elif game and event.keycode in [KEY_PAGEDOWN,KEY_PAGEUP]:
			turn_page(1 if event.keycode == KEY_PAGEDOWN else -1)

func _notification(what):
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		held_keys.clear()

func confirm_restart():
	modal = rect(self,0,0,1280,720,Color("08090b80"))
	var panel = rect(modal,797,245,466,230,Color("25221f"))
	label(panel,"开始新的旅程？",28,25,410,25,GOLD)
	label(panel,"当前旅程的进度会被覆盖，跨局记忆保留。",28,79,410,18)
	button(panel,"取消",28,149,190,48,toggle_settings)
	button(panel,"确认重新开始",238,149,200,48,func():
		toggle_settings()
		new_game(randi()))

func toggle_settings():
	skip()
	if modal:
		modal.queue_free()
		modal = null
		return
	modal = rect(self,0,0,1280,720,Color("08090b40"))
	rect(modal,780,0,500,720,Color("171619"))
	var panel = rect(modal,797,140,466,472,Color("25221f"))
	label(panel,"设置",36,24,350,28,GOLD)
	label(panel,"主音量",36,92,100)
	var volume = put(panel,HSlider.new(),140,93,212,26)
	var percent = label(panel,"%d%%" % settings.volume,357,91,73,19,GOLD)
	percent.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	volume.value = settings.volume
	volume.value_changed.connect(func(v):
		settings.volume = v
		percent.text = "%d%%" % v
		apply_settings())
	var titles := {"mute":"静音","motion":"减少动效","full":"全屏"}
	var y := 147
	for key in titles:
		var check = button(panel,titles[key],36,y,394,44,toggle_option.bind(key))
		check.name = key
		var state = label(check,"",266,7,34,19)
		var rail = switch_part(check,319,9,58,26)
		var knob = switch_part(check,323,12,20,20)
		check.toggled.connect(paint_switch.bind(state,rail,knob))
		check.toggle_mode = true
		var on = not settings.motion if key=="motion" else settings[key]
		check.set_pressed_no_signal(on)
		paint_switch(on,state,rail,knob)
		y += 56
	var row = put(panel,Control.new(),36,319,394,48)
	row.name = "Flow"
	label(row,"画面流动",0,8,106)
	for level in 4:
		var item = button(row,["关","弱","标准","强"][level],108+72*level,0,70,44,select_flow.bind(level))
		item.get_child(0).horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	refresh_flow()
	button(panel,"返回",36,389,394,48,toggle_settings)

func select_flow(level):
	settings.flow = level
	apply_settings()
	refresh_flow()

func refresh_flow():
	var row = modal.get_child(1).get_node("Flow")
	row.get_child(0).text = "画面流动" if settings.motion else "流动已暂停"
	for level in 4:
		var item = row.get_child(level+1)
		var selected = settings.flow == level
		item.disabled = not settings.motion
		item.modulate.a = 1.0 if settings.motion else .55
		var style = item.get_theme_stylebox("normal")
		style.bg_color = Color("60401e") if selected else Color("2a2622")
		style.border_color = GOLD if selected else Color("65523e")
		item.add_theme_stylebox_override("disabled",style)
		item.get_child(0).add_theme_color_override("font_color",GOLD if selected else PAPER)

func toggle_option(key):
	settings[key] = not settings[key]
	apply_settings()
	refresh_flow()

func switch_part(parent,x,y,w,h):
	var part = put(parent,Panel.new(),x,y,w,h)
	part.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var style = StyleBoxFlat.new()
	style.set_corner_radius_all(h/2)
	part.add_theme_stylebox_override("panel",style)
	return part

func paint_switch(on,state,rail,knob):
	state.text = "开" if on else "关"
	state.add_theme_color_override("font_color",GOLD if on else PAPER)
	rail.get_theme_stylebox("panel").bg_color = GOLD if on else Color("70675e")
	knob.get_theme_stylebox("panel").bg_color = Color("30251c") if on else PAPER
	knob.position.x = 354 if on else 322

func reveal(node,delay):
	if settings.motion:
		var duration := .25 if node is Land else .22
		if node == art:
			duration = .7
		elif node is Label:
			animation.tween_property(node,"position:y",node.position.y,duration).from(node.position.y+8).set_delay(delay)
		elif node is Button:
			duration = .18
			animation.tween_property(node,"position:x",node.position.x,duration).from(node.position.x-6).set_delay(delay)
		var fade = animation.tween_property(node,"modulate:a",1.0,duration).from(0.0).set_delay(delay)
		if node == art:
			fade.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		node.modulate.a = 0

func render():
	choice_delay = 0
	skip()
	if layer:
		if settings.motion:
			previous_art = art
			previous_art.reparent(self,false)
		layer.hide()
		layer.queue_free()
	battle = null
	party_faces.clear()
	shortcuts.clear()
	reading = null
	layer = rect(self,0,0,1280,720,Color("201e1c"))
	animation = create_tween().set_parallel().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	animation.tween_interval(.01)
	var place = game.st.place if game else "篝火约定"
	var scene_id = PLACES.get(place,"title_bg")
	if game and game.st.step=="ending" and game.st.outcome=="retreat":
		place = "渡口，夜里"
	backdrop(scene_id)
	ornament(layer,"ui_panel_bg",780,0,500,720,Color("141316eb"))
	rect(layer,780,0,500,720,Color("100f1359"))
	rect(layer,780,0,2,720,Color("846742"))
	label(layer,place,809,20,230,22,GOLD)
	button(layer,"设置",1161,16,82,40,toggle_settings)
	if game and not game.st.over:
		button(layer,"存档退出",1047,16,104,40,close_game)
	ornament(layer,"ui_brush_divider",809,70,434,1,Color("62513b"))
	if not game:
		title_menu()
		return
	party()
	var screen = game.current()
	var opts := {}
	var nums = game.option_nums()
	for i in nums.size():
		opts[nums[i]] = [screen.options[i].label,choose.bind(nums[i])]
	if game.st.over:
		opts[1] = ["回到标题",title]
	choices(opts,screen.prompt)
	var blocks = screen.blocks
	if blocks.is_empty():
		var recent := []
		for line in game.journal():
			if line != "" and not line.begins_with("▶") and not line.begins_with("【"):
				recent.append(line)
		blocks = [recent.slice(-4)]
	write_story(blocks)
	hint_box = rect(layer,496,149,260,46,Color("1d1916fa"))
	hint_box.z_index = 8
	hint_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hint_text = label(hint_box,"",12,9,236,17,PAPER)
	hint_box.hide()
	if game.st.step == "summary":
		media.cue("sfx_ending_sting")
	if formed or "pact.ok" in game.display_keys.values():
		var seal = rect(layer,103,574,574,120,Color("ac8953"))
		ornament(seal,"ui_card_bg",2,2,570,116,Color("221f1e"))
		ornament(seal,"icon_pact",22,31,62,58,Color.TRANSPARENT)
		label(seal,"约定成立",104,18,440,21,GOLD)
		label(seal,Game.Talk.card_text(game.st.pacts.back()),104,61,460,19,PAPER)
		reveal(seal,.1)
		formed = false

func title_menu():
	label(layer,"篝火约定",809,175,430,64,Color("f2e3b3"))
	label(layer,"世上的字都褪了。\n一句话要有人听见，才算数。",813,293,422,21)
	var opts := {1:["新的旅程",func(): new_game(randi())],3:["退出",close_game]}
	if FileAccess.file_exists(directory+"run.json"):
		var issue := Save.problem(Save.read(directory+"run.json"))
		if issue == "":
			opts[1][1] = confirm_restart
			opts[2] = ["继续游戏",resume_game]
		else:
			label(layer,issue,810,384,430,16)
	if storage.notice:
		label(layer,storage.notice,810,434,430,16,GOLD)
	choices(opts,"")

func choices(opts,prompt):
	menu = scroll_box(0,300)
	var body = menu.get_child(0)
	var y := 0.0
	if prompt != "":
		y += label(body,prompt,0,0,431,17,GOLD).size.y+10
	option_keys = opts.keys()
	option_keys.sort()
	for i in option_keys.size():
		var n = option_keys[i]
		shortcuts[i+1] = opts[n][1]
		var b = button(body,opts[n][0],0,y,432,44,activate.bind(opts[n][1]))
		var caption = b.get_child(0)
		caption.size.x = 382
		caption.position.x = 39
		b.size.y = maxf(44,caption.get_minimum_size().y+12)
		caption.position.y = (b.size.y-caption.get_minimum_size().y)/2
		label(b,"%d." % (i+1),12,caption.position.y,27,17,GOLD)
		reveal(b,i*.06)
		y += b.size.y+6
	body.custom_minimum_size.y = y
	menu.size.y = minf(311,y)
	menu.position.y = 702-menu.size.y
	menu_divider = rect(layer,809,menu.position.y-12,434,1,Color("62513b"))

func _process(delta):
	choice_delay = maxf(0,choice_delay-delta)
	if reading and not modal:
		reading.advance(delta)

func starts_paragraph(rows,i,start):
	if i==start or rows[i].who=="":
		return true
	return rows[i].who!=rows[i-1].who or rows[i].image.is_empty()!=rows[i-1].image.is_empty()

# 试排时只读已测量的两种行高。连续说话共用一张图，跨页重新起段。
func layout_page(rows,start,end,gap,sheet=null):
	var big := -1
	for i in range(start,end):
		if rows[i].image and starts_paragraph(rows,i,start):
			big = i
	var y := 0.0
	var floor_y := 0.0
	var face
	var inset := 0
	var large := false
	for i in range(start,end):
		var row = rows[i]
		var first = starts_paragraph(rows,i,start)
		var nodes := []
		if first:
			y = maxf(y,floor_y)
			face = null
			large = i==big
			inset = 0
			if row.image:
				var h = 150 if large else 90
				inset = 132 if large else 84
				floor_y = y+h+gap
				if sheet:
					face = put(sheet,Land.new(),0,y,inset-12,h)
					face.portrait = row.image.id
					face.change_face(row.image,false)
					nodes.append(face)
			if row.who!="":
				if sheet:
					row.tag.reparent(sheet,false)
					row.tag.position = Vector2(inset,y)
					row.tag.size.x = 431-inset
					nodes.append(row.tag)
				y += row.tag.size.y+1
		var height = row.large_height if large else row.words.size.y
		if sheet:
			if row.card:
				row.card.reparent(sheet,false)
				row.card.position.y = y
				nodes.append(row.card)
			var words = row.words
			words.reparent(sheet,false)
			words.position = Vector2(inset+10 if row.card else inset,y+6 if row.card else y)
			words.size = Vector2(411 if row.card else 431-inset,height)
			nodes.append(words)
			if row.info:
				sheet.get_meta("lines").append(row.info)
				row.info.nodes = nodes
				if face:
					row.info.face = face
					row.info.first = first
				for node in nodes:
					node.set_meta("home",node.position.y)
		y += height+gap+(12 if row.card else 0)
	return maxf(y,floor_y)-gap

func page_starts(rows,first,full_height,last_height,gap):
	var starts := []
	for i in rows.size():
		var limit = last_height if i==rows.size()-1 else full_height
		if i==0 or i==first or layout_page(rows,starts.back(),i+1,gap)>limit:
			starts.append(i)
	return starts

func write_story(blocks):
	reading = preload("reading.gd").new(self)
	weight = rect(layer,659,264 if art.scene_id=="scene_backroom" else 97,96,46,Color("221f1eed"))
	ornament(weight,"icon_weight",4,3,40,40,Color.TRANSPARENT)
	label(weight,"秤砣",49,10,46,16,GOLD)
	read_next = button(layer,"1.    继续阅读",809,650,432,46,turn_page.bind(1))
	pages.clear()
	story = put(layer,Control.new(),809,85,434,menu.position.y-144)
	story.clip_contents = true
	var body = put(story,Control.new(),0,0,434,story.size.y)
	var rows := []
	var number := -1
	var summary: bool = game.st.step == "summary"
	var history = game.journal().duplicate()
	var current_lines := 0
	for group in blocks:
		current_lines += group.size()
	if history.size() > current_lines+2:
		history.resize(history.size()-current_lines)
		for text in history.slice(-18):
			if text=="":
				continue
			var old = label(body,text,0,0,431,16,Color("7d7466"))
			if settings.motion:
				animation.tween_property(old,"theme_override_colors/font_color",Color("7d7466"),.6).from(MUTED).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
			rows.append({"words":old,"who":"","image":{},"info":null,"card":null})
	var current_row := rows.size()
	var display_keys = portraits.display_keys(game)
	for block in blocks:
		for raw in block:
			number += 1
			var line := str(raw).strip_edges()
			if line == "" or game.display_keys.get(number,"") == "pact.ok":
				continue
			var who := line.get_slice("：",0)
			if summary or who not in Render.SPEAKERS or "：" not in line:
				who = ""
			var text = line.trim_prefix(who+"：") if who else line
			var heading: bool = summary and number==0
			reading.register(number,text,heading)
			var info = reading.lines[number]
			info.image = portraits.dialogue(who,line,number,display_keys,info.after)
			var tag = label(body,who,0,0,431,16,Color(COLORS.get(who,"a89a84"))) if who else null
			var card = null
			if summary and not heading:
				card = ornament(body,"ui_card_bg",0,0,430,50,Color("221f1e"))
			var color = PAPER if who else MUTED
			if text.begins_with("——「"):
				color = GOLD
			var width = 347 if info.image else (411 if card else 431)
			var words = label(body,text,0,0,width,34 if heading else 18,Color("f2e3b3") if heading else color)
			if card:
				card.size.y = words.size.y+12
			var row = {"words":words,"tag":tag,"card":card,"who":who,"image":info.image,"info":info}
			if info.image:
				words.size.x = 299
				row.large_height = words.get_minimum_size().y
				words.size.x = width
				words.size.y = words.get_minimum_size().y
			rows.append(row)
	var full_height = read_next.position.y-144
	var last_height = menu.position.y-144
	page = 0
	var gap := 10
	var starts = page_starts(rows,current_row,full_height,last_height,gap)
	if game.battle_events and starts.size()>1:
		for spacing in [9,8,7,6]:
			var candidate = page_starts(rows,current_row,full_height,last_height,spacing)
			if candidate.size()<starts.size():
				starts = candidate
				gap = spacing
	for i in starts.size():
		var sheet = put(story,Control.new(),0,0,434,full_height)
		sheet.set_meta("lines",[])
		if starts[i]==current_row:
			page = i
		pages.append(sheet)
		var end = starts[i+1] if i+1<starts.size() else rows.size()
		layout_page(rows,starts[i],end,gap,sheet)
	body.queue_free()
	var bottom = story.position.y+story.size.y+3
	earlier = button(layer,"上一页",809,bottom,94,35,turn_page.bind(-1))
	more = button(layer,"下面还有  ↓",1080,bottom,160,35,turn_page.bind(1))
	more.get_child(0).add_theme_color_override("font_color",GOLD)
	page_number = label(layer,"",940,bottom+5,130,16,MUTED)
	display_page()

func turn_page(delta):
	skip()
	if delta == 1 and page == pages.size()-2:
		choice_delay = .5
	page = clampi(page+delta,0,maxi(0,pages.size()-1))
	display_page()
	if settings.motion and pages and not reading.rows.any(func(row): return not row.event.is_empty()):
		var sheet = pages[page]
		var y = sheet.position.y
		animation = create_tween().set_parallel().set_trans(Tween.TRANS_QUART).set_ease(Tween.EASE_OUT)
		animation.tween_property(sheet,"position:y",y,.30).from(y+8*delta)
		animation.tween_property(sheet,"modulate:a",1.0,.30).from(0.0)

func display_page():
	for i in pages.size():
		pages[i].visible = i==page
	earlier.visible = page>0
	more.visible = page+1<pages.size()
	menu.visible = not more.visible
	read_next.visible = more.visible
	var footer = read_next if more.visible else menu
	story.size.y = footer.position.y-144
	menu_divider.position.y = footer.position.y-12
	earlier.position.y = story.position.y+story.size.y+3
	more.position.y = earlier.position.y
	page_number.position.y = earlier.position.y+5
	reading.start(pages[page])
	page_number.text = "%d  /  %d" % [page+1,pages.size()] if pages.size()>1 else ""

func ornament(parent,id,x,y,w,h,fallback):
	var texture = media.image("ui",id)
	if not texture:
		return rect(parent,x,y,w,h,fallback)
	var node := TextureRect.new()
	node.texture = texture
	if id.begins_with("icon_"):
		node.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		node.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	if id=="icon_knot":
		var pad = put(parent,Panel.new(),x,y,w,h)
		var edge := StyleBoxFlat.new()
		edge.bg_color = Color("3a2f25")
		var ink = Shader.new()
		ink.code = """
shader_type canvas_item;
void fragment(){
	float light=dot(COLOR.rgb,vec3(.3,.6,.1));
	COLOR.rgb=mix(vec3(.24,.33,.32),vec3(.81,.91,.88),smoothstep(.015,.34,light));
}"""
		node.material = ShaderMaterial.new()
		node.material.shader = ink
		edge.set_corner_radius_all(15)
		pad.add_theme_stylebox_override("panel",edge)
		pad.mouse_filter = Control.MOUSE_FILTER_IGNORE
		x += 2
		y += 2
		w -= 4
		h -= 4
	node.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	node.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if id == "ui_brush_divider":
		y -= 7
		h = 15
	if id == "ui_option_mark":
		w = 14
		y = (h-14)/2
		h = 14
	return put(parent,node,x,y,w,h)

func backdrop(scene_id):
	var key = scene_id
	if game and game.st.step == "peddler":
		key = "scene_morning"
	elif scene_id == "scene_end_shore":
		key = {"retreat":"scene_end_night","dead":"scene_end_deck","held":"scene_end_held"}.get(game.st.outcome,key)
		if game.st.get("ending_id","")=="stop_leave":
			key = "scene_end_sail"
	elif scene_id in ["scene_campfire","scene_campfire_rock"] and ["vani","monk","kid"].any(func(id): return not game.present(id)):
		key = "scene_campfire_rock_empty"
	var fallback = {"scene_ditch":"scene_road","scene_backroom":"scene_inn","scene_morning":"scene_road","scene_campfire_rock":"scene_campfire",
		"scene_soup":"scene_ferry","scene_end_night":"scene_ferry","scene_end_deck":"scene_end_shore"}
	# 固定画幅，切景仅改变透明度。
	var frame = put(layer,Control.new(),0,0,1280,720)
	frame.clip_contents = true
	var canvas = put(frame,Control.new(),0,0,1280,720)
	art = put(canvas,Land.new(),0,0,780,720)
	art.scene_id = scene_id
	var used_key = key
	art.picture = media.image("scenes",key)
	if not art.picture and key in fallback:
		used_key = fallback[key]
		art.picture = media.image("scenes",used_key)
		if key in ["scene_end_deck","scene_end_night"]:
			art.self_modulate = Color("999999")
	if art.picture:
		art.size.x = 1280
		art.atmosphere(used_key,settings.motion,settings.flow)
	else:
		frame.size.x = 780
	if is_instance_valid(previous_art):
		if last_scene != key:
			previous_art.reparent(canvas,false)
			canvas.move_child(previous_art,0)
			animation.tween_callback(previous_art.queue_free).set_delay(.72)
		else:
			previous_art.queue_free()
		previous_art = null
	var night = key in ["scene_campfire","scene_campfire_rock","scene_end_night"]
	var dawn = key in ["scene_morning","scene_soup"]
	if not art.picture and night:
		var shade = rect(frame,0,0,780,720,Color("1b1a1f"))
		shade.modulate.a = .55
		if settings.motion and last_scene != key:
			animation.tween_property(shade,"modulate:a",.55,1.2).from(0.0).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	elif (night or dawn) and settings.motion and last_scene != key:
		# 原画不叠永久夜色。仅清单指定的结尾回退保留上面的 self_modulate。
		var veil = rect(frame,0,0,1280,720,Color("1b1a1f"))
		veil.modulate.a = .24 if night else .55
		animation.tween_property(veil,"modulate:a",0.0,1.2).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	if last_scene != key:
		reveal(art,0)
		last_scene = key
		media.cue("sfx_scene_change")
		var sound = {"title_bg":"","scene_inn":"amb_inn","scene_backroom":"amb_inn","scene_campfire":"amb_fire",
			"scene_campfire_rock":"amb_fire","scene_ferry":"amb_river","scene_end_shore":"amb_river","scene_soup":"amb_river"}.get(scene_id,"amb_wind")
		media.soundscape(sound,{"title_bg":"mus_title","scene_end_shore":"mus_ending"}.get(scene_id,""))

func party():
	# 清晨货郎的脸占据顶栏，队伍和钱袋一起移至画面底边。
	var y = 634 if art.scene_id=="scene_morning" or game.st.step=="peddler" else 24
	var x := 24
	for who in ["你","瓦妮","修士","小柯"]:
		var id = portraits.table.people[who].id
		var strip = rect(layer,x,y,126,62,Color("141316ed"))
		var face = put(strip,Land.new(),5,4,44,54)
		party_faces[id] = face
		face.portrait = id
		label(strip,who,58,4,66,17,PAPER)
		party_status[id] = label(strip,"",58,31,66,17,Color("ed9774"))
		party_marks[id] = rect(strip,0,0,3,62,Color("a24d39"))
		x += 131
	var wallet = rect(layer,570,y,186,62,Color("141316ed"))
	ornament(wallet,"icon_coin",4,15,32,32,Color.TRANSPARENT)
	wallet_text = label(wallet,"",36,18,96,16,GOLD)
	debt_box = put(wallet,Control.new(),103,0,80,62)
	ornament(debt_box,"icon_knot",0,16,30,30,Color.TRANSPARENT)
	label(debt_box,"欠账",32,18,48,16)

func update_hint(pos):
	if not is_instance_valid(hint_box):
		return
	var text := ""
	if debt_box.visible and debt_box.get_global_rect().has_point(pos):
		text = "小柯欠修士面包钱，两铜子。"
	elif weight.visible and weight.get_global_rect().has_point(pos):
		text = weight_hint
	hint_box.visible = text!=""
	if hint_box.visible:
		hint_text.text = text
		if art.scene_id=="scene_backroom":
			hint_box.position.y = 394
		elif art.scene_id=="scene_ferry":
			hint_box.position = Vector2(392,97)
		elif game.st.step=="peddler" or art.scene_id=="scene_morning":
			hint_box.position.y = 555
		else:
			hint_box.position.y = 149 if weight.visible else 91
		hint_box.size.y = hint_text.get_minimum_size().y+18

func apply_view(view,motion):
	wallet_text.text = "%d 铜子" % view.money if view.money>=0 else "—"
	debt_box.visible = view.debt
	for id in party_faces:
		var wound = view.wound[id]
		var absent = id in view.gone
		party_status[id].text = "离队" if absent else ("倒下" if wound >= Game.R.DOWN else ("带伤" if wound else ""))
		party_marks[id].visible = absent or wound>0
		var face = party_faces[id]
		var image = portraits.resolve(portraits.names[id],view)
		face.change_face(image,motion)
		if is_instance_valid(battle) and battle.hit_faces.has(id):
			battle.hit_faces[id].change_face(image,motion)
		if absent:
			face.set_condition(1,.45)
		elif wound >= Game.R.DOWN:
			face.set_condition(.8,.6)
		elif wound:
			face.set_condition(0,.85,true)
		else:
			face.set_condition(0,1)
