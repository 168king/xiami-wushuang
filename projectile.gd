class_name Projectile
extends Node2D
## 投射物（池重用）：直線飛行、拖尾、命中由 main 距離判定。

var active := false
var dir := Vector2.RIGHT
var speed := 520.0
var life := 0.0
var pierce := false
var from_player := true
var payload: Dictionary = {}
var _hit_ids := {}  # 已命中敵人 instance_id -> true（穿透去重）
var _sprite: Polygon2D
var _trail: Line2D
var _trail_points: Array[Vector2] = []


func _ready() -> void:
	_trail = Line2D.new()
	_trail.width = 3.0
	_trail.z_index = 30
	add_child(_trail)
	_sprite = Polygon2D.new()
	_sprite.polygon = PackedVector2Array([
		Vector2(10, 0), Vector2(-6, -4), Vector2(-10, 0), Vector2(-6, 4),
	])
	_sprite.z_index = 35
	add_child(_sprite)
	visible = false


func launch(pos: Vector2, p_dir: Vector2, color: Color, p_payload: Dictionary, p_from_player: bool = true, p_speed: float = 520.0, p_pierce: bool = false) -> void:
	global_position = pos
	reset_physics_interpolation()
	dir = p_dir.normalized()
	payload = p_payload
	from_player = p_from_player
	speed = p_speed
	pierce = p_pierce
	life = 1.4
	active = true
	visible = true
	rotation = dir.angle()
	_sprite.color = color
	_trail.default_color = Color(color.r, color.g, color.b, 0.5)
	_trail_points.clear()
	_trail.clear_points()
	_hit_ids.clear()


func _physics_process(delta: float) -> void:
	if not active:
		return
	life -= delta
	if life <= 0.0:
		deactivate()
		return
	global_position += dir * speed * delta
	_trail_points.push_front(global_position)
	if _trail_points.size() > 6:
		_trail_points.pop_back()
	_trail.clear_points()
	for p in _trail_points:
		_trail.add_point(to_local(p))


func deactivate() -> void:
	active = false
	visible = false
	_trail.clear_points()
	_hit_ids.clear()


func has_hit(e: Node) -> bool:
	return _hit_ids.has(e.get_instance_id())


func mark_hit(e: Node) -> void:
	_hit_ids[e.get_instance_id()] = true
