extends SceneTree

## 检查中层那个"先当作战斗"的教学框：节点在不在、definition 能不能解析。
func _initialize() -> void:
	var ps: PackedScene = load("res://maps/mid.tscn")
	var inst := ps.instantiate()
	var t: Node = null
	for c in inst.get_children():
		if String(c.name) == "BattleTeach":
			t = c
	if t == null:
		print("TEACH_ERR 没找到 BattleTeach")
	else:
		var d = t.get("definition")
		print("TEACH_OK pos=", t.position, " size=", t.size, " definition=", (d.id + " hp " + str(d.max_hp)) if d != null else "null")
	inst.free()
	quit()
