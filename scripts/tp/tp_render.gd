extends RefCounted
## 把一屏写成终端里好读的字：对白缩进两格，旁白顶格，段与段空一行。

const SPEAKERS := ["你", "瓦妮", "修士", "小柯", "老秤", "老板娘", "麻七", "田家的儿子", "等船的人", "疤脸", "阿满", "妇人", "货郎", "脚夫"]

static func line(l: String) -> String:
	var s := l.strip_edges()
	if s == "":
		return ""
	var i := s.find("：")
	if i > 0 and s.substr(0, i) in SPEAKERS:
		return "  " + s
	return s


static func block(lines: Array) -> String:
	var out: Array = []
	for l in lines:
		out.append(line(str(l)))
	return "\n".join(out)


static func options(screen: Dictionary) -> String:
	var out: Array = []
	if str(screen.get("prompt", "")) != "":
		out.append(str(screen["prompt"]))
	var opts: Array = screen["options"]
	var fixed := opts.any(func(o): return o.has("num"))
	for i in opts.size():
		var n: int = int(opts[i]["num"]) if fixed and opts[i].has("num") else i + 1
		out.append("  %d. %s" % [n, opts[i]["label"]])
	return "\n".join(out)


## agent 入口一次输出一整屏。
static func whole(screen: Dictionary) -> String:
	var parts: Array = []
	if str(screen.get("place", "")) != "":
		parts.append("【%s】" % screen["place"])
	for b in screen["blocks"]:
		parts.append(block(b))
	parts.append(options(screen))
	return "\n\n".join(parts)
