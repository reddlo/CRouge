extends RefCounted
## 文字版入口的逻辑：与画面版共用 GameFlow（同一套规则、流程与对白数据）。
## 每条命令独立执行：从存档里的选项序列重放到当前位置，处理一条命令，再写回存档。
## 只输出玩家在画面上此刻能看到的内容；存档里只有种子和选项编号，不含任何剧情或数值。

const GameFlow := preload("res://scripts/pact/game_flow.gd")

const SAVE_VERSION := 1
const USAGE := """用法（每条命令执行完就退出，进度存在存档文件里）：
  new <存档> [种子]        新开一局（存档已存在时拒绝，请换个名字或先删掉）
  look <存档>              重看当前画面
  choose <存档> <编号>     提交选项编号（从 1 开始），输出下一段
  export <存档> <输出文件> 导出整局记录：按顺序写明看到的内容、可选项和所做选择
说明：原型里没有随机，种子只会记在存档里，不影响结果；同样的选择必得同样的结果。"""


## 执行一条命令。返回 {"code": 退出码, "text": 要输出的文字}。
static func run(args: Array) -> Dictionary:
	if args.is_empty():
		return {"code": 2, "text": USAGE}
	var cmd: String = args[0]
	match cmd:
		"new":
			if args.size() < 2:
				return {"code": 2, "text": USAGE}
			return _new(args[1], int(args[2]) if args.size() > 2 and str(args[2]).is_valid_int() else 0)
		"look":
			if args.size() < 2:
				return {"code": 2, "text": USAGE}
			return _look(args[1])
		"choose":
			if args.size() < 3:
				return {"code": 2, "text": USAGE}
			return _choose(args[1], str(args[2]))
		"export":
			if args.size() < 3:
				return {"code": 2, "text": USAGE}
			return _export(args[1], args[2])
	return {"code": 2, "text": "未知的命令：%s\n\n%s" % [cmd, USAGE]}


static func _new(save_path: String, game_seed: int) -> Dictionary:
	if FileAccess.file_exists(save_path):
		return {"code": 1, "text": "存档已存在：%s。请换个名字，或先删掉它。" % save_path}
	var flow = GameFlow.new_game(game_seed)
	var err := _write_save(save_path, game_seed, [])
	if err != "":
		return {"code": 1, "text": err}
	return {"code": 0, "text": render(flow)}


static func _look(save_path: String) -> Dictionary:
	var loaded := _load(save_path)
	if loaded.has("error"):
		return {"code": 1, "text": loaded["error"]}
	return {"code": 0, "text": render(loaded["flow"])}


static func _choose(save_path: String, raw: String) -> Dictionary:
	var loaded := _load(save_path)
	if loaded.has("error"):
		return {"code": 1, "text": loaded["error"]}
	var flow = loaded["flow"]
	var n: int = flow.screen()["options"].size()
	if not raw.strip_edges().is_valid_int():
		return {"code": 1, "text": "无效输入「%s」：请输入 1 到 %d 之间的编号。进度没有改变。" % [raw, n]}
	var idx := int(raw) - 1
	var err: String = flow.choose(idx)
	if err != "":
		return {"code": 1, "text": "无效输入「%s」：%s进度没有改变。" % [raw, err]}
	var werr := _write_save(save_path, loaded["seed"], flow.choices_all)
	if werr != "":
		return {"code": 1, "text": werr}
	return {"code": 0, "text": render(flow)}


static func _export(save_path: String, out_path: String) -> Dictionary:
	var loaded := _load(save_path)
	if loaded.has("error"):
		return {"code": 1, "text": loaded["error"]}
	var all: Array = loaded["choices"]
	var flow = GameFlow.new_game(loaded["seed"])
	var parts: Array[String] = ["# 篝火约定 · 整局记录（种子 %d，共 %d 次选择）\n" % [loaded["seed"], all.size()]]
	for i in all.size():
		parts.append("## 第 %d 步\n\n%s\n\n**选择：%d. %s**\n" % [i + 1, render(flow), int(all[i]) + 1,
			flow.screen()["options"][int(all[i])]])
		flow.choose(int(all[i]))
	parts.append("## 当前画面\n\n%s\n" % render(flow))
	var f := FileAccess.open(out_path, FileAccess.WRITE)
	if f == null:
		return {"code": 1, "text": "写不了导出文件：%s" % out_path}
	f.store_string("\n".join(parts))
	f.close()
	return {"code": 0, "text": "已导出整局记录到：%s（%d 步）" % [out_path, all.size()]}


static func _load(save_path: String) -> Dictionary:
	if not FileAccess.file_exists(save_path):
		return {"error": "找不到存档：%s。先用 new 新开一局。" % save_path}
	var parsed = JSON.parse_string(FileAccess.get_file_as_string(save_path))
	if typeof(parsed) != TYPE_DICTIONARY or not parsed.has("choices"):
		return {"error": "存档格式不对：%s" % save_path}
	var game_seed := int(parsed.get("seed", 0))
	var flow = GameFlow.new_game(game_seed)
	for c in parsed["choices"]:
		var err: String = flow.choose(int(c))
		if err != "":
			return {"error": "存档里的选项与当前数据对不上（可能改过对白数据）：%s" % err}
	return {"flow": flow, "seed": game_seed, "choices": parsed["choices"]}


static func _write_save(save_path: String, game_seed: int, all: Array) -> String:
	var f := FileAccess.open(save_path, FileAccess.WRITE)
	if f == null:
		return "写不了存档：%s" % save_path
	f.store_string(JSON.stringify({"version": SAVE_VERSION, "seed": game_seed, "choices": all}, "  "))
	f.close()
	return ""


## 把当前画面渲染成文字：只含画面上看得见的东西。
static func render(flow) -> String:
	var s: Dictionary = flow.screen()
	var out: Array[String] = ["== %s ==" % s["title"], ""]
	for l in s["lines"]:
		out.append(("%s：%s" % [l["name"], l["text"]]) if l["name"] != "" else "（%s）" % l["text"])
	if s.get("refusal") != null:
		out.append("")
		out.append("【拒绝】%s" % s["refusal"]["text"])
	if s.get("card") != null:
		out.append("")
		out.append("【约定卡（未定）】%s" % s["card"]["text"])
	if s.get("log") != null:
		out.append("")
		out.append("—— 战斗记录 ——")
		out.append_array(s["log"])
	if s.get("report") != null:
		out.append("")
		out.append("—— %s ——" % ("结尾清单" if s["kind"] == "summary" else "战后清单"))
		for r in s["report"]:
			out.append("· " + r)
	out.append("")
	out.append("—— 队伍（公开信息） ——")
	out.append_array(flow.public_status())
	out.append("")
	out.append("可选：")
	for i in s["options"].size():
		out.append("  %d. %s" % [i + 1, s["options"][i]])
	return "\n".join(out)
