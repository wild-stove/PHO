class_name CutsceneLibrary
extends RefCounted
## 片头 / 死亡演出的内容清单。**要改内容就改这里**，或者直接替换 art/placeholder 下的图片。
##
## 占位阶段：各 3 张、每张 5 秒（见 §2.10）。

const SECONDS_PER_FRAME := 5.0

const INTRO := [
	"res://art/placeholder/intro_1.png",
	"res://art/placeholder/intro_2.png",
	"res://art/placeholder/intro_3.png",
]

const DEATH := [
	"res://art/placeholder/death_1.png",
	"res://art/placeholder/death_2.png",
	"res://art/placeholder/death_3.png",
]

static func intro_frames() -> Array:
	return INTRO.duplicate()

static func death_frames() -> Array:
	return DEATH.duplicate()
