class_name InputGate
extends RefCounted
## 轮询式输入的**按下沿检测 + 闸门**。
##
## 为什么不做「松开沿触发」：
##   如果界面是因为**计时器**切换的（片头 5 秒自动过完、死亡演出播完），切换那一刻按键
##   仍然按着 —— 松开沿会在**玩家松手的那一瞬间**触发一次，和按下沿的错误一模一样，只是
##   晚了几十毫秒。按下沿 + 闸门就没有这个漏洞。
##
## 闸门语义：重置时按着的键被记为「已经按下」，所以不会立刻产生边沿；
## 必须**先松开、再按下**才算一次输入 —— 这也正好符合玩家直觉（不想触发就别松手）。
##
## ⟨tick()⟩ 是纯逻辑，可以单元测试；⟨pressed_edge()⟩ 只是把真实 Input 喂给它。

var _down: Dictionary = {}

## 界面打开时调用：把当前按着的键记为已按下（**不是清空**）。
func reset(actions: Array) -> void:
	_down.clear()
	for a in actions:
		var n := String(a)
		set_state(n, Input.is_action_pressed(n))

func clear() -> void:
	_down.clear()

## 显式摆状态（测试用，也可用于手动播种）
func set_state(action: String, pressed: bool) -> void:
	_down[action] = pressed

func is_holding(action: String) -> bool:
	return bool(_down.get(action, false))

## 纯逻辑：喂进当前状态，返回这是否是**新的一次按下**。
func tick(action: String, pressed: bool) -> bool:
	var was := bool(_down.get(action, false))
	_down[action] = pressed
	return pressed and not was

func pressed_edge(action: String) -> bool:
	return tick(action, Input.is_action_pressed(action))
