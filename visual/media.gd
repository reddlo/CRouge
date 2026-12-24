extends Node

const BASE := "res://visual/assets/"
var images := {}
var sounds := {}
var tracks := {}
var closing := false

# 运行时直接加载源图，提前解码并上传，避免切换时同步读 PNG。
func warm_art():
	for folder in ["portraits","ui","scenes"]:
		var path = BASE+"art/"+folder
		if not DirAccess.dir_exists_absolute(path):
			continue
		for file in DirAccess.get_files_at(path):
			if file.get_extension() in ["png","webp","jpg"]:
				image(folder,file.get_basename())
				if folder=="scenes":
					preload("land.gd").warm_field(file.get_basename())
	for folder in ["ambience","music","sfx"]:
		var path = BASE+"audio/"+folder
		if DirAccess.dir_exists_absolute(path):
			for file in DirAccess.get_files_at(path):
				if file.get_extension()=="wav":
					sounds[path+"/"+file.get_basename()] = AudioStreamWAV.load_from_file(path+"/"+file)

func image(folder: String, id: String):
	if closing or id.is_empty():
		return null
	var key := BASE + "art/" + folder + "/" + id
	if not images.has(key):
		# 同一进程的素材集合固定，缺图也缓存，避免每行对白反复查盘。
		images[key] = null
		for ext in [".webp",".png",".jpg"]:
			if FileAccess.file_exists(key + ext):
				var raw := Image.load_from_file(key + ext)
				if raw:
					if folder=="portraits" or id.begins_with("icon_"):
						raw.generate_mipmaps()
					images[key] = ImageTexture.create_from_image(raw)
					break
	return images.get(key)

func play(folder: String, id: String, repeat := false):
	if closing or id.is_empty():
		return null
	var base := BASE + "audio/" + folder + "/" + id
	var stream: AudioStream
	var gain := -16.0 if folder=="ambience" else -6.0
	if id == "amb_inn" and not FileAccess.file_exists(base+".wav"):
		base = BASE+"audio/ambience/amb_wind"
		gain -= 12.0
	stream = sounds.get(base)
	for ext in [".ogg",".wav",".mp3"]:
		if stream:
			break
		if FileAccess.file_exists(base+ext):
			match ext:
				".ogg": stream = AudioStreamOggVorbis.load_from_file(base+ext)
				".wav": stream = AudioStreamWAV.load_from_file(base+ext)
				".mp3": stream = AudioStreamMP3.load_from_file(base+ext)
			break
	if not stream:
		return null
	sounds[base] = stream
	var player := AudioStreamPlayer.new()
	add_child(player)
	player.stream = stream
	if repeat:
		if id != "mus_ending":
			player.finished.connect(player.play)
		player.volume_db = -60
		player.set_meta("gain",gain)
		var fade = player.create_tween()
		player.set_meta("fade",fade)
		fade.tween_property(player,"volume_db",gain,1.2)
	else:
		player.finished.connect(player.queue_free)
	player.play()
	return player

func cue(event: String):
	if event == "sfx_scar_stop":
		var river = tracks.get("ambience",{}).get("player")
		if river:
			river.stream_paused = true
			river.get_meta("fade").kill()
			river.volume_db = -60
			var fade = river.create_tween()
			river.set_meta("fade",fade)
			fade.tween_interval(.4)
			fade.tween_callback(river.set_stream_paused.bind(false))
			fade.tween_property(river,"volume_db",river.get_meta("gain"),.75)
	return play("sfx",event)

func soundscape(ambience: String, music: String):
	for folder in ["ambience","music"]:
		var id := ambience if folder == "ambience" else music
		if tracks.has(folder):
			if tracks[folder].id == id:
				continue
			var old = tracks[folder].player
			if old:
				old.get_meta("fade").kill()
				var fade = old.create_tween()
				fade.tween_property(old,"volume_db",-60,1.0)
				fade.tween_callback(old.queue_free)
		tracks[folder] = {"id":id,"player":play(folder,id,true)}


func delayed_cue(owner_node: Node, event: String, delay: float):
	owner_node.create_tween().tween_callback(cue.bind(event)).set_delay(delay)
