class_name ItemDescBox
extends RefCounted
## 物品侧边说明框（Win95 cmd.exe 命令提示符风格，独立于选项行之外）。
## 战斗内（WindowsMenu 回忆页）与战斗外（PlayerStatusPanel 背包 / ShopWindow 商店）共用。
## 自动按父窗口在 1280×720 内的位置决定停靠在左侧还是右侧，保证不超出画面。

const WIDTH := 276.0
const GAP := 8.0
const PAD := 6.0
const INNER_PAD := 10.0
const MARGIN := 12.0
const SIDE_LEFT := -1
const SIDE_RIGHT := 1

const CMD_BG := Color("000000")
const CMD_TEXT := Color("cccccc")
const CMD_BRIGHT := Color("ffffff")
const CMD_DIM := Color("7a7a7a")
const CMD_RULE := Color("333333")
const CMD_WARN := Color("ff6b6b")
const TAG_EQUIP := Color("7cf0ff")
const TAG_CONSUME := Color("4cf07a")

const NO_LINE_START := "。，、；：！？）》」』"

## 按字符宽度自动换行（兼容中英文与数学符号，避免右侧裁切与孤立行首标点）。
static func wrap_lines(font: Font, text: String, max_w: float, font_size: int) -> PackedStringArray:
	var out := PackedStringArray()
	if text == "":
		return out
	for para in text.split("\n"):
		if para == "":
			out.append("")
			continue
		var cur := ""
		for i in range(para.length()):
			var ch := para.substr(i, 1)
			var cand := cur + ch
			if cur != "" and font.get_string_size(cand, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x > max_w:
				if NO_LINE_START.contains(ch) and cur.length() >= 2:
					out.append(cur.substr(0, cur.length() - 1))
					cur = cur.substr(cur.length() - 1, 1) + ch
				else:
					out.append(cur)
					cur = ch
			else:
				cur = cand
		if cur != "":
			out.append(cur)
	return out

## 计算说明框在父 Control 局部坐标系中的位置：优先贴 prefer_side，放不下则自动翻转到另一侧。
static func compute_rect(
	host: Control,
	box_size: Vector2,
	prefer_side: int = SIDE_RIGHT,
	anchor_y: float = 0.0,
	viewport_size: Vector2 = Vector2.ZERO
) -> Rect2:
	var vp := viewport_size if viewport_size.x > 0.0 and viewport_size.y > 0.0 else ViewportFrame.GAME_SIZE
	var sc := maxf(host.scale.x, 0.01)
	var right_x := host.size.x + GAP
	var left_x := -box_size.x - GAP
	var right_fits := host.position.x + (right_x + box_size.x) * sc <= vp.x - MARGIN
	var left_fits := host.position.x + left_x * sc >= MARGIN

	var local_x := right_x
	if prefer_side == SIDE_LEFT:
		if left_fits:
			local_x = left_x
		elif right_fits:
			local_x = right_x
		else:
			local_x = (MARGIN - host.position.x) / sc
	else:
		if right_fits:
			local_x = right_x
		elif left_fits:
			local_x = left_x
		else:
			local_x = (vp.x - MARGIN - host.position.x) / sc - box_size.x

	var min_y := (MARGIN - host.position.y) / sc
	var max_y := (vp.y - MARGIN - host.position.y) / sc - box_size.y
	var local_y := clampf(anchor_y, min_y, maxf(max_y, min_y))
	return Rect2(Vector2(local_x, local_y), box_size)

## 在父 Control 旁绘制当前选中物品的独立 cmd.exe 风格说明窗；若 item_id 无效则不绘制并返回空 Rect2。
static func draw_for_item(host: Control, item_id: String, opts: Dictionary = {}) -> Rect2:
	if host == null or item_id == "":
		return Rect2()
	var def := ItemLibrary.get_item(item_id)
	if def == null:
		return Rect2()

	var font := ThemeDB.fallback_font
	var title_h := float(opts.get("title_h", 26.0))
	var title_font_size := int(opts.get("title_font_size", 12))
	var prefer_side := int(opts.get("prefer_side", SIDE_RIGHT))
	var anchor_y := float(opts.get("anchor_y", 0.0))
	var vp: Vector2 = opts.get("viewport_size", ViewportFrame.GAME_SIZE)
	var inv = opts.get("inv", null)
	var price := int(opts.get("price", -1))
	var coupons := int(opts.get("coupons", -1))

	var desc_text := def.description if def.description != "" else "（暂无说明）"
	var desc_size := 13
	var line_h := 19.0
	var inner_w := WIDTH - PAD * 2.0 - INNER_PAD * 2.0
	var lines := wrap_lines(font, desc_text, inner_w, desc_size)

	var header_h := 20.0
	var meta_h := 18.0
	var rule_gap := 10.0
	var desc_h := maxf(float(lines.size()) * line_h, 38.0)
	var prompt_h := 20.0
	var body_h := INNER_PAD + header_h + meta_h + rule_gap + desc_h + 6.0 + prompt_h + INNER_PAD - 2.0
	var total_h := title_h + PAD + body_h + PAD
	var rect := compute_rect(host, Vector2(WIDTH, total_h), prefer_side, anchor_y, vp)

	# 1. Win95 外框 + 蓝标题栏 + 迷你黑底 C: 图标（与 BattleDialogueWindow 统一）
	Win95.raised(host, rect)
	var title_r := Rect2(rect.position, Vector2(rect.size.x, title_h))
	host.draw_rect(Rect2(title_r.position + Vector2(3.0, 3.0), title_r.size - Vector2(6.0, 5.0)), Win95.TITLE_BG, true)
	var ico_y := title_r.position.y + (title_h - 14.0) * 0.5
	var ico := Rect2(title_r.position.x + 7.0, ico_y, 16.0, 14.0)
	host.draw_rect(ico, CMD_BG, true)
	host.draw_rect(ico, Win95.FACE, false, 1.0)
	host.draw_string(font, Vector2(ico.position.x + 1.5, ico.position.y + 10.5), "C:",
		HORIZONTAL_ALIGNMENT_LEFT, -1, 9, Win95.LIGHT)
	host.draw_string(font, Vector2(title_r.position.x + 28.0, title_r.position.y + title_h - 7.0),
		"C:\\PHOrpg\\cmd.exe - 说明", HORIZONTAL_ALIGNMENT_LEFT, title_r.size.x - 36.0, title_font_size, Win95.TITLE_TEXT)

	# 2. 纯黑凹陷 cmd 视口
	var body_rect := Rect2(rect.position.x + PAD, rect.position.y + title_h + PAD, rect.size.x - PAD * 2.0, body_h)
	Win95.sunken(host, body_rect, CMD_BG)

	var x := body_rect.position.x + INNER_PAD
	var w := body_rect.size.x - INNER_PAD * 2.0
	var y := body_rect.position.y + INNER_PAD

	# 3. 顶部命令行：C:\ITEM> 物品名  [装备/消耗品]
	var cmd_prefix := "C:\\ITEM> "
	host.draw_string(font, Vector2(x, y + 14.0), cmd_prefix,
		HORIZONTAL_ALIGNMENT_LEFT, -1, 13, CMD_DIM)
	var pw := font.get_string_size(cmd_prefix, HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x
	host.draw_string(font, Vector2(x + pw, y + 14.0), def.display_name,
		HORIZONTAL_ALIGNMENT_LEFT, maxf(w - pw - 54.0, 40.0), 14, CMD_BRIGHT)
	var kind_tag := "[装备]" if def.is_equipment() else "[消耗品]"
	var tag_col := TAG_EQUIP if def.is_equipment() else TAG_CONSUME
	host.draw_string(font, Vector2(x, y + 14.0), kind_tag,
		HORIZONTAL_ALIGNMENT_RIGHT, w, 12, tag_col)
	y += header_h

	# 4. 副信息行（容量 / 穿脱 / 持有 / 商店价格）
	var meta := ""
	var meta_col := CMD_DIM
	if price > 0:
		var owned := int(inv.count_of(item_id)) if inv != null else 0
		meta = "售价 %d 卷  |  持有 ×%d" % [price, owned]
		if coupons >= 0 and coupons < price:
			meta += "  [卷不足]"
			meta_col = CMD_WARN
	elif def.is_equipment():
		var eq := ""
		if inv != null:
			eq = "  |  已装备" if inv.is_equipped(item_id) else "  |  未装备"
		meta = "容量 %d%s" % [def.capacity_cost, eq]
	else:
		if inv != null:
			meta = "持有 ×%d" % int(inv.count_of(item_id))
		else:
			meta = "单次消耗"
	host.draw_string(font, Vector2(x, y + 13.0), meta,
		HORIZONTAL_ALIGNMENT_LEFT, w, 12, meta_col)
	y += meta_h

	# 5. 终端细分隔线
	host.draw_line(Vector2(x, y + 4.0), Vector2(x + w, y + 4.0), CMD_RULE, 1.0)
	y += rule_gap

	# 6. 银灰终端正文
	var ty := y + 13.0
	for line in lines:
		host.draw_string(font, Vector2(x, ty), line,
			HORIZONTAL_ALIGNMENT_LEFT, w + 2.0, desc_size, CMD_TEXT)
		ty += line_h

	# 7. 底部终端提示符 + 下划线光标
	var py := body_rect.end.y - INNER_PAD - 2.0
	host.draw_string(font, Vector2(x, py), "C:\\ITEM>", HORIZONTAL_ALIGNMENT_LEFT, -1, 12, CMD_DIM)
	var end_pw := font.get_string_size("C:\\ITEM>", HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x
	host.draw_string(font, Vector2(x + end_pw, py), "_", HORIZONTAL_ALIGNMENT_LEFT, -1, 12, CMD_BRIGHT)

	return rect
