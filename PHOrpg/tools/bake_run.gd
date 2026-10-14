extends SceneTree

## 出两版：A = 用户给的；B = 把 ε-δ 与 ▽(grad) 对调（按场景接线：mid↔epsdelta、lower↔grad）
func _initialize() -> void:
	var B = load("res://tools/bake_tree_ref.gd")
	var a = B.bake_plan("res://tools/ref/plan_new.png", false, 0.5)
	var ea: Vector2 = TreeSource.MAP_CENTER["lv0_twig_epsdelta"]
	var eb: Vector2 = TreeSource.MAP_CENTER["lv0_branch_epsdelta"]
	var ga: Vector2 = TreeSource.MAP_CENTER["lv0_twig_grad"]
	var gb: Vector2 = TreeSource.MAP_CENTER["lv0_branch_grad"]
	TreeSource.MAP_CENTER["lv0_twig_epsdelta"] = ga
	TreeSource.MAP_CENTER["lv0_branch_epsdelta"] = gb
	TreeSource.MAP_CENTER["lv0_twig_grad"] = ea
	TreeSource.MAP_CENTER["lv0_branch_grad"] = eb
	var b = B.bake_plan("res://tools/ref/plan_new_swap.png", false, 0.5)
	print("BAKES ", JSON.stringify([a, b]))
	quit()
