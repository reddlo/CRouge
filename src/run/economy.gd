class_name RunEconomy
## 价钱、卖价、重看、收入。常数全在 data/run/economy.json，理由在 docs/design/05-run-and-economy.md。


static func e(key: String, fallback: Variant = 0) -> Variant:
	return RunData.eco().get(key, fallback)


## 一件货在摊上的价：格数底价 × 档次倍率（1.8 倍一档，和升档强度的价比一致）。
static func price(id: String, tier: int) -> int:
	var it := RunData.item(id)
	if it.is_empty():
		return 0
	var base := int(e("price_base")[int(it["cells"]) - 1])
	return maxi(1, (base * int(e("tier_mult")[tier]) + 50) / 100)


## 卖价：按现在的档次算价钱的一半，向下取整，至少一块。套着的、补过的不另算钱。
static func sell_value(h: Dictionary) -> int:
	if not h.has("id"):
		return 0
	return maxi(1, price(str(h["id"]), int(h.get("tier", 0))) * int(e("sell_pct")) / 100)


## 这一次重看要几块：第一次 reroll_first，之后每次多 reroll_step；难度阶可以再加。
static func reroll_cost(state: Dictionary) -> int:
	var n := int(state.get("now", {}).get("rerolls", 0))
	return int(e("reroll_first")) + n * int(e("reroll_step")) + RunRules.rank_v(state, "reroll_extra")


## 每晚的进账（不论输赢）。
static func income(state: Dictionary) -> int:
	var day := int(state["day"])
	var arr: Array = e("income")
	return maxi(0, int(arr[clampi(day - 1, 0, arr.size() - 1)]) - RunRules.rank_v(state, "income_minus"))


static func wild_money(day: int) -> int:
	var arr: Array = e("wild_money")
	return int(arr[clampi(day - 1, 0, arr.size() - 1)])


static func shop_goods_count(state: Dictionary) -> int:
	return maxi(3, int(e("shop_goods")) - RunRules.rank_v(state, "shop_goods_minus"))
