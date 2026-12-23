extends RefCounted

const Profile = preload("res://scripts/tp/tp_profile.gd")
var output := ""
var serial := 0
var ui
var rng := RandomNumberGenerator.new()
var pact := false

func capture(id):
	await ui.get_tree().process_frame
	await ui.get_tree().process_frame
	if output != "":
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
		for sheet in ui.pages:
			for node in sheet.get_children():
				if node is Label and node.position.y+sheet.position.y+node.size.y>ui.story.size.y+9:
					push_error("clipped "+node.text)
		assert(not ui.shortcuts.is_empty())

func pick(variant,turn):
	var ids := []
	for opt in ui.game.current().options:
		ids.append(opt.id)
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
	if args.size()>1:
		output = args[1]
		var dims := output.get_file().split("x")
		ui.get_window().size = Vector2i(int(dims[0]),int(dims[1]))
	await capture("title")
	ui.toggle_settings()
	await capture("settings")
	ui.toggle_settings()
	var seen := {}
	for n in 1000:
		var sit = Profile.from_seed(n).sit
		if seen.has(sit):
			continue
		ui.settings.motion = output == "" and seen.size()%2 == 0
		ui.new_game(n)
		for turn in 120:
			var step = ui.game.st.step
			await capture(step)
			if output != "" and is_instance_valid(ui.battle):
				for key in ui.battle.moments:
					ui.battle.seek(ui.battle.moments[key])
					await RenderingServer.frame_post_draw
					var snap = ui.get_viewport().get_texture().get_image()
					var err = snap.save_png(output.path_join("%02d_%s_%s.png" % [serial-1,step,key]))
					assert(err == OK)
					print("MOMENT ",step," ",key)
			if output != "" and step == "n1_fire":
				var start_page = ui.page
				assert(ui.more.visible)
				click(ui.more.get_global_rect().get_center())
				await ui.get_tree().process_frame
				assert(ui.page==start_page+1)
				print("PAGE_PASS")
			if turn == 2:
				var original = ui.game.current()
				ui.title()
				await capture("continue")
				ui.resume_game()
				assert(original == ui.game.current())
			if ui.game.st.over:
				print("PASS ",sit," seed=",n," choices=",turn," pacts=",ui.game.st.pact_order," outcome=",ui.game.st.outcome)
				seen[sit] = true
				break
			var number = ui.game.option_nums()[pick(seen.size(),turn)]
			if turn%2 == 0:
				var keys = ui.shortcuts.keys()
				ui.menu.get_child(0).get_child(keys.find(number)+int(ui.game.current().prompt!="")).pressed.emit()
			else:
				ui.activate(ui.shortcuts[number])
		assert(seen.has(sit))
		if output != "" or seen.size()==8:
			break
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

func input_check():
	ui.checking_input = true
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
	click(Vector2(984,670))
	await ui.get_tree().create_timer(.4).timeout
	assert(ui.game.st.step=="inn")
	print("CLICK_PASS")
	keypress(KEY_2)
	await ui.get_tree().create_timer(.4).timeout
	assert(ui.game.st.step=="inn_res" and ui.game.st.inn=="room")
	print("KEY_PASS")
	click(Vector2(1200,39))
	await ui.get_tree().process_frame
	assert(ui.modal)
	click(Vector2(803,417))
	await ui.get_tree().create_timer(.35).timeout
	assert(window.mode==Window.MODE_FULLSCREEN)
	click(Vector2(803,417))
	await ui.get_tree().create_timer(.35).timeout
	assert(window.mode==Window.MODE_WINDOWED)
	window.size = size
	click(Vector2(803,360))
	assert(not ui.settings.motion)
	keypress(KEY_ESCAPE)
	assert(not ui.modal)
	print("INPUT_PASS ",size," fullscreen on/off")
