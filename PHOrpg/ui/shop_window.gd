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

const STOCK_COM := [
	{"id": "frag_damping", "price": 3},
	{"id": "frag_tension", "price": 3},
	{"id": "frag_impulse", "price": 4},
	{"id": "frag_resonance", "price": 3},
]

func _current_stock() -> Array:
	return STOCK_COM if shop_name == "质心" else STOCK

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
	for entry in _current_stock():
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
	var st := _current_stock()
	if cursor < 0 or cursor >= st.size():
		return ""
	return String(st[cursor]["id"])

func _draw() -> void:
	super()
	var item_id := selected_item_id()
	if item_id != "":
		var entry: Dictionary = _current_stock()[cursor]
		ItemDescBox.draw_for_item(self, item_id, {
			"inv": Progress.inventory,
			"price": int(entry["price"]),
			"coupons": Progress.coupons,
			"prefer_side": ItemDescBox.SIDE_RIGHT,
			"title_h": TITLE_H,
			"title_font_size": 12,
		})

func on_row(index: int) -> void:
	var st := _current_stock()
	if index < 0 or index >= st.size():
		on_cancel()
		return
	var entry: Dictionary = st[index]
	var id := String(entry["id"])
	var price := int(entry["price"])
	var nm := ItemLibrary.display_name_of(id)
	if not Progress.spend_coupons(price):
		status_msg = "卷不够啊。……要不考虑一下分期？"
		relayout()
		queue_redraw()
		return
	Progress.inventory.add(id, 1)
	status_msg = "购入 %s ×1。明智的选择。" % nm
	relayout()
	queue_redraw()

func on_cancel() -> void:
	visible = false
	var bar := get_tree().get_first_node_in_group("world_cmd_bar")
	if bar != null and bar.has_method("show_toast"):
		bar.call("show_toast", "常来。下次带同学一起，返你两张卷。", Color("#ffcb57"), 2.4)
	closed.emit()
