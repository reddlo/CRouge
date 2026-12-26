extends RefCounted

const FOLDER := "res://tests/fixtures/battles/"
const CATALOG := "res://data/items/"

static func read(path: String) -> Variant:
	var parser := JSON.new()
	if parser.parse(FileAccess.get_file_as_string(path)) != OK:
		push_error("%s 第%d行 %s" % [path,parser.get_error_line(),parser.get_error_message()])
		return null
	return parser.data

static func battle(name: String) -> Dictionary:
	var b: Dictionary = read(FOLDER + name + ".json")
	b.opts = {"line":int(b.line), "nails":int(b.nails), "source":name+".json"}
	return b

static func items() -> Dictionary:
	var out := {}
	for file: String in DirAccess.get_files_at(CATALOG):
		if file.ends_with(".json"):
			for entry: Dictionary in read(CATALOG + file):
				out[entry.id] = entry
	return out
