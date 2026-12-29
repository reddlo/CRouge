extends SceneTree
const Lineups = preload("res://tools/trailer/lineups.gd")
const Live = preload("res://tools/trailer/battle_take.gd")
const Day = preload("res://tools/trailer/day.gd")
const Page = preload("res://tools/trailer/page.gd")
const Sound = preload("res://src/audio/audio.gd")
const Cut = preload("res://src/view/common/cut_theme.gd")
var table := Lineups.new()
var shots = Lineups.Rules.IO.load_json("res://tools/trailer/shots.json")
var casts = Lineups.Rules.IO.load_json("res://tools/trailer/casts.json")
var sound := Sound.new()
var overlay := Control.new()
var scene: Control
var shot: Dictionary
var current := -1
var audible := -1
var source: Array
var time: float
var duration: float
var job: Dictionary
var n := 0

func _initialize():
	job = JSON.parse_string(FileAccess.get_file_as_string(OS.get_cmdline_user_args()[2]))
	if not OS.has_feature("movie") or AudioServer.get_driver_name() != "Dummy":
		push_error("Offline Dummy driver required")
		quit(2)
		return
	print("PV ",AudioServer.get_driver_name()," ",AudioServer.get_mix_rate()," ",root.size)
	root.add_child(sound)
	sound.set_volume("music",0.0)
	sound._mix._rng.seed = 4128
	root.add_child(overlay)
	overlay.z_index = 100
	overlay.draw.connect(caption)
	seed(4128)

func _process(_delta):
	if n == 0:
		var viewport := root.get_visible_rect().size
		if viewport != Vector2(root.content_scale_size) or viewport.aspect() != Cut.BASE.aspect():
			push_error("Unexpected Movie Maker viewport %s" % viewport)
			return true
		root.canvas_transform = Transform2D.IDENTITY.scaled(viewport/Cut.BASE)
		print("PV_FRAME ",viewport," from ",root.size)
	OS.delay_msec(7)
	if n >= job.frames:
		print("PV_OK ",n)
		return true
	time = job.samples[n] if job.has("samples") else (job.start+n)/float(job.fps)
	var idx := 0
	while idx+1 < shots.size() and shots[idx+1].at <= time:
		idx += 1
	shot = shots[idx]
	duration = (shots[idx+1].at if idx+1<shots.size() else 60)-shot.at
	if idx != current:
		source = []
		if shot.take in casts:
			var j := idx
			while not shots[j].has("clock"):
				j -= 1
			source = shots[j].clock
		if not scene or not source or current < 0 or shots[current].take != shot.take:
			if scene:
				scene.free()
				sound.end_battle()
			if source:
				var b := table.match_data(casts[shot.take])
				scene = Live.new()
				scene.replay = Live.CleanReplay.new()
				scene.size = Cut.BASE
				root.add_child(scene)
				if not scene.setup(b.me,b.foe,b.log,table.catalog.items,b.opts):
					return true
			else:
				scene = Day.new() if shot.take in ["map","shop","shift"] else Page.new()
				scene.size = Cut.BASE
				root.add_child(scene)
				scene.start(shot,table.catalog)
				if shot.has("say"):
					sound.speak(shot.who," ".join(shot.say))
				elif shot.take=="wall":
					sound.ui_event("page")
		current = idx
	if shot.take=="title" and absf(time-55.5)<.0001:
		sound.finish_ending(true)
	if absf(time-59)<.0001:
		sound._mix.fire("dip",0,1.18)
	if absf(time-57.5)<.0001:
		sound._mix.fire("roll",0,.89)
	var age: float = time-shot.at
	if source:
		var clock := sample_clock()
		var live: Live = scene
		live.replay.banner_ok.clear()
		live.replay.hurried.clear()
		live.leverage = shot.get("leverage",false)
		for view in live._items.values():
			view.card.hide_tier = true
		live.crop_at = shot.get("crop","")
		live.show_buckets = not shot.get("hide_buckets",false)
		var prev := live.clock
		live.seek_seconds(clock)
		# Hold the actual actor's game highlight across the cut, including its recoil.
		if shot.has("spot"):
			var actor = live._items[shot.spot]
			actor.set_pose(1.0,actor._pulse,actor._tension)
			actor.pivot_offset = actor.size*.5
			actor.scale *= shot.boost
			if shot.has("offset"):
				live._rack.visible = false
				actor.position.y += shot.offset[1]
				actor.position.x = live.frame.item_rect(live.replay.cards[shot.spot]).position.x+shot.offset[0]
				# Let the glove catch the returning square behind its colored rim.
				if shot.take == "gulp":
					actor.z_index = 3
				elif shot.take == "push":
					live._items["1:7"].hide()
		if prev > clock or clock-prev > .14 or n == 0 or age == 0 and prev == 0:
			audible = -1
			while audible+1 < live.replay.score.hits.size() and live.replay.score.hits[audible+1]<clock-.0005:
				audible += 1
			sound.seek_battle(live.replay.options,live.replay.score.events,audible,int(live.replay.options.day))
		while audible+1 < live.replay.score.hits.size() and live.replay.score.hits[audible+1]<=clock+.0005:
			audible += 1
			var e: Dictionary = live.replay.score.events[audible]
			if (time >= 37.5 and time < 38) or (time < 2 and e.k != "落"):
				continue
			sound.battle_event(e)
			if e.k in ["落","声","崩","沾","减","变","钉","移","挡","口"]:
				print("SYNC ",time," ",e.k," ",e.i)
		var a := camera(shot.cam)
		var z := a.lerp(camera(shot.get("end",shot.cam)),smoothstep(0,1,age/duration))
		frame_scene(z)
	else:
		scene.pose(age)
		if shot.has("cam"):
			frame_scene(camera(shot.cam))
		if scene.cue:
			sound.ui_event(scene.cue)
			scene.cue = ""
	overlay.queue_redraw()
	n += 1
	return false

func frame_scene(z: Vector3):
	var reach := Cut.BASE*.5/z.z
	var center := Vector2(z.x,z.y).clamp(reach,Cut.BASE-reach)
	scene.scale = Vector2.ONE*z.z
	scene.position = Cut.BASE*.5-center*z.z

func camera(row: Array) -> Vector3:
	return Vector3(row[0],row[1],row[2])

func sample_clock() -> float:
	for i in range(1,source.size()):
		var a: Array = source[i-1]
		var b: Array = source[i]
		if time <= b[0]:
			return remap(time,a[0],b[0],a[1],b[1])+.00051
	return source[-1][1]

func caption():
	if not shot.has("text") or shot.take in ["title","card"]:
		return
	var text: String = shot.text
	var c := Vector2(960,448)
	var pt := 100
	var color := Cut.INK
	if time >= 9.5 and time < 12.5:
		c = Vector2(650,929)
		pt = 88
	elif shot.take in ["map","shop"]:
		overlay.draw_rect(Rect2(1276,0,644,1080),Cut.FOE)
		Cut.text(overlay,"By day,",Rect2(1292,305,607,186),153,Cut.PAPER,true)
		Cut.text(overlay,"shop.",Rect2(1292,491,607,218),201,Cut.PAPER,true)
		return
	elif shot.take=="shift":
		c = Vector2(960,271)
		pt = 127
	elif shot.take=="night":
		overlay.draw_rect(Rect2(0,0,644,1080),Cut.ME)
		Cut.text(overlay,"By night,",Rect2(12,305,620,186),153,Cut.PAPER,true)
		Cut.text(overlay,"fight.",Rect2(12,491,620,218),201,Cut.PAPER,true)
		return
	elif shot.take in ["nest","merge"]:
		c = Vector2(960,142)
		pt = 133
	c.y -= 16*(1-smoothstep(.0,.12,time-shot.at)) if shot.at not in [10.5,11.5] else 0
	var w := Cut.title().get_string_size(text,0,-1,pt).x+8
	Cut.text(overlay,text,Rect2(c-Vector2(w,pt*1.3)*.5,Vector2(w,pt*1.3)),pt,color,true)
