class_name FX
extends Node2D
## 特效池：傷害數字、粒子、刀光、殘影、彈字、預警形狀、升級光柱。
## 全部物件池重用，避免戰鬥中反覆建立/刪除節點（效能優化）。

const MAX_LABELS := 28
const MAX_EMITTERS := 12
const MAX_AFTERIMAGES := 14
const MAX_SLASHES := 8
const MAX_SPARKS := 10
const MAX_ORBS := 10
const MAX_BURSTS := 10
const MAX_SWOOSHES := 8

var _labels: Array[Label] = []
var _label_idx := 0
var _emitters: Array[CPUParticles2D] = []
var _emitter_idx := 0
var _afterimages: Array[Polygon2D] = []
var _after_idx := 0
var _slashes: Array[Polygon2D] = []
var _slash_idx := 0
var _sparks: Array[Line2D] = []
var _spark_idx := 0
var _orbs: Array[Polygon2D] = []
var _orb_idx := 0
var _bursts: Array[AnimatedSprite2D] = []
var _burst_idx := 0
var _swooshes: Array[Sprite2D] = []
var _swoosh_idx := 0
var _add_mat: CanvasItemMaterial

## 自適應特效品質：幀率持續偏低時自動減少小特效，暴擊/技能/奧義的大特效保留
var _q_tier := 0  # 0=高品質 1=省效能
var _q_timer := 0.0
var _q_low_time := 0.0
var _q_high_samples := 0
var _q_forced := -1  # >=0 時鎖定品質（autotest 用）
var _small_alt := 0
var q_skipped_small := 0


func _process(delta: float) -> void:
	_q_timer += delta
	if _q_timer < 0.5:
		return
	_q_timer = 0.0
	if _q_forced >= 0:
		_q_tier = _q_forced
		return
	var fps := float(Engine.get_frames_per_second())
	if _q_tier == 0:
		_q_low_time = _q_low_time + 0.5 if fps < 30.0 else 0.0
		if _q_low_time >= 2.0:
			_q_tier = 1
			_q_high_samples = 0
	else:
		_q_high_samples = _q_high_samples + 1 if fps >= 42.0 else 0
		if _q_high_samples >= 4:
			_q_tier = 0
			_q_low_time = 0.0


func quality_tier() -> int:
	return _q_tier


func force_quality(tier: int) -> void:
	_q_forced = tier
	if tier >= 0:
		_q_tier = tier


func _ready() -> void:
	z_index = 50
	for i in MAX_LABELS:
		var l := Label.new()
		l.visible = false
		l.z_index = 80
		add_child(l)
		_labels.append(l)
	for i in MAX_EMITTERS:
		var p := CPUParticles2D.new()
		p.one_shot = true
		p.explosiveness = 0.9
		p.amount = 16
		p.lifetime = 0.45
		p.emitting = false
		p.z_index = 60
		add_child(p)
		_emitters.append(p)
	for i in MAX_AFTERIMAGES:
		var a := Polygon2D.new()
		a.visible = false
		a.z_index = 40
		add_child(a)
		_afterimages.append(a)
	for i in MAX_SLASHES:
		var s := Polygon2D.new()
		s.visible = false
		s.z_index = 55
		add_child(s)
		_slashes.append(s)
	for i in MAX_SPARKS:
		var sp := Line2D.new()
		sp.visible = false
		sp.z_index = 65
		sp.width = 3.0
		add_child(sp)
		_sparks.append(sp)
	for i in MAX_ORBS:
		var o := Polygon2D.new()
		var pts := PackedVector2Array()
		for k in 10:
			var a := TAU * float(k) / 10.0
			pts.append(Vector2(cos(a), sin(a)) * 6.0)
		o.polygon = pts
		o.visible = false
		o.z_index = 62
		add_child(o)
		_orbs.append(o)
	_add_mat = CanvasItemMaterial.new()
	_add_mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	var frames := SpriteFrames.new()
	_add_sheet(frames, "small", "res://assets/vfx/smallhit.webp", 6, 5)
	_add_sheet(frames, "big", "res://assets/vfx/bighit.webp", 6, 5)
	_add_sheet(frames, "boom", "res://assets/vfx/explosion.webp", 6, 5)
	_add_sheet(frames, "charge", "res://assets/vfx/charged.webp", 7, 6)
	for i in MAX_BURSTS:
		var bs := AnimatedSprite2D.new()
		bs.sprite_frames = frames
		bs.material = _add_mat
		bs.visible = false
		bs.z_index = 66
		bs.animation_finished.connect(_on_burst_finished.bind(bs))
		add_child(bs)
		_bursts.append(bs)
	var twirl := load("res://assets/vfx/twirl_01.webp")
	for i in MAX_SWOOSHES:
		var sw := Sprite2D.new()
		sw.texture = twirl
		sw.material = _add_mat
		sw.visible = false
		sw.z_index = 56
		add_child(sw)
		_swooshes.append(sw)
	for p in _emitters:
		p.texture = load("res://assets/vfx/star_01.webp")


## 傷害數字：黃色斜體感（用 skew 模擬斜體）、暴擊放大加驚嘆號
var _num_stack := 0
var _num_last_msec := 0


func damage_number(pos: Vector2, dmg: int, crit: bool, counter: bool) -> void:
	var l := _labels[_label_idx]
	_label_idx = (_label_idx + 1) % MAX_LABELS
	l.text = "-" + str(dmg)
	var now := Time.get_ticks_msec()
	_num_stack = _num_stack + 1 if now - _num_last_msec < 140 else 0
	_num_last_msec = now
	l.add_theme_font_size_override("font_size", 72 if crit else 36)
	var col := Color(1.0, 0.85, 0.25) if crit else Color(1.0, 0.92, 0.45)
	if counter:
		col = Color(0.55, 1.0, 0.85)
	l.add_theme_color_override("font_color", col)
	if crit:
		l.add_theme_color_override("font_outline_color", Color(0.85, 0.25, 0.05))
		l.add_theme_constant_override("outline_size", 10)
	else:
		l.add_theme_color_override("font_outline_color", Color(0.1, 0.08, 0.02))
		l.add_theme_constant_override("outline_size", 6)
	l.position = pos + Vector2(randf_range(-22.0, 22.0), -90.0 - float(_num_stack % 5) * 30.0)
	l.rotation = -0.05
	l.scale = Vector2(1.6, 1.6) if crit else Vector2(1.3, 1.3)
	l.modulate = Color(1, 1, 1, 1)
	l.visible = true
	var tw := create_tween()
	tw.set_parallel(true)
	tw.tween_property(l, "position:y", l.position.y - 58.0, 0.65).set_ease(Tween.EASE_OUT)
	tw.tween_property(l, "scale", Vector2.ONE, 0.18).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_BACK)
	tw.tween_property(l, "modulate:a", 0.0, 0.65).set_delay(0.15)
	tw.chain().tween_callback(func() -> void: l.visible = false)
	if crit:
		ground_ring(pos, Color(1.0, 0.55, 0.20), 70.0)


## 大字彈字（必殺 / 克 / 升級 / 奧）
func pop_text(pos: Vector2, text: String, color: Color, size: int = 44) -> void:
	var l := _labels[_label_idx]
	_label_idx = (_label_idx + 1) % MAX_LABELS
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	l.add_theme_color_override("font_outline_color", Color(0.08, 0.05, 0.02))
	l.add_theme_constant_override("outline_size", 8)
	l.position = pos + Vector2(-30.0, -140.0)
	l.scale = Vector2(2.2, 2.2)
	l.modulate = Color(1, 1, 1, 1)
	l.visible = true
	var tw := create_tween()
	tw.set_parallel(true)
	tw.tween_property(l, "scale", Vector2.ONE, 0.16).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_BACK)
	tw.tween_property(l, "position:y", l.position.y - 40.0, 0.8)
	tw.tween_property(l, "modulate:a", 0.0, 0.8).set_delay(0.25)
	tw.chain().tween_callback(func() -> void: l.visible = false)


## 五行色粒子爆點
func burst(pos: Vector2, color: Color, amount: int = 16, speed: float = 260.0, dir: Vector2 = Vector2.ZERO) -> void:
	var p := _emitters[_emitter_idx]
	_emitter_idx = (_emitter_idx + 1) % MAX_EMITTERS
	p.position = pos
	if _q_tier == 1:
		amount = maxi(4, amount / 2)
	p.amount = clampi(amount, 4, 28)
	p.color = color
	p.direction = dir if dir != Vector2.ZERO else Vector2(0, -1)
	p.spread = 55.0 if dir != Vector2.ZERO else 180.0
	p.initial_velocity_min = speed * 0.5
	p.initial_velocity_max = speed
	p.gravity = Vector2(0, 420)
	p.scale_amount_min = 0.08
	p.scale_amount_max = 0.20
	p.emitting = false
	p.restart()
	p.emitting = true


## 刀光弧：以扇形多邊形快速放大淡出
var _pool_tweens := {}


func _pool_tween(node: Node) -> Tween:
	var old: Tween = _pool_tweens.get(node.get_instance_id())
	if old and old.is_valid():
		old.kill()
	var tw := create_tween()
	_pool_tweens[node.get_instance_id()] = tw
	return tw


func slash_arc(pos: Vector2, angle: float, radius: float, color: Color, big: bool = false) -> void:
	var s := _slashes[_slash_idx]
	_slash_idx = (_slash_idx + 1) % MAX_SLASHES
	var pts := PackedVector2Array()
	var span := 1.9 if big else 1.5
	var steps := 10
	pts.append(Vector2.ZERO)
	for i in range(steps + 1):
		var a := -span * 0.5 + span * float(i) / float(steps)
		pts.append(Vector2(cos(a), sin(a)) * radius)
	s.polygon = pts
	s.color = Color(color.r, color.g, color.b, 0.55)
	s.position = pos
	s.rotation = angle
	s.scale = Vector2(0.55, 0.55)
	s.visible = true
	s.modulate = Color.WHITE
	var tw := _pool_tween(s)
	tw.set_parallel(true)
	tw.tween_property(s, "scale", Vector2(1.08, 1.08), 0.14).set_ease(Tween.EASE_OUT)
	tw.tween_property(s, "modulate:a", 0.0, 0.16)
	tw.chain().tween_callback(func() -> void: s.visible = false)


## 閃避/突進殘影
func afterimage(poly: PackedVector2Array, pos: Vector2, color: Color, flip: bool) -> void:
	var a := _afterimages[_after_idx]
	_after_idx = (_after_idx + 1) % MAX_AFTERIMAGES
	a.polygon = poly
	a.color = Color(color.r, color.g, color.b, 0.45)
	a.position = pos
	a.scale = Vector2(-1.0 if flip else 1.0, 1.0)
	a.visible = true
	a.modulate = Color.WHITE
	var tw := _pool_tween(a)
	tw.tween_property(a, "modulate:a", 0.0, 0.28)
	tw.tween_callback(func() -> void: a.visible = false)


## 升級光柱
func light_pillar(pos: Vector2) -> void:
	var pillar := Polygon2D.new()
	pillar.polygon = PackedVector2Array([
		Vector2(-26, 0), Vector2(-14, -340), Vector2(14, -340), Vector2(26, 0),
	])
	pillar.color = Color(1.0, 0.92, 0.45, 0.55)
	pillar.position = pos
	pillar.z_index = 45
	add_child(pillar)
	var tw := create_tween()
	tw.set_parallel(true)
	tw.tween_property(pillar, "scale:x", 2.2, 0.5).set_ease(Tween.EASE_OUT)
	tw.tween_property(pillar, "modulate:a", 0.0, 0.7)
	tw.chain().tween_callback(pillar.queue_free)
	burst(pos + Vector2(0, -60), Color(1.0, 0.9, 0.4), 24, 320.0)


## 擊殺碎裂：多邊形碎片飛散
func shatter(pos: Vector2, color: Color) -> void:
	burst(pos + Vector2(0, -40), color, 26, 380.0)
	burst(pos + Vector2(0, -40), Color(1, 1, 1, 0.9), 10, 240.0)


## 火焰星芒爆發（參考拼天下桑影飄蹤演出）：橙焰星芒 + 白色火花圓環
func fire_starburst(pos: Vector2) -> void:
	burst(pos, Color(1.0, 0.55, 0.15), 28, 460.0)
	burst(pos, Color(1.0, 0.85, 0.30), 18, 340.0)
	burst(pos, Color(1, 1, 1, 0.95), 14, 300.0)
	var s := _slashes[_slash_idx]
	_slash_idx = (_slash_idx + 1) % MAX_SLASHES
	var pts := PackedVector2Array()
	var steps := 24
	for i in range(steps + 1):
		var a := TAU * float(i) / float(steps)
		pts.append(Vector2(cos(a), sin(a)) * 95.0)
	s.polygon = pts
	s.color = Color(1.0, 0.75, 0.30, 0.35)
	s.position = pos
	s.scale = Vector2(0.3, 0.3)
	s.rotation = 0.0
	s.visible = true
	s.modulate = Color.WHITE
	var tw := _pool_tween(s)
	tw.set_parallel(true)
	tw.tween_property(s, "scale", Vector2(1.5, 1.5), 0.32).set_ease(Tween.EASE_OUT)
	tw.tween_property(s, "modulate:a", 0.0, 0.32)
	tw.chain().tween_callback(func() -> void: s.visible = false)


## 命中火花：星芒線，方向感強
func hit_spark(pos: Vector2, dir: Vector2, crit: bool) -> void:
	var base_ang := dir.angle()
	var n := 7 if crit else 5
	var length := 34.0 if crit else 24.0
	for i in n:
		var sp := _sparks[_spark_idx]
		_spark_idx = (_spark_idx + 1) % MAX_SPARKS
		var ang := base_ang + randf_range(-1.1, 1.1)
		var d := Vector2(cos(ang), sin(ang))
		sp.points = PackedVector2Array([pos + d * 4.0, pos + d * length])
		sp.default_color = Color(1.0, 0.9, 0.45) if crit else Color(1.0, 0.97, 0.85)
		sp.width = 3.5 if crit else 2.5
		sp.modulate = Color(1, 1, 1, 1)
		sp.visible = true
		var tw := create_tween()
		tw.set_parallel(true)
		tw.tween_property(sp, "modulate:a", 0.0, 0.16)
		tw.tween_method(func(t: float) -> void:
			sp.points = PackedVector2Array([pos + d * (4.0 + 12.0 * t), pos + d * (length * (1.0 + 0.25 * t))]), 0.0, 1.0, 0.16)
		tw.chain().tween_callback(func() -> void: sp.visible = false)


## 擊殺魂魄光球：飛向玩家
func soul_orb(from: Vector2, target: Node2D, color: Color, on_arrive := Callable()) -> void:
	if target == null:
		return
	var o := _orbs[_orb_idx]
	_orb_idx = (_orb_idx + 1) % MAX_ORBS
	o.position = from + Vector2(0, -40)
	o.color = Color(color.r, color.g, color.b, 0.95)
	o.scale = Vector2.ONE
	o.modulate = Color(1, 1, 1, 1)
	o.visible = true
	var start := o.position
	var mid := start + Vector2(randf_range(-30.0, 30.0), -70.0)
	var tw := create_tween()
	tw.tween_method(func(t: float) -> void:
		if not is_instance_valid(target):
			return
		var end: Vector2 = target.global_position + Vector2(0, -50)
		var p1 := start.lerp(mid, t)
		var p2 := mid.lerp(end, t)
		o.position = p1.lerp(p2, t)
		o.scale = Vector2.ONE * (1.0 + 0.4 * sin(t * PI)), 0.0, 1.0, 0.5).set_ease(Tween.EASE_IN)
	if on_arrive.is_valid():
		tw.tween_callback(on_arrive)
	tw.tween_callback(func() -> void:
		o.visible = false
		burst(o.position, color, 5, 120.0))


const MAX_RINGS := 8
var _rings: Array[Line2D] = []
var _ring_idx := 0


## 地面橢圓斬擊環：擴大 + 淡出（拾星式大面積光環）
func ground_ring(pos: Vector2, color: Color, radius: float = 110.0) -> void:
	if _rings.is_empty():
		for i in MAX_RINGS:
			var ring := Line2D.new()
			var pts := PackedVector2Array()
			for k in 33:
				var a := TAU * float(k) / 32.0
				pts.append(Vector2(cos(a), sin(a)))
			ring.points = pts
			ring.width = 7.0
			ring.z_index = -1 # v24：地面環壓在角色腳下，不再浮在怪物腳邊
			ring.visible = false
			add_child(ring)
			_rings.append(ring)
	var r := _rings[_ring_idx]
	_ring_idx = (_ring_idx + 1) % MAX_RINGS
	r.global_position = pos + Vector2(0, 4)
	r.default_color = Color(color.r, color.g, color.b, 0.9)
	r.modulate.a = 1.0
	# 點以實際半徑建構，寬度用 tween 反向補償避免被 scale 放大
	var pts := PackedVector2Array()
	for k in 33:
		var a := TAU * float(k) / 32.0
		pts.append(Vector2(cos(a) * radius, sin(a) * radius * 0.45))
	r.points = pts
	r.scale = Vector2(0.55, 0.55)
	r.width = 6.0 / 0.55
	r.visible = true
	var tw := create_tween()
	tw.set_parallel(true)
	tw.tween_method(func(v: float) -> void:
		r.scale = Vector2(v, v)
		r.width = 6.0 / v, 0.55, 1.3, 0.38).set_ease(Tween.EASE_OUT)
	tw.tween_property(r, "modulate:a", 0.0, 0.38).set_delay(0.06)
	tw.chain().tween_callback(func() -> void: r.visible = false)


## 把 spritesheet 切成動畫幀加入 SpriteFrames
func _add_sheet(frames: SpriteFrames, anim: String, path: String, cols: int, rows: int) -> void:
	var tex: Texture2D = load(path)
	if tex == null:
		return
	frames.add_animation(anim)
	frames.set_animation_speed(anim, 30.0)
	frames.set_animation_loop(anim, false)
	var fw := int(tex.get_width()) / cols
	var fh := int(tex.get_height()) / rows
	for r in rows:
		for c in cols:
			var at := AtlasTexture.new()
			at.atlas = tex
			at.region = Rect2(c * fw, r * fh, fw, fh)
			frames.add_frame(anim, at)


## 開源素材命中爆發（small/big/boom/charge）
func hit_burst(pos: Vector2, kind: String, color: Color, sc: float = 1.0) -> void:
	if _bursts.is_empty():
		return
	if kind == "small":
		# 同畫面爆發太多或省效能模式時，跳過一半小爆發（大爆發永遠保留）
		var visible_count := 0
		for b in _bursts:
			if b.visible:
				visible_count += 1
		_small_alt += 1
		if visible_count >= 7 or (_q_tier == 1 and _small_alt % 2 == 0):
			q_skipped_small += 1
			return
	var bs := _bursts[_burst_idx]
	_burst_idx = (_burst_idx + 1) % MAX_BURSTS
	bs.global_position = pos
	bs.modulate = color
	bs.scale = Vector2(sc, sc)
	bs.rotation = randf() * TAU
	bs.visible = true
	bs.play(kind)


func _on_burst_finished(bs: AnimatedSprite2D) -> void:
	bs.visible = false


## 刀光揮砍（Kenney twirl 月牙素材）
func slash_swoosh(pos: Vector2, angle: float, radius: float, color: Color) -> void:
	if _swooshes.is_empty():
		return
	var sw := _swooshes[_swoosh_idx]
	_swoosh_idx = (_swoosh_idx + 1) % MAX_SWOOSHES
	sw.global_position = pos
	sw.modulate = Color(color.r, color.g, color.b, 0.95)
	sw.rotation = angle + PI * 0.5
	var base := radius * 2.0 / 512.0
	sw.scale = Vector2(base * 0.6, base * 0.6)
	sw.visible = true
	var tw := create_tween()
	tw.set_parallel(true)
	tw.tween_property(sw, "scale", Vector2(base * 1.15, base * 1.15), 0.16).set_ease(Tween.EASE_OUT)
	tw.tween_property(sw, "rotation", sw.rotation + 0.9, 0.16).set_ease(Tween.EASE_OUT)
	tw.tween_property(sw, "modulate:a", 0.0, 0.18).set_delay(0.04)
	tw.chain().tween_callback(func() -> void: sw.visible = false)
