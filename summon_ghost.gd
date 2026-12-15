class_name SummonGhost
extends Node2D
## 降靈鬼影：玩家身後半透明進場，施放協戰技後溶解退場（傘陣技停留較久並旋轉）

var game: Node = null
var ghost_id := ""
var lifetime := 1.2
var spin := false

var _t := 0.0
var _body: Sprite2D
var _mat: ShaderMaterial
var _dissolving := false


func setup(p_game: Node, p_ghost_id: String, p_lifetime: float = 1.2, p_spin: bool = false) -> void:
	game = p_game
	ghost_id = p_ghost_id
	lifetime = p_lifetime
	spin = p_spin
	var g: Dictionary = GameData.SUMMON_GHOSTS[ghost_id]
	var species := String(g["species"])
	_body = Sprite2D.new()
	_body.texture = Sprites.kuangzhu_texture() if species == "kuangzhu" else Sprites.enemy_texture(species)
	_body.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	var sc := minf(float(GameData.ENEMIES[species].get("scale", 1.0)) * 0.34, 0.36)
	_body.scale = Vector2(sc, sc)
	_body.offset = Vector2(0, -148)
	_body.modulate = Color(1.2, 0.9, 1.4, 0.85)
	_mat = ShaderMaterial.new()
	_mat.shader = preload("res://assets/shaders/sprite_fx.gdshader")
	_mat.set_shader_parameter("outline_color", Color(0.75, 0.35, 1.0))
	_mat.set_shader_parameter("outline_width", 5.0)
	_body.material = _mat
	add_child(_body)
	z_index = 5


func _process(delta: float) -> void:
	if game == null or not is_instance_valid(game.player):
		queue_free()
		return
	_t += delta
	var target: Vector2 = game.player.global_position + Vector2(-64, -6)
	global_position = global_position.lerp(target, clampf(delta * 10.0, 0.0, 1.0))
	if spin:
		_body.rotation += delta * 9.0
	if _t >= lifetime and not _dissolving:
		_dissolving = true
		var tw := create_tween()
		tw.tween_method(func(v: float) -> void: _mat.set_shader_parameter("dissolve", v), 0.0, 1.0, 0.35)
		tw.tween_callback(queue_free)
