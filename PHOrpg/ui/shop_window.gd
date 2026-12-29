class_name ShopWindow
extends Win95ListWindow
## 培训机构门店购买窗口（复用 Win95ListWindow）。
## 按 PHO/物品/0.md 第六节：商店**只卖 4 种碎片**，绝不卖函数；货币为「机构卷」。

signal closed()

const STOCK := [
	{"id": "frag_series", "price": 2},
	{"id": "frag_diff", "price": 2},
	{"id": "frag_remainder", "price": 2},
	{"id": "frag_product", "price": 3},
]

var shop_name: String = "圆辅导"
var tagline: String = "同学，这水平得报个冲刺班。"
var status_msg: String = ""

func _ready() -> void:
	super()
	title = shop_name
	width = 340.0
	relayout()

func open_shop(p_name: String = "圆辅导", p_tagline: String = "同学，这水平得报个冲刺班。") -> void:
	shop_name = p_name
	tagline = p_tagline
	title = shop_name
	status_msg = tagline
	open()

func header_lines() -> Array:
	return [
		"机构卷：%d 张   |   血量：%d / %d" % [Progress.coupons, int(round(Progress.player_hp)), int(round(Progress.player_max_hp))],
		status_msg,
	]

func rows() -> Array:
	var out: Array = []
	for entry in STOCK:
		var id := String(entry["id"])
		var price := int(entry["price"])
		var nm := ItemLibrary.display_name_of(id)
		var owned := Progress.inventory.count_of(id)
		out.append({
			"label": "%s（%d 卷 · 已有 %d）" % [nm, price, owned],
			"enabled": true,
		})
	out.append({"label": "离开门店", "enabled": true})
	return out

func selected_item_id() -> String:
	if cursor < 0 or cursor >= STOCK.size():
		return ""
	return String(STOCK[cursor]["id"])

func _draw() -> void:
	super()
	var item_id := selected_item_id()
	if item_id != "":
		var entry: Dictionary = STOCK[cursor]
		ItemDescBox.draw_for_item(self, item_id, {
			"inv": Progress.inventory,
			"price": int(entry["price"]),
			"coupons": Progress.coupons,
			"prefer_side": ItemDescBox.SIDE_RIGHT,
			"title_h": TITLE_H,
			"title_font_size": 12,
		})

func on_row(index: int) -> void:
	if index < 0 or index >= STOCK.size():
		on_cancel()
		return
	var entry: Dictionary = STOCK[index]
	var id := String(entry["id"])
	var price := int(entry["price"])
	var nm := ItemLibrary.display_name_of(id)
	if not Progress.spend_coupons(price):
		status_msg = "机构卷不够，多去理解几个对手再来。"
		relayout()
		queue_redraw()
		return
	Progress.inventory.add(id, 1)
	status_msg = "购入 %s ×1（当前持有 %d）" % [nm, Progress.inventory.count_of(id)]
	relayout()
	queue_redraw()

func on_cancel() -> void:
	visible = false
	closed.emit()
