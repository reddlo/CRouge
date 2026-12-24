extends RefCounted

const Memory = preload("res://scripts/tp/tp_memory.gd")
const Save = preload("res://scripts/tp/tp_save.gd")
var notice := ""

func read_json(path):
	if not FileAccess.file_exists(path):
		return {}
	var file := FileAccess.open(path,FileAccess.READ)
	var json := JSON.new()
	if file and json.parse(file.get_as_text()) == OK and json.data is Dictionary:
		return json.data
	return {}

func load_settings(path,settings):
	var data = read_json(path)
	for key in ["mute","motion","full"]:
		if data.get(key) is bool:
			settings[key] = data[key]
	var flow = data.get("flow")
	if (flow is float or flow is int) and flow>=0 and flow<=3 and flow==int(flow):
		settings.flow = int(flow)
	var volume = data.get("volume")
	if (volume is float or volume is int) and volume >= 0 and volume <= 100:
		settings.volume = volume

func valid_memory(path):
	var data = read_json(path)
	for k in ["facts","misreadings","endings","read"]:
		if not data.get(k,[]) is Array:
			return false
		for value in data.get(k,[]):
			if not value is String:
				return false
	return data.has_all(["facts","misreadings","endings","runs"]) and data.get("last","") is String and (data.runs is float or data.runs is int) and data.runs >= 0 and data.runs == int(data.runs)

func load_memory(path) -> Dictionary:
	if valid_memory(path):
		return Memory.load_from(path)
	if FileAccess.file_exists(path):
		var damaged = path+".bad-%d-%d" % [int(Time.get_unix_time_from_system()),Time.get_ticks_usec()]
		if DirAccess.rename_absolute(path,damaged) != OK:
			notice = "记忆文件无法读取，原文件已保留。"
			return Memory.load_from("")
		notice = "记忆文件损坏，已另存原文件。"
	if valid_memory(path+".bak"):
		var recovered = Memory.load_from(path+".bak")
		if store_memory(path,recovered):
			notice = "已从备份恢复跨局记忆。"
		return recovered
	return Memory.load_from("")

func store_memory(path,data):
	if not Save.write(path+".tmp",data) or not valid_memory(path+".tmp"):
		return false
	if FileAccess.file_exists(path):
		if not valid_memory(path) or DirAccess.copy_absolute(path,path+".bak.tmp") != OK:
			return false
		if DirAccess.rename_absolute(path+".bak.tmp",path+".bak") != OK:
			return false
	return DirAccess.rename_absolute(path+".tmp",path) == OK
