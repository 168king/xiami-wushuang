class_name Enemy
extends CharacterBody2D
## 敵人 AI：追擊（接近時減速停穩、不繞圈漂移）、分離轉向避免重疊、
## 近戰前搖預警、遠程射擊、Boss 鐮刀扇形與地刺排預警、30% 狂暴。

signal died(enemy: Enemy)
signal strike(enemy: Enemy)
signal shoot(enemy: Enemy, dir: Vector2)

const ACCEL := 1500.0
const FRICTION := 2200.0
const KNOCK_FRICTION := 1700.0

var enemy_id := "huohu"
var data: Dictionary = {}
var hp := 100
var max_hp := 100
var level := 1
var is_boss := false
var is_elite := false
var dead := false
var slow_factor := 1.0
var slow_timer := 0.0
var atk_down_t := 0.0
var atk_down_factor := 1.0

var _move_vel := Vector2.ZERO
var _knock := Vector2.ZERO
var _state := "chase" # chase / windup / recover / boss_windup
var _state_timer := 0.0
var _attack_cd := 0.0
var _think_timer := 0.0
var _desired := Vector2.ZERO
var _flash := 0.0
var _enraged := false
var _boss_pattern := 0
var _telegraph: Polygon2D
var _shadow: Polygon2D
var _seal_ring: Line2D
var _seal_label: Label
var _telegraph_dir := Vector2.RIGHT
var _attack_range := 90.0
var _strike_scale := Vector2.ONE
var _telegraph_kind := ""
var _walk_time := 0.0
var _base_scale := Vector2.ONE
var _hit_squash := 0.0
var _mat: ShaderMaterial
var _last_flash := -1.0
var _last_outline := -1.0
static var _shared_noise: NoiseTexture2D
var _outlined := false
var _outline_t := 0.0

var body: Sprite2D
var hp_bar_bg: ColorRect
var hp_bar: ColorRect
var name_label: Label
var game: Node = null
var target: Node2D = null


func _ready() -> void:
	collision_layer = 4
	collision_mask = 1
	var shape := CollisionShape2D.new()
	var circle := CircleShape2D.new()
	circle.radius = 13.0
	shape.shape = circle
	shape.position = Vector2(0, -6)
	add_child(shape)

	_shadow = Polygon2D.new()
	_shadow.polygon = PackedVector2Array([
		Vector2(-24, 0), Vector2(-14, -6), Vector2(14, -6), Vector2(24, 0), Vector2(14, 6), Vector2(-14, 6),
	])
	_shadow.color = Color(0, 0, 0, 0.38)
	_shadow.position = Vector2(0, 3)
	_shadow.z_index = -1
	add_child(_shadow)

	body = Sprite2D.new()
	body.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	body.offset = Vector2(0, -11)
	_mat = ShaderMaterial.new()
	_mat.shader = preload("res://assets/shaders/sprite_fx.gdshader")
	if _shared_noise == null:
		var noise := FastNoiseLite.new()
		noise.frequency = 0.08
		_shared_noise = NoiseTexture2D.new()
		_shared_noise.width = 128
		_shared_noise.height = 128
		_shared_noise.noise = noise
	_mat.set_shader_parameter("noise_tex", _shared_noise)
	body.material = _mat
	add_child(body)

	_telegraph = Polygon2D.new()
	_telegraph.visible = false
	_seal_ring = Line2D.new()
	_seal_ring.width = 3.0
	_seal_ring.default_color = Color(0.85, 0.45, 1.0, 0.95)
	var pts := PackedVector2Array()
	for i in 25:
		var ang := TAU * float(i) / 24.0
		pts.append(Vector2(cos(ang), sin(ang) * 0.45) * 52.0)
	_seal_ring.points = pts
	_seal_ring.visible = false
	_seal_ring.z_index = 5
	add_child(_seal_ring)
	_seal_label = Label.new()
	_seal_label.text = "封"
	_seal_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_seal_label.position = Vector2(-15, -118)
	_seal_label.size = Vector2(30, 24)
	_seal_label.add_theme_font_size_override("font_size", 20)
	_seal_label.add_theme_color_override("font_color", Color(0.90, 0.60, 1.0))
	_seal_label.add_theme_color_override("font_outline_color", Color(0.10, 0.02, 0.16))
	_seal_label.add_theme_constant_override("outline_size", 5)
	_seal_label.visible = false
	_seal_label.z_index = 6
	add_child(_seal_label)
	_telegraph.z_index = -2
	add_child(_telegraph)

	hp_bar_bg = ColorRect.new()
	hp_bar_bg.color = Color(0.08, 0.08, 0.10, 0.85)
	hp_bar_bg.size = Vector2(46, 6)
	hp_bar_bg.position = Vector2(-23, -78)
	add_child(hp_bar_bg)
	hp_bar = ColorRect.new()
	hp_bar.color = Color(0.92, 0.25, 0.22)
	hp_bar.size = Vector2(44, 4)
	hp_bar.position = Vector2(-22, -77)
	add_child(hp_bar)

	name_label = Label.new()
	name_label.add_theme_font_override("font", preload("res://assets/fonts/LXGWWenKaiTC-Regular.ttf"))
	name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	name_label.position = Vector2(-40, -98)
	name_label.size = Vector2(80, 18)
	name_label.add_theme_font_size_override("font_size", 13)
	name_label.add_theme_color_override("font_color", Color(1, 0.95, 0.85))
	name_label.add_theme_color_override("font_outline_color", Color(0.05, 0.04, 0.02))
	name_label.add_theme_constant_override("outline_size", 4)
	add_child(name_label)


func setup(p_enemy_id: String, p_level: int, hp_mult: float = 1.0, atk_mult: float = 1.0) -> void:
	enemy_id = p_enemy_id
	data = GameData.ENEMIES[enemy_id].duplicate()
	level = p_level
	is_boss = bool(data.get("boss", false))
	is_elite = bool(data.get("elite", false))
	max_hp = int(round(float(data["hp"]) * hp_mult))
	hp = max_hp
	data["atk"] = int(round(float(data["atk"]) * atk_mult))
	var sc := float(data.get("scale", 1.0)) * 0.34
	if enemy_id == "kuangzhu":
		body.texture = Sprites.kuangzhu_texture()
	else:
		body.texture = Sprites.enemy_texture(enemy_id)
	body.scale = Vector2(sc, sc)
	_base_scale = body.scale
	body.offset = Vector2(0, -148)
	var bar_y := -312.0 * sc - 12.0
	hp_bar_bg.position.y = bar_y
	hp_bar.position.y = bar_y + 1.0
	name_label.position.y = bar_y - 20.0
	name_label.text = "%s Lv.%d" % [String(data["name"]), level]
	if is_boss:
		name_label.add_theme_color_override("font_color", Color(1.0, 0.80, 0.35))
		hp_bar_bg.visible = false
		hp_bar.visible = false
	_update_hp_bar()
	_think_timer = randf() * 0.12


func _update_hp_bar() -> void:
	hp_bar.size.x = 44.0 * float(hp) / float(maxi(max_hp, 1))


func _physics_process(delta: float) -> void:
	_strike_scale = _strike_scale.move_toward(Vector2.ONE, delta * 6.0)
	if dead:
		return
	_flash = maxf(0.0, _flash - delta)
	_attack_cd = maxf(0.0, _attack_cd - delta)
	if slow_timer > 0.0:
		slow_timer -= delta
		if slow_timer <= 0.0:
			slow_factor = 1.0
	if atk_down_t > 0.0:
		atk_down_t -= delta
		if atk_down_t <= 0.0:
			atk_down_factor = 1.0
	body.modulate = Color(1.3, 0.85, 0.85) if _enraged else Color.WHITE
	if _mat:
		var fv := clampf(_flash / 0.10, 0.0, 1.0)
		if absf(fv - _last_flash) > 0.01:
			_last_flash = fv
			_mat.set_shader_parameter("flash", fv)
		var ov := 0.0
		if _outlined:
			_outline_t += delta
			ov = 6.0 + sin(_outline_t * 8.0) * 2.0
		if absf(ov - _last_outline) > 0.05:
			_last_outline = ov
			_mat.set_shader_parameter("outline_width", ov)

	if target == null or not is_instance_valid(target):
		_move_vel = _move_vel.move_toward(Vector2.ZERO, FRICTION * delta)
		_apply_velocity(delta)
		return

	_think_timer -= delta
	if _think_timer <= 0.0:
		_think_timer = 0.12
		_think()

	match _state:
		"chase":
			var target_vel := _desired
			var rate := ACCEL if target_vel != Vector2.ZERO else FRICTION
			_move_vel = _move_vel.move_toward(target_vel, rate * delta)
		"windup", "boss_windup":
			_move_vel = _move_vel.move_toward(Vector2.ZERO, FRICTION * delta)
			_state_timer -= delta
			_pulse_telegraph()
			if _state_timer <= 0.0:
				_execute_strike()
		"cast_windup":
			_move_vel = _move_vel.move_toward(Vector2.ZERO, FRICTION * delta)
			_state_timer -= delta
			if _state_timer <= 0.0:
				shoot.emit(self, _telegraph_dir)
				_state = "recover"
				_state_timer = 0.30
				_strike_scale = Vector2(1.10, 0.90)
		"recover":
			_move_vel = _move_vel.move_toward(Vector2.ZERO, FRICTION * delta)
			_state_timer -= delta
			if _state_timer <= 0.0:
				_state = "chase"
	_apply_velocity(delta)

	_hit_squash = maxf(0.0, _hit_squash - delta * 8.0)
	var hsx := 1.0 + 0.14 * _hit_squash
	var hsy := 1.0 - 0.17 * _hit_squash
	if _move_vel.length() > 20.0:
		_walk_time += delta * (5.0 + _move_vel.length() * 0.025)
		body.flip_h = _move_vel.x < 0.0
		if enemy_id == "tukuilei" or enemy_id == "shanjingwang":
			var h := absf(sin(_walk_time * 1.7))
			body.position.y = -h * 10.0
			body.rotation = sin(_walk_time * 1.7) * 0.05
			if _shadow:
				_shadow.scale = Vector2(1.0 - h * 0.30, 1.0 - h * 0.30)
				_shadow.color = Color(0, 0, 0, 0.38 - h * 0.16)
			body.scale = Vector2(_base_scale.x * hsx * (1.0 + 0.09 * (1.0 - h)), _base_scale.y * hsy * (1.0 - 0.11 * (1.0 - h))) * _strike_scale
		else:
			body.position.y = -absf(sin(_walk_time)) * 1.6
			body.rotation = sin(_walk_time) * 0.045
			if _shadow:
				_shadow.scale = Vector2.ONE
				_shadow.color = Color(0, 0, 0, 0.38)
			body.scale = Vector2(_base_scale.x * hsx, _base_scale.y * hsy) * _strike_scale
	else:
		body.position.y = 0.0
		body.rotation = 0.0
		body.scale = Vector2(_base_scale.x * hsx, _base_scale.y * hsy) * _strike_scale
	# 攻擊分鏡幀：前搖 atk1、出手 atk2（recover 前段），並面向攻擊方向
	if _state == "windup" or _state == "boss_windup" or _state == "cast_windup":
		body.texture = Sprites.enemy_anim_texture(enemy_id, "atk1")
		body.flip_h = _telegraph_dir.x < 0.0
		body.rotation = -0.06 * (1.0 if _telegraph_dir.x >= 0.0 else -1.0)
	elif _state == "recover" and _state_timer > (0.14 if bool(data.get("ranged", false)) else 0.38):
		body.texture = Sprites.enemy_anim_texture(enemy_id, "atk2")
		body.flip_h = _telegraph_dir.x < 0.0
	else:
		body.texture = Sprites.enemy_texture(enemy_id) if enemy_id != "kuangzhu" else Sprites.kuangzhu_texture()


func _apply_velocity(delta: float) -> void:
	_knock = _knock.move_toward(Vector2.ZERO, KNOCK_FRICTION * delta)
	velocity = _move_vel + _knock
	move_and_slide()


func _think() -> void:
	if _state != "chase" or target == null:
		return
	var to_target: Vector2 = target.global_position - global_position
	var dist := to_target.length()
	var dir := to_target.normalized()
	var speed := float(data["speed"]) * slow_factor * (1.25 if _enraged else 1.0)
	var attack_range := 52.0 * float(data.get("scale", 1.0)) + 26.0
	_attack_range = attack_range
	if bool(data.get("ranged", false)):
		attack_range = 300.0
	# 分離：避免與其他敵人重疊（防漂移堆疊）
	var sep := Vector2.ZERO
	if game:
		for other in game.enemies:
			if other == self or other.dead:
				continue
			var d: Vector2 = global_position - other.global_position
			var dl := d.length()
			if dl > 0.1 and dl < 44.0:
				sep += d.normalized() * (44.0 - dl) * 4.0
	if dist <= attack_range:
		# 進入射程：減速停穩（arrive），不繞圈
		if bool(data.get("ranged", false)) and dist < 170.0:
			_desired = -dir * speed * 0.7 + sep
		else:
			_desired = sep
		if _attack_cd <= 0.0:
			_start_attack(dir, dist)
	else:
		# 接近時依距離減速，避免衝過頭
		var arrive := clampf((dist - attack_range) / 90.0, 0.25, 1.0)
		_desired = dir * speed * arrive + sep


func _start_attack(dir: Vector2, dist: float) -> void:
	if is_boss:
		_boss_pattern = (_boss_pattern + 1) % 2
		_telegraph_kind = "fan" if _boss_pattern == 0 else "spikes"
		_telegraph_dir = dir
		_state = "boss_windup"
		_state_timer = 0.75 if not _enraged else 0.55
		_show_telegraph()
	elif bool(data.get("ranged", false)):
		_attack_cd = 1.6
		_telegraph_dir = dir
		_state = "cast_windup"
		_state_timer = 0.35
	else:
		_state = "windup"
		_state_timer = 0.45
		_telegraph_kind = "arc"
		_telegraph_dir = dir
		_show_telegraph()


func _show_telegraph() -> void:
	var pts := PackedVector2Array()
	if _telegraph_kind == "fan":
		pts.append(Vector2.ZERO)
		var steps := 12
		for i in range(steps + 1):
			var a := -0.85 + 1.7 * float(i) / float(steps)
			pts.append(Vector2(cos(a), sin(a)) * 210.0)
	elif _telegraph_kind == "spikes":
		pts = PackedVector2Array([
			Vector2(0, -26), Vector2(340, -26), Vector2(340, 26), Vector2(0, 26),
		])
	else: # arc
		pts.append(Vector2.ZERO)
		var steps := 8
		for i in range(steps + 1):
			var a := -0.8 + 1.6 * float(i) / float(steps)
			pts.append(Vector2(cos(a), sin(a)) * _attack_range)
	_telegraph.polygon = pts
	_telegraph.rotation = _telegraph_dir.angle()
	_telegraph.color = Color(1.0, 0.25, 0.20, 0.30)
	_telegraph.visible = true


func _pulse_telegraph() -> void:
	var a := 0.22 + 0.16 * (0.5 + 0.5 * sin(Time.get_ticks_msec() * 0.02))
	_telegraph.color.a = a


func _execute_strike() -> void:
	_telegraph.visible = false
	_state = "recover"
	_state_timer = 0.55
	_attack_cd = 1.15 if not is_boss else 1.5
	# 揮擊動畫（偏移量疊加，不與走路擠壓互搶）＋向前突進
	_strike_scale = Vector2(1.12, 0.88)
	_knock += _telegraph_dir * (140.0 if is_boss else 260.0)
	strike.emit(self)


## 命中判定（由 main 呼叫 strike 時檢查）：玩家是否在預警範圍內
func is_player_in_strike(p: Node2D) -> bool:
	var to_p: Vector2 = p.global_position - global_position
	var dist := to_p.length()
	if _telegraph_kind == "fan":
		if dist > 215.0:
			return false
		return absf(angle_difference(_telegraph_dir.angle(), to_p.angle())) < 0.9
	if _telegraph_kind == "spikes":
		var local := to_p.rotated(-_telegraph_dir.angle())
		return local.x > 0.0 and local.x < 345.0 and absf(local.y) < 34.0
	if dist > _attack_range + 10.0:
		return false
	return absf(angle_difference(_telegraph_dir.angle(), to_p.angle())) < 0.95


func set_sealable(on: bool) -> void:
	if _seal_ring:
		_seal_ring.visible = on and not dead
	if _seal_label:
		_seal_label.visible = on and not dead


func boss_telegraph_active() -> bool:
	return is_boss and _state == "boss_windup"


func interrupt() -> void:
	# 被暴擊打斷前搖：取消本次攻擊，短暫硬直
	if dead:
		return
	if _state == "windup" or _state == "boss_windup" or _state == "cast_windup":
		_state = "recover"
		_state_timer = 0.38
		_strike_scale = Vector2.ONE


func take_damage(amount: int, from_dir: Vector2, knock_power: float) -> void:
	if dead:
		return
	hp = maxi(0, hp - amount)
	_flash = 0.10
	_hit_squash = 1.0
	_knock = from_dir.normalized() * knock_power
	_update_hp_bar()
	if is_boss and not _enraged and hp <= int(max_hp * 0.3):
		_enraged = true
		if game:
			game.on_boss_enrage(self)
	if hp <= 0:
		dead = true
		_telegraph.visible = false
		hp_bar_bg.visible = false
		hp_bar.visible = false
		name_label.visible = false
		died.emit(self)
		var tw := create_tween()
		tw.set_parallel(true)
		if _mat:
			tw.tween_method(func(v: float) -> void: _mat.set_shader_parameter("dissolve", v), 0.0, 1.0, 0.4)
		else:
			tw.tween_property(body, "modulate:a", 0.0, 0.35)
		tw.tween_property(body, "scale", body.scale * 1.12, 0.4)
		tw.chain().tween_callback(queue_free)


func apply_slow(factor: float, duration: float) -> void:
	slow_factor = minf(slow_factor, factor)
	slow_timer = maxf(slow_timer, duration)


func apply_atk_down(factor: float, duration: float) -> void:
	atk_down_factor = minf(atk_down_factor, factor)
	atk_down_t = maxf(atk_down_t, duration)


func effective_atk() -> int:
	return int(round(float(data.get("atk", 0)) * atk_down_factor))


## 鎖定描邊開關（main 呼叫）
func set_outlined(on: bool) -> void:
	_outlined = on
	if not on and _mat:
		_mat.set_shader_parameter("outline_width", 0.0)
