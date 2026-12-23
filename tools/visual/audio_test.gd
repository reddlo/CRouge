extends SceneTree

func _initialize():
	check.call_deferred()

func check():
	var media = preload("res://visual/media.gd").new()
	root.add_child(media)
	var count := 0
	for folder in ["sfx","ambience","music"]:
		var path = media.BASE+"audio/"+folder+"/"
		for file in DirAccess.get_files_at(path):
			if not file.ends_with(".wav"):
				continue
			var id = file.get_basename()
			var player = media.cue(id) if folder=="sfx" else media.play(folder,id,true)
			assert(player and player.playing and player.stream.get_length()>0)
			assert(player.stream == media.sounds[path+id])
			print("WAV ",id," ",player.stream.get_length())
			player.stop()
			player.queue_free()
			count += 1
	assert(count==21)
	media.soundscape("amb_river","")
	var river = media.tracks.ambience.player
	await create_timer(1.3).timeout
	assert(river.volume_db <= -15)
	media.cue("sfx_scar_stop")
	assert(river.stream_paused)
	await create_timer(.32).timeout
	assert(river.stream_paused)
	await create_timer(.20).timeout
	assert(not river.stream_paused and river.volume_db < -20)
	await create_timer(.85).timeout
	assert(is_equal_approx(river.volume_db,-16))
	print("AUDIO_PASS ",count," river db=",river.volume_db)
	media.queue_free()
	await process_frame
	OS.delay_msec(250)
	quit()
