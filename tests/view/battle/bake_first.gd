extends SceneTree
## 在已导入的测试工程中生成一个自带阵容、定义与战报的首晚样本，避免校准后混用两版数值。
const Link := preload("res://tests/view/battle/integration.gd")
const Samples := preload("res://tests/view/battle/fixtures.gd")
const Text := preload("res://src/rules/phrase.gd")

func _init() -> void:
	var screen: Dictionary = Link.Rules.IO.load_json("res://tests/fixtures/views/battle.json")
	var body: Dictionary = screen.body
	var book := Link.table_for(body,Samples.items())
	var cfg: Dictionary = body.opts.duplicate()
	cfg.catalog = book
	var result := Link.Rules.run(body.me,body.foe,cfg)
	assert(not result.has("error"))
	for card: Dictionary in screen.shelf.items:
		card.lines = Text.lines_of(book.get_c(card.id,int(card.tier)))
	var state := {"shelf":screen.shelf.items}
	var summary := RunResult.summarize(state,body.me,body.foe,cfg,result)
	var sample := {"body":body,"shelf":state.shelf,"items":book.items,"result":summary}
	var dest := "res://tests/view/battle/first_night.json"
	var out := FileAccess.open(dest,FileAccess.WRITE)
	assert(out != null)
	out.store_string(JSON.stringify(sample," ",false)+"\n")
	out.close()
	print("首晚 ",summary.ticks," 拍，",summary.words)
	quit()
