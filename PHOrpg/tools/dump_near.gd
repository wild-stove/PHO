extends SceneTree

## 导出：①每张地图的近景**字符**（给近景编辑器当底图）②调色板 ③首批纹理样式。
## 只用 TreeSource（静态表），不碰 autoload —— 裸 SceneTree 里也能跑。
func _initialize() -> void:
	TreeSource._ensure()
	var ORDER: Array = TreeSource.PLAN_ORDER
	var NAME := {"lv0_root": "tree_root", "lv0_lower": "tree_lower"}
	var maps := {}
	for id in ORDER:
		var eng: Vector2i = TreeSource.MAP_ENG[id]
		var cols := eng.x + TreeSource.SCREEN_COLS
		var rows := eng.y + TreeSource.SCREEN_ROWS
		var w := TreeSource.window_for(String(id), cols, rows)
		var lines: Array = []
		for r in rows:
			var line := ""
			for c in cols:
				line += TreeSource.char_at(w.position.x + float(c), w.position.y + float(r))
			lines.append(line)
		maps[id] = {"eng": [eng.x, eng.y], "cols": cols, "rows": rows, "lines": lines}
	var pal := {"fill": ArtPalette.FILL.duplicate(), "leaf": ArtPalette.LEAF.duplicate(),
		"bark": ArtPalette.BARK.duplicate(), "line": ArtPalette.LINE.duplicate()}
	var styles := _styles()
	var all := {"maps": maps, "palette": pal, "styles": styles}
	var f := FileAccess.open("res://tools/ref/near_editor_data.json", FileAccess.WRITE)
	f.store_string(JSON.stringify(all))
	var n := f.get_length()
	f.close()
	print("NEAR_DUMP maps=%d styles=%d bytes=%d" % [maps.size(), styles.size(), n])
	quit()

## 首批样式：平台 + 已有物体（门 / 存档点 / 传送门）+ 树皮底纹。
## 一个样式 = {id, name, kind, w, h, cells:[行字符串]}，编辑器按左上角平铺。
func _styles() -> Array:
	return [
		{"id": "platform_a", "name": "平台·厚檐", "kind": "platform", "cells": ["▄▄▄▄▄▄▄▄", "▓▓▓▓▓▓▓▓", "▒▒▒▒▒▒▒▒"]},
		{"id": "platform_b", "name": "平台·木板", "kind": "platform", "cells": ["▀▀▀▀▀▀▀▀", "████████", "▓▒▓▒▓▒▓▒"]},
		{"id": "platform_c", "name": "平台·苔石", "kind": "platform", "cells": ["▁▁▁▁▁▁▁▁", "▒░░▒░░▒", "░░▒░░▒░"]},
		{"id": "platform_end_l", "name": "平台·左封头", "kind": "platform", "cells": ["◤▄▄▄", "█▓▓▓", "█▒▒▒"]},
		{"id": "platform_end_r", "name": "平台·右封头", "kind": "platform", "cells": ["▄▄▄◥", "▓▓▓█", "▒▒▒█"]},
		{"id": "bark_tile", "name": "树皮底纹 4×4", "kind": "texture", "cells": ["Φ∈∋β", "α≠∇ρ", "β≈σΣ", "†ε∮ν"]},
		{"id": "door_small", "name": "小门", "kind": "object", "cells": ["╔═══╗", "║   ║", "║   ●", "╚═══╝"]},
		{"id": "door_big", "name": "大门", "kind": "object", "cells": ["╔═════════╗", "║         ║", "║   ┌─┐   ║", "║   │ │   ║", "║   └─┘   ║", "║         ●", "╚═════════╝"]},
		{"id": "save_point", "name": "存档点", "kind": "object", "cells": [" ╔═╗ ", " ║◆║ ", " ╚═╝ ", "  │  "]},
		{"id": "portal", "name": "传送门", "kind": "object", "cells": [" ╭───╮ ", " │ ◎ │ ", " ╰───╯ "]},
		{"id": "sign", "name": "路牌", "kind": "object", "cells": ["┌─────┐", "│  →  │", "└──┬──┘", "   │   "]},
	]
