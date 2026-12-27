extends SceneTree
## 首晚样本：阵容不变，拿它自己的阵容按现在的规则和数值重算定义与战报（规则或物品数一变就要重出，.scratch/t.sh 会跑）。
## 不从 fixtures/views/battle.json 取阵容：那份会跟着界面样例换，12-27 就换成过一场野地战斗。
const Link := preload("res://tests/view/battle/integration.gd")
const Samples := preload("res://tests/view/battle/fixtures.gd")
const Text := preload("res://src/rules/phrase.gd")

func _init() -> void:
	var dest := "res://tests/view/battle/first_night.json"
	var old: Dictionary = Link.Rules.IO.load_json(dest)
	var body: Dictionary = old.body
	var book := Link.table_for(body,Samples.items())
	var cfg: Dictionary = body.opts.duplicate()
	cfg.catalog = book
	var result := Link.Rules.run(body.me,body.foe,cfg)
	assert(not result.has("error"))
	for card: Dictionary in old.shelf:
		card.lines = Text.card_of(book.get_c(card.id,int(card.tier)))["lines"]
	var state := {"shelf":old.shelf}
	var summary := RunResult.summarize(state,body.me,body.foe,cfg,result)
	var sample := {"body":body,"shelf":state.shelf,"items":book.items,"result":summary}
	var out := FileAccess.open(dest,FileAccess.WRITE)
	assert(out != null)
	out.store_string(JSON.stringify(sample," ",false)+"\n")
	out.close()
	print("首晚 ",summary.ticks," 拍，胜方 ",summary.winner)
	quit()
