class_name Player
extends CharacterBody2D
## 玩家：物理幀速度控制（加速度/摩擦力），放開搖桿立刻停住、不漂移。
## 移動與擊退分開計算；閃避是固定距離衝刺後硬停。

signal attack_hit(stage: int)
signal skill_hit(move: Dictionary, chain_bonus: float)
signal ult_hit
signal hurt

const ACCEL := 3200.0
const FRICTION := 3800.0
const KNOCK_FRICTION := 1800.0
const SPRITE_SCALE := 0.36

var class_id := "jianzong"
var speed := 270.0
var hp := 340
var max_hp := 340
var ult_gauge := 0.0
var facing := Vector2.RIGHT
var control_input := Vector2.ZERO # 由 main 每幀設定（搖桿/鍵盤/AUTO）
var dead := false

var _move_vel := Vector2.ZERO
var _knock := Vector2.ZERO
var _iframes := 0.0
var _guard_t := 0.0  # 霸體減傷剩餘秒數（戟門奧義）
var _attack_stage := 0
var _attack_timer := 0.0
var _attack_cd := 0.0
var _skill_cd := 0.0
var _move_cds := {}  # move_id -> 剩餘冷卻秒數（6 格直放用）
var cd_mult := 1.0  # 冷卻倍率（水魂/詞條，由 main 設定）
var ghost_mult := 1.0  # 鬼化時 1.25（冷卻流速與移速）
var _walk_time := 0.0
var _walk_dist := 0.0
var _last_step := -1
var _land_squash := 0.0
var _hurt_flash := 0.0
var _dash_move: Dictionary = {} # 突進招式進行中

var body: Sprite2D
var _attack_rot := 0.0
var _anim_kind := ""
var _anim_t := 0.0
var _anim_dur := 0.0


func play_anim(kind: String) -> void:
	_anim_kind = kind
	_anim_dur = 0.26 if kind == "cast" else 0.24
	_anim_t = _anim_dur
var shadow: Polygon2D
var _tex: Dictionary = {}
var game: Node = null # main，透過 group 取得


func _ready() -> void:
	collision_layer = 2
	collision_mask = 1
	var shape := CollisionShape2D.new()
	var circle := CircleShape2D.new()
	circle.radius = 13.0
	shape.shape = circle
	shape.position = Vector2(0, -6)
	add_child(shape)

	shadow = Polygon2D.new()
	shadow.polygon = PackedVector2Array([
		Vector2(-24, 0), Vector2(-14, -6), Vector2(14, -6), Vector2(24, 0), Vector2(14, 6), Vector2(-14, 6),
	])
	shadow.color = Color(0, 0, 0, 0.38)
	shadow.position = Vector2(0, 3)
	shadow.z_index = -1
	add_child(shadow)

	body = Sprite2D.new()
	body.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	body.scale = Vector2(SPRITE_SCALE, SPRITE_SCALE)
	body.offset = Vector2(0, -150)
	add_child(body)

	setup(class_id)


func setup(p_class_id: String) -> void:
	class_id = p_class_id
	_tex = Sprites.player_textures(class_id)
	body.texture = _tex["idle"]
	_update_body_side()


func _update_body_side() -> void:
	body.flip_h = facing.x < 0.0


func _physics_process(delta: float) -> void:
	if dead:
		velocity = Vector2.ZERO
		return
	_attack_cd = maxf(0.0, _attack_cd - delta)
	_skill_cd = maxf(0.0, _skill_cd - delta)
	for mid in _move_cds.keys():
		_move_cds[mid] = maxf(0.0, float(_move_cds[mid]) - delta * ghost_mult)
	_iframes = maxf(0.0, _iframes - delta)
	_guard_t = maxf(0.0, _guard_t - delta)
	_hurt_flash = maxf(0.0, _hurt_flash - delta)

	# 突進招式：固定速度衝向目標方向，結束硬停
	if not _dash_move.is_empty():
		_move_vel = _dash_move["dir"] * 560.0
		_dash_move["time"] = float(_dash_move["time"]) - delta
		if float(_dash_move["time"]) <= 0.0:
			_move_vel = Vector2.ZERO
			_dash_move.clear()
	else:
		var target := Vector2.ZERO
		if control_input.length() > 0.18:
			target = control_input.normalized() * speed * (1.15 if ghost_mult > 1.0 else 1.0) * minf(control_input.length(), 1.0)
			facing = control_input.normalized()
		# 有輸入用加速度、沒輸入用摩擦力：放開立刻停住
		var rate := ACCEL if target != Vector2.ZERO else FRICTION
		_move_vel = _move_vel.move_toward(target, rate * delta)

	_knock = _knock.move_toward(Vector2.ZERO, KNOCK_FRICTION * delta)
	velocity = _move_vel + _knock
	move_and_slide()

	# 走路動畫：距離驅動四步循環（跨步A→站→跨步B→站）+ 落地擠壓 + 騰空拉長 + 前傾 + 揚塵
	_land_squash = maxf(0.0, _land_squash - delta * 9.0)
	_attack_rot = move_toward(_attack_rot, 0.0, delta * 2.4)
	var back_set := facing.y < -0.45
	if _move_vel.length() > 30.0:
		_walk_dist += _move_vel.length() * delta
		var step := int(_walk_dist / 36.0)
		var phase := step % 4
		if back_set:
			body.texture = _tex["back_a"] if phase == 0 else (_tex["back_b"] if phase == 2 else _tex["back"])
		else:
			body.texture = _tex["walk_a"] if phase == 0 else (_tex["walk_b"] if phase == 2 else _tex["idle"])
		if step != _last_step:
			_last_step = step
			_land_squash = 1.0
			if game and game.has_method("fx_dust"):
				game.fx_dust(global_position + Vector2(0, 3))
		var frac := fmod(_walk_dist, 36.0) / 36.0
		var air := sin(frac * PI)
		body.position.y = -air * 2.4
		var sy := 1.0 + 0.035 * air - 0.075 * _land_squash
		var sx := 1.0 - 0.02 * air + 0.05 * _land_squash
		body.scale = Vector2(SPRITE_SCALE * sx, SPRITE_SCALE * sy)
		body.rotation = clampf(_move_vel.x * 0.00011, -0.055, 0.055) + sin(_walk_dist * 0.09) * 0.016 + _attack_rot
	else:
		body.texture = _tex["back"] if back_set else _tex["idle"]
		body.position.y = 0.0
		body.rotation = _attack_rot
		body.scale = Vector2(SPRITE_SCALE * (1.0 + 0.05 * _land_squash), SPRITE_SCALE * (1.0 - 0.075 * _land_squash))
	# 攻擊/施法分鏡幀（前搖→出手），背面時保留背面圖靠旋轉演出
	if _anim_t > 0.0:
		_anim_t = maxf(0.0, _anim_t - delta)
		if not back_set:
			var elapsed := _anim_dur - _anim_t
			if _anim_kind == "cast":
				body.texture = _tex["cast1"] if elapsed < 0.13 else _tex["cast2"]
			else:
				body.texture = _tex["atk1"] if elapsed < 0.08 else _tex["atk2"]
	_update_body_side()
	body.modulate = Color(2.2, 0.7, 0.7) if _hurt_flash > 0.0 else Color.WHITE


func try_attack() -> bool:
	if dead or _attack_cd > 0.0:
		return false
	_attack_stage = (_attack_stage % 3) + 1
	_attack_cd = 0.34 if _attack_stage < 3 else 0.48
	# 揮擊動畫（身體旋轉偏移，疊加在走路前傾上）
	var dir_sign := -1.0 if facing.x < 0.0 else 1.0
	_attack_rot = (0.16 if _attack_stage < 3 else 0.24) * dir_sign
	play_anim("atk")
	_knock += facing * 70.0
	# 命中幀（揮到一半）
	var stage := _attack_stage
	get_tree().create_timer(0.08).timeout.connect(func() -> void:
		if not dead:
			attack_hit.emit(stage)
	)
	return true


func move_cd_left(move_id: String) -> float:
	return float(_move_cds.get(move_id, 0.0))


func try_skill(move: Dictionary, chain_bonus: float) -> bool:
	if dead or _skill_cd > 0.0:
		return false
	if move_cd_left(String(move["id"])) > 0.0:
		return false
	_skill_cd = 0.25
	_move_cds[String(move["id"])] = float(move["cd"]) * cd_mult
	var mtype := String(move["type"])
	if mtype == "dash":
		_dash_move = {"dir": facing, "time": 0.22}
		if game:
			game.spawn_afterimage(self)
	_attack_rot = 0.30 * (-1.0 if facing.x < 0.0 else 1.0)
	get_tree().create_timer(0.10).timeout.connect(func() -> void:
		if not dead:
			skill_hit.emit(move, chain_bonus)
	)
	return true


func try_ult() -> bool:
	if dead or ult_gauge < 100.0:
		return false
	ult_gauge = 0.0
	_attack_rot = 0.42 * (-1.0 if facing.x < 0.0 else 1.0)
	get_tree().create_timer(0.14).timeout.connect(func() -> void:
		if not dead:
			ult_hit.emit()
	)
	return true



func apply_knockback(dir: Vector2, power: float) -> void:
	_knock = dir.normalized() * power


func take_damage(amount: int, from_dir: Vector2) -> void:
	if dead or _iframes > 0.0:
		return
	hp = maxi(0, hp - amount)
	_hurt_flash = 0.12
	apply_knockback(from_dir, 150.0)
	if hp <= 0:
		dead = true
	_iframes = maxf(_iframes, 0.25)
	hurt.emit()
	if dead:
		var tw := create_tween()
		tw.tween_property(body, "modulate:a", 0.0, 0.6)


func heal(amount: int) -> void:
	hp = mini(max_hp, hp + amount)


func is_invincible() -> bool:
	return _iframes > 0.0


## 漂移測試用：目前移動速度（不含擊退）
func move_speed() -> float:
	return _move_vel.length()
