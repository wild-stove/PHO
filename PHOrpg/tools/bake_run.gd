extends SceneTree

func _initialize() -> void:
	var B = load("res://tools/bake_tree_ref.gd")
	var out := []
	out.append(B.bake_region("res://tools/ref/final_bark.png", false, 1.0, Rect2(2560, 1300, 480, 620)))
	out.append(B.bake_region("res://tools/ref/final_branch.png", false, 1.0, Rect2(2600, 1560, 620, 300)))
	print("FINAL ", JSON.stringify(out))
	quit()
