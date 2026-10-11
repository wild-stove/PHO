extends Node2D
## M3c 视觉/交互验证：把 Win95 菜单放进一个空场景，用真实 BattleSession 填数据。
##
## 注意：真实流程是「拾取碎片 -> 菜单打开 -> 选一个行动 -> 菜单关闭、弹幕恢复」。
## 这个 lab 在行动后**重新打开**菜单，只是为了在一轮运行里同时观察
## 「理解置灰」和「寻思后解锁」两种状态。

var menu: WindowsMenu
var session: BattleSession

func _ready() -> void:
	var d := NPCDefinition.new()
	d.id = "int_face"
	d.display_name = "∫面"
	d.max_hp = 1.0
	d.attack_damage = 1.0
	d.ponder_step = 0.2
	d.ponder_lines = ["你懂了。"]
	d.outro_lines = ["你进入了复平面。"]
	var r := UnderstandingRule.new()
	r.min_understanding = 0.2
	d.understand_rule = r

	session = BattleSession.new(d, [Vector2(200.0, 300.0)])
	session.player_max_hp = 5.0
	session.start()
	session.player_hp = 3.0

	var layer := CanvasLayer.new()
	add_child(layer)
	menu = WindowsMenu.new()
	menu.title = "行动"
	layer.add_child(menu)
	menu.position = Vector2(900.0, 60.0)
	menu.action_chosen.connect(_on_action)
	menu.open(session)

	print("[menu_lab] size=", menu.size, " rows=", menu.hp_row_count(),
		" cursor=", menu.cursor, " understand_enabled=", menu.is_enabled(WindowsMenu.IDX_UNDERSTAND))

func _on_action(action: int) -> void:
	var out := session.perform(action)
	print("[menu_lab] action=", action, " line=", String(out.get("line", "")),
		" ended=", bool(out.get("ended", false)),
		" u=", snappedf(session.enemy.understanding, 0.01))
	menu.open(session)
	print("[menu_lab] after: understand_enabled=", menu.is_enabled(WindowsMenu.IDX_UNDERSTAND),
		" pos=", menu.position)