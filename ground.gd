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
				c = Color(0.35, 0.38, 0.45, 0.30)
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
		for ring in 3:
			var r := 150.0 + ring * 70.0
			draw_colored_polygon(PackedVector2Array([
				center + Vector2(0, -r * 0.6), center + Vector2(r, 0),
				center + Vector2(0, r * 0.6), center + Vector2(-r, 0),
			]), Color(0.30, 0.33, 0.40, 0.28))
	else:
		for i in range(_path_points.size() - 1):
			draw_line(_path_points[i], _path_points[i + 1], Color(0.42, 0.36, 0.26, 0.30), 46.0)
			draw_line(_path_points[i], _path_points[i + 1], Color(0.48, 0.41, 0.30, 0.24), 30.0)
	for sp in _speckles:
		draw_circle(sp[0], sp[2], sp[1])
	draw_rect(Rect2(Vector2.ZERO, world_size), Color(0.85, 0.70, 0.35, 0.35), false, 3.0)
