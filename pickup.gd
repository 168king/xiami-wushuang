class_name Pickup
extends Node2D
## 掉落物：金幣/藥水/招式書/血珀/裝備/材料。靠近玩家自動吸附拾取。

var kind := "gold" # gold / heal / item / book / xuepo / equip
var item_id := ""
var amount := 0
var move_id := ""
var equip_data: Dictionary = {}
var active := false
var _bob := 0.0
var _sprite: Sprite2D
var _label: Label
var _magnet := false


func _ready() -> void:
	_sprite = Sprite2D.new()
	_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_sprite.scale = Vector2(2.2, 2.2)
	_sprite.z_index = 20
	add_child(_sprite)
	_label = Label.new()
	_label.add_theme_font_override("font", preload("res://assets/fonts/LXGWWenKaiTC-Regular.ttf"))
	_label.position = Vector2(-30, -34)
	_label.size = Vector2(60, 16)
	_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_label.add_theme_font_size_override("font_size", 12)
	_label.add_theme_color_override("font_outline_color", Color(0.05, 0.04, 0.02))
	_label.add_theme_constant_override("outline_size", 4)
	add_child(_label)
	visible = false


func setup_gold(pos: Vector2, p_amount: int) -> void:
	_setup(pos, "gold")
	amount = p_amount
	_sprite.texture = Sprites.icon_texture(0)
	_fit_sprite(20.0)
	_label.text = ""
	_label.visible = false


func setup_heal(pos: Vector2) -> void:
	_setup(pos, "heal")
	_sprite.texture = Sprites.item_icon("potion")
	_fit_sprite(30.0)
	_label.text = "回血丹"
	_label.visible = true


func setup_item(pos: Vector2, p_item_id: String) -> void:
	_setup(pos, "item")
	item_id = p_item_id
	_sprite.texture = Sprites.item_icon("material")
	_fit_sprite(26.0)
	_label.text = String(GameData.ITEMS[p_item_id]["name"])
	_label.visible = true


func setup_book(pos: Vector2, p_move_id: String, move_name: String) -> void:
	_setup(pos, "book")
	move_id = p_move_id
	_sprite.texture = Sprites.item_icon("book")
	_fit_sprite(28.0)
	_label.text = move_name + "書"
	_label.add_theme_color_override("font_color", Color(1.0, 0.85, 0.40))
	_label.visible = true


func setup_xuepo(pos: Vector2, p_item_id: String) -> void:
	_setup(pos, "xuepo")
	item_id = p_item_id
	_sprite.texture = Sprites.item_icon("gem")
	_fit_sprite(28.0)
	_label.text = String(GameData.xuepo_by_id(p_item_id)["name"])
	_label.add_theme_color_override("font_color", Color(1.0, 0.55, 0.50))
	_label.visible = true


func setup_card(pos: Vector2, p_enemy_id: String) -> void:
	_setup(pos, "card")
	item_id = p_enemy_id
	_sprite.texture = Sprites.item_icon("gem")
	_sprite.modulate = Color(0.85, 0.5, 1.0)
	_fit_sprite(28.0)
	_label.text = String(GameData.ENEMIES[p_enemy_id]["name"]) + "牌"
	_label.add_theme_color_override("font_color", Color(0.85, 0.55, 1.0))
	_label.visible = true


func setup_equip(pos: Vector2, p_equip: Dictionary) -> void:
	_setup(pos, "equip")
	equip_data = p_equip
	_sprite.texture = Sprites.item_icon(String(p_equip["slot"]))
	_fit_sprite(30.0)
	var tier: Dictionary = GameData.EQUIP_TIERS[int(p_equip["tier"]) - 1]
	if bool(p_equip.get("sealed", false)):
		_label.text = "【封】" + String(p_equip["name"])
		_label.add_theme_color_override("font_color", Color(1.0, 0.82, 0.35))
	else:
		_label.text = String(p_equip["name"])
		_label.add_theme_color_override("font_color", tier["rarity_color"])
	_label.visible = true


func _setup(pos: Vector2, p_kind: String) -> void:
	global_position = pos
	reset_physics_interpolation()
	kind = p_kind
	active = true
	visible = true
	_magnet = false
	_bob = randf() * TAU
	_label.add_theme_color_override("font_color", Color(1, 0.95, 0.85))


## 依貼圖高度正規化顯示大小（生成圖 icon 較大）
func _fit_sprite(target_h: float = 28.0) -> void:
	if _sprite.texture:
		var h := float(_sprite.texture.get_height())
		if h > 0.0:
			var sc := target_h / h
			_sprite.scale = Vector2(sc, sc)


func _process(delta: float) -> void:
	if not active:
		return
	_bob += delta * 3.0
	_sprite.position.y = sin(_bob) * 3.0


## 回傳 true 表示已被拾取（由 main 處理入帳後呼叫 deactivate）
func update_magnet(player_pos: Vector2, delta: float, allow := true, magnet_radius := 110.0) -> bool:
	if not active:
		return false
	var d := player_pos - global_position
	var dist := d.length()
	if dist < 26.0:
		return true
	if dist < magnet_radius and allow:
		_magnet = true
	if not allow:
		_magnet = false
	if _magnet:
		global_position += d.normalized() * 340.0 * delta
	return false


func deactivate() -> void:
	active = false
	visible = false
