extends Node
## 全局模式栈 —— 整个游戏唯一的"我现在处于什么模式"权威。
##
## 为什么是栈而不是一个 enum 变量：
## 战斗和菜单会**同时存在**。菜单弹出时，战斗不是被卸载，而是被"定格"。
## 用栈表达叠加关系，用 paused 表达"还在但不再推进"，这两件事才能分开。

signal mode_pushed(mode: int)
signal mode_popped(mode: int)
signal top_changed(from: int, to: int)

enum Mode { NONE, OVERWORLD, DIALOGUE, BATTLE, MENU, TRANSITION }

## 压栈时，下面的模式是否要进入"定格"（暂停推进，但不卸载）。
const PAUSES_UNDERNEATH := {
	Mode.MENU: true,        # 菜单盖住战场 -> 弹幕定格，但战斗层仍然可见
	Mode.DIALOGUE: true,
	Mode.TRANSITION: true,
	Mode.BATTLE: false,     # 战斗盖住探索；探索的冻结由战斗层自己决定
	Mode.OVERWORLD: false,
}

var _stack: Array[int] = []
var _paused: Dictionary = {}   # Mode -> 引用计数，同一模式可以叠多层

# ---------------------------------------------------------------- 查询

func top() -> int:
	return _stack.back() if not _stack.is_empty() else Mode.NONE

func stack() -> Array[int]:
	return _stack.duplicate()

func is_empty() -> bool:
	return _stack.is_empty()

func has_mode(mode: int) -> bool:
	return _stack.has(mode)

func is_active(mode: int) -> bool:
	return top() == mode

## 该模式是否仍在栈中，但被上层压住而"定格"。
func is_paused(mode: int) -> bool:
	return int(_paused.get(mode, 0)) > 0

func mode_name(mode: int) -> String:
	return Mode.keys()[mode] if mode >= 0 and mode < Mode.size() else "INVALID"

# ---------------------------------------------------------------- 修改

func push_mode(mode: int) -> void:
	if mode == Mode.NONE:
		push_error("GameState.push_mode: NONE 不是可入栈的模式")
		return
	var prev := top()
	_stack.append(mode)
	if bool(PAUSES_UNDERNEATH.get(mode, true)) and prev != Mode.NONE:
		_add_pause(prev)
	mode_pushed.emit(mode)
	top_changed.emit(prev, mode)

func pop_mode() -> int:
	if _stack.is_empty():
		push_error("GameState.pop_mode: 模式栈为空")
		return Mode.NONE
	var popped := top()
	_stack.pop_back()
	var now := top()
	# 还债：入栈时给"下面那层"加了暂停计数，出栈时要还给同一层。
	# 注意不是还给自己 —— 自己身上的计数来自更上层，由更上层出栈时归还。
	if bool(PAUSES_UNDERNEATH.get(popped, true)) and now != Mode.NONE:
		_release_pause(now)
	mode_popped.emit(popped)
	top_changed.emit(popped, now)
	return now

## 移除**指定的**模式，不管它压在栈的哪个位置。返回有没有移除掉。
##
## 为什么需要它：模式可以**越过**另一层入栈 —— 控制台（MENU）开着时用调试命令开战，
## 栈会变成 [OVERWORLD, MENU, BATTLE]。此时关控制台若调 ⟨pop_mode()⟩，弹掉的是**栈顶的 BATTLE**，
## MENU 就永远卡在栈里（踩过：此后玩家面板再也打不开，因为它要求 top == OVERWORLD）。
func pop_mode_of(mode: int) -> bool:
	var at := _stack.rfind(mode)
	if at < 0:
		return false
	var below := _stack[at - 1] if at > 0 else Mode.NONE
	_stack.remove_at(at)
	# 还债：它入栈时暂停过下面那层，现在要还回去
	if bool(PAUSES_UNDERNEATH.get(mode, true)) and below != Mode.NONE:
		_release_pause(below)
	mode_popped.emit(mode)
	top_changed.emit(mode, top())
	return true

## 换掉栈顶（如 探索 -> 战斗 这种"不共存"的切换）。
func replace_top(mode: int) -> void:
	if mode == Mode.NONE:
		clear()
		return
	if _stack.is_empty():
		push_mode(mode)
		return
	pop_mode()
	push_mode(mode)

func clear() -> void:
	while not _stack.is_empty():
		pop_mode()

# ---------------------------------------------------------------- 内部

func _add_pause(mode: int) -> void:
	_paused[mode] = int(_paused.get(mode, 0)) + 1

func _release_pause(mode: int) -> void:
	var n := int(_paused.get(mode, 0)) - 1
	if n <= 0:
		_paused.erase(mode)
	else:
		_paused[mode] = n