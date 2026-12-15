class_name SpiritCompanion
extends Node2D
## 靈物（隨行妖寵）：跟隨玩家、飛撿掉落物、自動施放輔助技。邏輯由 main 驅動數值。

var game: Node = null
var pet_id := ""
var follow_offset := Vector2(-46, -24)
var skill_cd := 0.0
var _bob := 0.0
var _spr: Sprite2D
var _label: Label


func setup(p_game: Node, p_pet_id: String) -> void:
	game = p_game
	pet_id = p_pet_id
	var shadow := Polygon2D.new()
	shadow.polygon = PackedVector2Array([Vector2(-12, 0), Vector2(-7, -3), Vector2(7, -3), Vector2(12, 0), Vector2(7, 3), Vector2(-7, 3)])
	shadow.color = Color(0, 0, 0, 0.28)
	shadow.z_index = -1
	add_child(shadow)
	_spr = Sprite2D.new()
	_spr.texture = Sprites.enemy_texture(String(GameData.PETS[pet_id]["tex"]))
	_spr.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	var esc := float(GameData.ENEMIES.get(String(GameData.PETS[pet_id]["tex"]), {}).get("scale", 1.0)) * 0.20
	_spr.scale = Vector2(esc, esc)
	_spr.offset = Vector2(0, -148)
	_spr.modulate = Color(1.15, 1.15, 1.25, 0.95)
	add_child(_spr)
	_label = Label.new()
	_label.add_theme_font_override("font", preload("res://assets/fonts/LXGWWenKaiTC-Regular.ttf"))
	_label.text = String(GameData.PETS[pet_id]["name"])
	_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_label.position = Vector2(-40, -96)
	_label.size = Vector2(80, 20)
	_label.add_theme_font_size_override("font_size", 13)
	_label.add_theme_color_override("font_color", Color(0.95, 0.85, 0.55))
	_label.add_theme_color_override("font_outline_color", Color(0.05, 0.04, 0.02))
	_label.add_theme_constant_override("outline_size", 4)
	add_child(_label)


func _process(delta: float) -> void:
	if game == null or pet_id == "":
		return
	_bob += delta * 3.0
	if _spr:
		_spr.position.y = sin(_bob) * 2.5
	skill_cd = maxf(0.0, skill_cd - delta)
	var player: Node2D = game.player
	# 飛撿：找磁吸半徑內最近的掉落物
	var magnet_r: float = 110.0 + float(game.stats.get("magnet_bonus", 0.0))
	var best: Pickup = null
	var best_d := magnet_r
	for pk in game.pickups:
		if not pk.active:
			continue
		var d := global_position.distance_to(pk.global_position)
		if d < best_d:
			best_d = d
			best = pk
	if best != null:
		global_position = global_position.move_toward(best.global_position, 420.0 * delta)
		if global_position.distance_to(best.global_position) < 24.0:
			game._collect_pickup(best)
	else:
		var target_pos := player.global_position + follow_offset
		global_position = global_position.lerp(target_pos, minf(1.0, delta * 6.5))
	# 主動輔助技
	if skill_cd <= 0.0 and String(GameData.MAPS[game.current_map]["kind"]) == "field":
		if game._pet_try_skill(pet_id):
			var tier := int(game.profile.get("pets", {}).get("owned", {}).get(pet_id, {}).get("tier", 1))
			skill_cd = float(GameData.PETS[pet_id]["skill_cd"]) * (0.75 if tier >= 3 else 1.0)
