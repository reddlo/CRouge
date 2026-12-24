extends RefCounted

const R = preload("res://scripts/tp/tp_rules.gd")
var table = JSON.parse_string(FileAccess.get_file_as_string("res://data/visual/portrait_moods.json"))
var names := {}
var patterns := []
var media

func _init(source):
	media = source
	for who in table.people:
		names[table.people[who].id] = who
	# 保留表的先后顺序。只有花括号内的变量可以变化。
	var token = RegEx.create_from_string("[{][a-zA-Z_]+[}]")
	for entry in table.lines.values():
		if entry.mood != null:
			var pattern = token.sub(entry.text,"\\E.*\\Q",true)
			patterns.append([entry,RegEx.create_from_string("^\\Q"+pattern+"\\E$")])

func matches(who,entry):
	return entry.who==who or (entry.who=="{who}" and "hurt" in table.people[who].states)

# 结尾动态替换说话人时，tp_fight 用 block 直接插入 end.dead，未登记键。
# 只为显示补回这段的起点，避免“说完了。”误中 end.amang.ask。
func display_keys(game):
	var next = game.line_keys.find_key("end.dead2")
	if next==null:
		return game.display_keys
	var keys = game.display_keys.duplicate()
	var start = next-game.T.data().get("end.dead",[]).size()
	if start>=0 and not keys.has(start):
		keys[start] = "end.dead"
	return keys

func mood(who,line,number,keys):
	var start := -1
	for i in keys:
		if i<=number and i>start:
			start = i
	if start>=0:
		var entry = table.lines.get("%s#%d" % [keys[start],number-start])
		if entry and matches(who,entry):
			return entry.mood
	for pair in patterns:
		if matches(who,pair[0]) and pair[1].search(line):
			return pair[0].mood
	return table.people[who].default

func resolve(who,view,state = "") -> Dictionary:
	var person = table.people.get(who)
	if not person:
		return {}
	var id = person.id
	var wound = view.wound.get(id,0)
	if id in view.gone or wound>=R.DOWN:
		state = table.battle.down
	elif wound==R.HURT:
		state = table.battle.hurt
	if state not in person.states:
		state = person.default
	var base = "portrait_"+id
	for key in [base+"_"+state,base+"_"+person.default,base]:
		var image = media.image("portraits",key)
		if image:
			var box = table.crop.images.get(key,table.crop.default)
			var region = Rect2(box[0],box[1],box[2],box[3]) if key!=base else Rect2()
			return {"id":id,"key":key,"image":image,"crop":region}
	return {}

func dialogue(who,line,number,keys,view):
	if not table.people.has(who) or table.people[who].id in view.gone:
		return {}
	return resolve(who,view,mood(who,line,number,keys))
