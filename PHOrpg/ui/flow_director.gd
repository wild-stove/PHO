class_name FlowDirector
extends Node
## 游戏流程导演（§2.10）：主界面 -> 片头 -> 游戏 -> 死亡演出 -> 存档选择。
##
## 它不认识地图、不认识战斗规则，只认识「现在该显示哪个界面」和「Progress 里有什么」。
## 这样流程改动不会渗进战斗层或地图层。

enum Phase { MENU, NAMING, INTRO, PLAYING, DEATH, SAVE_SELECT }

## 进游戏时要显示 / 隐藏的层
const GAME_LAYERS := ["MapLayer", "EntityLayer", "DebugOverlay"]

@export var main_menu: MainMenu
@export var save_select: SaveSelect
@export var settings_window: SettingsWindow
@export var naming_screen: NamingScreen
@export var cutscene: Cutscene
@export var battle_layer: BattleLayer
@export var confirm_dialog: ConfirmDialog
@export var player_panel: PlayerStatusPanel
@export var dev_console: DevConsole
@export var game_root: Node

var phase: int = Phase.MENU
## 进游戏时要冻结 / 解冻的层（主界面与确认框都是模态）
var world_layers: Array[Node] = []
var _gate := InputGate.new()
## 上一帧的模式栈顶。用来识别「这一帧有窗口刚打开 / 关闭」——
## 那种情况下同一次 Esc 按键不能被当成新输入，否则"关掉一个窗口"会立刻"弹出另一个"。
var _last_top: int = -1

## 窗口「刚关掉」的那一帧，不要再吃同一个按键。
##
## ⟨_last_top⟩ 只挡得住「栈顶变了」的情况。控制台现在能从**栈中间**移除 MENU（见
## ⟨GameState.pop_mode_of⟩），关掉它时栈顶可能一点没变（BATTLE 还压在上面），
## 于是同一次按键会立刻把它再打开一次。
## FlowDirector 的 ⟨_process⟩ 排在 UILayer 之后，所以它总是最后一个说话的人 —— 必须自己记住。
var _window_closed_frame: int = -1

func _mark_window_closed() -> void:
	_window_closed_frame = Engine.get_process_frames()

func _ready() -> void:
	_resolve()
	_connect_all()
	show_main_menu()

func _resolve() -> void:
	var host := get_parent()
	if host == null:
		return
	if game_root == null:
		game_root = host
	if main_menu == null:
		main_menu = host.get_node_or_null("UILayer/MainMenu") as MainMenu
	if save_select == null:
		save_select = host.get_node_or_null("UILayer/SaveSelect") as SaveSelect
	if settings_window == null:
		settings_window = host.get_node_or_null("UILayer/SettingsWindow") as SettingsWindow
	if naming_screen == null:
		naming_screen = host.get_node_or_null("NamingScreen") as NamingScreen
	if cutscene == null:
		cutscene = host.get_node_or_null("Cutscene") as Cutscene
	if battle_layer == null:
		battle_layer = host.get_node_or_null("BattleLayer") as BattleLayer
	if confirm_dialog == null:
		confirm_dialog = host.get_node_or_null("UILayer/ConfirmDialog") as ConfirmDialog
	if player_panel == null:
		player_panel = host.get_node_or_null("UILayer/PlayerPanel") as PlayerStatusPanel
	if dev_console == null:
		dev_console = host.get_node_or_null("UILayer/DevConsole") as DevConsole
	if world_layers.is_empty():
		for n in ["MapLayer", "EntityLayer"]:
			var node := host.get_node_or_null(n)
			if node != null:
				world_layers.append(node)

func _connect_all() -> void:
	if main_menu != null:
		main_menu.new_game_requested.connect(_on_new_game)
		main_menu.continue_requested.connect(_on_continue)
		main_menu.load_requested.connect(show_save_select)
		main_menu.settings_requested.connect(show_settings)
		main_menu.quit_requested.connect(_on_quit)
	if save_select != null:
		save_select.slot_chosen.connect(_on_slot_chosen)
		save_select.cancelled.connect(show_main_menu)
	if settings_window != null:
		settings_window.closed.connect(show_main_menu)
	if naming_screen != null:
		naming_screen.name_confirmed.connect(_on_name_confirmed)
		naming_screen.cancelled.connect(show_main_menu)
	if cutscene != null:
		cutscene.finished.connect(_on_cutscene_finished)
		cutscene.death_continue_requested.connect(_on_death_continue)
		cutscene.death_menu_requested.connect(show_main_menu)
	if battle_layer != null:
		battle_layer.battle_finished.connect(_on_battle_finished)
	if confirm_dialog != null:
		confirm_dialog.confirmed.connect(_on_exit_confirmed)
		confirm_dialog.declined.connect(close_confirm)
	if player_panel != null:
		player_panel.closed.connect(_on_panel_closed)
	if dev_console != null:
		dev_console.closed.connect(_on_console_closed)

# ---------------------------------------------------------------- Esc 退出确认

func _process(_delta: float) -> void:
	var top := GameState.top()
	# 有窗口刚开或刚关的那一帧不吃 Esc —— 见 _last_top 的说明
	var top_just_changed := top != _last_top
	_last_top = top

	# 闸门**每帧都推**，这样「按键是否按着」始终跟真实一致
	var esc_edge := _gate.pressed_edge("cancel")
	var panel_edge := _gate.pressed_edge("open_panel")
	var console_edge := _gate.pressed_edge("toggle_console")

	if top_just_changed or Engine.get_process_frames() == _window_closed_frame:
		return
	if phase != Phase.PLAYING:
		return
	# 控制台是调试工具：探索与战斗中都要能开
	if console_edge:
		show_console()
		return
	# 其余只在探索中响应：主界面 / 存档窗口 / 玩家面板顶部都是 MENU；战斗顶部是 BATTLE
	if top != GameState.Mode.OVERWORLD:
		return
	if panel_edge:
		show_player_panel()
		return
	if esc_edge:
		show_confirm()

## 弹出「是否退出到主界面」
func show_confirm() -> void:
	if confirm_dialog == null:
		return
	if confirm_dialog.visible:
		return
	set_world_frozen(true)
	if not GameState.has_mode(GameState.Mode.MENU):
		GameState.push_mode(GameState.Mode.MENU)
	confirm_dialog.open_with("确定要退出到主界面吗？")

func close_confirm() -> void:
	if confirm_dialog != null:
		confirm_dialog.visible = false
	# 从确认框直接回主界面时不要解冻（主界面自己会保持冻结）
	if phase == Phase.PLAYING:
		set_world_frozen(false)
	if GameState.has_mode(GameState.Mode.MENU):
		GameState.pop_mode_of(GameState.Mode.MENU)

func _on_exit_confirmed() -> void:
	close_confirm()
	show_main_menu()

## 主界面 / 确认框是模态：冻结地图与玩家。
##
## **战斗中永远不解冻** —— 世界冻结有多个来源（战斗、面板、窗口），
## 「谁开谁冻、谁关谁解」在来源重叠时必然出错：最后关掉的那个会把别人还需要的冻结一起解掉。
## 踩过：控制台里 ⟨fight⟩ 开战、再关控制台，⟨_on_console_closed⟩ 就把战斗需要的冻结解了，
## 玩家于是在弹幕里自由走动（bug）。
## 有没有任何一个弹窗还开着。新增窗口时要加到这里 —— 否则它开着的时候世界会被解冻。
func any_window_open() -> bool:
	if dev_console != null and dev_console.visible:
		return true
	if player_panel != null and player_panel.visible:
		return true
	return false

func set_world_frozen(frozen: bool) -> void:
	if not frozen:
		# 战斗还开着 -> 不能解冻（踩过：控制台里 fight 开战、再关控制台，
		# _on_console_closed 就把战斗需要的冻结解了，玩家在弹幕里自由走动）。
		if battle_layer != null and battle_layer.is_active():
			return
		# 窗口还开着 -> 也不能解冻。这是上一条的**反方向**：
		# 控制台里 win 结束战斗，战斗收尾来解冻，而控制台还开着 ——
		# 于是玩家能一边看控制台一边在地图里跑。
		if any_window_open():
			return
	for n in world_layers:
		if n == null:
			continue
		n.process_mode = Node.PROCESS_MODE_DISABLED if frozen else Node.PROCESS_MODE_INHERIT

# ---------------------------------------------------------------- 调试控制台

## ~ 打开。探索和战斗里都能开；战斗会被「工具暂停」停住但状态不变。
func show_console() -> void:
	if dev_console == null or dev_console.visible:
		return
	set_world_frozen(true)
	if battle_layer != null and battle_layer.is_active():
		battle_layer.set_tool_pause(true)
	if not GameState.has_mode(GameState.Mode.MENU):
		GameState.push_mode(GameState.Mode.MENU)
	dev_console.open()

func _on_console_closed() -> void:
	_mark_window_closed()
	# 无论战斗当前是否仍处于 active（例如在控制台里执行了 win/flee/goto 结束战斗），
	# 都必须解除工具暂停，防止 BattleLayer/Menu 的 process 被永久留在 false 导致下一场战斗异常冻结！
	if battle_layer != null:
		battle_layer.set_tool_pause(false)
	set_world_frozen(false)
	if GameState.has_mode(GameState.Mode.MENU):
		GameState.pop_mode_of(GameState.Mode.MENU)

# ---------------------------------------------------------------- 玩家面板

## 世界里按 Q 打开。冻结世界并压入 MENU —— 和存档窗口同一套模态做法。
func show_player_panel() -> void:
	if player_panel == null or player_panel.visible:
		return
	set_world_frozen(true)
	if not GameState.has_mode(GameState.Mode.MENU):
		GameState.push_mode(GameState.Mode.MENU)
	player_panel.open()

func _on_panel_closed() -> void:
	_mark_window_closed()
	set_world_frozen(false)
	if GameState.has_mode(GameState.Mode.MENU):
		GameState.pop_mode_of(GameState.Mode.MENU)

# ---------------------------------------------------------------- 界面切换

func set_game_visible(v: bool) -> void:
	var host := get_parent()
	if host == null:
		return
	for n in GAME_LAYERS:
		var node := host.get_node_or_null(n)
		if node is CanvasItem:
			(node as CanvasItem).visible = v

func _enter_menu_mode() -> void:
	if not GameState.has_mode(GameState.Mode.MENU):
		GameState.push_mode(GameState.Mode.MENU)

func show_main_menu() -> void:
	phase = Phase.MENU
	set_game_visible(false)
	set_world_frozen(true)
	if save_select != null:
		save_select.visible = false
	if settings_window != null:
		settings_window.visible = false
	if main_menu != null:
		main_menu.open()
	_enter_menu_mode()
	var am := get_node_or_null("/root/AudioManager")
	if am != null:
		am.call("play_bgm", "title", 0.6)

func show_settings() -> void:
	phase = Phase.MENU
	set_game_visible(false)
	if main_menu != null:
		main_menu.visible = false
	if settings_window != null:
		settings_window.open()
	_enter_menu_mode()

func show_save_select() -> void:
	phase = Phase.SAVE_SELECT
	set_game_visible(false)
	if main_menu != null:
		main_menu.visible = false
	if save_select != null:
		save_select.refresh()
	_enter_menu_mode()

# ---------------------------------------------------------------- 菜单动作

func _on_new_game() -> void:
	Progress.reset_run()
	# 开局自带 1 个级数碎片，保证到达中层商店「圆辅导」之前有基础续航容错
	Progress.inventory.add("frag_series", 1)
	if naming_screen != null:
		phase = Phase.NAMING
		if main_menu != null:
			main_menu.visible = false
		set_game_visible(false)
		naming_screen.open()
	else:
		_play_intro()

func _on_name_confirmed(chosen_name: String) -> void:
	Progress.player_name = chosen_name
	_play_intro()

func _on_death_continue() -> void:
	var slot := newest_slot()
	if slot >= 0 and Progress.load_game(slot):
		start_game()
	else:
		show_save_select()

func _on_continue() -> void:
	var slot := newest_slot()
	if slot < 0 or not Progress.load_game(slot):
		show_main_menu()
		return
	start_game()

func _on_slot_chosen(slot: int) -> void:
	if not Progress.load_game(slot):
		return
	start_game()

func _on_quit() -> void:
	get_tree().quit()

## 最新（时间戳最大）的存档槽；没有则 -1。
func newest_slot() -> int:
	var best := -1
	var best_time := ""
	for i in range(Progress.SLOT_COUNT):
		var s := Progress.slot_summary(i)
		if not bool(s["exists"]):
			continue
		var t := String(s["saved_at"])
		if best < 0 or t > best_time:
			best = i
			best_time = t
	return best

# ---------------------------------------------------------------- 演出

func _play_intro() -> void:
	phase = Phase.INTRO
	if main_menu != null:
		main_menu.visible = false
	if save_select != null:
		save_select.visible = false
	set_game_visible(false)
	var am := get_node_or_null("/root/AudioManager")
	if am != null:
		am.call("play_bgm", "intro", 0.8)
	if cutscene == null:
		start_game()
		return
	cutscene.play_lv0_intro(Progress.player_name)

func play_death() -> void:
	phase = Phase.DEATH
	var am := get_node_or_null("/root/AudioManager")
	if am != null:
		am.call("stop_bgm", 0.25)
		am.call("play_sfx", "death_shatter", -2.0)
	if cutscene == null:
		show_save_select()
		return
	cutscene.play_death_screen(Progress.player_name, Progress.death_count, Progress.last_death_enemy_id)

func _on_cutscene_finished() -> void:
	match phase:
		Phase.INTRO:
			start_game()
		Phase.DEATH:
			show_save_select()
		_:
			pass

# ---------------------------------------------------------------- 进游戏

func start_game() -> void:
	phase = Phase.PLAYING
	if main_menu != null:
		main_menu.visible = false
	if save_select != null:
		save_select.visible = false
	set_game_visible(true)
	set_world_frozen(false)
	if GameState.has_mode(GameState.Mode.MENU):
		GameState.pop_mode_of(GameState.Mode.MENU)
	if game_root != null and game_root.has_method("start_game"):
		game_root.call("start_game")
	if Progress.count("key_hint_shown") <= 0:
		Progress.bump("key_hint_shown")
		var bar := get_tree().get_first_node_in_group("world_cmd_bar")
		if bar != null and bar.has_method("show_toast"):
			bar.call("show_toast", "WASD/方向键 移动跳跃 · E 交互/存档 · Q 状态与键位表 · Esc 菜单", Color("#5ef2e6"), 5.5)

# ---------------------------------------------------------------- 战斗结果

func _on_battle_finished(reason: int) -> void:
	if reason != BattleSession.Reason.PLAYER_DEFEATED:
		return
	var enemy_id := ""
	if battle_layer != null and battle_layer.session != null:
		var bdef: NPCDefinition = battle_layer.session.definition()
		if bdef != null:
			enemy_id = bdef.id
	Progress.record_death(enemy_id)
	set_game_visible(false)
	play_death()
