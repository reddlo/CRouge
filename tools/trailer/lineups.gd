extends RefCounted

const Rules = preload("res://src/rules/battle.gd")
var catalog = Rules.CatalogT.default_catalog()
var jar = Rules.IO.load_json("res://data/foes/d8.json")

# id:zero-based tier:innermost cell. Omitted cells pack from the centre.
func side(spec: String) -> Dictionary:
	var result := {"items":[]}
	var cell := 1
	for token in spec.split(" ",false):
		var bits := token.split(":")
		var id := bits[0]
		if bits.size() > 2:
			cell = int(bits[2])
		result.items.append({"id":id,"cell":cell,"tier":int(bits[1]) if bits.size()>1 else 0})
		cell += int(catalog.items[id].cells)
	assert(cell <= 10, spec)
	return result

func match_data(pair: Array) -> Dictionary:
	var foe: Dictionary
	var day := int(pair[2])
	var opts := {"day":day,"log":true,"autoplay":false,"line":catalog.rules.water_line[day-1]}
	if pair[1] is String:
		foe = side(pair[1])
	else:
		var parts := PackedStringArray()
		for it in jar[int(pair[1])].items:
			parts.append("%s:%d" % [it.id,it.tier])
		foe = side(" ".join(parts))
		opts.nails = 4
	var me := side(pair[0])
	var battle := Rules.run(me,foe,opts)
	assert(not battle.has("error"))
	return {"me":me,"foe":foe,"opts":opts,"log":battle.log}
