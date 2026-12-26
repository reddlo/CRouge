class_name RunQuests
## 托付：在肚里时改什么、几天内送到、送到留什么凹痕。数据在 data/run/quests.json（按 06 第 6 节转写）。


static func all() -> Dictionary:
	return RunData.get_all()["quests"]


static func by_n(n: int) -> Dictionary:
	return all().get(n, {})


static func by_id(id: String) -> Dictionary:
	for n in all():
		if str(all()[n].get("id", "")) == id:
			return all()[n]
	return {}


## 托付在肚里时的战斗开关；捎着会变沉：每上架压一晚 belly 加 quest_belly_per_night。
static func switches(qid: String, nights: int) -> Dictionary:
	var q := by_id(qid)
	var out: Dictionary = (q.get("switch", {}) as Dictionary).duplicate()
	out["belly"] = int(out.get("belly", 0)) + nights * int(RunEconomy.e("quest_belly_per_night"))
	return out
