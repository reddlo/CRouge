extends SceneTree
const Lineups = preload("res://tools/trailer/lineups.gd")
const Live = preload("res://tools/trailer/battle_take.gd")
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
	root.add_child(overlay)
	overlay.z_index = 100
	overlay.draw.connect(caption)
	seed(4128)

func _process(_delta):
	OS.delay_msec(7)
	if n >= job.frames:
		print("PV_OK ",n)
		return true
	time = job.samples[n] if job.has("samples") else (job.start+n)/float(job.fps)
	var idx := 0
	while idx+1 < shots.size() and shots[idx+1].at <= time:
		idx += 1
	shot = shots[idx]
	duration = (shots[idx+1].at if idx+1<shots.size() else 62)-shot.at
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
				scene = Page.new()
				scene.size = Cut.BASE
				root.add_child(scene)
				scene.start(shot,table.catalog)
				if shot.has("say"):
					sound.speak(shot.who," ".join(shot.say))
				elif shot.take=="wall":
					sound.ui_event("page")
				elif shot.take=="title":
					sound.finish_ending(true)
		current = idx
	var age: float = time-shot.at
	if source:
		var clock := sample_clock()
		var live: Live = scene
		live.replay.banner_ok.clear()
		live.show_buckets = not shot.get("hide_buckets",false)
		var prev := live.clock
		live.seek_seconds(clock)
		if prev > clock or clock-prev > .14 or n == 0 or age == 0 and prev == 0:
			audible = -1
			while audible+1 < live.replay.score.hits.size() and live.replay.score.hits[audible+1]<clock-.0005:
				audible += 1
			sound.seek_battle(live.replay.options,live.replay.score.events,audible,int(live.replay.options.day))
		while audible+1 < live.replay.score.hits.size() and live.replay.score.hits[audible+1]<=clock+.0005:
			audible += 1
			var e: Dictionary = live.replay.score.events[audible]
			if (time >= 37.3 and time < 38) or (time < 4 and e.k != "落"):
				continue
			sound.battle_event(e)
			if e.k in ["落","声","崩","沾"]:
				print("SYNC ",time," ",e.k," ",e.i)
		var a := camera(shot.cam)
		var z := a.lerp(camera(shot.get("end",shot.cam)),smoothstep(0,1,age/duration))
		scene.scale = Vector2.ONE*z.z
		scene.position = Cut.BASE*.5-Vector2(z.x,z.y)*z.z
	else:
		scene.pose(age)
		if scene.cue:
			sound.ui_event(scene.cue)
			scene.cue = ""
	overlay.queue_redraw()
	n += 1
	return false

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
	if not shot.has("text") or shot.take=="title":
		return
	var text: String = shot.text
	var pt := 89 if text=="BE HEAVIER." else 78
	var w := Cut.title().get_string_size(text,0,-1,pt).x+86
	var c := Vector2(960,51)
	if shot.take=="wall":
		c = Vector2(960,540)
		pt = 154
		w = 820
	elif time >= 8 and time < 11.5:
		c = Vector2(1390,788)
	elif shot.take=="jar":
		c = Vector2(1230,143)
	elif shot.take in ["nest","merge"]:
		c.y = 132
	var r := Rect2(c-Vector2(w,pt*1.26)*.5,Vector2(w,pt*1.26))
	Cut.slab(overlay,r,Cut.INK)
	Cut.text(overlay,text,r,pt,Cut.PAPER,true)
