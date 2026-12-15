class_name FloatingJoystick
extends Control
## 浮動虛擬搖桿：手指落在哪裡搖桿就出現在哪裡（左下區域），半透明不擋畫面。
## 放開立刻歸零（配合玩家摩擦力，停步不漂移）。

var value := Vector2.ZERO
var active := false
## v24：閒置時顯示淡淡的搖桿提示（左下藥水格上方），新玩家不用猜拖哪裡；主程式注入中文字型
var hint_font: Font
## 主程式注入：回傳 true 表示該位置是 HUD 按鈕，搖桿不啟動（避免點藥水/閃避時同時觸發移動）
var exclusion_check: Callable
var _touch_index := -1
var _base_pos := Vector2.ZERO
var _knob_pos := Vector2.ZERO
const RADIUS := 52.0
const DEADZONE := 0.16


func _ready() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	set_anchors_preset(Control.PRESET_FULL_RECT)
	get_tree().root.size_changed.connect(queue_redraw)


## 閒置提示的固定位置：左下藥水格（底部 84px）上方
func hint_home() -> Vector2:
	var vp := get_viewport_rect().size
	return Vector2(80.0, vp.y - 152.0)


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		var t := event as InputEventScreenTouch
		if t.pressed and _touch_index == -1 and _in_zone(t.position) and not _excluded(t.position):
			_touch_index = t.index
			active = true
			_base_pos = t.position
			_knob_pos = t.position
			queue_redraw()
		elif not t.pressed and t.index == _touch_index:
			_release()
	elif event is InputEventScreenDrag:
		var d := event as InputEventScreenDrag
		if d.index == _touch_index:
			var offset := d.position - _base_pos
			if offset.length() > RADIUS:
				offset = offset.normalized() * RADIUS
			_knob_pos = _base_pos + offset
			var v := offset / RADIUS
			value = v if v.length() > DEADZONE else Vector2.ZERO
			queue_redraw()


func _excluded(pos: Vector2) -> bool:
	return exclusion_check.is_valid() and bool(exclusion_check.call(pos))


func _in_zone(pos: Vector2) -> bool:
	var vp := get_viewport_rect().size
	return pos.x < minf(vp.x * 0.45, 320.0) and pos.y > vp.y * 0.45


func _release() -> void:
	_touch_index = -1
	active = false
	value = Vector2.ZERO
	queue_redraw()


func _draw() -> void:
	if not active:
		# v24 閒置提示：淡淡的底座＋搖桿頭＋方向刻度＋「移動」字樣，拖曳開始後改顯示浮動搖桿
		var home := hint_home()
		draw_circle(home, 42.0, Color(0.08, 0.10, 0.16, 0.16))
		draw_arc(home, 42.0, 0, TAU, 32, Color(0.9, 0.8, 0.5, 0.28), 2.0)
		for dir in [Vector2.UP, Vector2.DOWN, Vector2.LEFT, Vector2.RIGHT]:
			draw_line(home + dir * 30.0, home + dir * 38.0, Color(0.9, 0.8, 0.5, 0.35), 2.0)
		draw_circle(home, 18.0, Color(0.85, 0.75, 0.45, 0.28))
		draw_arc(home, 18.0, 0, TAU, 24, Color(1, 0.95, 0.8, 0.35), 2.0)
		if hint_font:
			draw_string(hint_font, home + Vector2(-20, 62), "移動", HORIZONTAL_ALIGNMENT_CENTER, 40.0, 13, Color(1.0, 0.95, 0.85, 0.55))
		return
	draw_circle(_base_pos, RADIUS, Color(0.08, 0.10, 0.16, 0.35))
	draw_arc(_base_pos, RADIUS, 0, TAU, 32, Color(0.9, 0.8, 0.5, 0.5), 2.0)
	draw_circle(_knob_pos, 24.0, Color(0.85, 0.75, 0.45, 0.55))
	draw_arc(_knob_pos, 24.0, 0, TAU, 24, Color(1, 0.95, 0.8, 0.7), 2.0)
