extends SceneTree
## 文字版入口（给试玩 agent 用）。请通过 tools/play_text.sh 或 tools/play_text.ps1 调用：
## 引擎自己的启动信息会被 --quiet 关掉，本脚本把输出写进一个 UTF-8 文件，由包装脚本原样打印。
## 直接调用：godot --headless --quiet --path . -s res://tools/play_text.gd -- <输出文件> <命令> <参数…>

const TextPlay := preload("res://scripts/pact/text_play.gd")


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if args.is_empty():
		printerr("缺少输出文件参数")
		quit(2)
		return
	var res: Dictionary = TextPlay.run(args.slice(1))
	var f := FileAccess.open(args[0], FileAccess.WRITE)
	if f == null:
		printerr("写不了输出文件：%s" % args[0])
		quit(2)
		return
	f.store_string(str(res["text"]) + "\n")
	f.close()
	quit(int(res["code"]))
