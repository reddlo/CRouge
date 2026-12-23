extends Node

const BASE := "res://visual/assets/"
var images := {}
var tracks := {}

func image(folder: String, id: String):
	var key := BASE + "art/" + folder + "/" + id
	if not images.has(key):
		for ext in [".webp",".png",".jpg"]:
			if FileAccess.file_exists(key + ext):
				var raw := Image.load_from_file(key + ext)
				if raw:
					images[key] = ImageTexture.create_from_image(raw)
					break
	return images.get(key)

func play(folder: String, id: String, repeat := false):
	var base := BASE + "audio/" + folder + "/" + id
	var stream: AudioStream
	var gain := -6.0
	if id == "amb_inn" and not FileAccess.file_exists(base+".wav"):
		base = BASE+"audio/ambience/amb_wind"
		gain -= 12.0
	for ext in [".ogg",".wav",".mp3"]:
		if FileAccess.file_exists(base+ext):
			match ext:
				".ogg": stream = AudioStreamOggVorbis.load_from_file(base+ext)
				".wav": stream = AudioStreamWAV.load_from_file(base+ext)
				".mp3": stream = AudioStreamMP3.load_from_file(base+ext)
			break
	if not stream:
		return null
	var player := AudioStreamPlayer.new()
	add_child(player)
	player.stream = stream
	if repeat:
		if id != "mus_ending":
			player.finished.connect(player.play)
		player.volume_db = -60
		player.create_tween().tween_property(player,"volume_db",gain,1.2)
	else:
		player.finished.connect(player.queue_free)
	player.play()
	return player

func cue(event: String):
	play("sfx","sfx_"+event)

func soundscape(ambience: String, music: String):
	for folder in ["ambience","music"]:
		var id := ambience if folder == "ambience" else music
		if tracks.has(folder):
			if tracks[folder].id == id:
				continue
			var old = tracks[folder].player
			if old:
				var fade = old.create_tween()
				fade.tween_property(old,"volume_db",-60,1.0)
				fade.tween_callback(old.queue_free)
		tracks[folder] = {"id":id,"player":play(folder,id,true)}


func delayed_cue(owner_node: Node, event: String, delay: float):
	owner_node.create_tween().tween_callback(cue.bind(event)).set_delay(delay)
