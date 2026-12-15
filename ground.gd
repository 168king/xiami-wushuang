class_name Ground
extends Node2D
## 地面繪製：生成圖地面紋理（主城石磚/草地/森林/古墓洞窟）+ 小徑與邊界。

var map_kind := "stone"
var world_size := Vector2(1800, 1800)
var _tex: Texture2D
var _tex_modulate := Color.WHITE
var _tile := false
var _speckles: Array = []
var _path_points: Array[Vector2] = []


func setup(p_kind: String, p_size: Vector2, seed_value: int) -> void:
	map_kind = p_kind
	world_size = p_size
	texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
	match map_kind:
		"stone":
			_tex = load("res://assets/art/ground_city.jpg")
			_tile = true
			_tex_modulate = Color(0.78, 0.80, 0.85)
		"grass":
			_tex = load("res://assets/art/ground-v3.jpg")
			_tile = false
			_tex_modulate = Color.WHITE
		"forest":
			_tex = load("res://assets/art/ground-v3.jpg")
			_tile = false
			_tex_modulate = Color(0.52, 0.68, 0.52)
		"dark":
			_tex = load("res://assets/art/ground_cave.jpg")
			_tile = true
			_tex_modulate = Color(0.85, 0.85, 0.95)
		_:
			_tex = load("res://assets/art/ground_city.jpg")
			_tile = true
			_tex_modulate = Color.WHITE
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value * 7 + 13
	_speckles.clear()
	for i in 260:
		var p := Vector2(rng.randf() * world_size.x, rng.randf() * world_size.y)
		var c: Color
		match map_kind:
			"grass":
				c = Color(0.20, 0.34, 0.16, 0.35)
			"forest":
				c = Color(0.13, 0.24, 0.12, 0.35)
			"dark":
				c = Color(0.30, 0.29, 0.36, 0.30)
			_:
				c = Color(0.55, 0.48, 0.36, 0.18)
		_speckles.append([p, c, rng.randf_range(2.0, 5.0)])
	_path_points = [
		Vector2(world_size.x * 0.5, world_size.y - 40),
		Vector2(world_size.x * 0.5, world_size.y * 0.62),
		Vector2(world_size.x * 0.42, world_size.y * 0.45),
		Vector2(world_size.x * 0.5, world_size.y * 0.30),
		Vector2(world_size.x * 0.5, world_size.y * 0.16),
	]
	queue_redraw()


func _draw_balustrade(x0: float, x1: float, y: float) -> void:
	draw_line(Vector2(x0, y), Vector2(x1, y), Color(0.60, 0.60, 0.54, 0.95), 5.0)
	draw_line(Vector2(x0, y + 14.0), Vector2(x1, y + 14.0), Color(0.50, 0.50, 0.44, 0.80), 3.0)
	var px := x0 + 10.0
	while px < x1 - 6.0:
		draw_rect(Rect2(px - 3.0, y - 6.0, 6.0, 26.0), Color(0.58, 0.58, 0.52, 0.95))
		draw_circle(Vector2(px, y - 8.0), 4.0, Color(0.66, 0.66, 0.58, 0.95))
		px += 46.0


func _draw() -> void:
	if _tex != null:
		if _tile:
			draw_texture_rect_region(_tex, Rect2(Vector2.ZERO, world_size), Rect2(Vector2.ZERO, world_size * 2.2), _tex_modulate)
		else:
			draw_texture_rect(_tex, Rect2(Vector2.ZERO, world_size), false, _tex_modulate)
	else:
		draw_rect(Rect2(Vector2.ZERO, world_size), Color(0.23, 0.26, 0.32))
	if map_kind == "stone":
		var center := world_size * 0.5
		var W := world_size.x
		# 大殿高台（上層平台）
		draw_rect(Rect2(0, 280, W, 180), Color(1.0, 0.99, 0.94, 0.16))
		draw_rect(Rect2(0, 280, W, 180), Color(0.55, 0.50, 0.40, 0.55), false, 3.0)
		# 高台石牆帶
		draw_rect(Rect2(0, 460, W, 100), Color(0.40, 0.42, 0.36, 0.62))
		for wy in range(472, 556, 16):
			draw_line(Vector2(0, wy), Vector2(W, wy), Color(0.30, 0.32, 0.27, 0.60), 2.0)
		for wx in range(30, int(W), 62):
			draw_line(Vector2(wx, 460), Vector2(wx, 560), Color(0.30, 0.32, 0.27, 0.35), 2.0)
		# 三道石階（中央＋左右）
		for sx in [center.x - 80.0, 180.0, W - 340.0]:
			draw_rect(Rect2(sx, 460, 160, 100), Color(0.62, 0.62, 0.55, 0.95))
			for sy in range(472, 556, 14):
				draw_line(Vector2(sx, sy), Vector2(sx + 160, sy), Color(0.40, 0.41, 0.36, 0.80), 2.0)
			draw_rect(Rect2(sx, 460, 160, 100), Color(0.45, 0.46, 0.40, 0.90), false, 3.0)
		# 石欄杆（高台前緣＋廣場南緣，中央留入口）
		_draw_balustrade(0.0, W, 452.0)
		_draw_balustrade(0.0, center.x - 110.0, 1252.0)
		_draw_balustrade(center.x + 110.0, W, 1252.0)
		# 太極廣場紋章（中央）
		var tc := Vector2(center.x, 880.0)
		var rx := 150.0
		var ry := 92.0
		var ring: PackedVector2Array = []
		for i in 40:
			var ang := TAU * float(i) / 40.0
			ring.append(tc + Vector2(cos(ang) * rx, sin(ang) * ry))
		draw_colored_polygon(ring, Color(0.92, 0.93, 0.88, 0.95))
		var black_col := Color(0.10, 0.11, 0.12, 0.97)
		var white_col := Color(0.92, 0.93, 0.88, 0.95)
		var top_fan: PackedVector2Array = [tc]
		for i in 21:
			var ang2 := PI * float(i) / 20.0
			top_fan.append(tc + Vector2(-cos(ang2) * rx, -sin(ang2) * ry))
		draw_colored_polygon(top_fan, black_col)
		var rc := tc + Vector2(rx * 0.5, 0)
		var right_fan: PackedVector2Array = [rc]
		for i in 21:
			var ang3 := PI * float(i) / 20.0
			right_fan.append(rc + Vector2(cos(ang3) * rx * 0.5, sin(ang3) * ry * 0.5))
		draw_colored_polygon(right_fan, black_col)
		var lc := tc + Vector2(-rx * 0.5, 0)
		var left_fan: PackedVector2Array = [lc]
		for i in 21:
			var ang4 := PI * float(i) / 20.0
			left_fan.append(lc + Vector2(-cos(ang4) * rx * 0.5, -sin(ang4) * ry * 0.5))
		draw_colored_polygon(left_fan, white_col)
		draw_circle(tc + Vector2(rx * 0.5, 0), 13.0, Color(0.92, 0.93, 0.88, 1.0))
		draw_circle(tc + Vector2(-rx * 0.5, 0), 13.0, Color(0.10, 0.11, 0.12, 1.0))
		var ring_line: PackedVector2Array = ring.duplicate()
		ring_line.append(ring[0])
		draw_polyline(ring_line, Color(0.55, 0.52, 0.42, 0.90), 4.0)
	else:
		for i in range(_path_points.size() - 1):
			draw_line(_path_points[i], _path_points[i + 1], Color(0.42, 0.36, 0.26, 0.30), 46.0)
			draw_line(_path_points[i], _path_points[i + 1], Color(0.48, 0.41, 0.30, 0.24), 30.0)
	for sp in _speckles:
		draw_circle(sp[0], sp[2], sp[1])
	draw_rect(Rect2(Vector2.ZERO, world_size), Color(0.85, 0.70, 0.35, 0.35), false, 3.0)
