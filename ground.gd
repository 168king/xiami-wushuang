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
			_tex_modulate = Color.WHITE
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
		# 中央廣場平台（天下無雙風：高台石板＋金像基座圈）
		var plat := Rect2(center - Vector2(330, 250), Vector2(660, 500))
		draw_rect(plat.grow(14.0), Color(0.45, 0.38, 0.28, 0.55))
		draw_rect(plat, Color(1.0, 0.98, 0.92, 0.20))
		draw_rect(plat, Color(0.62, 0.52, 0.36, 0.80), false, 4.0)
		draw_rect(plat.grow(-16.0), Color(0.62, 0.52, 0.36, 0.45), false, 2.0)
		# 廣場中央紋章圈
		var base_c := center + Vector2(0, -60)
		var circ: PackedVector2Array = []
		for i in 32:
			var ang := TAU * float(i) / 32.0
			circ.append(base_c + Vector2(cos(ang) * 110.0, sin(ang) * 66.0))
		draw_colored_polygon(circ, Color(0.50, 0.42, 0.30, 0.20))
		var circ_line: PackedVector2Array = circ.duplicate()
		circ_line.append(circ[0])
		draw_polyline(circ_line, Color(0.72, 0.60, 0.38, 0.50), 3.0)
		# 南側蓮池（石岸＋碧水＋蓮葉）
		var pond_y := world_size.y - 110.0
		draw_rect(Rect2(0, pond_y - 14.0, world_size.x, 14.0), Color(0.52, 0.47, 0.38, 0.95))
		draw_rect(Rect2(0, pond_y, world_size.x, 110.0), Color(0.16, 0.52, 0.48, 1.0))
		draw_rect(Rect2(0, pond_y, world_size.x, 26.0), Color(0.24, 0.62, 0.56, 0.80))
		var prng := RandomNumberGenerator.new()
		prng.seed = 42
		for i in 26:
			var lp := Vector2(prng.randf_range(30, world_size.x - 30), pond_y + prng.randf_range(14, 92))
			draw_circle(lp, prng.randf_range(5.0, 10.0), Color(0.24, 0.55, 0.30, 0.90))
			if i % 5 == 0:
				draw_circle(lp + Vector2(4, -3), 3.0, Color(0.95, 0.75, 0.80, 0.95))
	else:
		for i in range(_path_points.size() - 1):
			draw_line(_path_points[i], _path_points[i + 1], Color(0.42, 0.36, 0.26, 0.30), 46.0)
			draw_line(_path_points[i], _path_points[i + 1], Color(0.48, 0.41, 0.30, 0.24), 30.0)
	for sp in _speckles:
		draw_circle(sp[0], sp[2], sp[1])
	draw_rect(Rect2(Vector2.ZERO, world_size), Color(0.85, 0.70, 0.35, 0.35), false, 3.0)
