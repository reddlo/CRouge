extends RefCounted

const Profile = preload("res://scripts/tp/tp_profile.gd")
var output := ""
var serial := 0
var profiling := false
var frames := []
var scene_changes := []
var last_scene := ""
var last_frame := 0
var peak_bytes := 0
var video_bytes := 0

func sample_frame():
	var now := Time.get_ticks_usec()
	if last_frame:
		var ms := (now-last_frame)/1000.0
		frames.append(ms)
		if ui.last_scene!=last_scene:
			scene_changes.append([ui.last_scene,ms])
	last_frame = now
	last_scene = ui.last_scene
	peak_bytes = maxi(peak_bytes,OS.get_static_memory_usage())
	video_bytes = maxi(video_bytes,RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_VIDEO_MEM_USED))

func report_frames():
	RenderingServer.frame_post_draw.disconnect(sample_frame)
	frames.sort()
	print("FRAME_STATS size=",ui.get_window().size," n=",frames.size()," fps=",1000.0*frames.size()/frames.reduce(func(a,b):return a+b,0.0),
		" p95_ms=",frames[int(frames.size()*.95)]," p99_ms=",frames[int(frames.size()*.99)]," max_ms=",frames.back(),
		" engine_MiB=",peak_bytes/1048576.0," gpu_MiB=",video_bytes/1048576.0)
	print("SCENE_MS ",scene_changes)

var ui
var rng := RandomNumberGenerator.new()
var pact := false
const Strategy = preload("res://tools/tp_strat.gd")
var strategy = Strategy.new()

func capture(id):
	# 普通截图等到过渡结束，打击与约定仍由 read_scene 在对应帧截取。
	while output!="" and ui.animation and ui.animation.is_running():
		await ui.get_tree().process_frame
	await ui.get_tree().process_frame
	await ui.get_tree().process_frame
	if output != "" and not profiling:
		await RenderingServer.frame_post_draw
		var image = ui.get_viewport().get_texture().get_image()
		var err = image.save_png(output.path_join("%02d_%s.png" % [serial,id]))
		assert(err == OK)
	serial += 1
	var body = ui.menu.get_child(0)
	assert(ui.menu.position.y >= 380 and ui.menu.position.y+ui.menu.size.y <= 705)
	for child in body.get_children():
		assert(child.position.y+child.size.y <= body.custom_minimum_size.y+1)
		assert(child.size.x <= 434)
	if ui.game:
		assert(ui.story.size.y > 200)
		var numbers := []
		for sheet in ui.pages:
			var footer = ui.menu if sheet==ui.pages.back() else ui.read_next
			var height = footer.position.y-144
			var last_face
			for row in sheet.get_meta("lines"):
				if row.has("face"):
					last_face = row.face
			for row in sheet.get_meta("lines"):
				numbers.append(row.number)
				if row.has("face"):
					var expected = Vector2(120,150) if row.face==last_face else Vector2(72,90)
					assert(row.face.size.is_equal_approx(expected),str(row.face.size," ",expected))
					assert(is_equal_approx(row.nodes.back().position.x,expected.x+12),str(row.nodes.back().position," ",expected))
					assert(not row.heading and ui.game.st.step!="summary")
			for node in sheet.get_children():
				if node is Label:
					assert(node.size.y>=node.get_minimum_size().y and node.position.x+node.size.x<=432)
				if node.get_meta("home",node.position.y)+node.size.y>height+1:
					push_error("clipped "+(node.text if node is Label else str(node)))
		assert(numbers==ui.reading.lines.keys())
		assert(not ui.shortcuts.is_empty())

func pick(variant,turn):
	var ids := []
	for opt in ui.game.current().options:
		ids.append(opt.id)
	if variant == 1:
		strategy.belief = ui.game.st.profile.split
		return Strategy._index(ui.game.current().options,strategy.decide(ui.game))-1
	var priorities = ["pact:","pt:","m:pact","p:vani","p:monk","p:kid","end","none","back"]
	if variant == 0:
		if pact or turn>27:
			priorities = ["next","none","end","back"]
		for prefix in priorities:
			for i in ids.size():
				if ids[i].begins_with(prefix):
					if prefix == "pact:":
						pact = true
					return i
		return 0
	if turn>45:
		for id in ["next","none","end","back"]:
			if id in ids:
				return ids.find(id)
	return rng.randi_range(0,ids.size()-1)

func run(root):
	ui = root
	rng.seed = 101
	var args := OS.get_cmdline_user_args()
	if args.size()>1 and not args[1].begins_with("--"):
		output = args[1]
		var dims := output.get_file().split("x")
		ui.get_window().size = Vector2i(int(dims[0]),int(dims[1]))
	profiling = "--profile-run" in args
	ui.settings.motion = true
	await capture("title")
	ui.toggle_settings()
	await capture("settings")
	ui.toggle_settings()
	if profiling:
		await ui.get_tree().process_frame
		RenderingServer.frame_post_draw.connect(sample_frame)
	var seen := {}
	for n in 1000:
		var sit = Profile.from_seed(n).sit
		if seen.has(sit):
			continue
		ui.settings.motion = output!="" or seen.size()%2==0
		ui.new_game(n)
		for turn in 120:
			var step = ui.game.st.step
			await read_scene(step)
			if turn == 2:
				var original = ui.game.current()
				ui.title()
				await capture("continue")
				ui.resume_game()
				assert(original == ui.game.current())
				while ui.more.visible:
					ui.turn_page(1)
			if ui.game.st.over:
				print("PASS ",sit," seed=",n," choices=",turn," pacts=",ui.game.st.pact_order," outcome=",ui.game.st.outcome)
				seen[sit] = true
				break
			ui.settings.motion = output!="" or seen.size()%2==0
			var fixed = ui.game.option_nums()[pick(seen.size(),turn)]
			var number = ui.option_keys.find(fixed)+1
			assert(ui.shortcuts.keys()==range(1,ui.option_keys.size()+1))
			if turn%2 == 0:
				var keys = ui.shortcuts.keys()
				ui.menu.get_child(0).get_child(keys.find(number)+int(ui.game.current().prompt!="")).pressed.emit()
			else:
				ui.activate(ui.shortcuts[number])
		assert(seen.has(sit))
		if output != "" or seen.size()==8:
			break
	if profiling:
		report_frames()
	if output=="":
		storage_check()
		await repeat_check()
	if "--gallery" in args:
		await gallery()
	if "--input-check" in args:
		await input_check()
	print("TOUR_DONE ",seen.size()," scenes=",serial)
	ui.close_game()

func click(pos):
	var motion := InputEventMouseMotion.new()
	motion.position = pos
	motion.global_position = pos
	ui.get_viewport().push_input(motion,true)
	for down in [true,false]:
		var e := InputEventMouseButton.new()
		e.position = pos
		e.global_position = pos
		e.button_index = MOUSE_BUTTON_LEFT
		e.pressed = down
		ui.get_viewport().push_input(e,true)

func keypress(code):
	for down in [true,false]:
		var event := InputEventKey.new()
		event.keycode = code
		event.pressed = down
		ui.get_viewport().push_input(event,true)

func storage_check():
	var path = ui.directory+"storage/memory.json"
	var data = ui.Memory.load_from("")
	data.runs = 3
	assert(ui.storage.store_memory(path,data))
	data.runs = 4
	assert(ui.storage.store_memory(path,data))
	var bad = FileAccess.open(path,FileAccess.WRITE)
	bad.store_string("{")
	bad.close()
	assert(ui.storage.load_memory(path).runs == 3)
	assert(ui.Memory.load_from(path).runs == 3)
	assert(Array(DirAccess.get_files_at(path.get_base_dir())).any(func(f): return ".bad-" in f))
	ui.storage.notice = ""
	var opts = ui.settings.duplicate()
	assert(ui.Save.write(path,{"flow":3.5,"volume":"100","motion":1,"full":[],"mute":null,"bad":true}))
	ui.storage.load_settings(path,opts)
	assert(opts == ui.settings)
	print("STORAGE_PASS")

func guard_check():
	for motion in [false,true]:
		ui.settings.motion = motion
		ui.directory += "guard/"
		ui.new_game(777)
		ui.choose(1)
		assert(ui.game.st.step=="inn" and ui.more.visible)
		while ui.page < ui.pages.size()-2:
			ui.turn_page(1)
		await ui.get_tree().process_frame
		keypress(KEY_1)
		await ui.get_tree().create_timer(.05).timeout
		keypress(KEY_1)
		assert(not ui.more.visible and not ui.selecting and ui.game.st.step=="inn")
		ui.turn_page(-1)
		await ui.get_tree().process_frame
		var center = ui.read_next.get_global_rect().get_center()
		click(center)
		await ui.get_tree().create_timer(.05).timeout
		click(center)
		assert(not ui.more.visible and not ui.selecting and ui.game.st.step=="inn")
		ui.turn_page(-1)
		var key = InputEventKey.new()
		key.keycode = KEY_1
		key.pressed = true
		ui.get_viewport().push_input(key,true)
		await ui.get_tree().create_timer(.6).timeout
		key.echo = true
		ui.get_viewport().push_input(key,true)
		key.echo = false
		ui.get_viewport().push_input(key,true)
		assert(not ui.more.visible and not ui.selecting and ui.game.st.step=="inn")
		key.pressed = false
		ui.get_viewport().push_input(key,true)
		keypress(KEY_1)
		await ui.get_tree().create_timer(.4).timeout
		assert(ui.game.st.step=="inn_res")
		var old = ui.Save.read(ui.directory+"run.json")
		ui.title()
		keypress(KEY_1)
		await ui.get_tree().create_timer(.4).timeout
		assert(ui.modal and not ui.game)
		keypress(KEY_1)
		assert(ui.Save.read(ui.directory+"run.json")==old)
		keypress(KEY_ESCAPE)
		assert(not ui.modal)
		print("GUARD_PASS motion=",motion)

func input_check():
	ui.checking_input = true
	await guard_check()
	var window = ui.get_window()
	var size = window.size
	ui.settings.motion = true
	ui.new_game(0)
	await ui.get_tree().process_frame
	assert(ui.animation.is_running())
	click(Vector2(101,321))
	assert(not ui.animation.is_running())
	print("SKIP_PASS")
	await ui.get_tree().process_frame
	while ui.more.visible:
		click(Vector2(984,670))
		await ui.get_tree().process_frame
		assert(ui.game.st.step=="pro")
	await ui.get_tree().create_timer(.6).timeout
	click(Vector2(984,670))
	await ui.get_tree().create_timer(.4).timeout
	assert(ui.game.st.step=="inn")
	print("CLICK_PASS")
	while ui.more.visible:
		keypress(KEY_1)
		await ui.get_tree().process_frame
		assert(ui.game.st.step=="inn")
	await ui.get_tree().create_timer(.6).timeout
	keypress(KEY_2)
	await ui.get_tree().create_timer(.4).timeout
	assert(ui.game.st.step=="inn_res" and ui.game.st.inn=="room")
	print("KEY_PASS")
	click(Vector2(1200,39))
	await ui.get_tree().process_frame
	assert(ui.modal)
	var panel = ui.modal.get_child(1)
	assert(not panel.get_node("motion").button_pressed and not panel.get_node("mute").button_pressed)
	click(Vector2(1150,308))
	assert(ui.settings.mute and panel.get_node("mute").button_pressed)
	click(Vector2(1150,308))
	assert(not ui.settings.mute)
	click(Vector2(1043,246))
	assert(absf(ui.settings.volume-50)<=2)
	assert(panel.get_children().any(func(node):return node is Label and node.text=="%d%%" % ui.settings.volume))
	assert(ui.settings.flow==2)
	for level in [0,1,3,2]:
		click(Vector2(976+level*72,480))
		assert(ui.settings.flow==level)
		assert(ui.art.material.get_shader_parameter("moving")==(level>0))
		assert(is_equal_approx(ui.art.material.get_shader_parameter("strength"),ui.Land.FLOW[level]))
	print("SETTINGS_PASS")
	click(Vector2(1193,417))
	await ui.get_tree().create_timer(.35).timeout
	assert(window.mode==Window.MODE_FULLSCREEN)
	click(Vector2(1193,417))
	await ui.get_tree().create_timer(.35).timeout
	assert(window.mode==Window.MODE_WINDOWED)
	window.size = size
	click(Vector2(1193,360))
	assert(not ui.settings.motion and panel.get_node("motion").button_pressed)
	assert(not ui.art.material.get_shader_parameter("moving"))
	click(Vector2(1192,480))
	assert(ui.settings.flow==2 and not ui.art.material.get_shader_parameter("moving"))
	click(Vector2(1193,360))
	assert(ui.settings.motion and ui.art.material.get_shader_parameter("moving"))
	print("FLOW_LEVELS_PASS")
	keypress(KEY_ESCAPE)
	assert(not ui.modal)
	print("INPUT_PASS ",size," fullscreen on/off")

func read_scene(step):
	if step in ["ditch","ditch_after"]:
		assert(ui.art.scene_id=="scene_ditch")
		var ditch = ui.media.image("scenes","scene_ditch")
		assert(ui.art.picture==(ditch if ditch else ui.media.image("scenes","scene_road")))
	if step=="slope" and output!="":
		print("SLOPE_PAGE count=",ui.pages.size()-ui.page," lines=",ui.reading.lines.size())
	var first = true
	var recorded := {}
	var start = ui.page
	while true:
		var page_at_start = ui.page
		var footer = ui.read_next if ui.more.visible else ui.menu
		assert(ui.story.size.y==footer.position.y-144)
		assert(ui.menu_divider.position.y==footer.position.y-12)
		assert(ui.earlier.position.y+ui.earlier.size.y<=ui.menu_divider.position.y)
		if output != "":
			while not ui.reading.done:
				await RenderingServer.frame_post_draw
				var bounds = ui.art.get_global_rect()
				var frame = ui.art.get_parent().get_parent().get_global_rect()
				assert(bounds==frame)
				if profiling:
					continue
				var stage = ui.battle
				if not is_instance_valid(stage) or stage.active.is_empty():
					continue
				var beat = stage.active
				var tag := ""
				if beat.type=="replay" and stage.elapsed>=1.1:
					tag = "pact_trigger"
				if beat.type=="land" and stage.elapsed<.10:
					tag = "strike"
				if beat.fall and stage.elapsed>=.46:
					tag = "fall"
				if tag=="" or recorded.has(tag):
					continue
				var row = ui.reading.rows[ui.reading.cursor]
				assert(row.number==beat.line)
				assert(row.nodes.back().is_visible_in_tree() and row.nodes.back().modulate.a==1.0)
				for id in stage.hit_faces:
					assert(stage.hit_faces[id].current==ui.party_faces[id].current)
				if tag=="pact_trigger":
					assert(stage.speaker.current==ui.portraits.resolve(stage.NAMES[beat.who],row.after,"hard"))
					assert(stage.glow.get_minimum_size().y<=stage.quote.size.y-24)
				if step=="ferry":
					if tag=="pact_trigger":
						assert(ui.party_status.vani.text!="倒下")
						assert(stage.quote.modulate.a>.95)
					else:
						assert(ui.party_status.vani.text=="倒下")
				if tag=="strike":
					var strength = stage.hit_faces[beat.who].material.get_shader_parameter("impact")
					# 翻页第一句就是落招时，首个可读帧可能已过一帧。
					assert(is_equal_approx(strength,.30*(1-smoothstep(0,.22,stage.elapsed))))
				var image = ui.get_viewport().get_texture().get_image()
				var file = "%02d_%s_%s.png" % [serial if first else serial-1,step,tag]
				var err = image.save_png(output.path_join(file))
				assert(err==OK)
				recorded[tag] = true
				print("MOMENT ",step," ",tag," page=",ui.page+1," line=",beat.line," t=",stage.elapsed," V=",ui.party_status.vani.text," text=",row.text)
		if first:
			await capture(step)
			if output!="" and step=="n1_fire":
				print("FIRE_PAGE height=",ui.story.size.y," lines=",ui.reading.rows.size()," art=",ui.art.picture!=null)
				if ui.art.picture:
					assert(ui.art.self_modulate==Color.WHITE)
					for child in ui.art.get_parent().get_parent().get_children():
						if child is ColorRect:
							assert(is_zero_approx(child.modulate.a))
			first = false
		if not ui.more.visible:
			break
		assert(not ui.menu.visible)
		if output != "" and step=="ferry":
			assert(ui.party_status.vani.text!="倒下")
			print("BEFORE_FERRY page=",ui.page+1," V=",ui.party_status.vani.text)
		if (ui.page-start)%2==0:
			keypress(KEY_1)
		else:
			click(ui.read_next.get_global_rect().get_center())
		await ui.get_tree().process_frame
		assert(ui.page==page_at_start+1 and ui.game.st.step==step)
	assert(ui.menu.visible)
	if output!="" and step=="n1_fire":
		assert(ui.page>start)
		print("PAGE_PASS")

func repeat_check():
	ui.directory += "repeat/"
	var memory_path = ui.directory+"memory.json"
	var save_path = ui.directory+"run.json"
	var old = ui.Save.new_save(0,{},"memory.json")
	old.v = 2
	assert(ui.Save.write(save_path,old))
	ui.title()
	assert(not ui.option_keys.has(2))
	assert(ui.layer.get_children().any(func(node): return node is Label and "旧版本" in node.text))
	print("SAVE_V2_REJECTED")
	for run_no in 3:
		var before = ui.Memory.load_from(memory_path)
		ui.settings.motion = true
		ui.new_game(0)
		assert(ui.Save.read(save_path).v==3)
		assert(ui.game.st.memory.read==before.read and ui.game.st.memory.last==before.last)
		pact = false
		var short_count := 0
		var shorter := 0
		var echoes := 0
		var strikes := 0
		var replays := 0
		var flips := 0
		for turn in 120:
			var g = ui.game
			var shown = {}
			while true:
				var reader = ui.reading
				while not reader.done:
					var row = reader.rows[reader.cursor]
					var line = row.number
					var key = g.display_keys.get(line,"")
					assert(not shown.has(line))
					shown[line] = true
					if row.event:
						assert(is_instance_valid(ui.battle) and ui.battle.active.line==line)
						assert(row.nodes.back().is_visible_in_tree() and row.nodes.back().modulate.a==1.0)
						if row.event.type=="land":
							strikes += 1
							assert(ui.party_status[row.event.who].text==("倒下" if row.event.fall else "带伤"))
						if row.event.type=="replay":
							replays += 1
							assert(row.text.begins_with("——「"))
					reader.advance(row.duration-.01)
					assert(row.nodes.back().is_visible_in_tree() and row.nodes.back().modulate.a>.9)
					if key.ends_with(".short"):
						short_count += 1
					if key.ends_with(".short2"):
						shorter += 1
					if key.begins_with("echo."):
						assert(key in g.st.echoed)
						echoes += 1
					reader.advance(.02)
				if not ui.more.visible:
					break
				flips += 1
				keypress(KEY_1)
				assert(ui.game==g)
			assert(shown.size()==ui.reading.lines.size())
			if g.st.step=="inn":
				assert(ui.wallet_text.text=="%d 铜子" % g.st.money)
			if g.st.over:
				break
			ui.activate(ui.shortcuts[ui.option_keys.find(g.option_nums()[pick(0,turn)])+1])
			await ui.get_tree().process_frame
		var after = ui.Memory.load_from(memory_path)
		print("REPEAT ",run_no+1," read=",after.read.size()," last=",after.last," short=",short_count," short2=",shorter," echoes=",echoes," strikes=",strikes," replays=",replays," pages+=",flips)
		assert(ui.game.st.over and after.runs==run_no+1 and after.last==ui.game.st.ending_id)
		assert(after.read==ui.game.memory_out().read)
		assert(flips>0 and strikes>0 and replays==(1 if run_no==0 else 0))
		if run_no>0:
			assert(short_count>0 and echoes>0)
		if run_no==2:
			assert(shorter>0)
		print("MEMORY_PASS ",run_no+1)


# 各局使用独立存档，记录真实种子和逐次按下的选项编号。最后一局沿用种子 0 的记忆。
const ROUTES = {
	0: "111111114113331171111142324131311132713111211", # stop_return
	1: "121211112412323117111114213344127111211", # retreat
	2: "11111111411223115711111423241313127111211", # medicine
	4: "1113111341122311471111142324131312712111511", # held_留
	5: "13131111243141213111711112142324131312711121311", # stop_stay
	6: "1111111141151711111422131211133713121111", # stop_leave
	7: "1211111134121321171111132221113147111211", # persuade
	10: "111311114131311137111121422334412712151511", # held_many
	19: "11121112411233314711111423332412713111511", # dead
	74: "111211134131321157111114223344111313711121511", # held_债
	88: "12111111241313111711112142124134312711131511", # held_别
	504: "13111111343141313111711121422241313125711121311", # held_船
}

const END_NAMES = {"held_留":"held_stay","held_船":"held_ship","held_别":"held_goodbye","held_债":"held_debt"}
const PLACES = {"pro":"scene_backroom","ditch":"scene_ditch","ditch_after":"scene_ditch","m1":"scene_morning",
	"n2_open":"scene_campfire_rock","m2":"scene_soup"}
var shots := {}

func gallery():
	ui.settings.motion = false
	var base = ui.directory+"gallery/"
	ui.directory = base
	var old = ui.Save.new_save(0,{},"memory.json")
	old.v = 2
	assert(ui.Save.write(base+"run.json",old))
	ui.title()
	assert(not ui.option_keys.has(2))
	await capture("old_save_v2")
	var endings := {}
	for n in ROUTES.keys()+[0]:
		var repeat_run = n==0 and not endings.is_empty()
		ui.directory = base+str(n)+"/"
		ui.new_game(n)
		var route = ROUTES[n]
		for turn in route.length()+1:
			var g = ui.game
			var step = g.st.step
			var ending = g.st.get("ending_id","")
			var tag = END_NAMES.get(ending,ending)
			if step in PLACES:
				assert(ui.art.picture==ui.media.image("scenes",PLACES[step]))
			if ending:
				var picture = {"dead":"scene_end_deck","retreat":"scene_end_night","stop_leave":"scene_end_sail"}.get(ending,"scene_end_shore")
				if ending.begins_with("held_"):
					picture = "scene_end_held"
				assert(ui.art.picture!=null and ui.art.picture==ui.media.image("scenes",picture))
				assert(ui.art.self_modulate==Color.WHITE)
				if step=="summary":
					assert(not ui.more.visible,"清单出现尾页")
			var part := 1
			while true:
				var labels := []
				if ending and not endings.has(ending):
					labels.append("%s_%s_p%d" % [tag,step,part])
				for row in ui.reading.rows:
					if step=="ending" and row.text=="说完了。" and row.has("face") and row.face.portrait=="kid":
						var mood = "shaken" if ending=="dead" else "normal"
						var keys = ui.portraits.display_keys(g)
						assert(ui.portraits.mood("小柯","小柯："+row.text,row.number,keys)==mood)
						assert(row.image==ui.portraits.resolve("小柯",row.after,mood))
						print("ENDING_FACE ",ending," ",mood," ",row.image.key)
					var key = g.display_keys.get(row.number,"")
					if row.event.get("type")=="stopped":
						assert(g.st.ferry.segs==4)
						assert(ui.battle.arrow.points.is_empty())
						labels.append("ferry_four_spoken_scar_stopped")
					if key.begins_with("persuade.") and g.st.night==2:
						labels.append("night2_persuade")
					if key.begins_with("med.buy"):
						labels.append("medicine_bought")
					if repeat_run and key.ends_with(".short"):
						labels.append("repeat_short_"+step if step=="pro" else "repeat_short")
					if repeat_run and key.begins_with("echo."):
						labels.append("repeat_echo")
				if ui.weight.visible:
					labels.append("ferry_weight")
				for id in ui.party_status:
					if ui.party_status[id].text=="离队":
						labels.append("party_departure")
				for label in labels:
					if not shots.has(label):
						shots[label] = n
						print("GALLERY ",label," seed=",n," step=",step)
						await capture(label)
						if label=="ferry_weight":
							var icon = ui.weight.get_child(0)
							assert(icon is TextureRect and icon.texture==ui.media.image("ui","icon_weight"))
							await check_hint(ui.weight,"小柯","weight_now")
				if not ui.more.visible:
					break
				ui.turn_page(1)
				part += 1
			if g.st.over:
				endings[ending] = n
				break
			assert(turn<route.length())
			var fixed = int(route[turn])
			var shown = ui.option_keys.find(fixed)+1
			assert(shown>0)
			ui._process(.6)
			keypress(KEY_0+shown)
			assert(ui.record.choices.back()==fixed)
			await ui.get_tree().process_frame
		assert(ui.game.st.over)
	print("ENDINGS ",endings)
	assert(endings.size()==10)
	await missing_companion(base)
	for label in ["party_departure","night2_persuade","medicine_bought","repeat_short","ferry_four_spoken_scar_stopped"]:
		assert(shots.has(label),label)
	print("GALLERY_PASS ",endings.size())

func check_hint(node,expected,tag):
	var motion := InputEventMouseMotion.new()
	motion.position = node.get_global_rect().get_center()
	ui.get_viewport().push_input(motion,true)
	assert(ui.hint_box.visible and expected in ui.hint_text.text)
	await capture("hint_"+tag)
	motion.position = Vector2(5,5)
	ui.get_viewport().push_input(motion,true)
	assert(not ui.hint_box.visible)

func missing_companion(base):
	# 正常流程在渡口前最多记一次倒下。单独构造离队存档快照，不改生产规则。
	ui.directory = base+"fixture/"
	var memory = ui.Memory.load_from(base+"0/memory.json")
	memory.facts = ["K3"]
	assert(ui.Memory.save_to(ui.directory+"memory.json",memory))
	ui.new_game(0)
	for key in ROUTES[0]:
		var g = ui.game
		if g.st.step=="inn" and ui.weight.visible:
			await check_hint(ui.weight,"上一局","weight_memory")
		if g.st.step=="road_res":
			await check_hint(ui.debt_box,"修士","debt")
		if g.st.step=="slope_after":
			g.st.gone.append("kid")
		while ui.more.visible:
			ui.turn_page(1)
		ui.activate(ui.shortcuts[ui.option_keys.find(int(key))+1])
		await ui.get_tree().process_frame
		if g.st.step=="n2_open":
			var empty = ui.media.image("scenes","scene_campfire_rock_empty")
			assert(empty!=null and ui.art.picture==empty)
			assert(ui.art.self_modulate==Color.WHITE and ui.art.modulate==Color.WHITE)
			assert(ui.party_status.kid.text=="离队")
			await capture("fixture_night2_kid_absent")
			print("ABSENT_PASS original=",empty!=null)
			return
	assert(false,"未到第二夜")
