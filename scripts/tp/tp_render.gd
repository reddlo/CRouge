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
	var nums := option_nums(opts)
	var order: Array = range(opts.size())
	order.sort_custom(func(a, b): return int(nums[a]) < int(nums[b]))
	for i in order:
		out.append("  %d. %s" % [int(nums[i]), opts[i]["label"]])
	return "\n".join(out)


## 这一屏的选项编号：有固定编号的用固定编号，其余补最小的空号。
static func option_nums(opts: Array) -> Array:
	var out: Array = []
	var taken := {}
	for o in opts:
		if o.has("num"):
			taken[int(o["num"])] = true
	var auto := 0
	for o in opts:
		if o.has("num"):
			out.append(int(o["num"]))
			continue
		auto += 1
		while taken.has(auto):
			auto += 1
		taken[auto] = true
		out.append(auto)
	return out


## agent 入口一次输出一整屏。
static func whole(screen: Dictionary) -> String:
	var parts: Array = []
	if str(screen.get("place", "")) != "":
		parts.append("【%s】" % screen["place"])
	for b in screen["blocks"]:
		parts.append(block(b))
	parts.append(options(screen))
	return "\n\n".join(parts)
