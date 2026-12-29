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
		assert(lines==[row.show+"  "+row.text],str(key)+" 必须来自严肃释义")
		assert(CutTheme.wrap(CutTheme.body(),str(row.text),30,550).size() <= 4,key)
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
	assert(notes.call("lines",card)==[terms[c].show+"  "+terms[c].text],"没画到的第三项不能被计次")
	assert(notes.call("lines",{}).is_empty())
	# 名词解释每一条都有自己的小图，不落到占位方块（day5 包截图里那种黑底两道杠）
	var pictures: RefCounted = load("res://src/view/screens/term_pictures.gd").new()
	var blank: Array = []
	for key: String in terms:
		if not pictures.call("known",key):
			blank.append(key)
	if not blank.is_empty():
		print("TERMS_FAIL 这些词没有小图：",blank)
		quit(1)
		return
	if pictures.call("known","没有这个词"):
		print("TERMS_FAIL known 对不认识的键也说有图")
		quit(1)
		return
	# 清早每一课都有自己的示意图：teach.json 里排了天数的题目、第五族，都得在 screen.gd 的 LESSONS 里
	var lessons: Array = load("res://src/view/screens/screen.gd").get_script_constant_map()["LESSONS"]
	var topics: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/story/teach.json")).topics
	for k: String in topics:
		if (topics[k].has("day") or k == "fam5") and not lessons.has(k):
			print("TERMS_FAIL 清早这一课没有示意图：",k)
			quit(1)
			return
	print("TERMS_PASS ",terms.size()," 条逐字一致且都有小图，标记前三张不同物品，第三个词未被误计；清早 ",lessons.size()," 课都有示意图")
	quit()
