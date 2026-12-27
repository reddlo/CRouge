extends SceneTree

const NOTES := "res://src/view/common/term_notes.gd"
const PATH := "res://data/story/terms.json"

func _initialize() -> void:
	if not FileAccess.file_exists(NOTES):
		print("TERMS_FAIL 还没有两行脚注与三张卡的共用计数")
		quit(1)
		return
	var notes: Script = load(NOTES)
	var terms: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(PATH)).terms
	for key: String in terms:
		var row: Dictionary = terms[key]
		var lines: Array = notes.call("lines",{"id":"example","terms":[key]})
		assert(lines==[row.show+"　"+row.text],str(key)+" 必须来自严肃释义")
		assert(str(row.text).length()<=40,key)   # 15：一句大白话；68f33cd9 起上限 40 字
	var ks: Array = terms.keys()
	var a: String = ks[0]
	var b: String = ks[1]
	var c: String = ks[2]
	var card := {"id":"gundan","uid":8,"terms":[a,a,b,c]}
	var first: Array = notes.call("lines",card)
	assert(first.size()==2 and first[0].begins_with(terms[a].show) and first[1].begins_with(terms[b].show))
	for i: int in 5:
		card.uid = i
		notes.call("mark_seen",card)
		assert(notes.call("lines",card)==first,"同一物品重复画不能累计")
	card.id = "shuipiao"
	notes.call("mark_seen",card)
	card.id = "bingqiu"
	assert(notes.call("lines",card)==first,"第三张应当显示")
	notes.call("mark_seen",card)
	assert(notes.call("lines",card)==[terms[c].show+"　"+terms[c].text],"没画到的第三项不能被计次")
	assert(notes.call("lines",{}).is_empty())
	print("TERMS_PASS ",terms.size()," 条逐字一致，标记前三张不同物品，第三个词未被误计")
	quit()
