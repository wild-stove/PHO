extends SceneTree

func _initialize() -> void:
	var B = load("res://tools/bake_tree_ref.gd")
	var out := []
	# 全树结构（新调色板整体观感）
	out.append(B.bake_region("res://tools/ref/pal_tree.png", false, 0.35, Rect2(0, 0, 5600, 2040)))
	# 树干局部 1:1（看树皮长条）
	out.append(B.bake_region("res://tools/ref/pal_bark.png", false, 1.0, Rect2(2560, 1300, 480, 620)))
	# 大枝局部 1:1（看纹理是否顺着枝走）
	out.append(B.bake_region("res://tools/ref/pal_branch.png", false, 1.0, Rect2(2600, 1560, 620, 300)))
	# 叶（新叶档，远景口径）
	out.append(B.bake_region("res://tools/ref/pal_leaf.png", true, 1.0, Rect2(0, 0, 1121, 409)))
	print("PAL_BAKE ", JSON.stringify(out))
	quit()
