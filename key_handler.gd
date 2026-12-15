extends Node
## 鍵盤快捷鍵（桌面 Web）：1-6 技能格、Q/R 藥水、Esc 關面板。暫停時也能收到 Esc。

var game: Node


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS


func _unhandled_key_input(event: InputEvent) -> void:
	if game == null or not event.pressed or event.echo:
		return
	var k := (event as InputEventKey).physical_keycode
	if k == KEY_ESCAPE:
		var pb: Node = game.get("panel_box")
		if pb and bool(pb.get("visible")):
			game.call("_close_panel")
		return
	if get_tree().paused:
		return
	match k:
		KEY_1, KEY_2, KEY_3, KEY_4, KEY_5, KEY_6:
			game.call("_cast_slot", int(k) - int(KEY_1))
		KEY_Q:
			game.call("_use_potion_slot", "potion_s")
		KEY_R:
			game.call("_use_potion_slot", "potion_l")
		KEY_TAB:
			game.call("_cycle_lock")
		KEY_G:
			game.call("_activate_ghost_mode")
		KEY_V:
			game._cast_summon_skill()
		KEY_Z:
			game.call("_set_auto", not bool(game.get("auto_on")))
