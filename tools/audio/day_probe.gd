extends SceneTree
## 走真实 RunFlow 和页面的声音路由，截取私有总线限幅后的输出。无需设备或输入。
const Sound = preload("res://src/shell/sound.gd")
const Stage = preload("res://src/shell/stage.gd")
const Audio = preload("res://src/audio/audio.gd")
var stage := Stage.new()
var sound := Sound.new()
var capture := AudioEffectCapture.new()
var audio: Audio
var rate: int
var failed := false


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, reason: String) -> void:
	if not ok:
		printerr(reason)
		failed = true


func _route() -> Array:
	# 找第一天先逛摊再碰上事的一条路，地图内容改动后仍能按正常入口走。
	for run_seed in range(1, 33):
		var start := RunFlow.new_run(run_seed, "plain", 0, {"runs":5})
		for i in start.now.options.size():
			if start.now.options[i].kind != RunMap.KIND_SHOP:
				continue
			var shop: Dictionary = RunFlow.act(start, {"do":"go", "i":i}).state
			var fork: Dictionary = RunFlow.act(shop, {"do":"leave"}).state
			if fork.phase != "map":
				continue
			for j in fork.now.options.size():
				if fork.now.options[j].kind == RunMap.KIND_EVENT:
					var story: Dictionary = RunFlow.act(fork, {"do":"go", "i":j}).state
					print("白天实测 seed=", run_seed, " go=", i, " leave go=", j)
					return [start, shop, fork, story]
	return []


func _show(state: Dictionary) -> void:
	var view := RunFlow.view(state)
	stage.show_view(view)
	sound.on_view(view, stage.current)


func _run() -> void:
	var route := _route()
	if route.is_empty() or AudioServer.get_driver_name() != "Dummy":
		printerr("需要白天路线及 Dummy 驱动")
		quit(1)
		return
	root.add_child(stage)
	root.add_child(sound)
	audio = sound.audio as Audio
	rate = int(AudioServer.get_mix_rate())
	var bus := AudioServer.get_bus_index(audio._mix.out_bus)
	capture.buffer_length = 24.
	AudioServer.add_bus_effect(bus, capture)
	sound.volumes({"music":80, "sfx":80, "ambient":80, "master":80})
	_show(route[0])
	var player := audio._music.front
	var shore := audio._shore
	await create_timer(.6).timeout # 音乐从零入场，测量从推子到位开始。
	capture.clear_buffer()
	for i in route.size():
		if i > 0:
			sound.on_page_turn()
			_show(route[i])
		var pos := shore.get_playback_position()
		print("页 ", route[i].phase, " 实录时刻 ", float(capture.get_frames_available())/rate)
		await create_timer(3.5).timeout
		_check(player == audio._music.front and shore == audio._shore, "白天换页重建播放器")
		_check(shore.get_playback_position() > pos+2.5, "岸边声停播")
	var pcm := capture.get_buffer(capture.get_frames_available())
	_check(capture.get_discarded_frames()==0 and pcm.size() > rate*13, "白天总线取样不足")
	AudioServer.remove_bus_effect(bus, AudioServer.get_bus_effect_count(bus)-1)
	_measure(pcm)
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--wav="):
			_save(pcm,arg.trim_prefix("--wav="))
	var full := shore.volume_linear
	_check(full > 0., "岸边环境未播放")
	sound.on_view({"phase":"pause"}, null)
	await create_timer(.18).timeout
	_check(is_equal_approx(shore.volume_linear, full*.4) and not shore.stream_paused, "暂停岸边声未压至 40%")
	sound.on_view({"phase":"rack"}, null)
	await create_timer(.25).timeout
	_check(shore == audio._shore and shore.playing and shore.volume_linear > full*.8, "傍晚未承接白天环境")
	audio.set_volume("ambient",0.)
	_check(shore.volume_linear==0. and audio._music.front.volume_linear>0., "环境轨未独立静音")
	audio.set_volume("ambient",.8)
	audio.begin_battle({"line":100})
	audio._process(.10)
	_check(shore.volume_linear>0. and audio._beds[0].volume_linear>0., "水岸与雨声未交叉")
	audio._process(.30)
	_check(not shore.playing and audio._beds[0].volume_linear>0., "战斗没有接管环境声")
	audio.end_battle()
	for key in ["title","ending"]:
		audio.set_music(key)
		audio._process(.4)
		_check(shore.volume_linear>0. and shore.playing, "环境缺失 "+key)
	audio.finish_ending()
	_check(not shore.playing, "结局收尾残音")
	sound.free()
	stage.free()
	if not failed:
		print("白天总线实测通过")
	quit(1 if failed else 0)


func _measure(pcm: PackedVector2Array) -> void:
	var size := roundi(rate*.02)
	var lowest := 1.
	var at := 0
	var run := 0
	var longest := 0
	for start in range(0,pcm.size()-size+1,size):
		var power := 0.
		for i in range(start,start+size):
			power += pcm[i].length_squared()
		var level := sqrt(power/(2*size))
		if level < lowest:
			lowest = level
			at = start
		run = run+1 if linear_to_db(level)<-45. else 0
		longest = maxi(longest,run)
	print("总线 %.3f 秒，最低 %.2f dBFS @ %.3f 秒，低于 -45 dBFS 最长 %d ms" %
		[float(pcm.size())/rate,linear_to_db(lowest),float(at)/rate,longest*20])
	_check(longest<3,"白天总线断口")


func _save(pcm: PackedVector2Array,path: String) -> void:
	var samples := PackedByteArray()
	samples.resize(pcm.size()*4)
	for i in pcm.size():
		samples.encode_s16(4*i, roundi(pcm[i].x*32767))
		samples.encode_s16(4*i+2, roundi(pcm[i].y*32767))
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.stereo = true
	wav.mix_rate = rate
	wav.data = samples
	_check(wav.save_to_wav(path)==OK, "总线 WAV 写出失败")
