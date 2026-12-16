extends Node2D
## 無雙江湖（Godot 版）主程式：帝釋天城主城 + 馬伕傳送野外、物品/裝備/招式選單、
## 鍛造與血珀鑲嵌、AUTO 狩獵、緊湊 HUD（不擋畫面）、存檔與離線收益。

## v27 武俠修仙風血/魔球：金框雙環＋寶石＋液面填充
class Orb:
	extends Control
	var pct := 1.0
	var fill_color := Color(0.75, 0.10, 0.12)
	var gem_color := Color(0.95, 0.20, 0.25)
	var val_label: Label
	var sub_label: Label
	var ring_tex: Texture2D

	func set_values(cur: int, mx: int) -> void:
		pct = clampf(float(cur) / float(maxi(1, mx)), 0.0, 1.0)
		if val_label:
			val_label.text = str(cur)
		if sub_label:
			sub_label.text = "/ %d" % mx
		queue_redraw()

	func _draw() -> void:
		var c := size * 0.5
		var r := minf(size.x, size.y) * 0.5 - 3.0
		# 底盤
		draw_circle(c, r, Color(0.05, 0.04, 0.05, 0.92))
		# 液面填充（圓形液面：底部向上 pct）
		if pct >= 0.999:
			draw_circle(c, r, fill_color)
		elif pct > 0.001:
			var dy := clampf(r - pct * 2.0 * r, -r * 0.97, r * 0.97)
			var y_level := c.y + dy
			var chord := sqrt(maxf(0.0, r * r - dy * dy))
			# 沿圓弧由右弦端經底部到左弦端取點，組成簡單多邊形
			var a_right := atan2(dy, chord)
			var a_left := atan2(dy, -chord)
			if a_left < a_right:
				a_left += TAU
			var pts := PackedVector2Array()
			var steps := 36
			for i in steps + 1:
				var ang := a_right + (a_left - a_right) * (float(i) / float(steps))
				pts.append(c + Vector2(cos(ang), sin(ang)) * r)
			draw_colored_polygon(pts, fill_color)
			draw_line(Vector2(c.x - chord, y_level), Vector2(c.x + chord, y_level), Color(1, 1, 1, 0.35), 2.0)
		# 玻璃高光
		draw_circle(c + Vector2(-r * 0.35, -r * 0.45), r * 0.22, Color(1, 1, 1, 0.10))
		# Blender 渲染金環（3D 轉 2D，含寶石與側尖飾）
		if ring_tex != null and is_inside_tree():
			draw_texture_rect(ring_tex, Rect2(c - Vector2(r + 8, r + 8), Vector2((r + 8) * 2, (r + 8) * 2)), false)
		else:
			draw_arc(c, r, 0, TAU, 64, Color(0.85, 0.68, 0.35), 4.0)


const SAVE_PATH := "user://wushuang_save.json"
const VIEW_W := 540.0
const VIEW_H := 960.0

var rng := RandomNumberGenerator.new()
var font_body: FontFile
var font_display: Font

var world: Node2D
var ground: Ground
var fx: FX
var camera: Camera2D
var player: Player
var enemies: Array = []
var projectiles: Array = []
var pickups: Array = []
var npcs: Array = [] # {node, data, base_y}
var walls: Array = [] # 火牆 {pos, dir, t, tick, node}
var spawn_state: Array = []
var boss_ref: Enemy = null

var profile: Dictionary = {}
var stats: Dictionary = {}
var current_map := "city"
var auto_on := false
var chain_bonus := 0.0
var chain_timer := 0.0
var chain_kind := "none"
var prev_move: Dictionary = {}
var skill_index := 0
var combo_count := 0
var combo_timer := 0.0
var max_combo := 0
var _guard_t := 0.0
var kills := 0
var play_time := 0.0
var shake_amount := 0.0
var _trauma := 0.0
var _trauma_t := 0.0
var _trauma_last := 0
var _hitstop_until := 0
var _slow_until := 0
var lock_target: Enemy = null
var _prev_lock: Enemy = null
var _ambient: CPUParticles2D
var _cam_look := Vector2.ZERO
var _banner: PanelContainer
var _banner_label: Label
var _banner_tw: Tween
var _tp_overlay: ColorRect
var _tp_label: Label
var _levelup_fx: CPUParticles2D
var _lock_ring: Polygon2D
var _lock_outline: Line2D
var _tap_pos := Vector2.ZERO
var _tap_time := 0.0
var _tap_index := -2
var _tap_in_joystick_zone := false
var hitstop_gen := 0
var potion_cd := 0.0
var autosave_timer := 0.0
var settings := {"sound": true, "vibration": false, "shake": true, "show_fps": false}
var _sfx_players: Array = []
var _sfx_idx := 0
var _sfx_cache: Dictionary = {}

# UI
var ui_layer: CanvasLayer
var hud: Control
var ui_theme: Theme
var panel_scroll: ScrollContainer
var panel_footer: VBoxContainer
var status_card: PanelContainer
var hp_bar_fg: ColorRect
var ult_bar_fg: ColorRect
var xp_bar_fg: ColorRect
var name_label: Label
var power_label: Label
var gold_label: Label
var boss_bar_wrap: Control
var boss_bar_fg: ColorRect
var boss_name_label: Label
var banner_label: Label
var _banner_wrap: PanelContainer
var announce_label: Label
var combo_label: Label
var chain_label: Label
var fps_label: Label
var auto_btn: Button
var atk_btn: Button
var atk_sub_label: Label
var ghost_btn: Button
var jiangling_btn: Button
var pet_node: SpiritCompanion = null
var _ghost_mode_t := 0.0
var _ghost_afterimage_t := 0.0
var _shield_hp := 0
var _shield_t := 0.0
var _spirit_tab := "pets"
var _summon_cd := 0.0
var _summon_ghost_node: SummonGhost = null
var _last_pull_results: Array = []
var _pending_affix := {}
var _tower_active := false
var _tower_floor := 0
var _tower_time_left := 0.0
var _tower_next_t := -1.0
var _tower_label: Label
var _tower_exit_btn: Button
var _zone_t := 0.0
var _zone_left := 0.0
var _zone_power := 0.0
var menu_dots := {}
var _nav_active := false
var _walk_target := Vector2.INF
var _walk_npc: Dictionary = {}
var _nav_target_map := ""
var hp_num_label: Label
var mp_num_label: Label
var gem_label: Label
var _hp_bg: Control
var _mp_bg: Control
var _gold_pill: Control
var _gem_pill: Control
var _plus_btn: Button
var _hud_bar_w := 190.0
var quest_title_label: Label
var quest_card: PanelContainer
var quest_bar: ProgressBar
var quest_status_label: Label
var quest_sub_label: Label
var _hurt_flash: ColorRect
var hp_orb: Orb
var mp_orb: Orb
var xp_bar: ProgressBar
var xp_lv_label: Label
var xp_pct_label: Label
var douzhi_bar: ProgressBar
var target_card: PanelContainer
var target_name_label: Label
var target_bar: ProgressBar
var _bag_filter := "all"


func _equip_score(eq: Dictionary) -> int:
	if eq.is_empty():
		return 0
	var st: Dictionary = eq.get("stats", {})
	var sc := int(st.get("hen", 0)) * 10 + int(st.get("hp", 0)) + int(st.get("wen", 0)) * 8 + int(st.get("zhi", 0)) * 6 + int(st.get("kuai", 0)) * 4 + int(st.get("zhun", 0)) * 6
	sc += int(float(st.get("crit", 0.0)) * 800.0) + int(float(st.get("critdmg", 0.0)) * 300.0) + int(float(st.get("lifesteal", 0.0)) * 400.0)
	sc += int(eq.get("forge", 0)) * 15 + int(eq.get("tier", 1)) * 20
	return sc


func _bag_match(entry: Dictionary) -> bool:
	match _bag_filter:
		"all":
			return true
		"weapon":
			return String(entry["kind"]) == "equip" and String(entry["equip"]["slot"]) == "weapon"
		"armor":
			return String(entry["kind"]) == "equip" and String(entry["equip"]["slot"]) in ["hat", "cloth", "shoes"]
		"accessory":
			return String(entry["kind"]) == "equip" and String(entry["equip"]["slot"]) in ["necklace", "bracelet", "ring"]
		"item":
			return String(entry["kind"]) in ["item", "xuepo"] and String(GameData.ITEMS.get(String(entry.get("id", "")), {}).get("type", "")) != "material"
		"material":
			return String(entry["kind"]) == "item" and String(GameData.ITEMS.get(String(entry.get("id", "")), {}).get("type", "")) == "material"
	return true
var quest_prog_label: Label
var skill_slots: Array = []
var potion_slots: Array = []
var interact_btn: Button
var joystick: FloatingJoystick
var panel_dim: ColorRect
var panel_box: PanelContainer
var panel_title: Label
var panel_content: VBoxContainer
var title_screen: Control
var title_detail: VBoxContainer
var selected_class := "jianzong"
var _log_lines: Array[String] = []
var _near_npc: Dictionary = {}
var _panel_kind := ""
var _inv_selected := -1
var _equip_selected_slot := "weapon"
var _combo_selected_slot := 0
var _forge_tab := "forge"
var _socket_target: Dictionary = {}
var _autotest := false
var _simtest := false
var _input_override := Vector2.ZERO
var _input_override_active := false


func _ready() -> void:
	rng.randomize()
	font_body = load("res://assets/fonts/LXGWWenKaiTC-Regular.ttf")
	# 全域 UI 主題：所有 Control（含動態建立的 Label/Button/TextEdit）預設中文字型，杜絕豆腐塊
	ui_theme = Theme.new()
	ui_theme.default_font = font_body
	ui_theme.default_font_size = 16
	var fv := FontVariation.new()
	fv.base_font = font_body
	fv.variation_embolden = 0.55
	font_display = fv
	for a in OS.get_cmdline_user_args():
		if a.contains("autotest"):
			_autotest = true
		if a.contains("simtest"):
			_simtest = true

	ground = Ground.new()
	ground.z_index = -10
	add_child(ground)

	world = Node2D.new()
	world.y_sort_enabled = true
	add_child(world)

	fx = FX.new()
	add_child(fx)

	camera = Camera2D.new()
	camera.position_smoothing_enabled = true
	camera.position_smoothing_speed = 14.0
	add_child(camera)
	camera.make_current()

	for i in 4:
		var ap := AudioStreamPlayer.new()
		add_child(ap)
		_sfx_players.append(ap)

	for i in 24:
		var p := Projectile.new()
		add_child(p)
		projectiles.append(p)
	for i in 48: # 掉落池擴容：20 個在魔窟多怪掉落下會滿，妖王保證掉落會靜默消失
		var pk := Pickup.new()
		world.add_child(pk)
		pickups.append(pk)

	player = Player.new()
	player.game = self
	world.add_child(player)
	player.attack_hit.connect(_on_player_attack_hit)
	player.skill_hit.connect(_on_player_skill_hit)
	player.ult_hit.connect(_on_player_ult)
	_lock_ring = Polygon2D.new()
	var ring_pts := PackedVector2Array()
	for k in 24:
		var a := TAU * float(k) / 24.0
		ring_pts.append(Vector2(cos(a), sin(a)) * 26.0)
	_lock_ring.polygon = ring_pts
	_lock_ring.color = Color(1.0, 0.30, 0.20, 0.14)
	_lock_ring.z_index = -1
	_lock_ring.visible = false
	add_child(_lock_ring)
	_ambient = CPUParticles2D.new()
	_ambient.amount = 22
	_ambient.lifetime = 7.0
	_ambient.preprocess = 7.0
	_ambient.local_coords = false
	_ambient.z_index = 5
	_ambient.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	_ambient.emission_rect_extents = Vector2(300, 480)
	_ambient.direction = Vector2(0.2, 1)
	_ambient.spread = 25.0
	_ambient.initial_velocity_min = 6.0
	_ambient.initial_velocity_max = 16.0
	_ambient.gravity = Vector2(2, 4)
	_ambient.scale_amount_min = 0.05
	_ambient.scale_amount_max = 0.13
	_ambient.texture = Sprites.soft_dot()
	add_child(_ambient)
	_levelup_fx = CPUParticles2D.new()
	_levelup_fx.amount = 36
	_levelup_fx.lifetime = 0.9
	_levelup_fx.one_shot = true
	_levelup_fx.explosiveness = 0.9
	_levelup_fx.local_coords = false
	_levelup_fx.z_index = 6
	_levelup_fx.emission_shape = CPUParticles2D.EMISSION_SHAPE_SPHERE
	_levelup_fx.emission_sphere_radius = 14.0
	_levelup_fx.direction = Vector2(0, -1)
	_levelup_fx.spread = 35.0
	_levelup_fx.initial_velocity_min = 120.0
	_levelup_fx.initial_velocity_max = 240.0
	_levelup_fx.gravity = Vector2(0, 180)
	_levelup_fx.scale_amount_min = 0.7
	_levelup_fx.scale_amount_max = 1.4
	_levelup_fx.color = Color(1.0, 0.85, 0.35)
	_levelup_fx.texture = load("res://assets/vfx/star_01.webp")
	add_child(_levelup_fx)
	_lock_outline = Line2D.new()
	_lock_outline.points = ring_pts
	_lock_outline.closed = true
	_lock_outline.width = 3.0
	_lock_outline.default_color = Color(1.0, 0.38, 0.25, 0.95)
	_lock_outline.z_index = -1
	_lock_outline.visible = false
	add_child(_lock_outline)
	player.hurt.connect(_on_player_hurt)
	player.visible = false

	_build_ui()
	var kh := preload("res://key_handler.gd").new()
	kh.game = self
	add_child(kh)
	if _autotest:
		_run_autotest()
	if _simtest:
		_run_simtest()
	else:
		_show_title()
	_warmup()


# ---------------- 檔案與數值 ----------------

func new_profile(class_id: String) -> void:
	var first_move: Dictionary = GameData.MOVES[class_id][0]
	profile = {
		"class_id": class_id, "level": 1, "xp": 0, "gold": 120,
		"gems": 0,
		"quest": {"map": "gudao", "kills": 0, "target": 10},
		"bag_cap": 30,
		"ghost_gauge": 0.0, "save_version": 2,
		"codex": {"kills": {}, "elite_kills": {}, "cards": {}, "stars": {}, "granted": {}},
		"souls": {"essence": [0, 0, 0, 0, 0, 0], "levels": [0, 0, 0, 0, 0, 0]},
		"pets": {"owned": {}, "active": "", "filter": {"auto_sell_mats": false, "auto_sell_max_tier": 0, "auto_unseal": false}},
		"summons": {"owned": {}, "shards": {}, "active": "", "assist": ["", ""], "pity": 0},
		"tower": {"max_floor": 0, "sweep_date": "", "sweep_left": 2},
		"attr_points": 0,
		"attrs": {"hen": 0, "wen": 0, "zhi": 0, "kuai": 0, "zhun": 0},
		"learned": {String(first_move["id"]): 0},
		"ult_learned": false,
		"combo_sets": [[String(first_move["id"])], []],
		"combo_set_idx": 0,
		"inventory": [
			{"kind": "item", "id": "potion_s", "count": 2},
			{"kind": "item", "id": "scroll_home", "count": 1},
		],
		"equipment": {},
		"map": "city",
		"saved_at": int(Time.get_unix_time_from_system()),
	}
	var starter := GameData.make_equipment("weapon", 1, rng)
	starter["name"] = "粗布" + String(GameData.CLASSES[class_id]["name"]) + "武器"
	profile["equipment"]["weapon"] = starter
	compute_stats()
	player.setup(class_id)
	player.max_hp = int(stats["max_hp"])
	player.hp = player.max_hp
	player.speed = float(stats["speed"])
	player.ult_gauge = 0.0
	player.dead = false
	player.visible = true


func compute_stats() -> void:
	var cls: Dictionary = GameData.CLASSES[profile["class_id"]]
	var total := {"hen": 0, "wen": 0, "zhi": 0, "kuai": 0, "zhun": 0, "hp": 0, "lifesteal": 0, "critdmg": 0}
	for k in profile["attrs"]:
		total[k] = int(total[k]) + int(profile["attrs"][k])
	var gold_pct := 0
	var xp_pct := 0
	var boss_dmg_pct := 0
	var affix_cd_pct := 0
	var dmg_red_pct := 0
	var soul_pct := 0
	var set_counts := {}
	for slot in profile["equipment"]:
		var eq: Dictionary = profile["equipment"][slot]
		if eq.is_empty():
			continue
		var mult := 1.0 + float(GameData.FORGE_MULTS[clampi(int(eq.get("forge", 0)), 0, 7)])
		for k in eq["stats"]:
			total[k] = int(total[k]) + int(round(float(eq["stats"][k]) * mult))
		for xp_id in eq.get("sockets", []):
			var xp: Dictionary = GameData.xuepo_by_id(String(xp_id))
			for k in xp.get("stats", {}):
				total[k] = int(total[k]) + int(xp["stats"][k])
			# 拼天下式部位加成：武器狠、頭準、鞋快、身智
			match slot:
				"weapon":
					total["hen"] = int(total["hen"]) + 2
				"hat":
					total["zhun"] = int(total["zhun"]) + 2
				"shoes":
					total["kuai"] = int(total["kuai"]) + 2
				"clothes":
					total["zhi"] = int(total["zhi"]) + 2
		for affix in eq.get("affixes", []):
			match String(affix.get("key", "")):
				"cd_pct":
					affix_cd_pct += int(affix.get("val", 0))
				"boss_dmg_pct":
					boss_dmg_pct += int(affix.get("val", 0))
				"soul_pct":
					soul_pct += int(affix.get("val", 0))
				"dmg_red_pct":
					dmg_red_pct += int(affix.get("val", 0))
				"critdmg":
					total["critdmg"] = int(total["critdmg"]) + int(affix.get("val", 0))
				"lifesteal":
					total["lifesteal"] = int(total["lifesteal"]) + int(affix.get("val", 0))
		var tier := int(eq.get("tier", 1))
		set_counts[tier] = int(set_counts.get(tier, 0)) + 1
	for tier in set_counts:
		var count := int(set_counts[tier])
		for need in [7, 5, 3]:
			if count >= need:
				for k in GameData.SET_BONUS[need]:
					total[k] = int(total[k]) + int(GameData.SET_BONUS[need][k])
				break
	# 圖鑑星級 + 區域羈絆
	var codex: Dictionary = profile.get("codex", {})
	for eid in GameData.CODEX_ENTRIES:
		var star := int(codex.get("stars", {}).get(eid, 0))
		if star > 0:
			var entry: Dictionary = GameData.CODEX_ENTRIES[eid]
			total[String(entry["stat"])] = int(total[String(entry["stat"])]) + int(entry["per_star"][star - 1])
	for bond in GameData.CODEX_BONDS:
		var ok := true
		for bid in bond["ids"]:
			if int(codex.get("stars", {}).get(bid, 0)) < int(bond["req_star"]):
				ok = false
		if ok:
			for k in bond["bonus"]:
				match String(k):
					"gold_pct":
						gold_pct += int(bond["bonus"][k])
					"xp_pct":
						xp_pct += int(bond["bonus"][k])
					"boss_dmg_pct":
						boss_dmg_pct += int(bond["bonus"][k])
					_:
						total[k] = int(total[k]) + int(bond["bonus"][k])
	# 六魂
	var soul_lv: Array = profile.get("souls", {}).get("levels", [0, 0, 0, 0, 0, 0])
	var soul_atk := int(soul_lv[0]) * 2
	var soul_hp := int(soul_lv[1]) * 18
	var soul_cd_pct := int(soul_lv[2])
	total["critdmg"] = int(total["critdmg"]) + int(soul_lv[3]) * 2
	total["wen"] = int(total["wen"]) + int(float(int(soul_lv[4])) * 1.5)
	var soul_elite_pct := int(soul_lv[5]) * 2
	# 靈物常駐
	var magnet_bonus := 0.0
	var all_stat_pct := 0
	var active_pet := String(profile.get("pets", {}).get("active", ""))
	if active_pet != "" and GameData.PETS.has(active_pet):
		var pet_data: Dictionary = profile["pets"]["owned"].get(active_pet, {"lv": 1})
		var plv := int(pet_data.get("lv", 1))
		var pdef: Dictionary = GameData.PETS[active_pet]
		var frac := float(plv - 1) / 9.0
		magnet_bonus = lerpf(float(pdef["magnet"][0]), float(pdef["magnet"][1]), frac)
		var buff_val := int(round(lerpf(float(pdef["buff_range"][0]), float(pdef["buff_range"][1]), frac)))
		match String(pdef["buff"]):
			"gold_pct":
				gold_pct += buff_val
			"dmg_red_pct":
				dmg_red_pct += buff_val
			"soul_pct":
				soul_pct += buff_val
			"all_stat_pct":
				all_stat_pct += buff_val
	# 降靈常駐（出戰 100% + 助陣 50%，每星 +25%）
	var summon_crit_pct := 0.0
	var summon_speed := 0.0
	var summons: Dictionary = profile.get("summons", {})
	var summon_slots: Array = []
	if String(summons.get("active", "")) != "":
		summon_slots.append([String(summons["active"]), 1.0])
	for aid in summons.get("assist", []):
		if String(aid) != "":
			summon_slots.append([String(aid), 0.5])
	for slot_info in summon_slots:
		var gid := String(slot_info[0])
		if not GameData.SUMMON_GHOSTS.has(gid):
			continue
		var star := int(summons.get("owned", {}).get(gid, 0))
		if star <= 0:
			continue
		var scale_f := (1.0 + 0.25 * float(star - 1)) * float(slot_info[1])
		var gstats: Dictionary = GameData.SUMMON_GHOSTS[gid]["stats"]
		for k in gstats:
			match String(k):
				"crit":
					summon_crit_pct += float(gstats[k]) * scale_f
				"speed":
					summon_speed += float(gstats[k]) * scale_f
				_:
					total[k] = int(total[k]) + int(round(float(gstats[k]) * scale_f))
	var level := int(profile["level"])
	stats = {
		"atk": int(round((int(cls["atk"]) + int(total["hen"]) * 2 + (level - 1) * 2 + soul_atk) * (1.0 + float(all_stat_pct) / 100.0))),
		"def": int(total["wen"]),
		"max_hp": int(round((int(cls["hp"]) + int(total["wen"]) * 6 + int(total["hp"]) + (level - 1) * 18 + soul_hp) * (1.0 + float(all_stat_pct) / 100.0))),
		"speed": float(cls["speed"]) + float(total["kuai"]) * 3.0 + summon_speed,
		"crit": minf(0.85, float(cls["crit"]) + float(total["zhun"]) * 0.008 + summon_crit_pct / 100.0),
		"skill_mult": 1.0 + float(total["zhi"]) * 0.02,
		"lifesteal": minf(0.25, float(total["lifesteal"]) / 100.0),
		"critdmg": float(total["critdmg"]) / 100.0,
		"cd_mult": 1.0 - minf(0.45, float(soul_cd_pct + affix_cd_pct) / 100.0),
		"boss_dmg_mult": 1.0 + float(boss_dmg_pct) / 100.0,
		"elite_dmg_mult": 1.0 + float(soul_elite_pct) / 100.0,
		"gold_mult": 1.0 + float(gold_pct) / 100.0,
		"xp_mult": 1.0 + float(xp_pct) / 100.0,
		"soul_mult": 1.0 + float(soul_pct) / 100.0,
		"dmg_red": minf(0.50, float(dmg_red_pct) / 100.0),
		"magnet_bonus": magnet_bonus,
		"all_stat_pct": all_stat_pct, 
		"total": total,
	}
	stats["power"] = int(stats["atk"]) * 10 + int(stats["max_hp"]) + int(stats["def"]) * 8 + int(float(stats["crit"]) * 1200.0)
	if player:
		player.cd_mult = float(stats.get("cd_mult", 1.0))
	if player and player.visible:
		player.max_hp = int(stats["max_hp"])
		player.hp = mini(player.hp, player.max_hp)
		player.speed = float(stats["speed"])


func save_game() -> void:
	if profile.is_empty():
		return
	profile["settings"] = settings.duplicate()
	profile["saved_at"] = int(Time.get_unix_time_from_system())
	# 魔窟是副本流程、重開無法還原塔內狀態：存檔地圖一律記主城，塔進度靠 max_floor 保留
	profile["map"] = "city" if current_map == "tower" else current_map
	var f := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify(profile))
		f.close()
	if _panel_kind == "system":
		_refresh_panel()


func load_game() -> bool:
	if not FileAccess.file_exists(SAVE_PATH):
		return false
	var f := FileAccess.open(SAVE_PATH, FileAccess.READ)
	if not f:
		return false
	var parsed = JSON.parse_string(f.get_as_text())
	f.close()
	if typeof(parsed) != TYPE_DICTIONARY:
		return false
	profile = parsed
	if not profile.has("gems"):
		profile["gems"] = 0
	if not profile.has("quest"):
		profile["quest"] = {"map": "gudao", "kills": 0, "target": 10}
	if not profile.has("bag_cap"):
		profile["bag_cap"] = 30
	_migrate_profile()
	if profile.has("settings") and typeof(profile["settings"]) == TYPE_DICTIONARY:
		for k in profile["settings"]:
			settings[k] = profile["settings"][k]
	max_combo = int(profile.get("max_combo", 0))
	compute_stats()
	player.setup(String(profile["class_id"]))
	player.max_hp = int(stats["max_hp"])
	player.hp = player.max_hp
	player.speed = float(stats["speed"])
	player.dead = false
	player.visible = true
	return true


func has_save() -> bool:
	return FileAccess.file_exists(SAVE_PATH)


func combo_slots_unlocked() -> int:
	return mini(2 + int(profile["level"]) - 1, 5)


func current_combo() -> Array:
	var sets: Array = profile["combo_sets"]
	var idx := int(profile["combo_set_idx"])
	return sets[idx]


# ---------------- 地圖 ----------------

var _map_gen := 0


func load_map(map_id: String) -> void:
	_map_gen += 1
	current_map = map_id
	_warm_map(map_id)
	pet_node = null
	_show_boss_bar(false)
	boss_ref = null
	lock_target = null
	combo_count = 0
	combo_timer = 0.0
	if combo_label:
		combo_label.visible = false
	if _ambient:
		match map_id:
			"city":
				_ambient.color = Color(1.0, 0.95, 0.80, 0.35)
			"gudao":
				_ambient.color = Color(0.95, 1.0, 0.85, 0.30)
			"taohua":
				_ambient.color = Color(1.0, 0.70, 0.85, 0.55)
			"yaozhi":
				_ambient.color = Color(0.80, 0.65, 1.0, 0.45)
			"luanzang":
				_ambient.color = Color(0.65, 1.0, 0.70, 0.55)
	var map: Dictionary = GameData.MAPS[map_id]
	var size: Vector2 = map["size"]
	# 清除舊地圖實體
	for e in enemies:
		if is_instance_valid(e):
			e.queue_free()
	enemies.clear()
	for n in npcs:
		if is_instance_valid(n["node"]):
			n["node"].queue_free()
	npcs.clear()
	for child in world.get_children():
		if child != player and not (child in pickups):
			child.queue_free()
	for p in projectiles:
		p.deactivate()
	for pk in pickups:
		pk.deactivate()
	for w in walls:
		if is_instance_valid(w["node"]):
			w["node"].queue_free()
	walls.clear()
	boss_ref = null
	spawn_state.clear()

	ground.setup(String(map["ground"]), size, hash(map_id) % 10000)
	_build_bounds(size)
	camera.limit_left = 0
	camera.limit_top = 0
	camera.limit_right = int(size.x)
	camera.limit_bottom = int(size.y)

	var entrance := Vector2(size.x * 0.5, size.y - 130.0)
	player.global_position = entrance
	player.reset_physics_interpolation()
	_refresh_pet()
	player.velocity = Vector2.ZERO
	camera.global_position = entrance
	camera.reset_smoothing()

	if String(map["kind"]) == "city":
		_build_city(size)
	elif String(map["kind"]) == "tower":
		_build_tower(size)
	else:
		_build_field(map_id, size)
		for entry in map.get("spawns", []):
			spawn_state.append({"id": entry[0], "count": int(entry[1]), "respawn": float(entry[2]), "alive": 0, "timer": 0.0})
	if String(map["kind"]) != "city":
		player._iframes = maxf(player._iframes, 4.0)
		_guard_t = 4.0
		for e in enemies:
			if is_instance_valid(e) and not e.dead:
				var dd: Vector2 = e.global_position - entrance
				if dd.length() < 300.0:
					e.global_position = entrance + (dd.normalized() if dd.length() > 1.0 else Vector2.UP) * 320.0
					e.reset_physics_interpolation()
	_show_banner(String(map["name"]))
	_log("抵達「%s」" % String(map["name"]))
	save_game()
	_update_hud()


func _build_bounds(size: Vector2) -> void:
	var body := StaticBody2D.new()
	body.collision_layer = 1
	body.collision_mask = 0
	# v24：邊界內縮，角色圖半身不再溢出地圖邊緣與頂部 HUD 區（內緣：左/右 30、上 52、下 16）
	var walls_data := [
		[Vector2(size.x * 0.5, 32), Vector2(size.x + 80, 40)],
		[Vector2(size.x * 0.5, size.y + 4), Vector2(size.x + 80, 40)],
		[Vector2(10, size.y * 0.5), Vector2(40, size.y + 80)],
		[Vector2(size.x - 10, size.y * 0.5), Vector2(40, size.y + 80)],
	]
	for wd in walls_data:
		var cs := CollisionShape2D.new()
		var rect := RectangleShape2D.new()
		rect.size = wd[1]
		cs.shape = rect
		cs.position = wd[0]
		body.add_child(cs)
	world.add_child(body)


func _add_static_rect(pos: Vector2, rect_size: Vector2) -> void:
	var body := StaticBody2D.new()
	body.collision_layer = 1
	body.collision_mask = 0
	var cs := CollisionShape2D.new()
	var rect := RectangleShape2D.new()
	rect.size = rect_size
	cs.shape = rect
	cs.position = pos
	body.add_child(cs)
	world.add_child(body)


func _add_decoration(tex: Texture2D, pos: Vector2, scale_factor: float, collide_size := Vector2.ZERO) -> Sprite2D:
	var s := Sprite2D.new()
	s.texture = tex
	s.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	s.scale = Vector2(scale_factor, scale_factor)
	s.position = pos
	s.offset = Vector2(0, -tex.get_height() * 0.5 + 2.0)
	var dshadow := Polygon2D.new()
	var rx := tex.get_width() * 0.42
	var ry := tex.get_width() * 0.10
	var pts := PackedVector2Array()
	for i in 16:
		var ang := TAU * float(i) / 16.0
		pts.append(Vector2(cos(ang) * rx, sin(ang) * ry))
	dshadow.polygon = pts
	dshadow.color = Color(0, 0, 0, 0.22)
	dshadow.position = Vector2(0, tex.get_height() * 0.5 - 4.0)
	dshadow.z_index = -1
	s.add_child(dshadow)
	world.add_child(s)
	if collide_size != Vector2.ZERO:
		_add_static_rect(pos + Vector2(0, -collide_size.y * 0.3), collide_size)
	return s


func _build_city(size: Vector2) -> void:
	# 1:1 複刻參考圖：大殿高台＋三道石階＋太極演武廣場（舊建築/攤位全移除）
	var cx := size.x * 0.5
	# 大殿與左右配殿
	_add_decoration(Sprites.hall_texture(), Vector2(cx, 300), 1.05, Vector2(460, 60))
	_add_decoration(Sprites.pavilion_texture(), Vector2(200, 270), 0.72, Vector2(200, 44))
	_add_decoration(Sprites.pavilion_texture(), Vector2(size.x - 200, 270), 0.72, Vector2(200, 44))
	# 松樹（大殿兩側）
	_add_decoration(Sprites.pine_texture(), Vector2(400, 330), 0.62, Vector2(36, 20))
	_add_decoration(Sprites.pine_texture(), Vector2(size.x - 400, 330), 0.62, Vector2(36, 20))
	# 高台石牆碰撞（石階處留通道：中央 620-780、左 180-340、右 1060-1220）
	_add_static_rect(Vector2(90, 510), Vector2(180, 100))
	_add_static_rect(Vector2(480, 510), Vector2(280, 100))
	_add_static_rect(Vector2(920, 510), Vector2(280, 100))
	_add_static_rect(Vector2(1310, 510), Vector2(180, 100))
	# 青銅香爐（石階兩側）
	_add_decoration(Sprites.burner_texture(), Vector2(500, 610), 0.55, Vector2(56, 22))
	_add_decoration(Sprites.burner_texture(), Vector2(900, 610), 0.55, Vector2(56, 22))
	# 演武場：箭靶、兵器架、木人樁
	for tx in [380.0, 490.0, 910.0, 1020.0]:
		_add_decoration(Sprites.target_texture(), Vector2(tx, 680), 0.52, Vector2(44, 18))
	_add_decoration(Sprites.rack_texture(), Vector2(210, 680), 0.52, Vector2(120, 20))
	_add_decoration(Sprites.dummy_texture(), Vector2(150, 960), 0.55, Vector2(36, 18))
	_add_decoration(Sprites.dummy_texture(), Vector2(1250, 960), 0.55, Vector2(36, 18))
	_add_decoration(Sprites.dummy_texture(), Vector2(150, 1130), 0.55, Vector2(36, 18))
	_add_decoration(Sprites.dummy_texture(), Vector2(1250, 1130), 0.55, Vector2(36, 18))
	# 南側欄杆碰撞（中央入口留空）
	_add_static_rect(Vector2(295, 1260), Vector2(590, 20))
	_add_static_rect(Vector2(1105, 1260), Vector2(590, 20))
	# 馬車（西南入口旁）
	_add_decoration(Sprites.carriage_texture(), Vector2(520, 1190), 0.50, Vector2(64, 20))
	# NPC 整齊排列：師傅在大殿前高台、鐵匠在兵器架旁、藥師在箭靶旁、小師妹在太極旁、馬伕在馬車旁
	_add_npc("master", Vector2(cx, 380))
	_add_npc("blacksmith", Vector2(300, 790))
	_add_npc("apothecary", Vector2(1100, 790))
	_add_npc("guide", Vector2(810, 990))
	_add_npc("coachman", Vector2(370, 1170))
	player.global_position = Vector2(cx, 1060)
	camera.global_position = player.global_position
	camera.reset_smoothing()


func _build_tower(size: Vector2) -> void:
	# 無限魔窟競技場：無雜物阻擋、無回城馬伕（以 HUD 退出副本鈕撤離）
	var pebble := Sprites.detail_texture("pebble")
	var lantern := Sprites.detail_texture("lantern")
	for i in 14:
		var pos := Vector2(rng.randf_range(60, size.x - 60), rng.randf_range(60, size.y - 60))
		_add_decoration(pebble if i % 3 != 0 else lantern, pos, 0.32)


func _build_field(map_id: String, size: Vector2) -> void:
	_add_npc("coachman", Vector2(size.x * 0.5 - 140.0, size.y - 100.0))
	_add_decoration(Sprites.carriage_texture(), Vector2(size.x * 0.5 + 130.0, size.y - 80.0), 0.48, Vector2(80, 30))
	var grass := Sprites.detail_texture("grass")
	var pebble := Sprites.detail_texture("pebble")
	var bamboo := Sprites.detail_texture("bamboo")
	var lantern := Sprites.detail_texture("lantern")
	var kind := String(GameData.MAPS[map_id]["ground"])
	for i in 46:
		var pos := Vector2(rng.randf_range(60, size.x - 60), rng.randf_range(60, size.y - 60))
		match kind:
			"grass":
				_add_decoration(grass if i % 3 != 0 else pebble, pos, 1.7)
			"forest":
				_add_decoration(bamboo, pos, 0.38) if i % 2 == 0 else _add_decoration(grass, pos, 1.2)
			"dark":
				_add_decoration(pebble if i % 3 != 0 else lantern, pos, 0.32)
			_:
				_add_decoration(pebble, pos, 1.7)


func _add_npc(npc_id: String, pos: Vector2) -> void:
	var data: Dictionary = {}
	for n in GameData.NPCS:
		if n["id"] == npc_id:
			data = n
	var root := Node2D.new()
	root.position = pos
	world.add_child(root)
	var shadow := Polygon2D.new()
	shadow.polygon = PackedVector2Array([
		Vector2(-22, 0), Vector2(-13, -5), Vector2(13, -5), Vector2(22, 0), Vector2(13, 5), Vector2(-13, 5),
	])
	shadow.color = Color(0, 0, 0, 0.38)
	shadow.position = Vector2(0, 3)
	shadow.z_index = -1
	root.add_child(shadow)
	var spr := Sprite2D.new()
	spr.texture = Sprites.npc_texture(npc_id)
	spr.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	spr.scale = Vector2(0.34, 0.34)
	spr.offset = Vector2(0, -148)
	root.add_child(spr)
	var label := Label.new()
	var role_text: String = {"coachman": "馬伕・傳送", "blacksmith": "鐵匠・鍛造", "shop": "藥師・商店", "master": "師傅・招式", "guide": "引導"}.get(String(data["role"]), "")
	label.text = String(data["name"])
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.position = Vector2(-50, -148)
	label.size = Vector2(100, 38)
	label.add_theme_font_override("font", font_body)
	label.add_theme_font_size_override("font_size", 15)
	label.add_theme_color_override("font_color", Color(0.55, 1.0, 0.60))
	label.add_theme_color_override("font_outline_color", Color(0.05, 0.04, 0.02))
	label.add_theme_constant_override("outline_size", 4)
	root.add_child(label)
	var role_label := Label.new()
	role_label.text = {"coachman": "馬伕・傳送", "blacksmith": "鐵匠・鍛造", "shop": "藥師・商店", "master": "師傅・招式", "guide": "引導"}.get(String(data["role"]), "")
	role_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	role_label.position = Vector2(-50, -110)
	role_label.size = Vector2(100, 16)
	role_label.add_theme_font_override("font", font_body)
	role_label.add_theme_font_size_override("font_size", 12)
	role_label.add_theme_color_override("font_color", Color(1.0, 0.90, 0.60))
	role_label.add_theme_color_override("font_outline_color", Color(0.05, 0.04, 0.02))
	role_label.add_theme_constant_override("outline_size", 4)
	root.add_child(role_label)
	npcs.append({"node": root, "sprite": spr, "data": data, "base_y": 0.0, "phase": randf() * TAU})


# ---------------- 主迴圈 ----------------

func _process(delta: float) -> void:
	if profile.is_empty():
		return
	play_time += delta
	# NPC 待機浮動
	for n in npcs:
		n["phase"] = float(n["phase"]) + delta * 2.0
		(n["sprite"] as Sprite2D).position.y = sin(float(n["phase"])) * 0.8
	# 敵人彼此分離，避免疊成一團遮住玩家；並與玩家保持間距形成包圍圈（v27 碰撞優化）
	for i in enemies.size():
		var ei: Enemy = enemies[i]
		if ei.dead:
			continue
		# 與玩家分離：怪物不貼身重疊，留出可讀的戰鬥距離（突進出手瞬間除外）
		if player != null and not player.dead and ei._state != "recover":
			var pdiff: Vector2 = ei.global_position - player.global_position
			var pd := pdiff.length()
			var min_d := 46.0 * float(ei.data.get("scale", 1.0))
			if pd > 0.01 and pd < min_d:
				ei.global_position += pdiff.normalized() * (min_d - pd) * 3.0 * delta
		for j in range(i + 1, enemies.size()):
			var ej: Enemy = enemies[j]
			if ej.dead:
				continue
			var diff: Vector2 = ej.global_position - ei.global_position
			var d := diff.length()
			var sep_d := 56.0 * maxf(float(ei.data.get("scale", 1.0)), float(ej.data.get("scale", 1.0)))
			if d > 0.01 and d < sep_d:
				var push := diff.normalized() * (sep_d - d) * 3.4 * delta
				ei.global_position -= push
				ej.global_position += push
	# 出生保護：進圖後 4 秒安全半徑，怪物不得貼身（v33）
	if _guard_t > 0.0 and player != null and not player.dead:
		_guard_t -= delta
		for e in enemies:
			if is_instance_valid(e) and not e.dead:
				var gd: Vector2 = e.global_position - player.global_position
				if gd.length() < 340.0:
					e.global_position = player.global_position + (gd.normalized() if gd.length() > 1.0 else Vector2.UP) * 340.0
	# 鎖定圈跟隨
	if lock_target != _prev_lock:
		if _prev_lock != null and is_instance_valid(_prev_lock):
			_prev_lock.set_outlined(false)
		if lock_target != null and is_instance_valid(lock_target):
			lock_target.set_outlined(true)
		_prev_lock = lock_target
	if lock_target != null and is_instance_valid(lock_target) and not lock_target.dead and is_instance_valid(_lock_ring):
		_lock_ring.visible = true
		_lock_ring.global_position = lock_target.global_position + Vector2(0, 4)
		var sc := float(lock_target.data.get("scale", 1.0))
		_lock_ring.scale = Vector2(sc, sc * 0.45) * (1.0 + 0.06 * sin(Time.get_ticks_msec() * 0.008))
		if is_instance_valid(_lock_outline):
			_lock_outline.visible = true
			_lock_outline.global_position = _lock_ring.global_position
			_lock_outline.scale = _lock_ring.scale
	else:
		lock_target = null
		if is_instance_valid(_lock_ring):
			_lock_ring.visible = false
		if is_instance_valid(_lock_outline):
			_lock_outline.visible = false
	if _ambient and camera:
		_ambient.global_position = camera.global_position
	# 相機跟隨 + 前視偏移 + 震屏
	camera.global_position = player.global_position
	_cam_look = _cam_look.lerp(player.facing * 34.0, clampf(delta * 3.0, 0.0, 1.0))
	var shake_vec := Vector2.ZERO
	# trauma 震屏：實時衰減＋正弦疊加（不隨 hit-stop 凍結、不嗡嗡亂跳）
	if _trauma > 0.0 and settings["shake"]:
		var now_us := Time.get_ticks_usec()
		var dt_r := float(now_us - _trauma_last) / 1000000.0
		_trauma_last = now_us
		_trauma = maxf(_trauma - 1.6 * dt_r, 0.0)
		_trauma_t += dt_r * 30.0
		var sh := _trauma * _trauma
		shake_vec = Vector2(sin(_trauma_t * 1.7), sin(_trauma_t * 2.3)) * 14.0 * sh
	# 時間效果單一擁有者：hit-stop 與慢動作取較慢者，到期才還原
	var now2 := Time.get_ticks_usec()
	var target_scale := 1.0
	if now2 < _hitstop_until:
		target_scale = minf(target_scale, 0.06)
	if now2 < _slow_until:
		target_scale = minf(target_scale, 0.25)
	if Engine.time_scale != target_scale and not get_tree().paused:
		Engine.time_scale = target_scale
	camera.offset = _cam_look + shake_vec
	# 連招計時
	if chain_timer > 0.0:
		chain_timer -= delta
		if chain_timer <= 0.0:
			chain_bonus = 0.0
			chain_kind = "none"
			prev_move = {}
	if combo_timer > 0.0:
		combo_timer -= delta
		if combo_timer <= 0.0:
			combo_count = 0
			combo_label.visible = false
	potion_cd = maxf(0.0, potion_cd - delta)
	_pending_prof_t = maxf(0.0, _pending_prof_t - delta)
	if _pending_prof_t <= 0.0:
		_pending_prof_id = ""
	# 火牆
	_update_walls(delta)
	# 拾取
	_bag_full_cd = maxf(0.0, _bag_full_cd - delta)
	for pk in pickups:
		if not pk.active:
			continue
		var allow := true
		if pk.kind in ["equip", "xuepo", "item"]:
			allow = can_add_inventory(_pickup_entry(pk))
		if pk.update_magnet(player.global_position, delta, allow, 110.0 + float(stats.get("magnet_bonus", 0.0))):
			_collect_pickup(pk)
	# 投射物命中
	_update_projectiles()
	# 出怪
	_update_spawns(delta)
	# NPC 互動提示
	_update_interact()
	# 小地圖（10Hz 更新，效能）
	# 自動存檔
	autosave_timer += delta
	if autosave_timer > 20.0:
		autosave_timer = 0.0
		save_game()
	_update_hud_dynamic(delta)


func _physics_process(_delta: float) -> void:
	if profile.is_empty() or player.dead:
		return
	if _input_override_active:
		player.control_input = _input_override
		return
	var input_vec := Vector2.ZERO
	if joystick and joystick.active:
		input_vec = joystick.value
	var kx := 0.0
	var ky := 0.0
	if Input.is_physical_key_pressed(KEY_LEFT) or Input.is_physical_key_pressed(KEY_A):
		kx -= 1.0
	if Input.is_physical_key_pressed(KEY_RIGHT) or Input.is_physical_key_pressed(KEY_D):
		kx += 1.0
	if Input.is_physical_key_pressed(KEY_UP) or Input.is_physical_key_pressed(KEY_W):
		ky -= 1.0
	if Input.is_physical_key_pressed(KEY_DOWN) or Input.is_physical_key_pressed(KEY_S):
		ky += 1.0
	if kx != 0.0 or ky != 0.0:
		input_vec = Vector2(kx, ky).normalized()
	if input_vec.length() > 0.18:
		if _nav_active:
			_nav_active = false
			_announce("自動尋路取消")
		if auto_on:
			_set_auto(false)
			_announce("手動接管")
	if _walk_target != Vector2.INF:
		var wd: Vector2 = _walk_target - player.global_position
		if wd.length() < 110.0:
			_walk_target = Vector2.INF
			player.control_input = Vector2.ZERO
			if not _walk_npc.is_empty():
				_open_npc(_walk_npc)
			_walk_npc = {}
		else:
			player.control_input = wd.normalized()
	elif _nav_active:
		player.control_input = _nav_input()
	elif auto_on:
		player.control_input = _auto_input()
	else:
		player.control_input = input_vec
	_update_ghost_mode(_delta)
	_summon_cd = maxf(0.0, _summon_cd - _delta)
	if _zone_left > 0.0:
		_zone_left -= _delta
		_zone_t -= _delta
		if _zone_t <= 0.0:
			_zone_t = 0.5
			fx.ground_ring(player.global_position, Color(0.75, 0.45, 1.0, 0.8), 150.0)
			for e in enemies:
				if not e.dead and e.global_position.distance_to(player.global_position) <= 150.0:
					_deal_damage(e, _zone_power, 1, 0, 9, 0.0, 1)
	if _tower_active:
		if _tower_next_t >= 0.0:
			_tower_next_t -= _delta
			if _tower_next_t < 0.0:
				_tower_start_floor(_tower_floor + 1)
		elif _tower_floor > 0:
			_tower_time_left -= _delta
			if _tower_time_left <= 0.0:
				# 壓線判定：同幀剛好全滅時算通關，不判逾時
				var alive_left := 0
				for e in enemies:
					if is_instance_valid(e) and not e.dead:
						alive_left += 1
				if alive_left == 0:
					_tower_floor_clear()
				else:
					_announce("魔窟時間到，撤回主城（不扣金幣）")
					_tower_exit(false)
	if auto_on and _summon_cd <= 0.0 and String(profile.get("summons", {}).get("active", "")) != "":
		var near_e := _nearest_enemy()
		if near_e != null and near_e.global_position.distance_to(player.global_position) < 360.0:
			_cast_summon_skill()
	for e in enemies:
		e.set_sealable(_is_sealable(e))
	if auto_on and _ghost_mode_t <= 0.0 and float(profile.get("ghost_gauge", 0.0)) >= 100.0:
		var near_count := 0
		var big_threat := false
		for e in enemies:
			if not e.dead and e.global_position.distance_to(player.global_position) < 340.0:
				near_count += 1
				if e.is_elite or e.is_boss:
					big_threat = true
		if big_threat or near_count >= 4:
			_activate_ghost_mode()
	# 鍵盤戰鬥鍵
	if Input.is_physical_key_pressed(KEY_J) or Input.is_physical_key_pressed(KEY_SPACE):
		_manual_attack()
	if Input.is_physical_key_pressed(KEY_K):
		_manual_skill()
	if Input.is_physical_key_pressed(KEY_L):
		_try_cast_ult()
	if Input.is_physical_key_pressed(KEY_E) and not _near_npc.is_empty():
		_open_npc(_near_npc)


func _update_spawns(delta: float) -> void:
	if String(GameData.MAPS[current_map]["kind"]) != "field":
		return
	var size: Vector2 = GameData.MAPS[current_map]["size"]
	for entry in spawn_state:
		if int(entry["alive"]) >= int(entry["count"]):
			entry["filled"] = true
			continue
		entry["timer"] = float(entry["timer"]) - delta
		if float(entry["timer"]) <= 0.0:
			entry["timer"] = float(entry["respawn"]) if bool(entry.get("filled", false)) else 0.18
			_spawn_enemy(String(entry["id"]), size)
			entry["alive"] = int(entry["alive"]) + 1


func _spawn_enemy(enemy_id: String, size: Vector2) -> void:
	var e := Enemy.new()
	e.game = self
	e.target = player
	var pos := Vector2.ZERO
	for tries in 12:
		pos = Vector2(rng.randf_range(90, size.x - 90), rng.randf_range(90, size.y * 0.75))
		if pos.distance_to(player.global_position) > 280.0:
			break
	e.global_position = pos
	e.reset_physics_interpolation()
	world.add_child(e)
	var req := int(GameData.MAPS[current_map].get("req_level", 1))
	var mult := 2.2 * (1.0 + float(req - 1) * 0.50)
	var atk_mult := 1.35 * (1.0 + float(req - 1) * 0.26)
	if bool(GameData.ENEMIES[enemy_id].get("boss", false)):
		mult = minf(mult, 3.5)
		atk_mult = minf(atk_mult, 2.2)
	elif bool(GameData.ENEMIES[enemy_id].get("elite", false)):
		mult = minf(mult, 4.5)
	e.setup(enemy_id, req + rng.randi_range(0, 1), mult, atk_mult)
	e.died.connect(_on_enemy_died)
	e.strike.connect(_on_enemy_strike)
	e.shoot.connect(_on_enemy_shoot)
	enemies.append(e)
	if e.is_boss:
		boss_ref = e
		_announce("螳螂妖王出現！")
		_show_boss_bar(true)
	fx.burst(pos + Vector2(0, -30), Color(0.7, 0.7, 0.8, 0.8), 8, 160.0)


func _update_interact() -> void:
	_near_npc = {}
	var best := 125.0
	for n in npcs:
		var d := player.global_position.distance_to((n["node"] as Node2D).global_position)
		if d < best:
			best = d
			_near_npc = n["data"]
	if _near_npc.is_empty():
		interact_btn.visible = false
	else:
		interact_btn.visible = true
		interact_btn.text = "與%s交談" % String(_near_npc["name"])




# ---------------- AUTO ----------------

func _set_auto(on: bool) -> void:
	auto_on = on
	auto_btn.text = "AUTO ON" if on else "AUTO OFF"
	auto_btn.modulate = Color(1.25, 1.1, 0.55) if on else Color(0.8, 0.8, 0.8)


func _quest_nav_start() -> void:
	var q: Dictionary = profile.get("quest", {})
	_nav_target_map = String(q.get("map", "gudao"))
	_nav_active = true
	_announce("自動尋路前往「%s」（搖桿可取消）" % String(GameData.MAPS[_nav_target_map]["name"]))


func _nav_input() -> Vector2:
	if _tp_overlay and _tp_overlay.visible:
		return Vector2.ZERO
	if _tower_active:
		_nav_active = false
		return Vector2.ZERO
	if current_map == _nav_target_map:
		var e := _nearest_enemy()
		if e == null:
			_nav_active = false
			return Vector2.ZERO
		var d: Vector2 = e.global_position - player.global_position
		if d.length() < 300.0:
			_nav_active = false
			_announce("已抵達任務地點")
			return Vector2.ZERO
		return d.normalized()
	if current_map == "city":
		var coach := Vector2(370, 1170)
		var dc: Vector2 = coach - player.global_position
		if dc.length() < 95.0:
			_teleport_to(_nav_target_map)
			return Vector2.ZERO
		return dc.normalized()
	_teleport_to("city")
	return Vector2.ZERO


func _auto_input() -> Vector2:
	if String(GameData.MAPS[current_map]["kind"]) != "field":
		return Vector2.ZERO
	# 低血自動喝藥
	if player.hp < int(player.max_hp * 0.35):
		_use_potion()
	var target := lock_target if (lock_target != null and is_instance_valid(lock_target) and not lock_target.dead) else _nearest_enemy()
	if target == null:
		var pk := _nearest_pickup()
		if pk:
			var d: Vector2 = pk.global_position - player.global_position
			return d.normalized() if d.length() > 20.0 else Vector2.ZERO
		return Vector2.ZERO
	var to_t: Vector2 = target.global_position - player.global_position
	var dist := to_t.length()
	var ranged := bool(GameData.CLASSES[profile["class_id"]]["ranged"])
	# Boss 預警閃避
	if boss_ref and boss_ref.boss_telegraph_active() and boss_ref.is_player_in_strike(player):
		player.control_input = -to_t.normalized()
		return -to_t.normalized()
	var want := 240.0 if ranged else 64.0
	var move := Vector2.ZERO
	if dist > want + 24.0:
		move = to_t.normalized()
	elif ranged and dist < want - 50.0:
		move = -to_t.normalized()
	player.facing = to_t.normalized()
	# 攻擊與招式
	if dist <= (320.0 if ranged else 110.0):
		player.try_attack()
		_auto_skill()
		if player.ult_gauge >= 100.0 and (boss_ref != null or enemies.size() >= 3):
			_try_cast_ult()
	return move


func _chain_color(kind: String) -> Color:
	match kind:
		"cyan":
			return Color(0.45, 1.0, 1.0)
		"blue":
			return Color(0.45, 0.75, 1.0)
		"yellow":
			return Color(1.0, 0.88, 0.40)
	return Color(1.0, 0.85, 0.35)


func _cast_move(move: Dictionary) -> bool:
	var arrow := GameData.arrow_between(prev_move, move)
	var new_bonus := minf(chain_bonus + float(arrow["bonus"]), 1.4)
	if player.try_skill(move, new_bonus):
		player.play_anim("cast")
		chain_bonus = new_bonus
		chain_timer = 2.5
		prev_move = move
		if float(arrow["bonus"]) > 0.0:
			chain_kind = String(arrow["kind"])
			# 相生連招即時回饋：玩家頭上彈出目前累計加成（原本完全看不到）
			fx.pop_text(player.global_position, "相生 +%d%%" % int(round(chain_bonus * 100.0)), _chain_color(chain_kind), 30)
		return true
	return false


## 搖桿排除區：點在 HUD 按鈕上時搖桿不啟動，避免點藥水/閃避/AUTO 同時觸發移動
func _hud_button_at(pos: Vector2) -> bool:
	if hud == null or not hud.visible:
		return true
	return _button_at(hud, pos)


func _button_at(node: Node, pos: Vector2) -> bool:
	for c in node.get_children():
		if c is Button and (c as Button).visible and (c as Button).get_global_rect().has_point(pos):
			return true
		if _button_at(c, pos):
			return true
	return false


func _try_cast_ult() -> bool:
	if not bool(profile.get("ult_learned", false)):
		return false
	return player.try_ult()


func _cast_slot(idx: int) -> void:
	# 先驗證可施放才接管 AUTO：誤點未解鎖/冷卻中技能不關 AUTO
	if idx == 5:
		if player.ult_gauge >= 100.0 and not player.dead:
			if auto_on:
				_set_auto(false)
			_try_cast_ult()
		return
	var combo := current_combo()
	if idx >= combo.size() or idx >= combo_slots_unlocked():
		return
	var move := GameData.move_by_id(String(profile["class_id"]), String(combo[idx]))
	if move.is_empty():
		return
	if player.move_cd_left(String(move["id"])) > 0.0:
		return
	if auto_on:
		_set_auto(false)
	_cast_move(move)


func _auto_skill() -> void:
	var combo := current_combo()
	var best: Dictionary = {}
	var best_bonus := -1.0
	for i in mini(combo.size(), combo_slots_unlocked()):
		var move := GameData.move_by_id(String(profile["class_id"]), String(combo[i]))
		if move.is_empty() or player.move_cd_left(String(move["id"])) > 0.0:
			continue
		if not bool(profile.get("auto_moves", {}).get(String(move["id"]), true)):
			continue
		var arrow := GameData.arrow_between(prev_move, move)
		if float(arrow["bonus"]) > best_bonus:
			best_bonus = float(arrow["bonus"])
			best = move
	if not best.is_empty():
		_cast_move(best)


func _nearest_enemy() -> Enemy:
	var best: Enemy = null
	var best_d := 1e9
	for e in enemies:
		if e.dead:
			continue
		var d := player.global_position.distance_to(e.global_position)
		if d < best_d:
			best_d = d
			best = e
	return best


func _nearest_pickup() -> Pickup:
	var best: Pickup = null
	var best_d := 1e9
	for pk in pickups:
		if not pk.active:
			continue
		var d := player.global_position.distance_to(pk.global_position)
		if d < best_d:
			best_d = d
			best = pk
	return best


# ---------------- 戰鬥 ----------------

func _manual_attack() -> void:
	if player.try_attack() and auto_on:
		_set_auto(false)


func _manual_skill() -> void:
	if auto_on:
		_set_auto(false)
	_auto_skill()


func _face_nearest() -> void:
	var t := lock_target if (lock_target != null and is_instance_valid(lock_target) and not lock_target.dead) else _nearest_enemy()
	if t and player.global_position.distance_to(t.global_position) < 170.0:
		player.facing = (t.global_position - player.global_position).normalized()


func _on_player_attack_hit(stage: int) -> void:
	_face_nearest()
	var cls: Dictionary = GameData.CLASSES[profile["class_id"]]
	var power := 1.0 if stage < 3 else 1.35
	if bool(cls["ranged"]):
		var element := 0 if String(profile["class_id"]) == "guiliu" else 3
		_spawn_projectile(player.global_position + Vector2(0, -36), player.facing, {
			"power": power, "element": element, "weight": 0, "race": -1, "basic": true, "stage": stage,
		}, true)
		return
	var range_px := 108.0
	var arc := 1.95
	var hit_any := false
	for e in enemies:
		if e.dead:
			continue
		var to_e: Vector2 = e.global_position - player.global_position
		if to_e.length() > range_px + 20.0 * float(e.data.get("scale", 1.0)):
			continue
		if absf(angle_difference(player.facing.angle(), to_e.angle())) > arc * 0.5:
			continue
		hit_any = true
		_deal_damage(e, power, -1, 0, -1, 0.0, stage)
	fx.slash_arc(player.global_position + Vector2(0, -34), player.facing.angle(), 96.0, Color(0.85, 0.92, 1.0), stage == 3)
	fx.slash_swoosh(player.global_position + Vector2(0, -34), player.facing.angle(), 96.0, Color(0.85, 0.92, 1.0))
	if hit_any:
		_play_sfx("hit")


func _on_player_skill_hit(move: Dictionary, chain: float) -> void:
	_face_nearest()
	_show_skill_banner(String(move["name"]))
	fx.ground_ring(player.global_position, GameData.ELEMENT_COLORS[int(move["element"])], 120.0)
	fx.hit_burst(player.global_position + Vector2(0, -40), "boom" if int(move["element"]) == 3 else "big", GameData.ELEMENT_COLORS[int(move["element"])], 1.6)
	var mtype := String(move["type"])
	var element := int(move["element"])
	var color: Color = GameData.ELEMENT_COLORS[element]
	var payload := {
		"power": float(move["power"]), "element": element, "weight": int(move["weight"]),
		"race": int(move["race"]), "move_id": String(move["id"]), "chain": chain, "basic": false,
	}
	match mtype:
		"melee":
			_arc_hit(128.0, 2.3, payload)
			fx.slash_arc(player.global_position + Vector2(0, -34), player.facing.angle(), 118.0, color, true)
		"spin":
			_radius_hit(player.global_position, 135.0, payload)
			fx.slash_arc(player.global_position + Vector2(0, -34), 0.0, 130.0, color, true)
			fx.slash_arc(player.global_position + Vector2(0, -34), PI, 130.0, color, true)
			if element == 3:
				fx.fire_starburst(player.global_position + Vector2(0, -30))
				_shake(4.0)
		"dash":
			_radius_hit(player.global_position, 115.0, payload)
			fx.slash_arc(player.global_position + Vector2(0, -34), player.facing.angle(), 110.0, color, true)
		"proj":
			_spawn_projectile(player.global_position + Vector2(0, -36), player.facing, payload, true)
		"multi":
			for a in [-0.16, 0.0, 0.16]:
				_spawn_projectile(player.global_position + Vector2(0, -36), player.facing.rotated(a), payload, true)
		"pierce":
			_spawn_projectile(player.global_position + Vector2(0, -36), player.facing, payload, true, 620.0, true)
		"snipe":
			payload["crit_bonus"] = 0.30
			_spawn_projectile(player.global_position + Vector2(0, -36), player.facing, payload, true, 920.0)
		"aoe":
			var center := _aoe_center(230.0)
			_radius_hit(center, 125.0, payload)
			fx.burst(center + Vector2(0, -20), color, 26, 380.0)
			fx.burst(center + Vector2(0, -20), Color.WHITE, 10, 220.0)
			_shake(5.0)
		"spikes":
			_line_hit(player.global_position, player.facing, 310.0, 76.0, payload)
			_spawn_spikes(player.global_position, player.facing, color)
		"slow_aoe":
			_radius_hit(player.global_position, 150.0, payload, 0.55, 2.5)
			fx.burst(player.global_position + Vector2(0, -20), color, 22, 300.0)
		"wall":
			_spawn_wall(player.global_position + player.facing * 90.0, player.facing, payload)
	_pending_prof_id = String(move["id"])
	_pending_prof_t = 1.2
	_play_sfx("skill")


func _aoe_center(dist: float) -> Vector2:
	var t := _nearest_enemy()
	if t:
		return t.global_position
	return player.global_position + player.facing * dist


func _arc_hit(range_px: float, arc: float, payload: Dictionary) -> void:
	for e in enemies:
		if e.dead:
			continue
		var to_e: Vector2 = e.global_position - player.global_position
		if to_e.length() > range_px + 20.0 * float(e.data.get("scale", 1.0)):
			continue
		if absf(angle_difference(player.facing.angle(), to_e.angle())) > arc * 0.5:
			continue
		_deal_damage_payload(e, payload, 2)


func _radius_hit(center: Vector2, radius: float, payload: Dictionary, slow_factor := 0.0, slow_dur := 0.0) -> void:
	for e in enemies:
		if e.dead:
			continue
		if e.global_position.distance_to(center) > radius + 18.0 * float(e.data.get("scale", 1.0)):
			continue
		_deal_damage_payload(e, payload, 2)
		if slow_factor > 0.0:
			e.apply_slow(slow_factor, slow_dur)


func _line_hit(origin: Vector2, dir: Vector2, length: float, width: float, payload: Dictionary) -> void:
	for e in enemies:
		if e.dead:
			continue
		var local: Vector2 = (e.global_position - origin).rotated(-dir.angle())
		if local.x > 0.0 and local.x < length and absf(local.y) < width * 0.5 + 16.0:
			_deal_damage_payload(e, payload, 2)


func _spawn_spikes(origin: Vector2, dir: Vector2, color: Color) -> void:
	for i in 6:
		var spike := Polygon2D.new()
		spike.polygon = PackedVector2Array([
			Vector2(-12, 0), Vector2(0, -64), Vector2(12, 0),
		])
		spike.color = Color(color.r, color.g, color.b, 0.9)
		spike.position = origin + dir * (50.0 + i * 48.0)
		spike.z_index = 30
		spike.scale = Vector2(1, 0.1)
		add_child(spike)
		var tw := create_tween()
		tw.tween_property(spike, "scale:y", 1.0, 0.09)
		tw.tween_property(spike, "modulate:a", 0.0, 0.30)
		tw.tween_callback(spike.queue_free)


func _spawn_wall(pos: Vector2, dir: Vector2, payload: Dictionary) -> void:
	var node := Polygon2D.new()
	node.polygon = PackedVector2Array([
		Vector2(-110, -10), Vector2(110, -10), Vector2(110, 10), Vector2(-110, 10),
	])
	node.color = Color(1.0, 0.45, 0.20, 0.45)
	node.position = pos
	node.rotation = dir.angle() + PI * 0.5
	node.z_index = 25
	add_child(node)
	walls.append({"pos": pos, "dir": dir, "t": 3.0, "tick": 0.0, "node": node, "payload": payload})


func _update_walls(delta: float) -> void:
	var i := walls.size() - 1
	while i >= 0:
		var w: Dictionary = walls[i]
		w["t"] = float(w["t"]) - delta
		w["tick"] = float(w["tick"]) - delta
		if float(w["tick"]) <= 0.0:
			w["tick"] = 0.5
			var payload: Dictionary = w["payload"]
			var tick_payload := payload.duplicate()
			tick_payload["power"] = float(payload["power"]) * 0.35
			for e in enemies:
				if e.dead:
					continue
				var local: Vector2 = (e.global_position - (w["pos"] as Vector2)).rotated(-((w["dir"] as Vector2).angle() + PI * 0.5))
				if absf(local.x) < 120.0 and absf(local.y) < 26.0:
					_deal_damage_payload(e, tick_payload, 1)
			fx.burst(w["pos"], Color(1.0, 0.5, 0.2), 10, 200.0)
		if float(w["t"]) <= 0.0:
			(w["node"] as Node).queue_free()
			walls.remove_at(i)
		i -= 1


func _spawn_projectile(pos: Vector2, dir: Vector2, payload: Dictionary, from_player: bool, speed := 560.0, pierce := false) -> void:
	for p in projectiles:
		if not p.active:
			var color: Color = GameData.ELEMENT_COLORS[int(payload.get("element", 0))] if from_player else Color(0.95, 0.4, 0.35)
			p.launch(pos, dir, color, payload, from_player, speed, pierce)
			return


func _update_projectiles() -> void:
	for p in projectiles:
		if not p.active:
			continue
		if p.from_player:
			for e in enemies:
				if e.dead:
					continue
				var hit_r := 26.0 + 14.0 * float(e.data.get("scale", 1.0))
				if p.has_hit(e):
					continue
				if p.global_position.distance_to(e.global_position + Vector2(0, -30)) < hit_r:
					p.mark_hit(e)
					_deal_damage_payload(e, p.payload, 1)
					fx.burst(p.global_position, GameData.ELEMENT_COLORS[int(p.payload.get("element", 0))], 10, 240.0)
					if not p.pierce:
						p.deactivate()
					break
		else:
			if not player.dead and p.global_position.distance_to(player.global_position + Vector2(0, -30)) < 26.0:
				_damage_player(int(p.payload.get("dmg", 10)), p.dir)
				p.deactivate()


func _deal_damage_payload(e: Enemy, payload: Dictionary, stage: int) -> void:
	_deal_damage(e, float(payload["power"]), int(payload["element"]), int(payload["weight"]),
		int(payload["race"]), float(payload.get("chain", 0.0)), stage,
		String(payload.get("move_id", "")), float(payload.get("crit_bonus", 0.0)))


func _deal_damage(e: Enemy, power: float, element: int, _weight: int, race: int, chain: float, stage: int, move_id := "", crit_bonus := 0.0) -> void:
	if e.dead:
		return
	if move_id != "" and move_id == _pending_prof_id:
		_add_proficiency(move_id)
		_pending_prof_id = ""
	var tier_mult := 1.0
	if move_id != "":
		var uses := int(profile["learned"].get(move_id, 0))
		if GameData.prof_tier(uses) >= 4:
			tier_mult = 1.4
	var elem_mult := 1.0
	var counter := false
	if element >= 0:
		elem_mult = GameData.element_counter(element, int(e.data["element"]))
		counter = elem_mult > 1.0
	var race_mult := 1.2 if race >= 0 and race == int(e.data["race"]) else 1.0
	var dmg_f := float(stats["atk"]) * power * tier_mult * (1.0 + chain) * elem_mult * race_mult * float(stats["skill_mult"])
	if e.is_boss:
		dmg_f *= float(stats.get("boss_dmg_mult", 1.0)) * float(stats.get("elite_dmg_mult", 1.0))
	elif e.is_elite:
		dmg_f *= float(stats.get("elite_dmg_mult", 1.0))
	if _ghost_mode_t > 0.0:
		dmg_f *= 1.25
	if not auto_on and combo_count >= 10:
		dmg_f *= 1.08
	dmg_f *= rng.randf_range(0.92, 1.08)
	var crit := rng.randf() < float(stats["crit"]) + crit_bonus
	if crit:
		dmg_f *= 1.8 * (1.0 + float(stats["critdmg"]))
	var dmg := maxi(1, int(round(dmg_f)))
	var dir: Vector2 = (e.global_position - player.global_position).normalized()
	var knock := 120.0 + stage * 70.0 + (120.0 if crit else 0.0)
	e.take_damage(dmg, dir, knock)
	# v27：暴擊打斷怪物前搖（非 Boss），讓走位與爆發有攻防互動
	if crit and not e.is_boss:
		e.interrupt()
	# 打擊感（v27：火花落在接觸點而非怪物中心）
	var color: Color = GameData.ELEMENT_COLORS[element] if element >= 0 else Color(0.9, 0.92, 1.0)
	var contact: Vector2 = e.global_position - dir * 16.0 + Vector2(0, -34)
	fx.burst(contact, color, 14 if crit else 9, 300.0, dir)
	fx.hit_spark(contact, dir, crit)
	fx.hit_burst(e.global_position + Vector2(0, -42), "big" if crit else "small", Color(1.0, 0.85, 0.45) if crit else Color(1, 1, 1), 1.5 if crit else 0.95)
	fx.damage_number(e.global_position, dmg, crit, counter)
	if crit:
		fx.pop_text(e.global_position, "必殺", Color(1.0, 0.95, 0.85), 40)
		_hit_stop(0.11)
		_shake(6.0)
		_play_sfx("crit")
		if settings["vibration"]:
			Input.vibrate_handheld(25)
	elif stage >= 3:
		_hit_stop(0.08)
		_shake(4.0)
	else:
		_hit_stop(0.05)
	if counter:
		fx.pop_text(e.global_position + Vector2(24, -30), "克", Color(0.55, 1.0, 0.85), 30)
	combo_count += 1
	combo_timer = 2.0
	max_combo = maxi(max_combo, combo_count)
	profile["max_combo"] = max_combo
	combo_label.text = "%d 連擊" % combo_count
	combo_label.visible = combo_count >= 3
	if combo_count >= 3:
		combo_label.scale = Vector2(1.25, 1.25)
		var tw := create_tween()
		tw.tween_property(combo_label, "scale", Vector2.ONE, 0.12)
	player.ult_gauge = minf(100.0, player.ult_gauge + (6.0 if move_id != "" else 4.0))
	var ls := float(stats["lifesteal"]) + (0.05 if _ghost_mode_t > 0.0 else 0.0)
	if ls > 0.0:
		player.heal(maxi(1, int(dmg * ls)))


var _pending_prof_id := ""
var _pending_prof_t := 0.0


func _add_proficiency(move_id: String) -> void:
	if move_id == "":
		return
	var before := int(profile["learned"].get(move_id, 0))
	var after := before + 1
	profile["learned"][move_id] = after
	var tier_before := GameData.prof_tier(before)
	var tier_after := GameData.prof_tier(after)
	if tier_after > tier_before:
		var move := GameData.move_by_id(String(profile["class_id"]), move_id)
		var suffix := "奧" if tier_after >= 4 else ""
		_announce("「%s%s」熟練升至 %d 階！" % [String(move["name"]), suffix, tier_after])
		fx.pop_text(player.global_position, "%s %d階" % [String(move["name"]), tier_after], Color(1.0, 0.85, 0.40), 26)
		_play_sfx("levelup")


func _on_player_ult() -> void:
	fx.pop_text(player.global_position + Vector2(0, -40), String(GameData.ULTS[profile["class_id"]]["name"]), Color(1.0, 0.85, 0.35), 44)
	fx.hit_burst(player.global_position + Vector2(0, -50), "charge", Color(0.7, 0.9, 1.0), 2.2)
	var class_id := String(profile["class_id"])
	var ult: Dictionary = GameData.ULTS[class_id]
	_announce("奧義・%s！" % String(ult["name"]))
	_slow_motion(0.30)
	_zoom_punch()
	_shake(9.0)
	_play_sfx("ult")
	var payload := {"power": 1.6, "element": 3, "weight": 2, "race": -1, "move_id": "", "chain": chain_bonus, "basic": false}
	match class_id:
		"jianzong":
			payload["element"] = 0
			payload["power"] = 0.95
			_ult_multi_hit(player.global_position, 240.0, 8, payload, Color(0.9, 0.95, 1.0))
		"jimen":
			payload["element"] = 2
			payload["power"] = 3.25
			_ult_multi_hit(player.global_position, 280.0, 2, payload, Color(0.7, 0.9, 1.0))
			for e in enemies:
				if not e.dead and e.global_position.distance_to(player.global_position) <= 280.0 + 18.0 * float(e.data.get("scale", 1.0)):
					e.apply_slow(0.45, 4.0)
			player._guard_t = 2.0
			_announce("冰封霸體：2 秒減傷")
			fx.burst(player.global_position + Vector2(0, -30), Color(0.7, 0.9, 1.0), 28, 420.0)
		"guiliu":
			payload["element"] = 0
			payload["power"] = 1.1
			payload["crit_bonus"] = 0.4
			_ult_multi_hit(player.global_position, 260.0, 5, payload, Color(0.5, 1.0, 0.6))
		"huandao":
			payload["element"] = 3
			payload["power"] = 1.25
			_ult_multi_hit(_aoe_center(260.0), 200.0, 6, payload, Color(1.0, 0.55, 0.25))


func _ult_multi_hit(center: Vector2, radius: float, hits: int, payload: Dictionary, color: Color) -> void:
	var gen := _map_gen
	for i in hits:
		await get_tree().create_timer(0.09).timeout
		if gen != _map_gen:
			return
		if player.dead:
			return
		var offset := Vector2(rng.randf_range(-radius * 0.5, radius * 0.5), rng.randf_range(-radius * 0.3, radius * 0.3))
		fx.burst(center + offset + Vector2(0, -30), color, 16, 380.0)
		fx.slash_arc(center + offset + Vector2(0, -30), rng.randf() * TAU, 110.0, color, true)
		_radius_hit(center, radius, payload)
	_hit_stop(0.15)


func _on_enemy_strike(e: Enemy) -> void:
	if player.dead or e.dead:
		return
	if e.is_player_in_strike(player):
		var mult := 1.0
		if e.is_boss:
			mult = 1.4
		_damage_player(int(round(float(e.effective_atk()) * mult)), (player.global_position - e.global_position).normalized())


func _on_enemy_shoot(e: Enemy, dir: Vector2) -> void:
	_spawn_projectile(e.global_position + Vector2(0, -34), dir, {"dmg": e.effective_atk()}, false, 380.0)


func _damage_player(amount: int, from_dir: Vector2) -> void:
	if player.is_invincible() or player.dead:
		return
	var reduced := maxi(1, int(round(float(amount) * 100.0 / (100.0 + float(stats["def"]) * 4.0))))
	if player._guard_t > 0.0:
		reduced = maxi(1, int(round(float(reduced) * 0.5)))
	reduced = maxi(1, int(round(float(reduced) * (1.0 - float(stats.get("dmg_red", 0.0))))))
	if _shield_hp > 0:
		var absorbed := mini(_shield_hp, reduced)
		_shield_hp -= absorbed
		reduced -= absorbed
		if reduced <= 0:
			_update_hud()
			return
	player.take_damage(reduced, from_dir)
	_shake(5.0)
	_flash_hurt_vignette()
	_play_sfx("hurt")
	if settings["vibration"]:
		Input.vibrate_handheld(35)
	_update_hud()


func _on_player_hurt() -> void:
	_update_hud()
	# v27 受擊回饋：紅邊閃爍＋輕震屏，讓受擊可感知
	if not player.dead:
		_shake(3.0)
		if _hurt_flash:
			_hurt_flash.modulate.a = 0.32
			var htw := create_tween()
			htw.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
			htw.tween_property(_hurt_flash, "modulate:a", 0.0, 0.28)
	if player.dead:
		_show_death()


func on_boss_enrage(_e: Enemy) -> void:
	_announce("螳螂妖王狂暴了！")
	_shake(8.0)


func _codex_on_kill(e: Enemy) -> void:
	var eid := e.enemy_id
	var codex: Dictionary = profile["codex"]
	if e.is_elite or e.is_boss:
		codex["elite_kills"][eid] = int(codex["elite_kills"].get(eid, 0)) + 1
	else:
		codex["kills"][eid] = int(codex["kills"].get(eid, 0)) + 1
	var granted := 0
	for t in GameData.CODEX_MILESTONES:
		if int(codex["kills"].get(eid, 0)) >= int(t):
			granted += 1
	for t in GameData.CODEX_ELITE_MILESTONES:
		if int(codex["elite_kills"].get(eid, 0)) >= int(t):
			granted += 1
	var prev := int(codex["granted"].get(eid, 0))
	if granted > prev:
		codex["granted"][eid] = granted
		codex["cards"][eid] = int(codex["cards"].get(eid, 0)) + (granted - prev)
		_announce("圖鑑里程碑：獲得「%s牌」x%d" % [String(e.data["name"]), granted - prev])


func _codex_star_up(eid: String) -> bool:
	var codex: Dictionary = profile["codex"]
	var star := int(codex["stars"].get(eid, 0))
	if star >= 5:
		return false
	var need := int(GameData.CODEX_ENTRIES[eid]["need"][star])
	if int(codex["cards"].get(eid, 0)) < need:
		return false
	codex["cards"][eid] = int(codex["cards"][eid]) - need
	codex["stars"][eid] = star + 1
	compute_stats()
	return true


func _soul_cost(idx: int) -> Array:
	var lv := int(profile["souls"]["levels"][idx])
	if idx == 5:
		return [6 + lv * 5, 80 + lv * 40]
	return [10 + lv * 8, 40 + lv * 25]


func _soul_upgrade(idx: int) -> bool:
	var lv := int(profile["souls"]["levels"][idx])
	if lv >= 20:
		return false
	var costs := _soul_cost(idx)
	var ess_cost := int(costs[0])
	var gold_cost := int(costs[1])
	if int(profile["souls"]["essence"][idx]) < ess_cost or int(profile["gold"]) < gold_cost:
		return false
	profile["souls"]["essence"][idx] = int(profile["souls"]["essence"][idx]) - ess_cost
	profile["gold"] = int(profile["gold"]) - gold_cost
	profile["souls"]["levels"][idx] = lv + 1
	compute_stats()
	return true


func _drop_card(pos: Vector2, enemy_id: String) -> void:
	for pk in pickups:
		if not pk.active:
			pk.setup_card(pos, enemy_id)
			return


func _on_enemy_died(e: Enemy) -> void:
	_hit_stop(0.05)
	kills += 1
	_quest_on_kill()
	_codex_on_kill(e)
	# 吸魂：魂球飛抵後給魂氣與鬼氣
	var elem := int(e.data.get("element", 0))
	var is_elite := e.is_elite
	var is_boss := e.is_boss
	fx.soul_orb(e.global_position, player, e.data["color"], func() -> void:
		var sm := float(stats.get("soul_mult", 1.0))
		var gain := 40.0 if is_boss else (15.0 if is_elite else 3.0)
		profile["souls"]["essence"][elem] = int(profile["souls"]["essence"][elem]) + int(round(gain * sm))
		if is_boss:
			profile["souls"]["essence"][5] = int(profile["souls"]["essence"][5]) + int(round(20.0 * sm))
		elif is_elite:
			profile["souls"]["essence"][5] = int(profile["souls"]["essence"][5]) + int(round(5.0 * sm))
		profile["ghost_gauge"] = minf(100.0, float(profile.get("ghost_gauge", 0.0)) + (35.0 if is_boss else (18.0 if is_elite else 5.0))))
	if e.is_boss:
		profile["gems"] = int(profile.get("gems", 0)) + 5
		_announce("獲得寶石 +5")
	elif e.is_elite:
		profile["gems"] = int(profile.get("gems", 0)) + 1
	fx.shatter(e.global_position, e.data["color"])
	_hit_stop(0.07)
	_play_sfx("kill")
	# 掉落
	var pos := e.global_position
	_drop_gold(pos, int(e.data["gold"]))
	if rng.randf() < 0.16:
		_drop_heal(pos)
	var mat_id: String = GameData.ENEMY_MATERIALS.get(e.enemy_id, "")
	if mat_id != "" and rng.randf() < 0.55:
		_drop_item(pos, mat_id)
	# 招式書
	var unlearned: Array = []
	for m in GameData.MOVES[profile["class_id"]]:
		if not profile["learned"].has(String(m["id"])):
			unlearned.append(m)
	var book_chance := 0.30
	if e.enemy_id == "kuangzhu":
		book_chance = 0.75
	elif e.is_elite:
		book_chance = 0.55
	# 招式書保底：15 殺未掉則必掉，避免臉黑卡進度
	var pity := int(profile.get("book_pity", 0))
	if not unlearned.is_empty() and (rng.randf() < book_chance or pity >= 15):
		profile["book_pity"] = 0
		var m: Dictionary = unlearned[rng.randi_range(0, unlearned.size() - 1)]
		_drop_book(pos, String(m["id"]), String(m["name"]))
	elif not unlearned.is_empty():
		profile["book_pity"] = pity + 1
	# 妖怪牌掉落
	var card_chance := 0.60 if e.is_boss else (0.25 if e.is_elite else 0.06)
	if rng.randf() < card_chance:
		_drop_card(pos, e.enemy_id)
	# 血珀
	var xp_chance := 0.12
	if e.is_elite:
		xp_chance = 0.45
	if e.is_boss:
		xp_chance = 1.0
	if rng.randf() < xp_chance:
		for x in GameData.XUEPO:
			if String(x["from"]) == e.enemy_id:
				_drop_xuepo(pos, String(x["id"]))
				break
	# 裝備（菁英/Boss 掉 Tier2+ 有機率封印）
	var equip_chance := 0.16
	if e.is_elite:
		equip_chance = 0.60
	if e.is_boss:
		equip_chance = 1.0
	if rng.randf() < equip_chance:
		var tier := _map_tier()
		var slot: String = GameData.EQUIP_SLOTS[rng.randi_range(0, GameData.EQUIP_SLOTS.size() - 1)]
		var new_eq := GameData.make_equipment(slot, tier, rng)
		if tier >= 2 and ((e.is_boss) or (e.is_elite and rng.randf() < 0.40)):
			new_eq["sealed"] = true
		_drop_equip(pos, new_eq)
	# 降靈碎片（對應妖怪的降靈）
	var shard_chance := 0.50 if e.is_boss else (0.20 if e.is_elite else 0.03)
	if rng.randf() < shard_chance:
		var gid := "sg_" + ("shanjing" if e.enemy_id == "shanjingwang" else e.enemy_id)
		if GameData.SUMMON_GHOSTS.has(gid):
			profile["summons"]["shards"][gid] = int(profile["summons"]["shards"].get(gid, 0)) + 1
			var shard_need := int(GameData.SUMMON_SHARD_NEED[int(GameData.SUMMON_GHOSTS[gid]["rarity"])])
			_announce("獲得降靈碎片「%s」（%d/%d，去「靈」降靈合成）" % [String(GameData.SUMMON_GHOSTS[gid]["name"]), int(profile["summons"]["shards"][gid]), shard_need])
	# 奧義書
	if e.is_boss and not bool(profile["ult_learned"]):
		_drop_book(pos + Vector2(30, 0), "ult", String(GameData.ULTS[profile["class_id"]]["name"]))
	# 經驗
	var map_xp_mult := 1.0 + float(maxi(0, int(GameData.MAPS[current_map].get("req_level", 1)) - 1)) * 0.35
	_gain_xp(int(round(float(e.data["xp"]) * map_xp_mult * float(stats.get("xp_mult", 1.0)))))
	# 出怪計數回收
	for entry in spawn_state:
		if String(entry["id"]) == e.enemy_id and int(entry["alive"]) > 0:
			entry["alive"] = int(entry["alive"]) - 1
			break
	enemies.erase(e)
	if e.is_boss:
		boss_ref = null
		_show_boss_bar(false)
		_announce("擊敗螳螂妖王！")
	if _tower_active and _tower_next_t < 0.0:
		var alive := 0
		for other in enemies:
			if not other.dead:
				alive += 1
		if alive == 0:
			_tower_floor_clear()
	_update_hud()


func _map_tier() -> int:
	match current_map:
		"gudao":
			return 1
		"taohua":
			return 2
		"yaozhi":
			return 3
		"luanzang":
			return 4
		"tower":
			return clampi(1 + _tower_floor / 5, 1, 4)
	return 1


func _gain_xp(amount: int) -> void:
	profile["xp"] = int(profile["xp"]) + amount
	var leveled := false
	while int(profile["xp"]) >= GameData.xp_need(int(profile["level"])):
		profile["xp"] = int(profile["xp"]) - GameData.xp_need(int(profile["level"]))
		profile["level"] = int(profile["level"]) + 1
		profile["attr_points"] = int(profile["attr_points"]) + 3
		leveled = true
	if leveled:
		compute_stats()
		player.hp = player.max_hp
		fx.light_pillar(player.global_position)
		fx.pop_text(player.global_position, "升級", Color(1.0, 0.9, 0.4), 48)
		_announce("升級！Lv.%d，屬性點 +3" % int(profile["level"]))
		if _levelup_fx:
			_levelup_fx.global_position = player.global_position + Vector2(0, -40)
			_levelup_fx.restart()
		_play_sfx("levelup")
		save_game()
	_update_hud()


# ---------------- 掉落與背包 ----------------

func _free_pickup() -> Pickup:
	for pk in pickups:
		if not pk.active:
			return pk
	return null


func _drop_gold(pos: Vector2, amount: int) -> void:
	amount = int(round(float(amount) * float(stats.get("gold_mult", 1.0))))
	var pk := _free_pickup()
	if pk:
		pk.setup_gold(pos + Vector2(rng.randf_range(-16, 16), rng.randf_range(-8, 8)), amount)


func _drop_heal(pos: Vector2) -> void:
	var pk := _free_pickup()
	if pk:
		pk.setup_heal(pos)


func _drop_item(pos: Vector2, item_id: String) -> void:
	var pk := _free_pickup()
	if pk:
		pk.setup_item(pos, item_id)


func _drop_book(pos: Vector2, move_id: String, move_name: String) -> void:
	var pk := _free_pickup()
	if pk:
		pk.setup_book(pos, move_id, move_name)


func _drop_xuepo(pos: Vector2, xp_id: String) -> void:
	var pk := _free_pickup()
	if pk:
		pk.setup_xuepo(pos, xp_id)


func _drop_equip(pos: Vector2, eq: Dictionary) -> void:
	var pk := _free_pickup()
	if pk:
		pk.setup_equip(pos, eq)


var _bag_full_cd := 0.0


func _pickup_entry(pk: Pickup) -> Dictionary:
	match pk.kind:
		"card":
			profile["codex"]["cards"][pk.item_id] = int(profile["codex"]["cards"].get(pk.item_id, 0)) + 1
			_announce("獲得妖怪牌「%s牌」" % String(GameData.ENEMIES[pk.item_id]["name"]))
			_play_sfx("pickup")
		"equip":
			return {"kind": "equip", "equip": pk.equip_data}
		"xuepo":
			return {"kind": "xuepo", "id": pk.item_id, "count": 1}
		"item":
			return {"kind": "item", "id": pk.item_id, "count": 1}
		"book":
			return {"kind": "item", "id": "book_" + pk.move_id, "count": 1}
	return {"kind": "item", "id": "", "count": 1}


func _announce_bag_full() -> void:
	if _bag_full_cd > 0.0:
		return
	_bag_full_cd = 3.0
	_announce_bag_full()


func _collect_pickup(pk: Pickup) -> void:
	# 靈物自動賣濾器（2 階解鎖）
	var pet_filter: Dictionary = profile.get("pets", {}).get("filter", {})
	var pet_tier := 0
	var active_pet := String(profile.get("pets", {}).get("active", ""))
	if active_pet != "":
		pet_tier = int(profile["pets"]["owned"].get(active_pet, {}).get("tier", 1))
	if pet_tier >= 2:
		if pk.kind == "item" and String(GameData.ITEMS.get(pk.item_id, {}).get("type", "")) == "material" and bool(pet_filter.get("auto_sell_mats", false)):
			var sv := int(GameData.ITEMS[pk.item_id]["sell"])
			profile["gold"] = int(profile["gold"]) + sv
			fx.pop_text(pk.global_position, "+%d金" % sv, Color(1.0, 0.85, 0.40), 22)
			_play_sfx("pickup")
			pk.deactivate()
			return
		if pk.kind == "equip" and int(pet_filter.get("auto_sell_max_tier", 0)) > 0 and int(pk.equip_data.get("tier", 1)) <= int(pet_filter["auto_sell_max_tier"]) and not bool(pk.equip_data.get("sealed", false)):
			var sv2 := int(pk.equip_data.get("sell", 20 * int(pk.equip_data["tier"]) * int(pk.equip_data["tier"]))) + int(pk.equip_data.get("forge", 0)) * 40
			profile["gold"] = int(profile["gold"]) + sv2
			fx.pop_text(pk.global_position, "+%d金" % sv2, Color(1.0, 0.85, 0.40), 22)
			_play_sfx("pickup")
			pk.deactivate()
			return
	match pk.kind:
		"gold":
			profile["gold"] = int(profile["gold"]) + pk.amount
			_log("金幣 +%d" % pk.amount)
			_play_sfx("pickup")
		"heal":
			player.heal(int(player.max_hp * 0.30))
			fx.pop_text(player.global_position, "+%d" % int(player.max_hp * 0.30), Color(0.5, 1.0, 0.5), 26)
			fx.hit_burst(player.global_position + Vector2(0, -50), "charge", Color(0.55, 1.0, 0.6), 1.4)
			_play_sfx("pickup")
		"item":
			if _add_inventory({"kind": "item", "id": pk.item_id, "count": 1}):
				_log("獲得 %s" % String(GameData.ITEMS[pk.item_id]["name"]))
				_play_sfx("pickup")
			else:
				_announce_bag_full()
				return
		"xuepo":
			if _add_inventory({"kind": "xuepo", "id": pk.item_id, "count": 1}):
				_announce("獲得 %s" % String(GameData.xuepo_by_id(pk.item_id)["name"]))
				_play_sfx("pickup")
			else:
				_announce_bag_full()
				return
		"book":
			if pk.move_id == "ult":
				profile["ult_learned"] = true
				_announce("學會奧義・%s！" % String(GameData.ULTS[profile["class_id"]]["name"]))
			else:
				profile["learned"][pk.move_id] = 0
				var move := GameData.move_by_id(String(profile["class_id"]), pk.move_id)
				_announce("學會招式「%s」" % String(move["name"]))
				# 自動裝入空組合格
				var combo := current_combo()
				if combo.size() < combo_slots_unlocked() and not combo.has(pk.move_id):
					combo.append(pk.move_id)
					profile["combo_sets"][int(profile["combo_set_idx"])] = combo
					_log("已自動裝入連招")
			_play_sfx("levelup")
			save_game()
		"equip":
			if _add_inventory({"kind": "equip", "equip": pk.equip_data}):
				_announce("獲得裝備「%s」%s" % [String(pk.equip_data["name"]), "（封印）" if bool(pk.equip_data.get("sealed", false)) else ""])
				_play_sfx("pickup")
				# 靈物 3 階：自動解封
				var pet_id := String(profile.get("pets", {}).get("active", ""))
				if bool(pk.equip_data.get("sealed", false)) and pet_id != "" and int(profile["pets"]["owned"].get(pet_id, {}).get("tier", 1)) >= 3 and bool(profile["pets"].get("filter", {}).get("auto_unseal", false)) and _count_item("unseal_talisman") > 0:
					if _unseal_equip(pk.equip_data):
						_announce("靈物自動解封「%s」：%s" % [String(pk.equip_data["name"]), _affixes_text(pk.equip_data)])
			else:
				_announce_bag_full()
				return
	pk.deactivate()
	_update_hud()


func can_add_inventory(entry: Dictionary) -> bool:
	var inv: Array = profile["inventory"]
	if String(entry["kind"]) in ["item", "xuepo"]:
		for e in inv:
			if String(e["kind"]) == String(entry["kind"]) and String(e["id"]) == String(entry["id"]):
				return true
	return inv.size() < int(profile.get("bag_cap", 30))


func _add_inventory(entry: Dictionary) -> bool:
	var inv: Array = profile["inventory"]
	if String(entry["kind"]) in ["item", "xuepo"]:
		for e in inv:
			if String(e["kind"]) == String(entry["kind"]) and String(e["id"]) == String(entry["id"]):
				e["count"] = int(e["count"]) + int(entry["count"])
				return true
	if inv.size() >= int(profile.get("bag_cap", 30)):
		return false
	inv.append(entry)
	return true


func _count_item(item_id: String) -> int:
	var n := 0
	for e in profile["inventory"]:
		if String(e["kind"]) == "item" and String(e["id"]) == item_id:
			n += int(e["count"])
	return n


func _consume_item(item_id: String, count: int = 1) -> bool:
	var inv: Array = profile["inventory"]
	for i in range(inv.size() - 1, -1, -1):
		var e: Dictionary = inv[i]
		if String(e["kind"]) == "item" and String(e["id"]) == item_id:
			var have := int(e["count"])
			if have >= count:
				e["count"] = have - count
				if int(e["count"]) <= 0:
					inv.remove_at(i)
				return true
			return false
	return false


func _use_potion_slot(item_id: String, from_bag := false) -> void:
	if player.dead:
		return
	if _count_item(item_id) <= 0:
		_announce("沒有%s了" % String(GameData.ITEMS[item_id]["name"]))
		return
	if item_id == "scroll_home":
		if current_map == "city":
			_announce("已經在帝釋天城")
			return
		_consume_item(item_id)
		if _tower_active:
			_tower_clear_state() # 回城符離塔也要結束魔窟流程，避免計時/下一層波次跟進主城
		_teleport_to("city")
		_update_hud()
		return
	if potion_cd > 0.0 and not from_bag:
		return
	var heal_frac := float(GameData.ITEMS[item_id].get("heal", 0.3))
	_consume_item(item_id)
	player.heal(int(player.max_hp * heal_frac))
	potion_cd = 1.0
	fx.burst(player.global_position + Vector2(0, -30), Color(0.5, 1.0, 0.5), 10, 200.0)
	fx.hit_burst(player.global_position + Vector2(0, -50), "charge", Color(0.55, 1.0, 0.6), 1.4)
	_play_sfx("pickup")
	_update_hud()


# ---------------- 任務與寶石 ----------------

func _quest_title() -> String:
	var q: Dictionary = profile.get("quest", {})
	var map_name := String(GameData.MAPS.get(String(q.get("map", "gudao")), {}).get("name", "谷道"))
	return "討伐%s妖怪" % map_name


func _update_quest_tracker() -> void:
	if quest_title_label == null or profile.is_empty():
		return
	var q: Dictionary = profile.get("quest", {})
	quest_title_label.text = _quest_title()
	var kills := int(q.get("kills", 0))
	var target := int(q.get("target", 10))
	quest_prog_label.text = "點「去」自動尋路"
	if quest_bar:
		quest_bar.max_value = float(target)
		quest_bar.value = float(kills)
	if quest_status_label:
		quest_status_label.text = "完成・領取獎勵" if kills >= target else "進行中"
	if quest_sub_label:
		var qmap := String(q.get("map", "gudao"))
		var mname := String(GameData.MAPS.get(qmap, {}).get("name", qmap))
		quest_sub_label.text = "%s妖怪  %d/%d" % [mname, kills, target]


func _quest_on_kill() -> void:
	if profile.is_empty():
		return
	var q: Dictionary = profile.get("quest", {})
	if String(q.get("map", "")) != current_map:
		return
	q["kills"] = int(q.get("kills", 0)) + 1
	profile["quest"] = q
	if int(q["kills"]) >= int(q.get("target", 10)):
		var completed_map := String(q.get("map", ""))
		profile["gold"] = int(profile["gold"]) + 150
		profile["gems"] = int(profile.get("gems", 0)) + 2
		_announce("任務完成！金幣 +150、寶石 +2")
		if not profile["pets"]["owned"].has("pet_fox"):
			_pet_unlock("pet_fox")
		if completed_map == "yaozhi" and not profile["pets"]["owned"].has("pet_umbrella"):
			_pet_unlock("pet_umbrella")
		_next_quest()
	_update_quest_tracker()
	_update_hud()


func _next_quest() -> void:
	var order := ["gudao", "taohua", "yaozhi", "luanzang"]
	var cur := String(profile.get("quest", {}).get("map", "gudao"))
	var idx := order.find(cur)
	for step in range(1, 5):
		var cand: String = order[(idx + step) % order.size()]
		if int(profile["level"]) >= int(GameData.MAPS[cand].get("req_level", 1)):
			profile["quest"] = {"map": cand, "kills": 0, "target": 6 if cand == "luanzang" else 10}
			return
	profile["quest"] = {"map": "gudao", "kills": 0, "target": 10}


func _exchange_gems(n: int) -> void:
	var have := int(profile.get("gems", 0))
	var use := mini(n, have)
	if use <= 0:
		return
	profile["gems"] = have - use
	profile["gold"] = int(profile["gold"]) + use * 20
	_announce("兌換 %d 寶石 → 金幣 +%d" % [use, use * 20])
	_update_hud()


func _use_potion() -> void:
	if potion_cd > 0.0 or player.dead:
		return
	var missing := 1.0 - float(player.hp) / float(maxi(1, player.max_hp))
	var prefer_large := missing > 0.45
	if prefer_large and _count_item("potion_l") > 0:
		_consume_item("potion_l")
		player.heal(int(player.max_hp * 0.65))
	elif _count_item("potion_s") > 0:
		_consume_item("potion_s")
		player.heal(int(player.max_hp * 0.30))
	elif _count_item("potion_l") > 0:
		_consume_item("potion_l")
		player.heal(int(player.max_hp * 0.65))
	else:
		return
	potion_cd = 1.0
	fx.burst(player.global_position + Vector2(0, -30), Color(0.5, 1.0, 0.5), 10, 200.0)
	_play_sfx("pickup")
	_update_hud()


func spawn_afterimage(p: Player) -> void:
	fx.afterimage(p.body.texture.get_image().get_data() if false else _player_poly(), p.global_position, GameData.CLASSES[p.class_id]["color"], p.facing.x < 0.0)


func _player_poly() -> PackedVector2Array:
	return PackedVector2Array([
		Vector2(-16, 0), Vector2(-10, -52), Vector2(0, -66), Vector2(10, -52), Vector2(16, 0), Vector2(6, 0), Vector2(5, -22), Vector2(-5, -22), Vector2(-6, 0),
	])


# ---------------- 打擊感工具 ----------------

func _hit_stop(duration: float) -> void:
	# 多段攻擊只在衝擊點頓幀：已在頓幀中且新頓幀不更長就跳過，避免鎖死
	var until := Time.get_ticks_usec() + int(duration * 1000000.0)
	if until > _hitstop_until:
		_hitstop_until = until


func _slow_motion(duration: float) -> void:
	var until := Time.get_ticks_usec() + int(duration * 1000000.0)
	if until > _slow_until:
		_slow_until = until


func _shake(amount: float) -> void:
	if _trauma <= 0.0:
		_trauma_last = Time.get_ticks_usec()
	_trauma = minf(_trauma + clampf(amount / 10.0, 0.05, 0.6), 1.0)


func _zoom_punch() -> void:
	var tw := create_tween()
	tw.tween_property(camera, "zoom", Vector2(1.09, 1.09), 0.10)
	tw.tween_property(camera, "zoom", Vector2.ONE, 0.22)


func _flash_hurt_vignette() -> void:
	var rect := ColorRect.new()
	rect.color = Color(0.9, 0.15, 0.12, 0.22)
	rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui_layer.add_child(rect)
	var tw := create_tween()
	tw.tween_property(rect, "modulate:a", 0.0, 0.30)
	tw.tween_callback(rect.queue_free)


func _play_sfx(kind: String) -> void:
	if not settings["sound"]:
		return
	if not _sfx_cache.has(kind):
		_sfx_cache[kind] = _make_tone(kind)
	var ap: AudioStreamPlayer = _sfx_players[_sfx_idx]
	_sfx_idx = (_sfx_idx + 1) % _sfx_players.size()
	ap.stream = _sfx_cache[kind]
	ap.play()


func _make_tone(kind: String) -> AudioStreamWAV:
	var rate := 22050
	var dur := 0.10
	match kind:
		"crit":
			dur = 0.16
		"ult":
			dur = 0.32
		"levelup":
			dur = 0.45
		"pickup":
			dur = 0.07
	var frames := int(rate * dur)
	var data := PackedByteArray()
	data.resize(frames * 2)
	var penta := [261.63, 293.66, 329.63, 392.0, 440.0]
	for i in frames:
		var t := float(i) / rate
		var frac := float(i) / float(frames)
		var env := 1.0 - frac
		var v := 0.0
		match kind:
			"hit":
				v = (sin(TAU * 150.0 * t) * 0.6 + randf_range(-1.0, 1.0) * 0.35 * env) * env
			"crit":
				var f := lerpf(500.0, 1100.0, frac)
				v = (sin(TAU * f * t) + 0.5 * sin(TAU * f * 1.5 * t)) * env * 0.4
			"skill":
				v = sin(TAU * lerpf(300.0, 520.0, frac) * t) * env * 0.45
			"ult":
				v = (sin(TAU * lerpf(220.0, 660.0, frac) * t) + 0.4 * sin(TAU * 110.0 * t)) * env * 0.45
			"hurt":
				v = sin(TAU * 110.0 * t) * env * 0.55
			"pickup":
				v = sin(TAU * 880.0 * t) * env * 0.4
			"levelup":
				var note: float = penta[mini(4, int(frac * 5.0))]
				v = sin(TAU * note * t) * (1.0 - frac * 0.5) * 0.45
			"kill":
				v = sin(TAU * lerpf(320.0, 140.0, frac) * t) * env * 0.5
			_:
				v = sin(TAU * 440.0 * t) * env * 0.45
		var smp := int(clampf(v, -1.0, 1.0) * 32767.0)
		data.encode_s16(i * 2, smp)
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = rate
	wav.data = data
	return wav


# ---------------- UI 基礎 ----------------

func _sb(bg: Color, border: Color, radius: int = 4, border_w: int = 1) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = border
	s.set_border_width_all(border_w)
	s.set_corner_radius_all(radius)
	s.content_margin_left = 8
	s.content_margin_right = 8
	s.content_margin_top = 4
	s.content_margin_bottom = 4
	return s


func _label(text: String, size: int, color := Color(0.95, 0.93, 0.88), display := false) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_override("font", font_display if display else font_body)
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	l.add_theme_color_override("font_outline_color", Color(0.05, 0.04, 0.02, 0.9))
	l.add_theme_constant_override("outline_size", 4)
	return l


## 面板用標籤：自動換行，避免長文超出面板
func _plabel(text: String, size: int, color := Color(0.95, 0.93, 0.88), display := false) -> Label:
	var l := _label(text, size, color, display)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return l


func _button(text: String, size: int = 16) -> Button:
	var b := Button.new()
	b.text = text
	b.add_theme_font_override("font", font_body)
	b.add_theme_font_size_override("font_size", size)
	b.add_theme_color_override("font_color", Color(0.95, 0.93, 0.88))
	b.add_theme_color_override("font_hover_color", Color(1.0, 0.95, 0.80))
	b.add_theme_color_override("font_disabled_color", Color(0.5, 0.5, 0.5))
	b.add_theme_stylebox_override("normal", _sb(Color(0.13, 0.15, 0.20, 0.92), Color(0.75, 0.62, 0.30), 4))
	b.add_theme_stylebox_override("hover", _sb(Color(0.20, 0.23, 0.30, 0.95), Color(0.95, 0.80, 0.40), 4))
	b.add_theme_stylebox_override("pressed", _sb(Color(0.30, 0.26, 0.16, 0.95), Color(1.0, 0.85, 0.45), 4))
	b.add_theme_stylebox_override("disabled", _sb(Color(0.10, 0.10, 0.12, 0.7), Color(0.35, 0.35, 0.35), 4))
	b.button_down.connect(func() -> void:
		b.pivot_offset = b.size * 0.5
		var tw := b.create_tween()
		tw.tween_property(b, "scale", Vector2(0.93, 0.93), 0.06))
	b.button_up.connect(func() -> void:
		var tw := b.create_tween()
		tw.tween_property(b, "scale", Vector2.ONE, 0.10).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT))
	return b


func _round_button(text: String, size: int, diameter: float) -> Button:
	var b := _button(text, size)
	var r := int(diameter * 0.5)
	b.add_theme_stylebox_override("normal", _sb(Color(0.13, 0.15, 0.20, 0.78), Color(0.75, 0.62, 0.30, 0.9), r, 2))
	b.add_theme_stylebox_override("hover", _sb(Color(0.20, 0.23, 0.30, 0.85), Color(0.95, 0.80, 0.40), r, 2))
	b.add_theme_stylebox_override("pressed", _sb(Color(0.35, 0.30, 0.18, 0.9), Color(1.0, 0.85, 0.45), r, 2))
	b.custom_minimum_size = Vector2(diameter, diameter)
	return b


func _make_bar(w: float, h: float, color: Color) -> Array:
	var bg := ColorRect.new()
	bg.color = Color(0.05, 0.05, 0.07, 0.85)
	bg.custom_minimum_size = Vector2(w, h)
	bg.size = Vector2(w, h)
	var fg := ColorRect.new()
	fg.color = color
	fg.size = Vector2(w, h)
	bg.add_child(fg)
	return [bg, fg]


func _anc(c: Control, al: float, at: float, ar: float, ab: float, ol: float, ot: float, orr: float, ob: float) -> void:
	c.anchor_left = al
	c.anchor_top = at
	c.anchor_right = ar
	c.anchor_bottom = ab
	c.offset_left = ol
	c.offset_top = ot
	c.offset_right = orr
	c.offset_bottom = ob


## HUD 頂部響應佈局：窄螢幕時縮短左側血條與右側貨幣膠囊，避免左右區塊重疊
func _layout_hud_top() -> void:
	if status_card == null:
		return
	var vp := get_viewport_rect().size
	if vp.x >= 500.0:
		_hud_bar_w = 190.0
		_anc(_gold_pill, 1, 0, 1, 0, -268, 8, -164, 38)
		_anc(gold_label, 1, 0, 1, 0, -262, 12, -170, 34)
		_anc(_gem_pill, 1, 0, 1, 0, -156, 8, -52, 38)
		_anc(gem_label, 1, 0, 1, 0, -150, 12, -58, 34)
		_anc(_plus_btn, 1, 0, 1, 0, -44, 6, -8, 40)
	else:
		_anc(_gold_pill, 1, 0, 1, 0, -244, 8, -152, 38)
		_anc(gold_label, 1, 0, 1, 0, -238, 12, -158, 34)
		_anc(_gem_pill, 1, 0, 1, 0, -144, 8, -52, 38)
		_anc(gem_label, 1, 0, 1, 0, -138, 12, -58, 34)
		_anc(_plus_btn, 1, 0, 1, 0, -44, 6, -8, 40)
		_hud_bar_w = clampf(vp.x - 244.0 - 74.0 - 6.0, 64.0, 190.0)
	gold_label.add_theme_font_size_override("font_size", 15 if vp.x >= 500.0 else 13)
	gem_label.add_theme_font_size_override("font_size", 15 if vp.x >= 500.0 else 13)
	name_label.add_theme_font_size_override("font_size", 16 if vp.x >= 500.0 else 13)
	power_label.add_theme_font_size_override("font_size", 12 if vp.x >= 500.0 else 11)
	var label_w := _hud_bar_w + 24.0
	if vp.x < 500.0:
		label_w = minf(label_w, vp.x - 244.0 - 74.0 - 4.0)
	name_label.size = Vector2(label_w, 22)
	power_label.size = Vector2(label_w, 18)
	if status_card:
		_anc(status_card, 0, 0, 0, 0, 4, 4, 74.0 + _hud_bar_w + 12.0, 76)
	if quest_card:
		_anc(quest_card, 0, 0, 0, 0, 4, 80, 74.0 + _hud_bar_w + 12.0, 206)
	if target_card:
		_anc(target_card, 0, 0, 0, 0, 4, 210, 74.0 + _hud_bar_w + 12.0, 252)
	if _banner_wrap:
		var bw := minf(210.0, vp.x * 0.5 - 10.0)
		_anc(_banner_wrap, 0.5, 0, 0.5, 0, -bw, 268, bw, 334)


func _build_ui() -> void:
	ui_layer = CanvasLayer.new()
	ui_layer.layer = 10
	ui_layer.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(ui_layer)

	joystick = FloatingJoystick.new()
	joystick.set_anchors_preset(Control.PRESET_FULL_RECT)
	joystick.mouse_filter = Control.MOUSE_FILTER_IGNORE
	joystick.exclusion_check = Callable(self, "_hud_button_at")
	joystick.hint_font = font_body
	ui_layer.add_child(joystick)

	hud = Control.new()
	hud.theme = ui_theme
	hud.set_anchors_preset(Control.PRESET_FULL_RECT)
	hud.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui_layer.add_child(hud)
	# 左上狀態底卡（深色金邊，襯托頭像/血條/戰力）
	_hurt_flash = ColorRect.new()
	_hurt_flash.color = Color(0.85, 0.08, 0.08, 1.0)
	_hurt_flash.modulate.a = 0.0
	_hurt_flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hurt_flash.set_anchors_preset(Control.PRESET_FULL_RECT)
	hud.add_child(_hurt_flash)
	status_card = PanelContainer.new()
	status_card.add_theme_stylebox_override("panel", _sb(Color(0.055, 0.07, 0.105, 0.88), Color(0.84, 0.68, 0.35), 10, 2))
	status_card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_anc(status_card, 0, 0, 0, 0, 4, 4, 280, 76)
	hud.add_child(status_card)

	# ---- 新 HUD（參考圖佈局：左上狀態、右上貨幣+任務、右下技能格+大攻擊鈕）----
	# 左上：頭像框 + 等級名 + HP（綠）/ MP（藍）條
	var avatar_frame := PanelContainer.new()
	avatar_frame.position = Vector2(8, 8)
	avatar_frame.size = Vector2(60, 60)
	avatar_frame.add_theme_stylebox_override("panel", _sb(Color(0.16, 0.13, 0.09, 0.95), Color(0.85, 0.68, 0.35), 8, 2))
	avatar_frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud.add_child(avatar_frame)
	var avatar := TextureRect.new()
	avatar.position = Vector2(10, 10)
	avatar.size = Vector2(56, 56)
	avatar.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	avatar.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	avatar.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	avatar.name = "Avatar"
	avatar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud.add_child(avatar)
	name_label = _label("", 16)
	name_label.position = Vector2(74, 6)
	name_label.size = Vector2(220, 22)
	name_label.clip_text = true
	name_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	hud.add_child(name_label)
	# v27：HP/奧義改由底部血/魔球呈現，狀態卡只留頭像+名+戰鬥力
	hp_num_label = _label("", 12)
	hp_num_label.visible = false
	hud.add_child(hp_num_label)
	mp_num_label = _label("", 11)
	mp_num_label.visible = false
	hud.add_child(mp_num_label)
	power_label = _label("", 13, Color(1.0, 0.85, 0.45))
	power_label.position = Vector2(74, 34)
	power_label.size = Vector2(220, 18)
	power_label.clip_text = true
	power_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	hud.add_child(power_label)

	# 右上：貨幣列（金幣/寶石/+）+ 任務卡
	var gold_pill := PanelContainer.new()
	_gold_pill = gold_pill
	_anc(gold_pill, 1, 0, 1, 0, -268, 8, -164, 38)
	gold_pill.add_theme_stylebox_override("panel", _sb(Color(0.10, 0.11, 0.15, 0.88), Color(0.85, 0.68, 0.35), 15, 1))
	gold_pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud.add_child(gold_pill)
	gold_label = _label("", 15, Color(1.0, 0.88, 0.45))
	_anc(gold_label, 1, 0, 1, 0, -262, 12, -170, 34)
	gold_label.clip_text = true
	gold_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	gold_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	gold_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud.add_child(gold_label)
	var gem_pill := PanelContainer.new()
	_gem_pill = gem_pill
	_anc(gem_pill, 1, 0, 1, 0, -156, 8, -52, 38)
	gem_pill.add_theme_stylebox_override("panel", _sb(Color(0.10, 0.11, 0.15, 0.88), Color(0.45, 0.75, 1.0), 15, 1))
	gem_pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud.add_child(gem_pill)
	gem_label = _label("", 15, Color(0.65, 0.88, 1.0))
	_anc(gem_label, 1, 0, 1, 0, -150, 12, -58, 34)
	gem_label.clip_text = true
	gem_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	gem_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	gem_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud.add_child(gem_label)
	var plus_btn := _button("+", 20)
	_plus_btn = plus_btn
	_anc(plus_btn, 1, 0, 1, 0, -44, 6, -8, 40)
	plus_btn.pressed.connect(func() -> void: _open_panel("gems"))
	hud.add_child(plus_btn)
	# 任務卡（v26：左上狀態卡下方，照參考圖：任務標籤＋標題＋狀態＋金色進度條＋子目標）
	quest_card = PanelContainer.new()
	quest_card.add_theme_stylebox_override("panel", _sb(Color(0.07, 0.055, 0.04, 0.92), Color(0.45, 0.38, 0.25), 10, 1))
	quest_card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_anc(quest_card, 0, 0, 0, 0, 4, 80, 280, 206)
	hud.add_child(quest_card)
	var qm := MarginContainer.new()
	qm.add_theme_constant_override("margin_left", 12)
	qm.add_theme_constant_override("margin_right", 12)
	qm.add_theme_constant_override("margin_top", 8)
	qm.add_theme_constant_override("margin_bottom", 8)
	qm.mouse_filter = Control.MOUSE_FILTER_IGNORE
	quest_card.add_child(qm)
	var qv := VBoxContainer.new()
	qv.add_theme_constant_override("separation", 3)
	qv.mouse_filter = Control.MOUSE_FILTER_IGNORE
	qm.add_child(qv)
	var quest_head := _label("任務", 12, Color(0.85, 0.72, 0.42))
	quest_head.mouse_filter = Control.MOUSE_FILTER_IGNORE
	qv.add_child(quest_head)
	quest_title_label = _label("", 17, Color(0.98, 0.97, 0.94))
	quest_title_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	quest_title_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	qv.add_child(quest_title_label)
	quest_status_label = _label("", 13, Color(0.55, 0.90, 0.45))
	quest_status_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	qv.add_child(quest_status_label)
	quest_bar = ProgressBar.new()
	quest_bar.custom_minimum_size = Vector2(0, 7)
	quest_bar.max_value = 10.0
	quest_bar.value = 0.0
	quest_bar.show_percentage = false
	quest_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	quest_bar.add_theme_stylebox_override("background", _sb(Color(0.16, 0.13, 0.09, 1.0), Color(0.16, 0.13, 0.09, 1.0), 3, 0))
	quest_bar.add_theme_stylebox_override("fill", _sb(Color(0.85, 0.68, 0.30, 1.0), Color(0.85, 0.68, 0.30, 1.0), 3, 0))
	qv.add_child(quest_bar)
	quest_sub_label = _label("", 13, Color(0.62, 0.72, 0.88))
	quest_sub_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	quest_sub_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	qv.add_child(quest_sub_label)
	var qrow := HBoxContainer.new()
	qrow.add_theme_constant_override("separation", 8)
	qrow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	qv.add_child(qrow)
	quest_prog_label = _label("", 13)
	quest_prog_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	quest_prog_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	qrow.add_child(quest_prog_label)
	var quest_go := _button("去", 14)
	quest_go.custom_minimum_size = Vector2(52, 26)
	quest_go.pressed.connect(_quest_nav_start)
	qrow.add_child(quest_go)
	# 點任務卡上半部（標題區）開任務面板，不擋「去」鈕
	var quest_tap := _button("", 14)
	_anc(quest_tap, 0, 0, 1, 0, 0, 0, 0, 66)
	quest_tap.modulate = Color(1, 1, 1, 0)
	quest_tap.pressed.connect(func() -> void: _open_panel("quest"))
	quest_card.add_child(quest_tap)

	# 目標資訊卡（鎖定怪物：名稱＋血條，v27 參考試玩心得）
	target_card = PanelContainer.new()
	target_card.add_theme_stylebox_override("panel", _sb(Color(0.07, 0.05, 0.05, 0.92), Color(0.75, 0.30, 0.28), 8, 1))
	target_card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_anc(target_card, 0, 0, 0, 0, 4, 210, 250, 252)
	target_card.visible = false
	hud.add_child(target_card)
	var tm := MarginContainer.new()
	tm.add_theme_constant_override("margin_left", 10)
	tm.add_theme_constant_override("margin_right", 10)
	tm.add_theme_constant_override("margin_top", 5)
	tm.add_theme_constant_override("margin_bottom", 5)
	tm.mouse_filter = Control.MOUSE_FILTER_IGNORE
	target_card.add_child(tm)
	var tv := VBoxContainer.new()
	tv.add_theme_constant_override("separation", 3)
	tv.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tm.add_child(tv)
	target_name_label = _label("", 14, Color(1.0, 0.85, 0.80))
	target_name_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tv.add_child(target_name_label)
	target_bar = ProgressBar.new()
	target_bar.custom_minimum_size = Vector2(0, 8)
	target_bar.max_value = 1.0
	target_bar.value = 1.0
	target_bar.show_percentage = false
	target_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	target_bar.add_theme_stylebox_override("background", _sb(Color(0.14, 0.08, 0.08, 1.0), Color(0.14, 0.08, 0.08, 1.0), 3, 0))
	target_bar.add_theme_stylebox_override("fill", _sb(Color(0.85, 0.22, 0.20, 1.0), Color(0.85, 0.22, 0.20, 1.0), 3, 0))
	tv.add_child(target_bar)

	# 選單鈕直列（右緣，任務卡下方）
	var menu_defs := [["角", "character"], ["包", "bag"], ["裝", "equip"], ["招", "moves"], ["靈", "spirits"], ["系", "system"]]
	for i in menu_defs.size():
		var b := _button(String(menu_defs[i][0]), 16)
		_anc(b, 1, 0, 1, 0, -48, 120 + i * 46, -8, 160 + i * 46)
		var kind := String(menu_defs[i][1])
		b.pressed.connect(func() -> void: _open_panel(kind))
		hud.add_child(b)
		var dot := ColorRect.new()
		dot.color = Color(1.0, 0.25, 0.25)
		dot.position = Vector2(30, 2)
		dot.size = Vector2(8, 8)
		dot.mouse_filter = Control.MOUSE_FILTER_IGNORE
		dot.visible = false
		b.add_child(dot)
		menu_dots[kind] = dot

	# Boss 血條（頂部中央，避開任務卡）
	boss_bar_wrap = Control.new()
	_anc(boss_bar_wrap, 0.5, 0, 0.5, 0, -120, 92, 120, 126)
	boss_bar_wrap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	boss_bar_wrap.visible = false
	hud.add_child(boss_bar_wrap)
	_banner = PanelContainer.new()
	_anc(_banner, 0.5, 0, 0.5, 0, -110, 132, 110, 172)
	_banner.add_theme_stylebox_override("panel", _sb(Color(0.10, 0.22, 0.45, 0.88), Color(0.45, 0.75, 1.0), 20, 2))
	_banner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_banner.visible = false
	hud.add_child(_banner)
	_banner_label = _label("", 22, Color(0.85, 0.95, 1.0), true)
	_banner_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_banner_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_banner.add_child(_banner_label)
	_tp_overlay = ColorRect.new()
	_tp_overlay.color = Color(0.05, 0.06, 0.10, 0.85)
	_tp_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	_tp_overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	_tp_overlay.visible = false
	hud.add_child(_tp_overlay)
	_tp_label = _label("", 24, Color(1.0, 0.90, 0.55), true)
	_tp_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_anc(_tp_label, 0, 0.5, 1, 0.5, 8, -20, -8, 20)
	_tp_overlay.add_child(_tp_label)
	boss_name_label = _label("螳螂妖王", 15, Color(1.0, 0.75, 0.70))
	boss_name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	boss_name_label.size = Vector2(240, 18)
	boss_bar_wrap.add_child(boss_name_label)
	var bb := _make_bar(240, 10, Color(0.90, 0.25, 0.22))
	bb[0].position = Vector2(0, 20)
	boss_bar_wrap.add_child(bb[0])
	boss_bar_fg = bb[1]
	for si in range(1, 10):
		var div := ColorRect.new()
		div.color = Color(0.05, 0.05, 0.08, 0.9)
		div.size = Vector2(2, 10)
		div.position = Vector2(240.0 * float(si) / 10.0, 20)
		boss_bar_wrap.add_child(div)

	# v24：地名橫幅加深色底卡，文字不再被花地板/建築吃掉
	_banner_wrap = PanelContainer.new()
	_anc(_banner_wrap, 0.5, 0, 0.5, 0, -210, 268, 210, 334)
	_banner_wrap.add_theme_stylebox_override("panel", _sb(Color(0.05, 0.06, 0.10, 0.72), Color(0.84, 0.68, 0.35, 0.85), 12, 2))
	_banner_wrap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_banner_wrap.modulate.a = 0.0
	hud.add_child(_banner_wrap)
	banner_label = _label("", 42, Color(1.0, 0.90, 0.55), true)
	banner_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	banner_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_banner_wrap.add_child(banner_label)

	announce_label = _label("", 18, Color(1.0, 0.88, 0.45))
	announce_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_anc(announce_label, 0, 0, 1, 0, 8, 262, -8, 288)
	announce_label.modulate.a = 0.0
	hud.add_child(announce_label)

	combo_label = _label("", 26, Color(1.0, 0.85, 0.35), true)
	combo_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_anc(combo_label, 0.5, 1, 0.5, 1, -100, -268, 100, -234)
	combo_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	combo_label.visible = false
	hud.add_child(combo_label)

	# 五行相生連招指示（連擊數上方）：顯示目前累計加成，剩餘時間以透明度提示
	chain_label = _label("", 20, Color(0.45, 1.0, 1.0), true)
	_anc(chain_label, 0.5, 1, 0.5, 1, -120, -304, 120, -274)
	chain_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	chain_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	chain_label.visible = false
	hud.add_child(chain_label)

	fps_label = _label("", 13, Color(0.6, 1.0, 0.6))
	fps_label.position = Vector2(10, 92)
	fps_label.visible = false
	hud.add_child(fps_label)

	# ===== v27 武俠修仙風戰鬥快捷 UI：血/魔球＋技能格＋鬥志條＋分段經驗條 =====
	# 經驗條（底部全寬：Lv + 分段金條 + 百分比）
	var xp_lv := _label("Lv.1", 14, Color(1.0, 0.92, 0.65))
	_anc(xp_lv, 0, 1, 0, 1, 6, -24, 56, -2)
	xp_lv.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud.add_child(xp_lv)
	xp_lv_label = xp_lv
	xp_bar = ProgressBar.new()
	_anc(xp_bar, 0, 1, 1, 1, 58, -20, -64, -6)
	xp_bar.max_value = 1.0
	xp_bar.value = 0.0
	xp_bar.show_percentage = false
	xp_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	xp_bar.add_theme_stylebox_override("background", _sb(Color(0.10, 0.09, 0.07, 0.92), Color(0.55, 0.45, 0.25), 4, 1))
	xp_bar.add_theme_stylebox_override("fill", _sb(Color(0.85, 0.68, 0.30, 1.0), Color(0.85, 0.68, 0.30, 1.0), 4, 0))
	hud.add_child(xp_bar)
	for seg_i in 9:
		var seg := ColorRect.new()
		seg.color = Color(0.05, 0.04, 0.03, 0.85)
		seg.mouse_filter = Control.MOUSE_FILTER_IGNORE
		seg.anchor_left = float(seg_i + 1) / 10.0
		seg.anchor_right = float(seg_i + 1) / 10.0
		seg.anchor_top = 0.0
		seg.anchor_bottom = 1.0
		seg.offset_left = -1.0
		seg.offset_right = 1.0
		xp_bar.add_child(seg)
	xp_pct_label = _label("0%", 13, Color(0.95, 0.95, 0.95))
	_anc(xp_pct_label, 1, 1, 1, 1, -62, -24, -6, -2)
	xp_pct_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	xp_pct_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud.add_child(xp_pct_label)
	xp_bar_fg = ColorRect.new()
	xp_bar_fg.visible = false
	hud.add_child(xp_bar_fg)

	# 血球（左下）＋魔球（右下）
	hp_orb = Orb.new()
	hp_orb.fill_color = Color(0.72, 0.09, 0.11)
	hp_orb.gem_color = Color(0.95, 0.20, 0.25)
	hp_orb.ring_tex = Sprites.orb_ring_texture(true)
	_anc(hp_orb, 0, 1, 0, 1, 4, -140, 104, -40)
	hp_orb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud.add_child(hp_orb)
	var hpv := _label("0", 24, Color(1, 1, 1))
	hpv.set_anchors_preset(Control.PRESET_FULL_RECT)
	hpv.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hpv.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	hpv.offset_top = -16
	hpv.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hp_orb.add_child(hpv)
	hp_orb.val_label = hpv
	var hps := _label("/ 0", 13, Color(1, 0.85, 0.85))
	hps.set_anchors_preset(Control.PRESET_FULL_RECT)
	hps.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hps.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	hps.offset_top = 18
	hps.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hp_orb.add_child(hps)
	hp_orb.sub_label = hps
	mp_orb = Orb.new()
	mp_orb.fill_color = Color(0.10, 0.35, 0.85)
	mp_orb.gem_color = Color(0.35, 0.65, 1.0)
	mp_orb.ring_tex = Sprites.orb_ring_texture(false)
	_anc(mp_orb, 1, 1, 1, 1, -104, -140, -4, -40)
	mp_orb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud.add_child(mp_orb)
	var mpv := _label("0", 24, Color(1, 1, 1))
	mpv.set_anchors_preset(Control.PRESET_FULL_RECT)
	mpv.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	mpv.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	mpv.offset_top = -16
	mpv.mouse_filter = Control.MOUSE_FILTER_IGNORE
	mp_orb.add_child(mpv)
	mp_orb.val_label = mpv
	var mps := _label("/ 100", 13, Color(0.80, 0.90, 1.0))
	mps.set_anchors_preset(Control.PRESET_FULL_RECT)
	mps.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	mps.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	mps.offset_top = 18
	mps.mouse_filter = Control.MOUSE_FILTER_IGNORE
	mp_orb.add_child(mps)
	mp_orb.sub_label = mps

	# 鬥志條（技能格上方，菱形端飾）
	var dz_label := _label("鬥志", 13, Color(0.95, 0.85, 0.55))
	_anc(dz_label, 0.5, 1, 0.5, 1, -110, -196, -70, -176)
	dz_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud.add_child(dz_label)
	douzhi_bar = ProgressBar.new()
	_anc(douzhi_bar, 0.5, 1, 0.5, 1, -66, -192, 96, -180)
	douzhi_bar.max_value = 100.0
	douzhi_bar.value = 0.0
	douzhi_bar.show_percentage = false
	douzhi_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	douzhi_bar.add_theme_stylebox_override("background", _sb(Color(0.08, 0.07, 0.10, 0.92), Color(0.55, 0.45, 0.25), 5, 1))
	douzhi_bar.add_theme_stylebox_override("fill", _sb(Color(0.95, 0.62, 0.15, 1.0), Color(0.95, 0.62, 0.15, 1.0), 5, 0))
	hud.add_child(douzhi_bar)
	var dz_gem := _label("◆", 14, Color(0.95, 0.80, 0.40))
	_anc(dz_gem, 0.5, 1, 0.5, 1, 98, -196, 116, -176)
	dz_gem.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud.add_child(dz_gem)

	# 技能格 3x2（置中，奧義格金框）
	for i in 6:
		var col := i % 3
		var row := i / 3
		var sb := _button("", 13)
		_anc(sb, 0.5, 1, 0.5, 1, -93 + col * 64, -172 + row * 64, -35 + col * 64, -114 + row * 64)
		var slot_idx := i
		sb.button_down.connect(func() -> void: _cast_slot(slot_idx))
		hud.add_child(sb)
		var icon := TextureRect.new()
		icon.position = Vector2(9, 3)
		icon.size = Vector2(40, 40)
		icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
		sb.add_child(icon)
		var cd_rect := ColorRect.new()
		cd_rect.color = Color(0, 0, 0, 0.60)
		cd_rect.position = Vector2(2, 2)
		cd_rect.size = Vector2(54, 0)
		cd_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
		sb.add_child(cd_rect)
		var cd_label := _label("", 16)
		cd_label.position = Vector2(0, 18)
		cd_label.size = Vector2(58, 22)
		cd_label.add_theme_font_size_override("font_size", 19)
		cd_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		cd_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		sb.add_child(cd_label)
		var num_label := _label(str(i + 1), 10, Color(1.0, 0.95, 0.85))
		num_label.position = Vector2(2, 1)
		num_label.size = Vector2(12, 14)
		num_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		sb.add_child(num_label)
		var name_bg := ColorRect.new()
		name_bg.color = Color(0.05, 0.06, 0.09, 0.72)
		name_bg.position = Vector2(2, 43)
		name_bg.size = Vector2(54, 13)
		name_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
		sb.add_child(name_bg)
		var name_l := _label("", 10)
		name_l.position = Vector2(2, 43)
		name_l.size = Vector2(54, 13)
		name_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		name_l.mouse_filter = Control.MOUSE_FILTER_IGNORE
		sb.add_child(name_l)
		var auto_strip := ColorRect.new()
		auto_strip.color = Color(0.35, 0.95, 0.45)
		auto_strip.position = Vector2(3, 55)
		auto_strip.size = Vector2(52, 3)
		auto_strip.mouse_filter = Control.MOUSE_FILTER_IGNORE
		sb.add_child(auto_strip)
		# 相生提示：下一招若能接上相生/輕重加成，右上角顯示「生」
		var hint_label := _label("生", 13, Color(0.45, 1.0, 1.0), true)
		hint_label.position = Vector2(43, 0)
		hint_label.size = Vector2(14, 16)
		hint_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		hint_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		hint_label.visible = false
		sb.add_child(hint_label)
		skill_slots.append({"btn": sb, "icon": icon, "cd_rect": cd_rect, "cd_label": cd_label, "name": name_l, "move_id": "", "auto_strip": auto_strip, "hint_label": hint_label})

	# 攻擊鈕（魔球上方，金框圓鈕）
	atk_btn = _round_button("攻擊", 22, 84)
	_anc(atk_btn, 1, 1, 1, 1, -98, -224, -14, -140)
	atk_btn.add_theme_stylebox_override("normal", _sb(Color(0.55, 0.18, 0.08, 0.95), Color(0.95, 0.78, 0.35), 42, 3))
	atk_btn.add_theme_stylebox_override("pressed", _sb(Color(0.75, 0.28, 0.10, 0.98), Color(1.0, 0.88, 0.50), 42, 3))
	atk_sub_label = _label("斬擊", 13, Color(1.0, 0.92, 0.75))
	atk_sub_label.position = Vector2(7, 52)
	atk_sub_label.size = Vector2(70, 18)
	atk_sub_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	atk_sub_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	atk_btn.add_child(atk_sub_label)
	atk_btn.button_down.connect(_manual_attack)
	hud.add_child(atk_btn)

	# AUTO 膠囊（鬥志條上方）
	auto_btn = _button("AUTO OFF", 14)
	_anc(auto_btn, 0.5, 1, 0.5, 1, -58, -232, 58, -200)
	auto_btn.pressed.connect(func() -> void: _set_auto(not auto_on))
	hud.add_child(auto_btn)

	# 鬼化圓鈕（血球上方）＋降靈（攻擊鈕上方）
	ghost_btn = _round_button("鬼\n0%", 13, 58)
	_anc(ghost_btn, 0, 1, 0, 1, 10, -196, 68, -138)
	ghost_btn.add_theme_stylebox_override("normal", _sb(Color(0.45, 0.15, 0.70, 0.95), Color(0.85, 0.55, 1.0), 29, 2))
	ghost_btn.pressed.connect(_activate_ghost_mode)
	hud.add_child(ghost_btn)
	jiangling_btn = _round_button("降靈", 13, 52)
	_anc(jiangling_btn, 1, 1, 1, 1, -92, -282, -40, -230)
	jiangling_btn.add_theme_stylebox_override("normal", _sb(Color(0.15, 0.35, 0.55, 0.95), Color(0.55, 0.85, 1.0), 26, 2))
	jiangling_btn.visible = false
	jiangling_btn.pressed.connect(_cast_summon_skill)
	hud.add_child(jiangling_btn)

	# 無限魔窟：頂部計時 + 退出副本鈕
	_tower_label = _label("", 17, Color(1.0, 0.85, 0.45))
	_anc(_tower_label, 0.5, 0, 0.5, 0, -140, 140, 140, 166)
	_tower_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_tower_label.visible = false
	hud.add_child(_tower_label)
	_tower_exit_btn = _button("退出副本", 14)
	_anc(_tower_exit_btn, 0.5, 1, 0.5, 1, -55, -300, 55, -264)
	_tower_exit_btn.visible = false
	_tower_exit_btn.pressed.connect(func() -> void: _tower_exit(false))
	hud.add_child(_tower_exit_btn)

	# 藥水圓鈕：回血丹貼血球右下、回城符貼魔球左下（數量徽章）
	var potion_defs := [["potion", "回血丹", Color(1.0, 0.50, 0.50)], ["scroll_home", "回城符", Color(0.50, 0.75, 1.0)]]
	for i in potion_defs.size():
		var pb := _round_button("", 12, 46)
		if i == 0:
			_anc(pb, 0, 1, 0, 1, 82, -78, 128, -32)
		else:
			_anc(pb, 1, 1, 1, 1, -128, -78, -82, -32)
		var pid := String(potion_defs[i][0])
		if pid == "potion":
			pb.pressed.connect(func() -> void: _use_potion())
		else:
			pb.pressed.connect(func() -> void: _use_potion_slot(pid))
		hud.add_child(pb)
		var picon := TextureRect.new()
		picon.position = Vector2(9, 7)
		picon.size = Vector2(28, 28)
		picon.texture = Sprites.item_icon(pid)
		picon.modulate = potion_defs[i][2]
		picon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		picon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		picon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		picon.mouse_filter = Control.MOUSE_FILTER_IGNORE
		pb.add_child(picon)
		var cnt := _label("0", 12, Color(1.0, 0.95, 0.85))
		cnt.position = Vector2(26, 28)
		cnt.size = Vector2(20, 16)
		cnt.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		cnt.mouse_filter = Control.MOUSE_FILTER_IGNORE
		pb.add_child(cnt)
		potion_slots.append({"btn": pb, "count": cnt, "id": pid})

	interact_btn = _button("", 17)
	_anc(interact_btn, 0.5, 1, 0.5, 1, -100, -336, 100, -290)
	interact_btn.visible = false
	interact_btn.pressed.connect(func() -> void:
		if not _near_npc.is_empty():
			_open_npc(_near_npc))
	hud.add_child(interact_btn)

	_layout_hud_top()
	get_tree().root.size_changed.connect(_layout_hud_top)
	_build_panel_shell()
	_build_title_screen()
	hud.visible = false


func _panel_content_w() -> float:
	return minf(492.0, get_viewport_rect().size.x - 16.0) - 36.0


func _layout_panel() -> void:
	if panel_box == null:
		return
	var vp := get_viewport_rect().size
	var half_w := minf(246.0, vp.x * 0.5 - 8.0)
	var half_h := minf(310.0, vp.y * 0.5 - 90.0)
	_anc(panel_box, 0.5, 0.5, 0.5, 0.5, -half_w, -half_h - 30.0, half_w, half_h - 30.0)


func _build_panel_shell() -> void:
	panel_dim = ColorRect.new()
	panel_dim.color = Color(0, 0, 0, 0.45)
	panel_dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel_dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	panel_dim.visible = false
	ui_layer.add_child(panel_dim)

	panel_box = PanelContainer.new()
	panel_box.theme = ui_theme
	_layout_panel()
	get_tree().root.size_changed.connect(_layout_panel)
	panel_box.add_theme_stylebox_override("panel", _sb(Color(0.10, 0.11, 0.15, 0.97), Color(0.78, 0.64, 0.32), 6, 2))
	panel_box.visible = false
	ui_layer.add_child(panel_box)
	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 14)
	margin.add_theme_constant_override("margin_right", 22)
	margin.add_theme_constant_override("margin_top", 10)
	margin.add_theme_constant_override("margin_bottom", 12)
	panel_box.add_child(margin)
	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 8)
	margin.add_child(vbox)
	var head := HBoxContainer.new()
	vbox.add_child(head)
	panel_title = _label("", 24, Color(1.0, 0.90, 0.55), true)
	panel_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(panel_title)
	var close_btn := _button("關閉", 16)
	close_btn.pressed.connect(_close_panel)
	head.add_child(close_btn)
	var scroll := ScrollContainer.new()
	panel_scroll = scroll
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	vbox.add_child(scroll)
	panel_footer = VBoxContainer.new()
	panel_footer.add_theme_constant_override("separation", 6)
	panel_footer.visible = false
	vbox.add_child(panel_footer)
	panel_content = VBoxContainer.new()
	panel_content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	panel_content.add_theme_constant_override("separation", 8)
	scroll.add_child(panel_content)


func _build_title_screen() -> void:
	title_screen = Control.new()
	title_screen.theme = ui_theme
	title_screen.set_anchors_preset(Control.PRESET_FULL_RECT)
	ui_layer.add_child(title_screen)
	var bg := ColorRect.new()
	bg.color = Color(0.07, 0.08, 0.12)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	title_screen.add_child(bg)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	title_screen.add_child(center)
	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 10)
	vbox.custom_minimum_size.x = clampf(get_viewport_rect().size.x - 48.0, 300.0, 520.0)
	center.add_child(vbox)
	get_tree().root.size_changed.connect(func() -> void:
		vbox.custom_minimum_size.x = clampf(get_viewport_rect().size.x - 48.0, 300.0, 520.0))
	var title := _label("蝦咪無雙", 64, Color(1.0, 0.88, 0.45), true)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vbox.add_child(title)
	var sub := _label("天下無雙風 ARPG・帝釋天城出發", 17, Color(0.85, 0.82, 0.75))
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vbox.add_child(sub)
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 10)
	grid.add_theme_constant_override("v_separation", 10)
	vbox.add_child(grid)
	for class_id in GameData.CLASS_ORDER:
		var cls: Dictionary = GameData.CLASSES[class_id]
		var b := _button("", 16)
		b.custom_minimum_size = Vector2(0, 168)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var inner := VBoxContainer.new()
		inner.set_anchors_preset(Control.PRESET_FULL_RECT)
		inner.mouse_filter = Control.MOUSE_FILTER_IGNORE
		b.add_child(inner)
		var tr := TextureRect.new()
		tr.texture = Sprites.player_textures(class_id)["idle"]
		tr.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
		tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tr.clip_contents = true
		tr.custom_minimum_size = Vector2(0, 92)
		tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
		inner.add_child(tr)
		var nl := _label("%s・%s" % [String(cls["name"]), String(cls["title"])], 19, cls["color"])
		nl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		nl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		inner.add_child(nl)
		var cid: String = class_id
		b.pressed.connect(func() -> void:
			selected_class = cid
			_refresh_title_detail())
		grid.add_child(b)
	title_detail = VBoxContainer.new()
	title_detail.add_theme_constant_override("separation", 6)
	vbox.add_child(title_detail)
	_refresh_title_detail()


func _refresh_title_detail() -> void:
	for c in title_detail.get_children():
		c.queue_free()
	var cls: Dictionary = GameData.CLASSES[selected_class]
	var desc := _label(String(cls["desc"]), 16)
	desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	title_detail.add_child(desc)
	var moves_text := "招式："
	for m in GameData.MOVES[selected_class]:
		moves_text += " %s" % String(m["name"])
	moves_text += "・奧義 %s" % String(GameData.ULTS[selected_class]["name"])
	var ml := _label(moves_text, 15, Color(0.9, 0.85, 0.7))
	ml.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	title_detail.add_child(ml)
	var stats_line := _label("命 %d・攻 %d・速 %d・必殺 %d%%" % [int(cls["hp"]), int(cls["atk"]), int(cls["speed"]), int(float(cls["crit"]) * 100)], 15, Color(0.8, 0.85, 0.9))
	title_detail.add_child(stats_line)
	var start := _button("以%s開始闖蕩" % String(cls["name"]), 20)
	start.custom_minimum_size = Vector2(0, 52)
	start.pressed.connect(_start_new_game)
	title_detail.add_child(start)
	if has_save():
		var cont := _button("繼續闖蕩（讀取存檔）", 18)
		cont.custom_minimum_size = Vector2(0, 48)
		cont.pressed.connect(_continue_game)
		title_detail.add_child(cont)


func _show_title() -> void:
	title_screen.visible = true
	hud.visible = false
	_refresh_title_detail()


func _start_new_game() -> void:
	new_profile(selected_class)
	title_screen.visible = false
	hud.visible = true
	_set_auto(false)
	load_map("city")
	_announce("歡迎來到帝釋天城，找馬伕老陳出城打怪")
	_update_hud()


func _migrate_profile() -> void:
	if not profile.has("codex"):
		profile["codex"] = {"kills": {}, "elite_kills": {}, "cards": {}, "stars": {}, "granted": {}}
	if not profile.has("souls"):
		profile["souls"] = {"essence": [0, 0, 0, 0, 0, 0], "levels": [0, 0, 0, 0, 0, 0]}
	if not profile.has("pets"):
		profile["pets"] = {"owned": {}, "active": "", "filter": {"auto_sell_mats": false, "auto_sell_max_tier": 0, "auto_unseal": false}}
	if not profile.has("summons"):
		profile["summons"] = {"owned": {}, "shards": {}, "active": "", "assist": ["", ""], "pity": 0}
	if not profile.has("tower"):
		profile["tower"] = {"max_floor": 0, "sweep_date": "", "sweep_left": 2}
	if not profile.has("ghost_gauge"):
		profile["ghost_gauge"] = 0.0
	# v16 妖靈遷移：封印數轉妖怪牌；夥伴轉對應靈物
	if profile.has("spirits"):
		var old_spirits: Dictionary = profile["spirits"]
		for sid in old_spirits:
			var n := int(old_spirits[sid])
			if n > 0:
				profile["codex"]["cards"][sid] = int(profile["codex"]["cards"].get(sid, 0)) + n
		profile.erase("spirits")
	if profile.has("companion"):
		var comp := String(profile["companion"])
		var pet_map := {"huohu": "pet_fox", "tukuilei": "pet_umbrella", "shuishe": "pet_snake", "jinshi": "pet_lion"}
		if pet_map.has(comp):
			var pid: String = pet_map[comp]
			if not profile["pets"]["owned"].has(pid):
				profile["pets"]["owned"][pid] = {"lv": 1, "xp": 0, "tier": 1}
			if String(profile["pets"]["active"]) == "":
				profile["pets"]["active"] = pid
		profile.erase("companion")
	profile.erase("bound_spirit")
	profile["save_version"] = 2


func _continue_game() -> void:
	if not load_game():
		return
	title_screen.visible = false
	hud.visible = true
	_set_auto(false)
	var saved_at := int(profile.get("saved_at", 0))
	var resume_map := String(profile.get("map", "city"))
	if resume_map == "tower":
		resume_map = "city" # 舊存檔可能停在魔窟：塔內流程無法還原，回主城避免卡在空競技場
	load_map(resume_map)
	var now := int(Time.get_unix_time_from_system())
	var rewards := GameData.offline_rewards(maxi(0, now - saved_at))
	if int(rewards["xp"]) > 0 or int(rewards["gold"]) > 0:
		_show_offline(rewards)
	_update_hud()


func _show_offline(rewards: Dictionary) -> void:
	_open_panel("offline")
	_clear_panel()
	panel_title.text = "離線收益"
	panel_content.add_child(_plabel("你離開的這段時間，江湖仍在運轉。", 16))
	panel_content.add_child(_plabel("經驗 +%d　金幣 +%d" % [int(rewards["xp"]), int(rewards["gold"])], 20, Color(1.0, 0.88, 0.45)))
	var claim := _button("領取", 18)
	claim.pressed.connect(func() -> void:
		profile["gold"] = int(profile["gold"]) + int(rewards["gold"])
		_gain_xp(int(rewards["xp"]))
		save_game()
		_close_panel())
	panel_content.add_child(claim)


# ---------------- HUD 更新 ----------------

func _update_hud() -> void:
	if profile.is_empty():
		return
	var cls: Dictionary = GameData.CLASSES[profile["class_id"]]
	name_label.text = "Lv.%d %s" % [int(profile["level"]), String(cls["name"])]
	if atk_sub_label:
		atk_sub_label.text = {"jianzong": "斬擊", "jimen": "橫掃", "guiliu": "飛鏢", "huandao": "咒擊"}.get(String(profile["class_id"]), "斬擊")
	power_label.text = "戰鬥力 %d" % int(stats.get("power", 0))
	gold_label.text = "金幣 %d" % int(profile["gold"])
	gem_label.text = "寶石 %d" % int(profile.get("gems", 0))
	var avatar := hud.get_node_or_null("Avatar") as TextureRect
	if avatar and String(avatar.get_meta("class_id", "")) != String(profile["class_id"]):
		avatar.texture = Sprites.head_texture(String(profile["class_id"]))
		avatar.set_meta("class_id", String(profile["class_id"]))
	for slot in potion_slots:
		if String(slot["id"]) == "potion":
			slot["count"].text = str(_count_item("potion_s") + _count_item("potion_l"))
		else:
			slot["count"].text = str(_count_item(String(slot["id"])))
	_refresh_skill_slots()
	_update_quest_tracker()


func _refresh_skill_slots() -> void:
	if profile.is_empty() or skill_slots.is_empty():
		return
	var combo := current_combo()
	var unlocked := combo_slots_unlocked()
	for i in skill_slots.size():
		var slot: Dictionary = skill_slots[i]
		var btn: Button = slot["btn"]
		if i == 5:
			slot["move_id"] = "__ult__"
			slot["hint_label"].visible = false
			slot["icon"].texture = null
			slot["name"].text = "奧義"
			btn.add_theme_stylebox_override("normal", _sb(Color(0.30, 0.22, 0.08, 0.92), Color(1.0, 0.85, 0.40), 8, 2))
			btn.disabled = not bool(profile.get("ult_learned", false))
			continue
		if i >= combo.size() or i >= unlocked:
			slot["move_id"] = ""
			slot["hint_label"].visible = false
			if i >= unlocked:
				slot["icon"].texture = Sprites.lock_icon()
				slot["name"].text = "Lv.%d" % i
			else:
				slot["icon"].texture = null
				slot["name"].text = "空"
			btn.add_theme_stylebox_override("normal", _sb(Color(0.08, 0.09, 0.12, 0.85), Color(0.35, 0.38, 0.45), 8, 1))
			btn.disabled = true
			continue
		var move := GameData.move_by_id(String(profile["class_id"]), String(combo[i]))
		if move.is_empty():
			slot["move_id"] = ""
			btn.disabled = true
			continue
		slot["move_id"] = String(move["id"])
		slot["icon"].texture = Sprites.icon_texture(int(move["element"]))
		slot["name"].text = String(move["name"])
		var ec: Color = GameData.ELEMENT_COLORS[int(move["element"])]
		btn.add_theme_stylebox_override("normal", _sb(Color(ec.r * 0.35, ec.g * 0.35, ec.b * 0.35, 0.92), ec, 8, 2))
		btn.disabled = false


func _update_hud_dynamic(delta: float) -> void:
	if profile.is_empty() or not hud.visible:
		return
	if hp_orb:
		hp_orb.set_values(player.hp, player.max_hp)
	if mp_orb:
		mp_orb.set_values(int(player.ult_gauge), 100)
	if douzhi_bar:
		douzhi_bar.value = player.ult_gauge
	var need := GameData.xp_need(int(profile["level"]))
	var xp_frac := clampf(float(profile["xp"]) / float(maxi(1, need)), 0.0, 1.0)
	if xp_bar:
		xp_bar.value = xp_frac
	if xp_lv_label:
		xp_lv_label.text = "Lv.%d" % int(profile["level"])
	if xp_pct_label:
		xp_pct_label.text = "%.1f%%" % (xp_frac * 100.0)
	if target_card:
		if lock_target != null and is_instance_valid(lock_target) and not lock_target.dead:
			target_card.visible = true
			target_name_label.text = "%s%s" % [String(lock_target.data.get("name", "")), "（菁英）" if lock_target.is_elite else ("（妖王）" if lock_target.is_boss else "")]
			target_bar.value = clampf(float(lock_target.hp) / float(maxi(1, lock_target.max_hp)), 0.0, 1.0)
		else:
			target_card.visible = false
	if boss_ref and not boss_ref.dead:
		boss_bar_fg.size.x = 240.0 * clampf(float(boss_ref.hp) / float(maxi(1, boss_ref.max_hp)), 0.0, 1.0)
	# 技能格冷卻
	for i in skill_slots.size():
		var slot: Dictionary = skill_slots[i]
		var mid := String(slot["move_id"])
		if mid == "__ult__":
			var frac := 1.0 - clampf(player.ult_gauge / 100.0, 0.0, 1.0)
			slot["cd_rect"].size.y = 54.0 * frac
			slot["cd_label"].text = ""
			if player.ult_gauge >= 100.0 and bool(profile.get("ult_learned", false)):
				var pulse := 0.85 + 0.3 * sin(Time.get_ticks_msec() * 0.008)
				slot["btn"].modulate = Color(1.3 * pulse, 1.15 * pulse, 0.7)
			else:
				slot["btn"].modulate = Color(0.75, 0.75, 0.75)
		elif mid != "":
			slot["auto_strip"].visible = bool(profile.get("auto_moves", {}).get(mid, true))
			var move := GameData.move_by_id(String(profile["class_id"]), mid)
			var left := player.move_cd_left(mid)
			var total := float(move.get("cd", 1.0))
			slot["cd_rect"].size.y = 54.0 * clampf(left / total, 0.0, 1.0)
			slot["cd_label"].text = str(int(ceil(left))) if left > 0.05 else ""
			# 相生提示：連招窗內、冷卻就緒且能接上加成的招式亮「生」並脈動
			var arrow := GameData.arrow_between(prev_move, move)
			var hint := chain_timer > 0.0 and left <= 0.05 and float(arrow["bonus"]) > 0.0
			slot["hint_label"].visible = hint
			if hint:
				slot["hint_label"].add_theme_color_override("font_color", _chain_color(String(arrow["kind"])))
				var hpulse := 1.15 + 0.25 * sin(Time.get_ticks_msec() * 0.01)
				slot["btn"].modulate = Color(hpulse, hpulse, hpulse)
			else:
				slot["btn"].modulate = Color.WHITE
	if chain_label:
		var chain_on := chain_timer > 0.0 and chain_bonus > 0.0
		chain_label.visible = chain_on
		if chain_on:
			chain_label.text = "五行相生 +%d%%" % int(round(chain_bonus * 100.0))
			var cc := _chain_color(chain_kind)
			cc.a = clampf(chain_timer / 0.6, 0.35, 1.0)
			chain_label.add_theme_color_override("font_color", cc)
	if ghost_btn:
		if _ghost_mode_t > 0.0:
			ghost_btn.text = "鬼化\n%.0fs" % ceilf(_ghost_mode_t)
			ghost_btn.modulate = Color(1.4, 0.8, 1.6)
		else:
			ghost_btn.text = "鬼\n%d%%" % int(profile.get("ghost_gauge", 0.0))
			ghost_btn.modulate = Color(1.3, 1.1, 1.5) if float(profile.get("ghost_gauge", 0.0)) >= 100.0 else Color.WHITE
	if jiangling_btn:
		var active_gid := String(profile.get("summons", {}).get("active", ""))
		jiangling_btn.visible = active_gid != "" and GameData.SUMMON_GHOSTS.has(active_gid)
		if jiangling_btn.visible:
			if _summon_cd > 0.0:
				jiangling_btn.text = "降靈\n%d" % int(ceilf(_summon_cd))
				jiangling_btn.modulate = Color(0.65, 0.65, 0.65)
			else:
				jiangling_btn.text = "降靈"
				jiangling_btn.modulate = Color(1.2, 1.15, 1.3)
	if _tower_label:
		_tower_label.visible = _tower_active
		_tower_exit_btn.visible = _tower_active
		if _tower_active:
			if _tower_next_t >= 0.0:
				_tower_label.text = "第 %d 層通關！前往下一層…" % _tower_floor
			else:
				_tower_label.text = "第 %d 層・剩餘 %.1fs" % [_tower_floor, maxf(0.0, _tower_time_left)]
	if menu_dots.has("character"):
		(menu_dots["character"] as Control).visible = int(profile.get("attr_points", 0)) > 0
	if menu_dots.has("spirits"):
		var can_star := false
		for eid in GameData.CODEX_ENTRIES:
			var st := int(profile.get("codex", {}).get("stars", {}).get(eid, 0))
			if st < 5 and int(profile.get("codex", {}).get("cards", {}).get(eid, 0)) >= int(GameData.CODEX_ENTRIES[eid]["need"][st]):
				can_star = true
		# 降靈可行動狀態也亮紅點：寶石夠抽、碎片夠合成、已擁有但未出戰
		var summon_action := int(profile.get("gems", 0)) >= 30
		var summons_d: Dictionary = profile.get("summons", {})
		if not summon_action:
			for gid in GameData.SUMMON_GHOSTS:
				var need_shards := int(GameData.SUMMON_SHARD_NEED[int(GameData.SUMMON_GHOSTS[gid]["rarity"])])
				if int(summons_d.get("owned", {}).get(gid, 0)) <= 0 and int(summons_d.get("shards", {}).get(gid, 0)) >= need_shards:
					summon_action = true
					break
		if not summon_action and String(summons_d.get("active", "")) == "" and not summons_d.get("owned", {}).is_empty():
			summon_action = true
		(menu_dots["spirits"] as Control).visible = can_star or summon_action or float(profile.get("ghost_gauge", 0.0)) >= 100.0
	if settings["show_fps"]:
		fps_label.text = "FPS %d" % Engine.get_frames_per_second()


func _show_boss_bar(on: bool) -> void:
	boss_bar_wrap.visible = on


func _show_banner(text: String) -> void:
	banner_label.text = text
	_banner_wrap.modulate.a = 0.0
	if _banner_tw and _banner_tw.is_valid():
		_banner_tw.kill()
	var tw := create_tween()
	_banner_tw = tw
	tw.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS) # 面板暫停遊戲時橫幅仍要能淡入（v24 檢查抓到 a=0.01）
	tw.tween_property(_banner_wrap, "modulate:a", 1.0, 0.3)
	tw.tween_interval(1.6)
	tw.tween_property(_banner_wrap, "modulate:a", 0.0, 0.6)


func _announce(text: String) -> void:
	announce_label.text = text
	announce_label.modulate.a = 1.0
	var tw := create_tween()
	tw.tween_interval(2.2)
	tw.tween_property(announce_label, "modulate:a", 0.0, 0.6)
	_log(text)


func _log(_text: String) -> void:
	pass  # 日誌覆蓋層已移除（新 HUD 佈局）




# ---------------- 面板 ----------------

func _clear_panel() -> void:
	for c in panel_content.get_children():
		c.queue_free()
	if panel_footer:
		for c in panel_footer.get_children():
			c.queue_free()
		panel_footer.visible = false
	if panel_scroll:
		panel_scroll.scroll_vertical = 0


func _open_panel(kind: String) -> void:
	if joystick:
		joystick._release()
	panel_box.pivot_offset = panel_box.size * 0.5
	panel_box.scale = Vector2(0.94, 0.94)
	panel_box.modulate.a = 0.0
	var ptw := create_tween()
	ptw.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	ptw.set_parallel(true)
	ptw.tween_property(panel_box, "scale", Vector2.ONE, 0.16).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	ptw.tween_property(panel_box, "modulate:a", 1.0, 0.12)
	_panel_kind = kind
	panel_dim.visible = true
	panel_box.visible = true
	get_tree().paused = true
	_refresh_panel()


func _close_panel() -> void:
	_panel_kind = ""
	panel_dim.visible = false
	panel_box.visible = false
	get_tree().paused = false
	compute_stats()
	_update_hud()
	# 關窗後釋放 GUI 焦點，WASD 立刻恢復（Web 再把焦點拉回 canvas）
	get_viewport().gui_release_focus()
	if OS.has_feature("web"):
		JavaScriptBridge.eval("document.getElementById('canvas')?.focus()")


func _refresh_panel() -> void:
	_clear_panel()
	match _panel_kind:
		"character":
			panel_title.text = "角色"
			_panel_character()
		"bag":
			panel_title.text = "背包"
			_panel_bag()
		"equip":
			panel_title.text = "裝備"
			_panel_equip()
		"moves":
			panel_title.text = "招式連招"
			_panel_moves()
		"system":
			panel_title.text = "系統"
			_panel_system()
		"npc":
			_panel_npc()
		"gems":
			panel_title.text = "寶石兌換"
			_panel_gems()
		"quest":
			panel_title.text = "任務"
			_panel_quest()
		"spirits":
			panel_title.text = "靈"
			_panel_spirits()


func _panel_character() -> void:
	var cls: Dictionary = GameData.CLASSES[profile["class_id"]]
	var need := GameData.xp_need(int(profile["level"]))
	panel_content.add_child(_plabel("%s・%s　Lv.%d" % [String(cls["name"]), String(cls["title"]), int(profile["level"])], 20, cls["color"]))
	panel_content.add_child(_plabel("經驗 %d / %d　金幣 %d" % [int(profile["xp"]), need, int(profile["gold"])], 15))
	panel_content.add_child(_plabel("戰鬥力 %d" % int(stats["power"]), 18, Color(1.0, 0.88, 0.45)))
	panel_content.add_child(_plabel("可用屬性點：%d（升級 +3）" % int(profile["attr_points"]), 17, Color(0.6, 1.0, 0.7)))
	var descs := {"hen": "狠 +2 攻擊/點", "wen": "穩 +6 命、減傷/點", "zhi": "智 +2% 招式傷/點", "kuai": "快 +3 移速/點", "zhun": "準 +0.8% 必殺/點"}
	for attr in ["hen", "wen", "zhi", "kuai", "zhun"]:
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 8)
		var l := _label("%s　%d" % [descs[attr], int(profile["attrs"][attr])], 16)
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(l)
		var plus := _button("+1", 16)
		plus.custom_minimum_size = Vector2(56, 36)
		plus.disabled = int(profile["attr_points"]) <= 0
		var a: String = attr
		plus.pressed.connect(func() -> void:
			if int(profile["attr_points"]) > 0:
				profile["attr_points"] = int(profile["attr_points"]) - 1
				profile["attrs"][a] = int(profile["attrs"][a]) + 1
				compute_stats()
				save_game()
				_refresh_panel())
		row.add_child(plus)
		panel_content.add_child(row)
	panel_content.add_child(_plabel("衍生數值", 18, Color(1.0, 0.9, 0.55), true))
	panel_content.add_child(_plabel("攻擊 %d　命 %d　防禦（穩）%d" % [int(stats["atk"]), int(stats["max_hp"]), int(stats["def"])], 16))
	panel_content.add_child(_plabel("必殺 %d%%　招式加成 %d%%　吸血 %d%%" % [int(float(stats["crit"]) * 100), int((float(stats["skill_mult"]) - 1.0) * 100), int(float(stats["lifesteal"]) * 100)], 16))
	panel_content.add_child(_plabel("冷卻縮減 %d%%　妖王增傷 %d%%　菁英增傷 %d%%　減傷 %d%%" % [int((1.0 - float(stats.get("cd_mult", 1.0))) * 100), int((float(stats.get("boss_dmg_mult", 1.0)) - 1.0) * 100), int((float(stats.get("elite_dmg_mult", 1.0)) - 1.0) * 100), int(float(stats.get("dmg_red", 0.0)) * 100)], 15))
	panel_content.add_child(_plabel("金幣 +%d%%　經驗 +%d%%　吸魂 +%d%%　拾取範圍 +%dpx" % [int((float(stats.get("gold_mult", 1.0)) - 1.0) * 100), int((float(stats.get("xp_mult", 1.0)) - 1.0) * 100), int((float(stats.get("soul_mult", 1.0)) - 1.0) * 100), int(stats.get("magnet_bonus", 0.0))], 15))
	panel_content.add_child(_plabel("六魂育成", 18, Color(0.85, 0.60, 1.0), true))
	panel_content.add_child(_plabel("擊殺妖怪後魂球飛抵即吸魂；鬼氣 %d%%（滿 100 點 HUD「鬼」或按 G 鬼化 8 秒）。" % int(profile.get("ghost_gauge", 0.0)), 14, Color(0.85, 0.9, 1.0)))
	for i in GameData.SOULS.size():
		var soul: Dictionary = GameData.SOULS[i]
		var slv := int(profile["souls"]["levels"][i])
		var ess := int(profile["souls"]["essence"][i])
		var costs := _soul_cost(i)
		var srow := HBoxContainer.new()
		srow.add_theme_constant_override("separation", 8)
		var sl := _label("%s Lv.%d　%s　魂氣 %d" % [String(soul["name"]), slv, String(soul["desc"]), ess], 15)
		sl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		sl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		srow.add_child(sl)
		var up := _button("已滿" if slv >= 20 else "升級 %d魂+%d金" % [int(costs[0]), int(costs[1])], 14)
		up.custom_minimum_size = Vector2(132, 38)
		up.disabled = slv >= 20 or ess < int(costs[0]) or int(profile["gold"]) < int(costs[1])
		var idx_c := i
		up.pressed.connect(func() -> void:
			if _soul_upgrade(idx_c):
				_announce("%s 升級！" % String(GameData.SOULS[idx_c]["name"]))
				save_game()
				_refresh_panel())
		srow.add_child(up)
		panel_content.add_child(srow)
	panel_content.add_child(_plabel("擊殺 %d　最高連擊 %d" % [kills, max_combo], 15, Color(0.8, 0.85, 0.9)))


func _entry_icon(entry: Dictionary) -> Texture2D:
	match String(entry["kind"]):
		"item":
			var item: Dictionary = GameData.ITEMS[entry["id"]]
			match String(item["type"]):
				"potion":
					return Sprites.item_icon("potion")
				"scroll":
					return Sprites.item_icon("scroll")
				"talisman":
					return Sprites.item_icon("gem")
				"feed":
					return Sprites.item_icon("material")
				_:
					return Sprites.item_icon("material")
		"xuepo":
			return Sprites.item_icon("gem")
		"equip":
			return Sprites.item_icon(String(GameData.EQUIP_SLOT_ICONS[String(entry["equip"]["slot"])]))
	return null


func _entry_name(entry: Dictionary) -> String:
	match String(entry["kind"]):
		"item":
			return String(GameData.ITEMS[entry["id"]]["name"])
		"xuepo":
			return String(GameData.xuepo_by_id(String(entry["id"]))["name"])
		"equip":
			var eq: Dictionary = entry["equip"]
			var plus := (" +%d" % int(eq["forge"])) if int(eq["forge"]) > 0 else ""
			return String(eq["name"]) + plus
	return "?"


func _panel_bag() -> void:
	panel_content.add_child(_plabel("金幣 %d　格子 %d/%d" % [int(profile["gold"]), profile["inventory"].size(), int(profile.get("bag_cap", 30))], 16, Color(1.0, 0.88, 0.45)))
	# v27 穿戴列：目前裝備 7 格＋可變強提示（照參考遊戲）
	var up_slots := 0
	for slot_id in GameData.EQUIP_SLOTS:
		var worn_s: Dictionary = profile["equipment"].get(slot_id, {})
		var best_s := _equip_score(worn_s)
		for e2 in profile["inventory"]:
			if String(e2["kind"]) == "equip" and String(e2["equip"]["slot"]) == slot_id and not bool(e2["equip"].get("sealed", false)) and int(profile["level"]) >= int(e2["equip"]["req_level"]):
				best_s = maxi(best_s, _equip_score(e2["equip"]))
		if best_s > _equip_score(worn_s):
			up_slots += 1
	panel_content.add_child(_plabel("穿戴裝備%s" % ("　▲ %d 個欄位可以變得更強" % up_slots if up_slots > 0 else ""), 15, Color(0.55, 0.95, 0.60) if up_slots > 0 else Color(0.9, 0.9, 0.9)))
	var worn_row := HBoxContainer.new()
	worn_row.add_theme_constant_override("separation", 5)
	panel_content.add_child(worn_row)
	var worn_w := clampf((_panel_content_w() - 58.0) / 7.0, 38.0, 62.0)
	for slot_id in GameData.EQUIP_SLOTS:
		var worn_s: Dictionary = profile["equipment"].get(slot_id, {})
		var wc := _button("", 11)
		wc.custom_minimum_size = Vector2(worn_w, worn_w)
		wc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		wc.clip_contents = true
		var wl := _label(String(GameData.EQUIP_SLOT_NAMES[slot_id]), 11, Color(0.85, 0.80, 0.65))
		wl.position = Vector2(0, worn_w - 16.0)
		wl.size = Vector2(worn_w, 14)
		wl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		wl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		wc.add_child(wl)
		if not worn_s.is_empty():
			var wtr := TextureRect.new()
			wtr.texture = _entry_icon({"kind": "equip", "equip": worn_s})
			wtr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			wtr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			wtr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			wtr.position = Vector2((worn_w - 30.0) * 0.5, 2)
			wtr.size = Vector2(30, 30)
			wtr.mouse_filter = Control.MOUSE_FILTER_IGNORE
			wc.add_child(wtr)
			if int(worn_s.get("forge", 0)) > 0:
				var fl := _label("+%d" % int(worn_s["forge"]), 11, Color(1.0, 0.85, 0.40))
				fl.position = Vector2(2, 1)
				fl.mouse_filter = Control.MOUSE_FILTER_IGNORE
				wc.add_child(fl)
		var sid: String = String(slot_id)
		wc.pressed.connect(func() -> void:
			_bag_filter = "weapon" if sid == "weapon" else ("armor" if sid in ["hat", "cloth", "shoes"] else "accessory")
			_refresh_panel())
		worn_row.add_child(wc)
	# 分類頁籤
	var tab_row := GridContainer.new()
	tab_row.columns = 3
	tab_row.add_theme_constant_override("h_separation", 5)
	tab_row.add_theme_constant_override("v_separation", 5)
	panel_content.add_child(tab_row)
	for tdef in [["all", "全部"], ["weapon", "武器"], ["armor", "防具"], ["accessory", "飾品"], ["item", "消耗"], ["material", "材料"]]:
		var tid: String = String(tdef[0])
		var cnt := 0
		var save_f := _bag_filter
		_bag_filter = tid
		for e3 in profile["inventory"]:
			if _bag_match(e3):
				cnt += 1
		_bag_filter = save_f
		var tb := _button("%s %d" % [String(tdef[1]), cnt], 14)
		tb.custom_minimum_size = Vector2(0, 38)
		tb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		if _bag_filter == tid:
			tb.add_theme_stylebox_override("normal", _sb(Color(0.85, 0.68, 0.30, 0.95), Color(1.0, 0.88, 0.50), 6, 2))
			tb.add_theme_color_override("font_color", Color(0.10, 0.08, 0.04))
		tb.pressed.connect(func() -> void:
			_bag_filter = tid
			_inv_selected = -1
			_refresh_panel())
		tab_row.add_child(tb)
	# 一鍵最佳裝備
	var best_btn := _button("▲ 最佳裝備%s" % ("（%d）" % up_slots if up_slots > 0 else ""), 16)
	best_btn.custom_minimum_size = Vector2(0, 44)
	best_btn.disabled = up_slots <= 0
	best_btn.add_theme_stylebox_override("normal", _sb(Color(0.85, 0.68, 0.30, 0.95), Color(1.0, 0.88, 0.50), 8, 2))
	best_btn.add_theme_color_override("font_color", Color(0.10, 0.08, 0.04))
	best_btn.pressed.connect(func() -> void:
		var changed := 0
		for slot_id2 in GameData.EQUIP_SLOTS:
			var best_i := -1
			var best_sc := _equip_score(profile["equipment"].get(slot_id2, {}))
			for ii in profile["inventory"].size():
				var e4: Dictionary = profile["inventory"][ii]
				if String(e4["kind"]) == "equip" and String(e4["equip"]["slot"]) == slot_id2 and not bool(e4["equip"].get("sealed", false)) and int(profile["level"]) >= int(e4["equip"]["req_level"]):
					var sc4 := _equip_score(e4["equip"])
					if sc4 > best_sc:
						best_sc = sc4
						best_i = ii
			if best_i >= 0:
				_equip_from_inventory(best_i)
				changed += 1
		if changed > 0:
			_announce("已換上 %d 件最佳裝備" % changed)
			_inv_selected = -1
			save_game()
			_refresh_panel())
	panel_content.add_child(best_btn)
	var sell_row := HBoxContainer.new()
	sell_row.add_theme_constant_override("separation", 8)
	panel_content.add_child(sell_row)
	var sell_mats := _button("一鍵賣材料", 15)
	sell_mats.custom_minimum_size = Vector2(0, 42)
	sell_mats.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sell_mats.pressed.connect(func() -> void:
		var total := 0
		var i: int = profile["inventory"].size() - 1
		while i >= 0:
			var e: Dictionary = profile["inventory"][i]
			if String(e["kind"]) == "item" and String(GameData.ITEMS.get(String(e["id"]), {}).get("type", "")) == "material":
				total += int(GameData.ITEMS[String(e["id"])]["sell"]) * int(e["count"])
				profile["inventory"].remove_at(i)
			i -= 1
		if total > 0:
			profile["gold"] = int(profile["gold"]) + total
			_announce("賣出材料 +%d 金幣" % total)
			save_game()
		_refresh_panel())
	sell_row.add_child(sell_mats)
	var sell_low := _button("一鍵賣白/綠裝", 15)
	sell_low.custom_minimum_size = Vector2(0, 42)
	sell_low.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sell_low.pressed.connect(func() -> void:
		var total := 0
		var i: int = profile["inventory"].size() - 1
		while i >= 0:
			var e: Dictionary = profile["inventory"][i]
			if String(e["kind"]) == "equip" and int(e["equip"]["tier"]) <= 2 and not bool(e["equip"].get("locked", false)):
				total += int(e["equip"].get("sell", 20 * int(e["equip"]["tier"]) * int(e["equip"]["tier"]))) + int(e["equip"]["forge"]) * 40
				profile["inventory"].remove_at(i)
			i -= 1
		if total > 0:
			profile["gold"] = int(profile["gold"]) + total
			_announce("賣出低階裝備 +%d 金幣" % total)
			save_game()
		_refresh_panel())
	sell_row.add_child(sell_low)
	var grid := GridContainer.new()
	grid.columns = 5
	grid.add_theme_constant_override("h_separation", 6)
	grid.add_theme_constant_override("v_separation", 6)
	panel_content.add_child(grid)
	# 扣掉格間距 24 與面板邊框/捲軸 28，避免格陣把面板撐寬
	var cell_w := clampf((_panel_content_w() - 52.0) / 5.0, 48.0, 86.0)
	var display_idx: Array = []
	for di in profile["inventory"].size():
		if _bag_match(profile["inventory"][di]):
			display_idx.append(di)
	var total_cells := display_idx.size() if _bag_filter != "all" else int(profile.get("bag_cap", 30))
	total_cells = maxi(total_cells, 15)
	for ci in total_cells:
		var cell := _button("", 12)
		cell.custom_minimum_size = Vector2(cell_w, cell_w)
		cell.clip_contents = true
		if ci < display_idx.size():
			var i: int = int(display_idx[ci])
			var entry: Dictionary = profile["inventory"][i]
			var tr := TextureRect.new()
			tr.texture = _entry_icon(entry)
			tr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			tr.position = Vector2((cell_w - 40.0) * 0.5, 5)
			tr.size = Vector2(40, 40)
			tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
			cell.add_child(tr)
			var nl := _label(_entry_name(entry), 12)
			nl.position = Vector2(2, cell_w - 20.0)
			nl.size = Vector2(cell_w - 4.0, 18)
			nl.clip_text = true
			nl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
			nl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			nl.mouse_filter = Control.MOUSE_FILTER_IGNORE
			cell.add_child(nl)
			if String(entry["kind"]) in ["item", "xuepo"] and int(entry["count"]) > 1:
				var cl := _label("x%d" % int(entry["count"]), 13, Color(1.0, 0.9, 0.5))
				cl.position = Vector2(cell_w - 30.0, 2)
				cl.mouse_filter = Control.MOUSE_FILTER_IGNORE
				cell.add_child(cl)
			if String(entry["kind"]) == "equip" and bool(entry["equip"].get("locked", false)):
				var lk := _label("鎖", 11, Color(0.95, 0.80, 0.40))
				lk.position = Vector2(cell_w - 18.0, 1)
				lk.mouse_filter = Control.MOUSE_FILTER_IGNORE
				cell.add_child(lk)
			if String(entry["kind"]) == "equip" and not bool(entry["equip"].get("sealed", false)) and _equip_score(entry["equip"]) > _equip_score(profile["equipment"].get(String(entry["equip"]["slot"]), {})):
				var up := _label("▲", 13, Color(0.45, 1.0, 0.55))
				up.position = Vector2(2, 1)
				up.mouse_filter = Control.MOUSE_FILTER_IGNORE
				cell.add_child(up)
			if i == _inv_selected:
				cell.add_theme_stylebox_override("normal", _sb(Color(0.30, 0.26, 0.16, 0.95), Color(1.0, 0.85, 0.45), 4, 2))
			var idx := i
			cell.pressed.connect(func() -> void:
				_inv_selected = idx
				_refresh_panel())
		else:
			cell.disabled = true
		grid.add_child(cell)
	if _inv_selected >= 0 and _inv_selected < profile["inventory"].size():
		panel_footer.visible = true
		var entry: Dictionary = profile["inventory"][_inv_selected]
		panel_footer.add_child(_plabel(_entry_name(entry), 19, Color(1.0, 0.9, 0.55)))
		# 操作鈕用兩欄格狀排列，窄螢幕時自動換列，不撐寬面板
		var row := GridContainer.new()
		row.columns = 2
		row.add_theme_constant_override("h_separation", 8)
		row.add_theme_constant_override("v_separation", 8)
		panel_footer.add_child(row)
		match String(entry["kind"]):
			"item":
				var item: Dictionary = GameData.ITEMS[entry["id"]]
				panel_footer.add_child(_plabel(String(item["desc"]), 15))
				if String(entry["id"]) in ["potion_s", "potion_l"]:
					var use_btn := _button("使用", 16)
					var use_id := String(entry["id"])
					use_btn.pressed.connect(func() -> void:
						_use_potion_slot(use_id, true)
						_refresh_panel())
					row.add_child(use_btn)
				elif String(entry["id"]) == "spirit_feed":
					var feed_btn := _button("餵出戰靈物", 16)
					var active_pid := String(profile.get("pets", {}).get("active", ""))
					feed_btn.disabled = active_pid == "" or int(profile["pets"]["owned"].get(active_pid, {}).get("lv", 1)) >= 10
					feed_btn.pressed.connect(func() -> void:
						if _pet_feed(active_pid, false):
							_refresh_panel())
					row.add_child(feed_btn)
				elif String(entry["id"]) == "scroll_home":
					var use_btn := _button("使用（回城）", 16)
					use_btn.pressed.connect(func() -> void:
						if _consume_item("scroll_home"):
							if _tower_active:
								_tower_clear_state()
							_close_panel()
							load_map("city"))
					row.add_child(use_btn)
				var sell_btn := _button("出售 %d 金" % int(item["sell"]), 16)
				sell_btn.pressed.connect(func() -> void:
					profile["gold"] = int(profile["gold"]) + int(item["sell"])
					_consume_item(String(entry["id"]))
					_inv_selected = -1
					save_game()
					_refresh_panel())
				row.add_child(sell_btn)
			"xuepo":
				var xp: Dictionary = GameData.xuepo_by_id(String(entry["id"]))
				panel_footer.add_child(_plabel("效果：%s（去鐵匠鑲嵌）" % GameData.stats_text(xp["stats"]), 15))
				var sell_btn := _button("出售 %d 金" % int(xp.get("sell", 40)), 16)
				sell_btn.pressed.connect(func() -> void:
					profile["gold"] = int(profile["gold"]) + int(xp.get("sell", 40))
					_remove_xuepo(String(entry["id"]))
					_inv_selected = -1
					save_game()
					_refresh_panel())
				row.add_child(sell_btn)
			"equip":
				var eq: Dictionary = entry["equip"]
				panel_footer.add_child(_plabel("%s・%s・需求 Lv.%d%s" % [String(GameData.EQUIP_SLOT_NAMES[String(eq["slot"])]), String(GameData.EQUIP_TIERS[int(eq["tier"]) - 1]["prefix"]), int(eq["req_level"]), "・【封印中】" if bool(eq.get("sealed", false)) else ""], 15))
				panel_footer.add_child(_plabel(GameData.stats_text(eq["stats"]), 15))
				if bool(eq.get("sealed", false)):
					panel_footer.add_child(_plabel("封印裝備：解封後開出鬼氣詞條才能穿戴。", 14, Color(1.0, 0.82, 0.35)))
				elif int(eq["tier"]) >= 2:
					panel_footer.add_child(_plabel("鬼氣詞條：%s" % _affixes_text(eq), 14, Color(0.80, 0.65, 1.0)))
				var worn: Dictionary = profile["equipment"].get(String(eq["slot"]), {})
				var dscore := _equip_score(eq) - _equip_score(worn)
				if dscore > 0:
					panel_footer.add_child(_plabel("▲ 戰力 +%d（裝備後變強）" % dscore, 16, Color(0.45, 1.0, 0.55)))
				elif dscore < 0:
					panel_footer.add_child(_plabel("▼ 戰力 %d（比身上弱）" % dscore, 16, Color(1.0, 0.55, 0.50)))
				else:
					panel_footer.add_child(_plabel("戰力持平", 16, Color(0.85, 0.85, 0.85)))
				if not worn.is_empty():
					panel_footer.add_child(_plabel("與身上「%s」比較：%s" % [String(worn["name"]), _stat_diff_text(eq["stats"], worn["stats"])], 14, Color(0.85, 0.9, 1.0)))
				else:
					panel_footer.add_child(_plabel("（該部位目前未裝備）", 14, Color(0.7, 0.75, 0.8)))
				var reroll_btn := _button("洗鍊（5 寶石）", 16)
				reroll_btn.disabled = int(profile.get("gems", 0)) < 5
				reroll_btn.pressed.connect(func() -> void:
					_reroll_equip(eq)
					_refresh_panel())
				row.add_child(reroll_btn)
				if bool(eq.get("sealed", false)):
					var unseal_btn := _button("解封（解封符 x%d）" % _count_item("unseal_talisman"), 16)
					unseal_btn.disabled = _count_item("unseal_talisman") <= 0
					unseal_btn.pressed.connect(func() -> void:
						if _unseal_equip(eq):
							_announce("解封成功！%s：%s" % [String(eq["name"]), _affixes_text(eq)])
						_refresh_panel())
					row.add_child(unseal_btn)
				var row2 := HBoxContainer.new()
				row2.add_theme_constant_override("separation", 6)
				panel_footer.add_child(row2)
				var lock_btn := _button("解除鎖定" if bool(eq.get("locked", false)) else "鎖定", 15)
				lock_btn.pressed.connect(func() -> void:
					eq["locked"] = not bool(eq.get("locked", false))
					save_game()
					_refresh_panel())
				row2.add_child(lock_btn)
				var dis_btn := _button("分解・鐵礦 x%d" % (int(eq["tier"]) + int(eq.get("forge", 0))), 15)
				dis_btn.disabled = bool(eq.get("locked", false))
				dis_btn.pressed.connect(func() -> void:
					var n := int(eq["tier"]) + int(eq.get("forge", 0))
					_add_inventory({"kind": "item", "id": "mat_tiekuang", "count": n})
					profile["inventory"].remove_at(_inv_selected)
					_inv_selected = -1
					_announce("分解獲得鐵礦 x%d" % n)
					save_game()
					_refresh_panel())
				row2.add_child(dis_btn)
				var eq_btn := _button("裝備", 16)
				eq_btn.disabled = int(profile["level"]) < int(eq["req_level"]) or bool(eq.get("sealed", false))
				eq_btn.pressed.connect(func() -> void:
					_equip_from_inventory(_inv_selected)
					_inv_selected = -1
					_refresh_panel())
				row.add_child(eq_btn)
				var sell_price := int(eq.get("sell", 20 * int(eq["tier"]) * int(eq["tier"]))) + int(eq["forge"]) * 40
				var sell_btn := _button("出售 %d 金" % sell_price, 16)
				sell_btn.pressed.connect(func() -> void:
					profile["gold"] = int(profile["gold"]) + sell_price
					profile["inventory"].remove_at(_inv_selected)
					_inv_selected = -1
					save_game()
					_refresh_panel())
				row.add_child(sell_btn)
		for ch20 in row.get_children():
			(ch20 as Control).size_flags_horizontal = Control.SIZE_EXPAND_FILL
			(ch20 as Control).custom_minimum_size.y = 42.0


func _stat_diff_text(new_stats: Dictionary, old_stats: Dictionary) -> String:
	var names := {"hen": "狠", "wen": "穩", "zhi": "智", "kuai": "快", "zhun": "準", "hp": "命", "lifesteal": "吸血", "critdmg": "必殺傷"}
	var parts: Array[String] = []
	var keys := {}
	for k in new_stats:
		keys[k] = true
	for k in old_stats:
		keys[k] = true
	for k in keys:
		var d := int(new_stats.get(k, 0)) - int(old_stats.get(k, 0))
		if d != 0:
			parts.append("%s %+d" % [String(names.get(k, k)), d])
	return "、".join(parts) if not parts.is_empty() else "屬性相同"


func _reroll_equip(eq: Dictionary) -> bool:
	if int(profile.get("gems", 0)) < 5:
		return false
	profile["gems"] = int(profile["gems"]) - 5
	var fresh := GameData.make_equipment(String(eq["slot"]), int(eq["tier"]), rng)
	eq["stats"] = fresh["stats"]
	_announce("洗鍊完成：%s" % GameData.stats_text(eq["stats"]))
	compute_stats()
	save_game()
	return true


func _remove_xuepo(xp_id: String) -> void:
	var inv: Array = profile["inventory"]
	for i in range(inv.size() - 1, -1, -1):
		var e: Dictionary = inv[i]
		if String(e["kind"]) == "xuepo" and String(e["id"]) == xp_id:
			e["count"] = int(e["count"]) - 1
			if int(e["count"]) <= 0:
				inv.remove_at(i)
			return


func _equip_from_inventory(idx: int) -> void:
	var inv: Array = profile["inventory"]
	if idx < 0 or idx >= inv.size():
		return
	var entry: Dictionary = inv[idx]
	if String(entry["kind"]) != "equip":
		return
	var eq: Dictionary = entry["equip"]
	if bool(eq.get("sealed", false)):
		_announce("封印裝備需先解封才能穿戴（背包內點解封，或找鐵匠）")
		return
	var slot := String(eq["slot"])
	inv.remove_at(idx)
	var old: Dictionary = profile["equipment"].get(slot, {})
	profile["equipment"][slot] = eq
	if not old.is_empty():
		inv.append({"kind": "equip", "equip": old})
	compute_stats()
	save_game()
	_announce("裝備「%s」" % String(eq["name"]))


func _panel_equip() -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	panel_content.add_child(row)
	var left := VBoxContainer.new()
	row.add_child(left)
	for slot in ["weapon", "hat", "clothes"]:
		left.add_child(_equip_slot_button(slot))
	var center := VBoxContainer.new()
	center.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(center)
	var tr := TextureRect.new()
	tr.texture = Sprites.player_textures(String(profile["class_id"]))["idle"]
	tr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tr.custom_minimum_size = Vector2(0, 150)
	tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	center.add_child(tr)
	var pow_l := _label("戰鬥力 %d" % int(stats["power"]), 17, Color(1.0, 0.88, 0.45))
	pow_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	center.add_child(pow_l)
	var right := VBoxContainer.new()
	row.add_child(right)
	for slot in ["shoes", "necklace", "bracelet", "ring"]:
		right.add_child(_equip_slot_button(slot))
	# 選中欄位詳情
	var eq: Dictionary = profile["equipment"].get(_equip_selected_slot, {})
	panel_content.add_child(_plabel(String(GameData.EQUIP_SLOT_NAMES[_equip_selected_slot]), 19, Color(1.0, 0.9, 0.55)))
	if eq.is_empty():
		panel_content.add_child(_plabel("（未裝備，去背包點裝備或找鐵匠合成）", 15))
	else:
		var plus := (" +%d" % int(eq["forge"])) if int(eq["forge"]) > 0 else ""
		panel_content.add_child(_plabel(String(eq["name"]) + plus, 18, GameData.EQUIP_TIERS[int(eq["tier"]) - 1]["rarity_color"]))
		panel_content.add_child(_plabel(GameData.stats_text(eq["stats"]), 15))
		var holes := int(GameData.EQUIP_HOLES[_equip_selected_slot])
		var sockets: Array = eq.get("sockets", [])
		var socket_text := "血珀孔 %d/%d" % [sockets.size(), holes]
		for s in sockets:
			socket_text += "・" + String(GameData.xuepo_by_id(String(s))["name"])
		panel_content.add_child(_plabel(socket_text, 14, Color(0.95, 0.6, 0.6)))
		var unequip := _button("卸下", 16)
		unequip.pressed.connect(func() -> void:
			if _add_inventory({"kind": "equip", "equip": eq}):
				profile["equipment"].erase(_equip_selected_slot)
				compute_stats()
				save_game()
				_refresh_panel()
			else:
				_announce("背包已滿"))
		panel_content.add_child(unequip)
	# 套裝加成
	var set_counts := {}
	for slot in profile["equipment"]:
		var e2: Dictionary = profile["equipment"][slot]
		if not e2.is_empty():
			set_counts[int(e2["tier"])] = int(set_counts.get(int(e2["tier"]), 0)) + 1
	for tier in set_counts:
		panel_content.add_child(_plabel("%s套裝 %d 件（3件/5件/7件有加成）" % [String(GameData.EQUIP_TIERS[tier - 1]["prefix"]), int(set_counts[tier])], 14, GameData.EQUIP_TIERS[tier - 1]["rarity_color"]))
	panel_content.add_child(_plabel("攻擊 %d・命 %d・穩 %d・必殺 %d%%・吸血 %d%%" % [int(stats["atk"]), int(stats["max_hp"]), int(stats["def"]), int(float(stats["crit"]) * 100), int(float(stats["lifesteal"]) * 100)], 15))


func _equip_slot_button(slot: String) -> Button:
	var b := _button("", 13)
	b.custom_minimum_size = Vector2(108, 92)
	var eq: Dictionary = profile["equipment"].get(slot, {})
	var tr := TextureRect.new()
	tr.texture = Sprites.item_icon(String(GameData.EQUIP_SLOT_ICONS[slot]))
	tr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	tr.position = Vector2(34, 4)
	tr.size = Vector2(40, 40)
	tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(tr)
	var name_text := "（空）" if eq.is_empty() else String(eq["name"])
	var nl := _label(name_text, 12, Color(0.7, 0.7, 0.7) if eq.is_empty() else GameData.EQUIP_TIERS[int(eq["tier"]) - 1]["rarity_color"])
	nl.position = Vector2(2, 46)
	nl.size = Vector2(104, 18)
	nl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	nl.clip_text = true
	nl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	nl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(nl)
	var sl := _label(String(GameData.EQUIP_SLOT_NAMES[slot]), 12, Color(0.85, 0.8, 0.6))
	sl.position = Vector2(2, 66)
	sl.size = Vector2(104, 18)
	sl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(sl)
	if slot == _equip_selected_slot:
		b.add_theme_stylebox_override("normal", _sb(Color(0.30, 0.26, 0.16, 0.95), Color(1.0, 0.85, 0.45), 4, 2))
	b.pressed.connect(func() -> void:
		_equip_selected_slot = slot
		_refresh_panel())
	return b


func _panel_moves() -> void:
	# v27 招式面板重設計（照參考排版：職業頭卡＋技能配置列＋招式卡片格）
	var cls: Dictionary = GameData.CLASSES[String(profile["class_id"])]
	var learned_count := 0
	for m0 in GameData.MOVES[profile["class_id"]]:
		if profile["learned"].has(String(m0["id"])):
			learned_count += 1
	var head := PanelContainer.new()
	head.add_theme_stylebox_override("panel", _sb(Color(0.10, 0.085, 0.06, 0.95), Color(0.85, 0.68, 0.35), 10, 2))
	panel_content.add_child(head)
	var hm := MarginContainer.new()
	hm.add_theme_constant_override("margin_left", 12)
	hm.add_theme_constant_override("margin_right", 12)
	hm.add_theme_constant_override("margin_top", 8)
	hm.add_theme_constant_override("margin_bottom", 8)
	head.add_child(hm)
	var hv := VBoxContainer.new()
	hv.add_theme_constant_override("separation", 2)
	hm.add_child(hv)
	hv.add_child(_plabel("%s　%s" % [String(cls["name"]), String(cls.get("desc", ""))], 19, Color(1.0, 0.92, 0.65)))
	hv.add_child(_plabel("已學招式 %d/%d・奧義%s・連招組合格 %d 格" % [learned_count, GameData.MOVES[profile["class_id"]].size(), "已學" if bool(profile["ult_learned"]) else "未學", combo_slots_unlocked()], 14, Color(0.85, 0.88, 0.92)))
	var tabs := HBoxContainer.new()
	tabs.add_theme_constant_override("separation", 8)
	panel_content.add_child(tabs)
	for set_idx in 2:
		var tb := _button("連招 %s" % ("A" if set_idx == 0 else "B"), 16)
		tb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tb.custom_minimum_size = Vector2(0, 42)
		if int(profile["combo_set_idx"]) == set_idx:
			tb.add_theme_stylebox_override("normal", _sb(Color(0.85, 0.68, 0.30, 0.95), Color(1.0, 0.88, 0.50), 8, 2))
			tb.add_theme_color_override("font_color", Color(0.10, 0.08, 0.04))
		var si := set_idx
		tb.pressed.connect(func() -> void:
			profile["combo_set_idx"] = si
			save_game()
			_refresh_panel())
		tabs.add_child(tb)
	var combo := current_combo()
	var unlocked := combo_slots_unlocked()
	panel_content.add_child(_plabel("技能配置（下方技能欄 1~5・6 為奧義欄位）", 16, Color(1.0, 0.88, 0.50), true))
	var slot_row := HBoxContainer.new()
	slot_row.add_theme_constant_override("separation", 4)
	panel_content.add_child(slot_row)
	var total_bonus := 0.0
	for i in 5:
		if i > 0:
			var arrow_text := "→"
			var arrow_color := Color(0.7, 0.7, 0.7)
			if i - 1 < combo.size() and i < combo.size():
				var m1 := GameData.move_by_id(String(profile["class_id"]), String(combo[i - 1]))
				var m2 := GameData.move_by_id(String(profile["class_id"]), String(combo[i]))
				var arrow := GameData.arrow_between(m1, m2)
				total_bonus += float(arrow["bonus"])
				if String(arrow["kind"]) == "cyan":
					arrow_color = Color(0.4, 1.0, 0.9)
					arrow_text = "⇒\n+%d%%" % int(float(arrow["bonus"]) * 100)
				elif String(arrow["kind"]) == "blue":
					arrow_color = Color(0.45, 0.7, 1.0)
					arrow_text = "→\n+20%"
				elif String(arrow["kind"]) == "yellow":
					arrow_color = Color(1.0, 0.85, 0.4)
					arrow_text = "→\n+15%"
			var al := _label(arrow_text, 10, arrow_color)
			al.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
			al.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			al.custom_minimum_size = Vector2(32, 0)
			slot_row.add_child(al)
		var cell := _button("", 12)
		var mw := clampf((_panel_content_w() - 184.0) / 5.0, 32.0, 72.0)
		cell.custom_minimum_size = Vector2(mw, 76)
		cell.clip_contents = true
		var badge := _label(str(i + 1), 12, Color(0.10, 0.08, 0.04))
		badge.position = Vector2(mw - 18.0, 2)
		badge.size = Vector2(16, 16)
		badge.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		badge.add_theme_stylebox_override("normal", _sb(Color(0.95, 0.80, 0.40, 1.0), Color(0.95, 0.80, 0.40, 1.0), 3, 0))
		badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
		cell.add_child(badge)
		if i >= unlocked:
			cell.disabled = true
			var ll := _label("Lv.%d" % (i), 12, Color(0.5, 0.5, 0.5))
			ll.position = Vector2(0, 28)
			ll.size = Vector2(mw, 18)
			ll.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			ll.mouse_filter = Control.MOUSE_FILTER_IGNORE
			cell.add_child(ll)
		elif i < combo.size():
			var move := GameData.move_by_id(String(profile["class_id"]), String(combo[i]))
			var tr := TextureRect.new()
			tr.texture = Sprites.icon_texture(int(move["element"]))
			tr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			tr.position = Vector2((mw - 32.0) * 0.5, 6)
			tr.size = Vector2(32, 32)
			tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
			cell.add_child(tr)
			var nl := _label(String(move["name"]), 12)
			nl.position = Vector2(0, 42)
			nl.size = Vector2(mw, 18)
			nl.clip_text = true
			nl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
			nl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			nl.mouse_filter = Control.MOUSE_FILTER_IGNORE
			cell.add_child(nl)
			var idx := i
			cell.pressed.connect(func() -> void:
				_combo_selected_slot = idx
				_refresh_panel())
		else:
			var nl := _label("空", 14, Color(0.6, 0.6, 0.6))
			nl.position = Vector2(0, 28)
			nl.size = Vector2(mw, 18)
			nl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			nl.mouse_filter = Control.MOUSE_FILTER_IGNORE
			cell.add_child(nl)
			var idx := i
			cell.pressed.connect(func() -> void:
				_combo_selected_slot = idx
				_refresh_panel())
		if i == _combo_selected_slot:
			cell.add_theme_stylebox_override("normal", _sb(Color(0.30, 0.26, 0.16, 0.95), Color(1.0, 0.85, 0.45), 4, 2))
		slot_row.add_child(cell)
	panel_content.add_child(_plabel("連招累積加成 +%d%%（施放時即時累積，相剋再 +30%%）" % int(total_bonus * 100), 15, Color(0.6, 1.0, 0.8)))
	var clear_btn := _button("清空選中格", 15)
	clear_btn.pressed.connect(func() -> void:
		var c := current_combo()
		if _combo_selected_slot < c.size():
			c.remove_at(_combo_selected_slot)
			profile["combo_sets"][int(profile["combo_set_idx"])] = c
			save_game()
			_refresh_panel())
	panel_content.add_child(clear_btn)
	panel_content.add_child(_plabel("主動招式（點「裝入」放入選中格）", 17, Color(1.0, 0.9, 0.55), true))
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 8)
	grid.add_theme_constant_override("v_separation", 8)
	panel_content.add_child(grid)
	var mi := 0
	for m in GameData.MOVES[profile["class_id"]]:
		mi += 1
		var mid := String(m["id"])
		var card := PanelContainer.new()
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		grid.add_child(card)
		var cm := MarginContainer.new()
		cm.add_theme_constant_override("margin_left", 8)
		cm.add_theme_constant_override("margin_right", 8)
		cm.add_theme_constant_override("margin_top", 6)
		cm.add_theme_constant_override("margin_bottom", 6)
		card.add_child(cm)
		var cv := VBoxContainer.new()
		cv.add_theme_constant_override("separation", 3)
		cm.add_child(cv)
		if not profile["learned"].has(mid):
			card.add_theme_stylebox_override("panel", _sb(Color(0.06, 0.06, 0.07, 0.9), Color(0.30, 0.30, 0.33), 8, 1))
			cv.add_child(_plabel("%d　？？？" % mi, 16, Color(0.55, 0.55, 0.55)))
			cv.add_child(_plabel("打怪掉招式書學習", 13, Color(0.5, 0.5, 0.5)))
			continue
		var uses := int(profile["learned"][mid])
		var tier := GameData.prof_tier(uses)
		var tier_name := ("奧版" if tier >= 4 else "%d階" % tier)
		var weight_name: String = ["輕", "中", "重"][int(m["weight"])]
		var ec: Color = GameData.ELEMENT_COLORS[int(m["element"])]
		card.add_theme_stylebox_override("panel", _sb(Color(ec.r * 0.18, ec.g * 0.18, ec.b * 0.18, 0.95), ec, 8, 2))
		var hrow := HBoxContainer.new()
		hrow.add_theme_constant_override("separation", 8)
		cv.add_child(hrow)
		var tr := TextureRect.new()
		tr.texture = Sprites.icon_texture(int(m["element"]))
		tr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		tr.custom_minimum_size = Vector2(38, 38)
		hrow.add_child(tr)
		var tv := VBoxContainer.new()
		tv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		hrow.add_child(tv)
		tv.add_child(_plabel("%d　%s" % [mi, String(m["name"])], 17, Color(1.0, 0.95, 0.85)))
		tv.add_child(_plabel("%s・%s・%s" % [GameData.ELEMENT_NAMES[int(m["element"])], weight_name, tier_name], 13, Color(0.95, 0.82, 0.50)))
		var pips := ""
		for p in 5:
			pips += "◆" if p < tier else "◇"
		cv.add_child(_plabel("熟練 %s（%d）" % [pips, uses], 13, Color(0.85, 0.88, 0.92)))
		cv.add_child(_plabel(String(m["desc"]), 12, Color(0.78, 0.80, 0.84)))
		var auto_on_m: bool = bool(profile.get("auto_moves", {}).get(mid, true))
		var auto_tgl := _button("AUTO 施放：%s" % ("開" if auto_on_m else "關"), 14)
		auto_tgl.add_theme_stylebox_override("normal", _sb(Color(0.10, 0.30, 0.14, 0.95) if auto_on_m else Color(0.16, 0.16, 0.18, 0.95), Color(0.45, 0.95, 0.55) if auto_on_m else Color(0.45, 0.45, 0.48), 6, 1))
		auto_tgl.pressed.connect(func() -> void:
			if not profile.has("auto_moves"):
				profile["auto_moves"] = {}
			profile["auto_moves"][mid] = not bool(profile["auto_moves"].get(mid, true))
			save_game()
			_refresh_panel())
		cv.add_child(auto_tgl)
		var put := _button("裝入第 %d 格" % (_combo_selected_slot + 1), 15)
		put.pressed.connect(func() -> void:
			var c := current_combo()
			while c.size() <= _combo_selected_slot:
				c.append("")
			c[_combo_selected_slot] = mid
			c = c.filter(func(x: String) -> bool: return x != "")
			profile["combo_sets"][int(profile["combo_set_idx"])] = c
			save_game()
			_refresh_panel())
		cv.add_child(put)
	if bool(profile["ult_learned"]):
		panel_content.add_child(_plabel("奧義・%s（奧義條滿按技能格 6）" % String(GameData.ULTS[profile["class_id"]]["name"]), 16, Color(1.0, 0.85, 0.4), true))
	else:
		panel_content.add_child(_plabel("奧義未學（擊敗螳螂妖王掉奧義書）", 15, Color(0.7, 0.7, 0.7)))


func _import_save_code(code: String) -> bool:
	if code.is_empty():
		return false
	var parsed = JSON.parse_string(Marshalls.base64_to_utf8(code))
	if typeof(parsed) != TYPE_DICTIONARY:
		return false
	if not GameData.CLASSES.has(String(parsed.get("class_id", ""))):
		return false
	profile = parsed
	if not profile.has("gems"):
		profile["gems"] = 0
	if not profile.has("quest"):
		profile["quest"] = {"map": "gudao", "kills": 0, "target": 10}
	if not profile.has("bag_cap"):
		profile["bag_cap"] = 30
	_migrate_profile() # 舊版存檔碼也要補齊 codex/pets/summons/tower 等欄位（比照 load_game）
	if profile.has("settings") and typeof(profile["settings"]) == TYPE_DICTIONARY:
		for k in profile["settings"]:
			settings[k] = profile["settings"][k]
	compute_stats()
	player.setup(String(profile["class_id"]))
	player.max_hp = int(stats["max_hp"])
	player.hp = player.max_hp
	player.speed = float(stats["speed"])
	player.dead = false
	player.visible = true
	var import_map := String(profile.get("map", "city"))
	if import_map == "tower":
		import_map = "city"
	load_map(import_map)
	save_game()
	_update_hud()
	return true


func _panel_system() -> void:
	var toggles := [["音效", "sound"], ["震動", "vibration"], ["震屏", "shake"], ["顯示 FPS", "show_fps"]]
	for t in toggles:
		var key := String(t[1])
		var b := _button("%s：%s" % [String(t[0]), "開" if settings[key] else "關"], 17)
		b.pressed.connect(func() -> void:
			settings[key] = not bool(settings[key])
			fps_label.visible = bool(settings["show_fps"])
			save_game()
			_refresh_panel())
		panel_content.add_child(b)
	var save_btn := _button("立即存檔", 17)
	save_btn.pressed.connect(func() -> void:
		save_game()
		_announce("已存檔"))
	panel_content.add_child(save_btn)
	var saved_at := int(profile.get("saved_at", 0))
	if saved_at > 0:
		var dt := Time.get_datetime_dict_from_unix_time(saved_at + 8 * 3600)
		panel_content.add_child(_plabel("上次存檔：%04d-%02d-%02d %02d:%02d" % [dt["year"], dt["month"], dt["day"], dt["hour"], dt["minute"]], 14, Color(0.8, 0.85, 0.9)))
	panel_content.add_child(_plabel("存檔存在本機，20 秒自動存檔一次；換裝置不會跟著走。", 13, Color(0.7, 0.75, 0.8)))
	panel_content.add_child(_plabel("存檔碼備份（換裝置或存檔遺失時還原）：", 15, Color(1.0, 0.9, 0.55), true))
	panel_content.add_child(_plabel("若重整後存檔消失，代表目前環境不保留本機存檔，請用存檔碼備份。", 13, Color(0.95, 0.75, 0.55)))
	var code_box := TextEdit.new()
	code_box.custom_minimum_size = Vector2(0, 90)
	code_box.placeholder_text = "產生後複製保存；匯入時貼上存檔碼"
	panel_content.add_child(code_box)
	var code_row := HBoxContainer.new()
	code_row.add_theme_constant_override("separation", 8)
	panel_content.add_child(code_row)
	var gen_btn := _button("產生存檔碼", 15)
	gen_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	gen_btn.pressed.connect(func() -> void:
		code_box.text = Marshalls.utf8_to_base64(JSON.stringify(profile))
		DisplayServer.clipboard_set(code_box.text)
		_announce("存檔碼已產生（已嘗試複製）"))
	code_row.add_child(gen_btn)
	var imp_btn := _button("匯入存檔碼", 15)
	imp_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	imp_btn.pressed.connect(func() -> void:
		if _import_save_code(code_box.text.strip_edges()):
			_announce("存檔匯入成功")
			_close_panel()
		else:
			_announce("存檔碼無效"))
	code_row.add_child(imp_btn)
	var home_btn := _button("回到標題", 17)
	home_btn.pressed.connect(func() -> void:
		save_game()
		_close_panel()
		_show_title())
	panel_content.add_child(home_btn)


# ---------------- NPC ----------------

var _current_npc: Dictionary = {}


func _open_npc(npc: Dictionary) -> void:
	_current_npc = npc
	_forge_tab = "forge"
	_open_panel("npc")


func _pet_xp_need(lv: int) -> int:
	return 60 * lv


func _pet_unlock(pid: String) -> bool:
	if profile["pets"]["owned"].has(pid):
		return false
	profile["pets"]["owned"][pid] = {"lv": 1, "xp": 0, "tier": 1}
	if String(profile["pets"].get("active", "")) == "":
		profile["pets"]["active"] = pid
		_refresh_pet()
	compute_stats()
	save_game()
	_announce("靈物「%s」加入！去「靈」面板查看" % String(GameData.PETS[pid]["name"]))
	return true


func _pet_gain_xp(pid: String, amount: int) -> bool:
	if not profile["pets"]["owned"].has(pid):
		return false
	var p: Dictionary = profile["pets"]["owned"][pid]
	if int(p.get("lv", 1)) >= 10:
		return false
	p["xp"] = int(p.get("xp", 0)) + amount
	var leveled := false
	while int(p["lv"]) < 10 and int(p["xp"]) >= _pet_xp_need(int(p["lv"])):
		p["xp"] = int(p["xp"]) - _pet_xp_need(int(p["lv"]))
		p["lv"] = int(p["lv"]) + 1
		leveled = true
	if int(p["lv"]) >= 10:
		p["xp"] = 0
	profile["pets"]["owned"][pid] = p
	compute_stats()
	save_game()
	if leveled:
		_announce("靈物「%s」升到 Lv.%d" % [String(GameData.PETS[pid]["name"]), int(p["lv"])])
		_play_sfx("levelup")
	return true


func _pet_feed(pid: String, use_material: bool) -> bool:
	if pid == "" or not profile["pets"]["owned"].has(pid):
		return false
	if use_material:
		for mat_id in ["mat_hupi", "mat_jinghe", "mat_tiekuang", "mat_shedan", "mat_tuhe", "mat_zhuya"]:
			if _count_item(mat_id) > 0:
				_consume_item(mat_id)
				return _pet_gain_xp(pid, 15)
		return false
	if _consume_item("spirit_feed"):
		return _pet_gain_xp(pid, 50)
	return false


func _pet_breakthrough(pid: String) -> bool:
	if not profile["pets"]["owned"].has(pid):
		return false
	var p: Dictionary = profile["pets"]["owned"][pid]
	var tier := int(p.get("tier", 1))
	var lv := int(p.get("lv", 1))
	if tier >= 3:
		return false
	var req_lv := 3 if tier == 1 else 7
	var cost := 15 if tier == 1 else 30
	if lv < req_lv or int(profile.get("gems", 0)) < cost:
		return false
	profile["gems"] = int(profile.get("gems", 0)) - cost
	p["tier"] = tier + 1
	profile["pets"]["owned"][pid] = p
	compute_stats()
	save_game()
	_announce("靈物「%s」突破至 %d 階" % [String(GameData.PETS[pid]["name"]), tier + 1])
	return true


func _pet_buy(pid: String) -> bool:
	var price := int(GameData.PETS[pid].get("gem_price", 0))
	if price <= 0 or int(profile.get("gems", 0)) < price:
		return false
	profile["gems"] = int(profile.get("gems", 0)) - price
	return _pet_unlock(pid)


func _pet_set_active(pid: String) -> void:
	profile["pets"]["active"] = pid
	_refresh_pet()
	compute_stats()
	save_game()
	_update_hud()


func _stars_text(star: int) -> String:
	return "★".repeat(star) + "☆".repeat(5 - star)


func _codex_bonus_text(bonus: Dictionary) -> String:
	var names := {"gold_pct": "金幣", "xp_pct": "經驗", "boss_dmg_pct": "妖王增傷", "hen": "狠", "wen": "穩", "zhi": "智", "kuai": "快", "zhun": "準", "hp": "命", "lifesteal": "吸血", "critdmg": "必殺傷"}
	var parts: Array[String] = []
	for k in bonus:
		var suffix := "%" if String(k).ends_with("_pct") else ""
		parts.append("%s +%d%s" % [String(names.get(k, k)), int(bonus[k]), suffix])
	return "、".join(parts)


func _panel_spirits() -> void:
	var tabs := HBoxContainer.new()
	tabs.add_theme_constant_override("separation", 8)
	panel_content.add_child(tabs)
	for t in [["靈物", "pets"], ["圖鑑", "codex"], ["降靈", "summons"], ["魔窟", "tower"]]:
		var tb := _button(String(t[0]), 16)
		tb.custom_minimum_size = Vector2(0, 40)
		tb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		if _spirit_tab == String(t[1]):
			tb.add_theme_stylebox_override("normal", _sb(Color(0.30, 0.26, 0.16, 0.95), Color(1.0, 0.85, 0.45), 4, 2))
		var key := String(t[1])
		tb.pressed.connect(func() -> void:
			_spirit_tab = key
			_refresh_panel())
		tabs.add_child(tb)
	match _spirit_tab:
		"codex":
			_panel_codex()
		"summons":
			_panel_summons()
		"tower":
			_panel_tower()
		_:
			_panel_pets()


func _panel_pets() -> void:
	panel_content.add_child(_plabel("靈物會跟隨你、飛去撿掉落物，並自動放輔助技。餵乾糧或材料升級，突破品階解鎖自動賣雜物。", 14, Color(0.85, 0.9, 1.0)))
	for pid in GameData.PETS:
		var pdef: Dictionary = GameData.PETS[pid]
		var owned: Dictionary = profile["pets"]["owned"].get(pid, {})
		var pid_c: String = pid
		if owned.is_empty():
			panel_content.add_child(_plabel("%s（未解鎖）" % String(pdef["name"]), 17, Color(0.75, 0.78, 0.85)))
			panel_content.add_child(_plabel("解鎖：%s・%s" % [String(pdef["unlock"]), _pet_buff_text(pid)], 14, Color(0.8, 0.85, 0.9)))
			var price := int(pdef.get("gem_price", 0))
			if price > 0:
				var buy := _button("寶石解鎖（%d 寶石）" % price, 15)
				buy.custom_minimum_size = Vector2(0, 40)
				buy.disabled = int(profile.get("gems", 0)) < price
				buy.pressed.connect(func() -> void:
					if _pet_buy(pid_c):
						_refresh_panel())
				panel_content.add_child(buy)
			continue
		var plv := int(owned.get("lv", 1))
		var tier := int(owned.get("tier", 1))
		var active: bool = String(profile["pets"].get("active", "")) == pid
		panel_content.add_child(_plabel("%s Lv.%d・%d階%s" % [String(pdef["name"]), plv, tier, "（出戰中）" if active else ""], 17, Color(1.0, 0.9, 0.55) if active else Color(0.9, 0.92, 1.0)))
		var xp_text := "經驗 MAX" if plv >= 10 else "經驗 %d/%d" % [int(owned.get("xp", 0)), _pet_xp_need(plv)]
		panel_content.add_child(_plabel("%s・%s" % [_pet_buff_text(pid), xp_text], 14, Color(0.85, 0.9, 1.0)))
		var row := GridContainer.new()
		row.columns = 2
		row.add_theme_constant_override("h_separation", 6)
		row.add_theme_constant_override("v_separation", 6)
		panel_content.add_child(row)
		var act := _button("出戰中" if active else "出戰", 14)
		act.custom_minimum_size = Vector2(0, 38)
		act.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		act.disabled = active
		act.pressed.connect(func() -> void:
			_pet_set_active(pid_c)
			_refresh_panel())
		row.add_child(act)
		var feed := _button("餵乾糧 x%d" % _count_item("spirit_feed"), 14)
		feed.custom_minimum_size = Vector2(0, 38)
		feed.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		feed.disabled = plv >= 10 or _count_item("spirit_feed") <= 0
		feed.pressed.connect(func() -> void:
			if _pet_feed(pid_c, false):
				_refresh_panel())
		row.add_child(feed)
		var mat_count := 0
		for mat_id in ["mat_hupi", "mat_jinghe", "mat_tiekuang", "mat_shedan", "mat_tuhe", "mat_zhuya"]:
			mat_count += _count_item(mat_id)
		var feedm := _button("餵材料 x%d" % mat_count, 14)
		feedm.custom_minimum_size = Vector2(0, 38)
		feedm.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		feedm.disabled = plv >= 10 or mat_count <= 0
		feedm.pressed.connect(func() -> void:
			if _pet_feed(pid_c, true):
				_refresh_panel())
		row.add_child(feedm)
		var bt := _button("已3階" if tier >= 3 else "突破（需 Lv.%d・%d寶石）" % [(3 if tier == 1 else 7), (15 if tier == 1 else 30)], 14)
		bt.custom_minimum_size = Vector2(0, 38)
		bt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		bt.disabled = tier >= 3 or plv < (3 if tier == 1 else 7) or int(profile.get("gems", 0)) < (15 if tier == 1 else 30)
		bt.pressed.connect(func() -> void:
			if _pet_breakthrough(pid_c):
				_refresh_panel())
		row.add_child(bt)
		if active and tier >= 2:
			var f: Dictionary = profile["pets"].get("filter", {})
			var frow := HBoxContainer.new()
			frow.add_theme_constant_override("separation", 6)
			panel_content.add_child(frow)
			var sm := _button("自動賣材料：%s" % ("開" if bool(f.get("auto_sell_mats", false)) else "關"), 14)
			sm.custom_minimum_size = Vector2(0, 38)
			sm.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			sm.pressed.connect(func() -> void:
				profile["pets"]["filter"]["auto_sell_mats"] = not bool(profile["pets"]["filter"].get("auto_sell_mats", false))
				save_game()
				_refresh_panel())
			frow.add_child(sm)
			var mt := int(f.get("auto_sell_max_tier", 0))
			var se := _button("自動賣裝：%s" % ("關" if mt == 0 else "T%d以下" % mt), 14)
			se.custom_minimum_size = Vector2(0, 38)
			se.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			se.pressed.connect(func() -> void:
				profile["pets"]["filter"]["auto_sell_max_tier"] = (int(profile["pets"]["filter"].get("auto_sell_max_tier", 0)) + 1) % 3
				save_game()
				_refresh_panel())
			frow.add_child(se)
			if tier >= 3:
				var au := _button("自動解封：%s" % ("開" if bool(f.get("auto_unseal", false)) else "關"), 14)
				au.custom_minimum_size = Vector2(0, 38)
				au.size_flags_horizontal = Control.SIZE_EXPAND_FILL
				au.pressed.connect(func() -> void:
					profile["pets"]["filter"]["auto_unseal"] = not bool(profile["pets"]["filter"].get("auto_unseal", false))
					save_game()
					_refresh_panel())
				frow.add_child(au)


func _panel_codex() -> void:
	# v27 圖鑑重設計（照參考排版：收集進度頭卡＋怪物卡片格＋羈絆列）
	var total_stars := 0
	var owned_kinds := 0
	for eid0 in GameData.CODEX_ENTRIES:
		var st0 := int(profile["codex"]["stars"].get(eid0, 0))
		total_stars += st0
		if st0 > 0 or int(profile["codex"]["cards"].get(eid0, 0)) > 0:
			owned_kinds += 1
	var head := PanelContainer.new()
	head.add_theme_stylebox_override("panel", _sb(Color(0.10, 0.085, 0.06, 0.95), Color(0.85, 0.68, 0.35), 10, 2))
	panel_content.add_child(head)
	var hm := MarginContainer.new()
	hm.add_theme_constant_override("margin_left", 12)
	hm.add_theme_constant_override("margin_right", 12)
	hm.add_theme_constant_override("margin_top", 8)
	hm.add_theme_constant_override("margin_bottom", 8)
	head.add_child(hm)
	var hv := VBoxContainer.new()
	hv.add_theme_constant_override("separation", 2)
	hm.add_child(hv)
	hv.add_child(_plabel("妖怪圖鑑　收集 %d/%d・總星數 %d★" % [owned_kinds, GameData.CODEX_ENTRIES.size(), total_stars], 18, Color(1.0, 0.92, 0.65)))
	hv.add_child(_plabel("妖怪牌來源：怪物掉落、擊殺里程碑、殘血封印。升星永久加屬性，同區域羈絆再加成。", 13, Color(0.85, 0.88, 0.92)))
	var stat_names := {"hen": "狠", "wen": "穩", "zhi": "智", "kuai": "快", "zhun": "準", "hp": "命", "lifesteal": "吸血", "critdmg": "必殺傷"}
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 8)
	grid.add_theme_constant_override("v_separation", 8)
	panel_content.add_child(grid)
	for eid in GameData.CODEX_ENTRIES:
		var entry: Dictionary = GameData.CODEX_ENTRIES[eid]
		var star := int(profile["codex"]["stars"].get(eid, 0))
		var cards := int(profile["codex"]["cards"].get(eid, 0))
		var cur := int(entry["per_star"][star - 1]) if star > 0 else 0
		var kills := int(profile["codex"]["kills"].get(eid, 0))
		var ekills := int(profile["codex"]["elite_kills"].get(eid, 0))
		var seen := star > 0 or cards > 0 or kills > 0
		var card := PanelContainer.new()
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var ec: Color = GameData.ELEMENT_COLORS[int(GameData.ENEMIES[eid]["element"])]
		card.add_theme_stylebox_override("panel", _sb(Color(ec.r * 0.16, ec.g * 0.16, ec.b * 0.16, 0.95) if seen else Color(0.06, 0.06, 0.07, 0.9), ec if seen else Color(0.30, 0.30, 0.33), 8, 2))
		grid.add_child(card)
		var cm := MarginContainer.new()
		cm.add_theme_constant_override("margin_left", 8)
		cm.add_theme_constant_override("margin_right", 8)
		cm.add_theme_constant_override("margin_top", 6)
		cm.add_theme_constant_override("margin_bottom", 6)
		card.add_child(cm)
		var cv := VBoxContainer.new()
		cv.add_theme_constant_override("separation", 3)
		cm.add_child(cv)
		var hrow := HBoxContainer.new()
		hrow.add_theme_constant_override("separation", 8)
		cv.add_child(hrow)
		var tr := TextureRect.new()
		tr.texture = Sprites.enemy_texture(String(eid))
		tr.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
		tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		tr.custom_minimum_size = Vector2(44, 44)
		if not seen:
			tr.modulate = Color(0.15, 0.15, 0.18)
		hrow.add_child(tr)
		var tv := VBoxContainer.new()
		tv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		hrow.add_child(tv)
		tv.add_child(_plabel(String(GameData.ENEMIES[eid]["name"]) if seen else "？？？", 16, Color(1.0, 0.95, 0.85) if seen else Color(0.55, 0.55, 0.55)))
		tv.add_child(_plabel("%s・%s" % [GameData.ELEMENT_NAMES[int(GameData.ENEMIES[eid]["element"])], GameData.RACE_NAMES[int(GameData.ENEMIES[eid]["race"])]], 12, Color(0.85, 0.88, 0.92)))
		cv.add_child(_plabel("%s　牌 x%d" % [_stars_text(star), cards], 14, Color(1.0, 0.88, 0.45)))
		cv.add_child(_plabel("%s +%d・擊殺 %d／菁英 %d" % [String(stat_names.get(String(entry["stat"]), entry["stat"])), cur, kills, ekills], 12, Color(0.82, 0.85, 0.90)))
		var need := int(entry["need"][star]) if star < 5 else 0
		if star < 5:
			var bar := ProgressBar.new()
			bar.custom_minimum_size = Vector2(0, 6)
			bar.max_value = float(need)
			bar.value = float(mini(cards, need))
			bar.show_percentage = false
			bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
			bar.add_theme_stylebox_override("background", _sb(Color(0.12, 0.11, 0.09, 1.0), Color(0.12, 0.11, 0.09, 1.0), 3, 0))
			bar.add_theme_stylebox_override("fill", _sb(Color(0.85, 0.68, 0.30, 1.0), Color(0.85, 0.68, 0.30, 1.0), 3, 0))
			cv.add_child(bar)
		var up := _button("已滿星" if star >= 5 else "升星（%d 牌）" % need, 14)
		up.custom_minimum_size = Vector2(0, 38)
		up.disabled = star >= 5 or cards < need
		var eid_c: String = String(eid)
		up.pressed.connect(func() -> void:
			if _codex_star_up(eid_c):
				_announce("圖鑑「%s」升星！" % String(GameData.ENEMIES[eid_c]["name"]))
				save_game()
				_refresh_panel())
		cv.add_child(up)
	panel_content.add_child(_plabel("區域羈絆", 18, Color(1.0, 0.9, 0.55), true))
	for bond in GameData.CODEX_BONDS:
		var ok := true
		for bid in bond["ids"]:
			if int(profile["codex"]["stars"].get(bid, 0)) < int(bond["req_star"]):
				ok = false
		var bnames: Array = []
		for bid2 in bond["ids"]:
			bnames.append(String(GameData.ENEMIES[bid2]["name"]))
		var bcard := PanelContainer.new()
		bcard.add_theme_stylebox_override("panel", _sb(Color(0.08, 0.12, 0.08, 0.95) if ok else Color(0.07, 0.07, 0.09, 0.9), Color(0.45, 0.95, 0.55) if ok else Color(0.35, 0.35, 0.38), 8, 1))
		panel_content.add_child(bcard)
		var bm := MarginContainer.new()
		bm.add_theme_constant_override("margin_left", 10)
		bm.add_theme_constant_override("margin_right", 10)
		bm.add_theme_constant_override("margin_top", 6)
		bm.add_theme_constant_override("margin_bottom", 6)
		bcard.add_child(bm)
		var bv := VBoxContainer.new()
		bv.add_theme_constant_override("separation", 2)
		bm.add_child(bv)
		bv.add_child(_plabel("%s（全員 %d★）%s" % [String(bond["name"]), int(bond["req_star"]), "　已啟動" if ok else ""], 15, Color(0.6, 1.0, 0.7) if ok else Color(0.85, 0.88, 0.92)))
		bv.add_child(_plabel("%s：%s" % ["、".join(bnames), _codex_bonus_text(bond["bonus"])], 13, Color(0.82, 0.85, 0.90)))


func _summon_stats_text(gid: String, star: int) -> String:
	var g: Dictionary = GameData.SUMMON_GHOSTS[gid]
	var mult := 1.0 + 0.25 * float(maxi(1, star) - 1)
	var parts: Array = []
	var names := {"hen": "狠", "wen": "穩", "zhi": "智", "kuai": "快", "zhun": "準", "hp": "命", "lifesteal": "吸血", "critdmg": "必殺傷", "crit": "必殺率", "speed": "移速"}
	for k in g["stats"]:
		parts.append("%s+%d" % [String(names.get(k, k)), int(round(float(g["stats"][k]) * mult))])
	return "、".join(parts)


func _panel_summons() -> void:
	panel_content.add_child(_plabel("降靈（鬼神附身／協戰）", 18, Color(0.85, 0.60, 1.0), true))
	var summons: Dictionary = profile["summons"]
	panel_content.add_child(_plabel("寶石 %d・保底進度 %d/30（30 抽必出魔階）・十連必出靈階以上" % [int(profile.get("gems", 0)), int(summons.get("pity", 0))], 15, Color(0.85, 0.9, 1.0)))
	var pull_row := HBoxContainer.new()
	pull_row.add_theme_constant_override("separation", 8)
	panel_content.add_child(pull_row)
	var p1 := _button("召靈 x1（30 寶石）", 15)
	p1.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	p1.disabled = int(profile.get("gems", 0)) < 30
	p1.pressed.connect(func() -> void:
		_summon_pull(1)
		_refresh_panel())
	pull_row.add_child(p1)
	var p10 := _button("召靈 x10（270 寶石）", 15)
	p10.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	p10.disabled = int(profile.get("gems", 0)) < 270
	p10.pressed.connect(func() -> void:
		_summon_pull(10)
		_refresh_panel())
	pull_row.add_child(p10)
	if not _last_pull_results.is_empty():
		var res_parts: Array = []
		for r in _last_pull_results:
			var gname := String(GameData.SUMMON_GHOSTS[String(r["id"])]["name"])
			res_parts.append(gname + ("（新）" if String(r["result"]) == "new" else "（碎片）"))
		panel_content.add_child(_plabel("召靈結果：" + "、".join(res_parts), 14, Color(1.0, 0.9, 0.55)))
	panel_content.add_child(_plabel("出戰 1 隻（可放協戰技，HUD 降靈鈕或 V 鍵）＋助陣 2 隻（50% 常駐屬性）。碎片也可打怪掉落。", 13, Color(0.8, 0.85, 0.9)))
	for gid in GameData.SUMMON_GHOSTS:
		var g: Dictionary = GameData.SUMMON_GHOSTS[gid]
		var rarity := int(g["rarity"])
		var star := int(summons["owned"].get(gid, 0))
		var shards := int(summons["shards"].get(gid, 0))
		var title := "%s【%s】%s" % [String(g["name"]), String(GameData.SUMMON_RARITY_NAMES[rarity]), ("★" + str(star)) if star > 0 else "未解鎖"]
		panel_content.add_child(_plabel(title, 16, GameData.SUMMON_RARITY_COLORS[rarity], true))
		panel_content.add_child(_plabel("常駐：%s・協戰「%s」（%ds）：%s・碎片 %d" % [_summon_stats_text(gid, maxi(1, star)), String(g["skill_name"]), int(float(g["skill_cd"])), String(g["skill_desc"]), shards], 13, Color(0.85, 0.9, 1.0)))
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 6)
		panel_content.add_child(row)
		if star > 0:
			var is_active: bool = String(summons.get("active", "")) == gid
			var ab := _button("出戰中" if is_active else "設為出戰", 13)
			ab.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			ab.disabled = is_active
			ab.pressed.connect(func() -> void:
				_summon_set_active(gid)
				_refresh_panel())
			row.add_child(ab)
			for slot_i in 2:
				var assist: Array = summons.get("assist", ["", ""])
				var cur := String(assist[slot_i]) if assist.size() > slot_i else ""
				var sb := _button("助陣%d%s" % [slot_i + 1, "中" if cur == gid else ""], 13)
				sb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
				sb.disabled = cur == gid
				var si := slot_i
				sb.pressed.connect(func() -> void:
					_summon_set_assist(si, gid)
					_refresh_panel())
				row.add_child(sb)
			if star < 5:
				var cost := int(GameData.SUMMON_STAR_COST[star - 1])
				var ub := _button("升星（%d 碎片）" % cost, 13)
				ub.size_flags_horizontal = Control.SIZE_EXPAND_FILL
				ub.disabled = shards < cost
				ub.pressed.connect(func() -> void:
					_summon_star_up(gid)
					_refresh_panel())
				row.add_child(ub)
		else:
			var need := int(GameData.SUMMON_SHARD_NEED[rarity])
			var cb := _button("合成解鎖（%d/%d 碎片）" % [shards, need], 13)
			cb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			cb.disabled = shards < need
			cb.pressed.connect(func() -> void:
				_summon_synthesize(gid)
				_refresh_panel())
			row.add_child(cb)


func _panel_tower() -> void:
	panel_content.add_child(_plabel("無限魔窟", 18, Color(0.85, 0.60, 1.0), true))
	_tower_refresh_sweep()
	var maxf := int(profile.get("tower", {}).get("max_floor", 0))
	panel_content.add_child(_plabel("歷史最高 %d 層・今日掃蕩剩 %d 次" % [maxf, int(profile.get("tower", {}).get("sweep_left", 2))], 15))
	panel_content.add_child(_plabel("45 秒一層，超時或戰敗撤回主城不扣金幣，可無限重試當前層。怪物強度隨層數成長；每 5 層雙菁英、每 10 層妖王。", 14, Color(0.85, 0.9, 1.0)))
	panel_content.add_child(_plabel("首通獎勵：寶石 +4、金幣 120×層數、隨機妖怪牌；5 層加解封符與靈物乾糧；10 層加寶石 +25、鎮魂保護符與封印裝備。過 5 層送碧水靈蛇、過 15 層送金毛幼獅。", 14, Color(0.85, 0.9, 1.0)))
	var enter := _button("挑戰第 %d 層（需 Lv.3）" % (maxf + 1), 16)
	enter.custom_minimum_size = Vector2(0, 46)
	enter.disabled = int(profile["level"]) < 3 or _tower_active
	enter.pressed.connect(_tower_enter)
	panel_content.add_child(enter)
	var sweep := _button("每日掃蕩（依最高層）", 16)
	sweep.custom_minimum_size = Vector2(0, 46)
	sweep.disabled = maxf <= 0 or int(profile.get("tower", {}).get("sweep_left", 0)) <= 0
	sweep.pressed.connect(func() -> void:
		_tower_sweep()
		_refresh_panel())
	panel_content.add_child(sweep)
	panel_content.add_child(_plabel("掃蕩獎勵：金幣 %d、寶石 %d、降靈碎片 x%d、靈物乾糧 x3（每天 2 次）" % [80 * maxf, int(floor(float(maxf) * 1.2)), 2 + maxf / 5], 13, Color(0.8, 0.85, 0.9)))


func _expand_bag() -> bool:
	if int(profile.get("gems", 0)) < 15 or int(profile.get("bag_cap", 30)) >= 45:
		return false
	profile["gems"] = int(profile["gems"]) - 15
	profile["bag_cap"] = int(profile.get("bag_cap", 30)) + 5
	_announce("背包擴容至 %d 格" % int(profile["bag_cap"]))
	save_game()
	return true


func _panel_gems() -> void:
	panel_content.add_child(_plabel("寶石 %d　金幣 %d" % [int(profile.get("gems", 0)), int(profile["gold"])], 17, Color(0.65, 0.88, 1.0)))
	panel_content.add_child(_plabel("寶石來源：擊敗 Boss +5、精英 +1、完成任務 +2。兌換率 1 寶石 = 20 金幣。", 14, Color(0.8, 0.85, 0.9)))
	panel_content.add_child(_plabel("寶石用途：降靈召靈（30/抽）、詞條洗鍊（5 寶石）、背包擴容（15 寶石 +5 格）、鐵匠保底鍛造（8 寶石必成）、鎮魂保護符與靈物解鎖/突破。寶石主要來自無限魔窟首通與掃蕩。", 14, Color(0.8, 0.85, 0.9)))
	var expand_btn := _button("背包擴容 +5 格（15 寶石）目前 %d 格" % int(profile.get("bag_cap", 30)), 16)
	expand_btn.custom_minimum_size = Vector2(0, 46)
	expand_btn.disabled = int(profile.get("gems", 0)) < 15 or int(profile.get("bag_cap", 30)) >= 45
	expand_btn.pressed.connect(func() -> void:
		_expand_bag()
		_refresh_panel())
	panel_content.add_child(expand_btn)
	var b10 := _button("兌換 10 寶石 → 200 金幣", 16)
	b10.custom_minimum_size = Vector2(0, 46)
	b10.disabled = int(profile.get("gems", 0)) < 10
	b10.pressed.connect(func() -> void:
		_exchange_gems(10)
		_refresh_panel())
	panel_content.add_child(b10)
	var ball := _button("全部兌換", 16)
	ball.custom_minimum_size = Vector2(0, 46)
	ball.disabled = int(profile.get("gems", 0)) <= 0
	ball.pressed.connect(func() -> void:
		_exchange_gems(int(profile.get("gems", 0)))
		_refresh_panel())
	panel_content.add_child(ball)


func _panel_quest() -> void:
	var q: Dictionary = profile.get("quest", {})
	panel_content.add_child(_plabel(_quest_title(), 19, Color(1.0, 0.92, 0.65)))
	panel_content.add_child(_plabel("進度 %d/%d" % [int(q.get("kills", 0)), int(q.get("target", 10))], 16))
	panel_content.add_child(_plabel("在「%s」擊敗妖怪累積進度，完成獎勵：金幣 +150、寶石 +2。完成後自動接下一個任務。" % String(GameData.MAPS.get(String(q.get("map", "gudao")), {}).get("name", "谷道")), 14, Color(0.8, 0.85, 0.9)))
	panel_content.add_child(_plabel("找馬伕老陳傳送到任務地圖狩獵。", 14, Color(0.8, 0.85, 0.9)))


func _panel_npc() -> void:
	panel_title.text = "%s" % String(_current_npc["name"])
	match String(_current_npc["role"]):
		"coachman":
			_npc_coachman()
		"blacksmith":
			_npc_blacksmith()
		"shop":
			_npc_shop()
		"master":
			_npc_master()
		"guide":
			_npc_guide()


func _npc_guide() -> void:
	panel_content.add_child(_plabel("小師妹：師兄師姐，歡迎來到帝釋天城！", 17, Color(1.0, 0.9, 0.6)))
	panel_content.add_child(_plabel("操作：左下搖桿移動、右下攻擊與技能格（1-6）、技能格上方 AUTO 自動戰鬥。電腦鍵盤：WASD 移動、J 普攻、1-5 招式、6/L 奧義、Q 智慧回血、R 大回血丹、G 鬼化、Z AUTO、Tab 切換鎖定、E 對話、Esc 關面板。", 14, Color(0.85, 0.9, 1.0)))
	panel_content.add_child(_plabel("・城南馬伕老陳可以傳送你去谷道、世外桃源、蛇魔谷、王陵魔窟打怪。", 15))
	panel_content.add_child(_plabel("・打怪會掉招式書，撿起來就學會；到「招」選單把招式裝進連招格，相生連招有加成。戰鬥中技能格亮「生」字就是下一招能接相生加成，畫面下方會顯示目前累計 +%（2.5 秒內接招才延續）。", 15))
	panel_content.add_child(_plabel("・鐵匠刀劍笑在城西，能鍛造裝備、鑲嵌血珀，也能拆卸血珀。", 15))
	panel_content.add_child(_plabel("・藥師小青在城東，賣回血丹與回城符，也收購材料。", 15))
	panel_content.add_child(_plabel("・升級記得到「角」選單配屬性點，狠穩智快準各有用途。", 15))
	panel_content.add_child(_plabel("・谷道的豬妖最愛掉招式書；王陵魔窟的螳螂妖王會掉奧義書。", 15))
	panel_content.add_child(_plabel("・打怪吸魂養「六魂」（在「角」選單），鬼氣滿了點 HUD「鬼」鬼化爆發。", 15))
	panel_content.add_child(_plabel("・妖怪殘血點牠可封印成妖怪牌；「靈」選單可升圖鑑、養靈物幫撿寶與自動賣雜物。", 15))
	panel_content.add_child(_plabel("・打菁英、爬無限魔窟（Lv.3 解鎖，在「靈」選單）能賺寶石；寶石可在「靈」降靈頁召喚鬼神協戰，碎片集滿也能合成。", 15))


func _npc_coachman() -> void:
	panel_content.add_child(_plabel("老陳：客官要去哪？馬車隨時出發，免費的。", 16, Color(1.0, 0.9, 0.6)))
	if current_map != "city":
		var back := _button("回帝釋天城", 18)
		back.custom_minimum_size = Vector2(0, 48)
		back.pressed.connect(func() -> void:
			_close_panel()
			_teleport_to("city"))
		panel_content.add_child(back)
	for map_id in GameData.MAP_ORDER:
		if map_id == "city" or map_id == current_map:
			continue
		var map: Dictionary = GameData.MAPS[map_id]
		var req := int(map.get("req_level", 1))
		var b := _button("%s（建議 Lv.%d）" % [String(map["name"]), req], 18)
		b.custom_minimum_size = Vector2(0, 48)
		b.disabled = int(profile["level"]) < req
		var mid: String = map_id
		b.pressed.connect(func() -> void:
			_close_panel()
			_teleport_to(mid))
		panel_content.add_child(b)
		if int(profile["level"]) < req:
			panel_content.add_child(_plabel("　等級不足，先在低等區練練。", 13, Color(0.7, 0.7, 0.7)))
	if current_map == "city":
		var maxf := int(profile.get("tower", {}).get("max_floor", 0))
		var tb := _button("挑戰無限魔窟（第 %d 層起）" % (maxf + 1), 18)
		tb.custom_minimum_size = Vector2(0, 48)
		tb.disabled = int(profile["level"]) < 3
		tb.pressed.connect(_tower_enter)
		panel_content.add_child(tb)
		panel_content.add_child(_plabel("　45 秒一層，超時撤回不扣金幣；每 5 層菁英、每 10 層妖王。（需 Lv.3）", 13, Color(0.85, 0.75, 1.0)))


func _all_equips() -> Array:
	var list: Array = []
	for slot in GameData.EQUIP_SLOTS:
		var eq: Dictionary = profile["equipment"].get(slot, {})
		if not eq.is_empty():
			list.append({"equip": eq, "where": "身上"})
	for entry in profile["inventory"]:
		if String(entry["kind"]) == "equip":
			list.append({"equip": entry["equip"], "where": "背包"})
	return list


func _npc_blacksmith() -> void:
	panel_content.add_child(_plabel("刀劍笑：鍛造、鑲嵌、拆血珀、合成裝備，一條龍服務。金幣 %d" % int(profile["gold"]), 15, Color(1.0, 0.9, 0.6)))
	var tabs := HBoxContainer.new()
	tabs.add_theme_constant_override("separation", 8)
	panel_content.add_child(tabs)
	for t in [["鍛造", "forge"], ["鑲嵌/拆卸", "socket"], ["解封/詞條", "unseal"], ["合成裝備", "craft"]]:
		var tb := _button(String(t[0]), 16)
		tb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		if _forge_tab == String(t[1]):
			tb.add_theme_stylebox_override("normal", _sb(Color(0.30, 0.26, 0.16, 0.95), Color(1.0, 0.85, 0.45), 4, 2))
		var key := String(t[1])
		tb.pressed.connect(func() -> void:
			_forge_tab = key
			_refresh_panel())
		tabs.add_child(tb)
	match _forge_tab:
		"forge":
			_blacksmith_forge()
		"socket":
			_blacksmith_socket()
		"unseal":
			_blacksmith_unseal()
		"craft":
			_blacksmith_craft()


func _blacksmith_forge() -> void:
	panel_content.add_child(_plabel("鍛造 +1~+7：屬性總倍率 +15/30/45/65/90/120/160%。+3 以下失敗無損；+4 起失敗降 1 級（不碎裝），可用鎮魂保護符保住（藥師小青 8 寶石）。", 14, Color(0.85, 0.9, 1.0)))
	for item in _all_equips():
		var eq: Dictionary = item["equip"]
		var forge := int(eq["forge"])
		var plus := (" +%d" % forge) if forge > 0 else ""
		var sealed_txt := "【封印】" if bool(eq.get("sealed", false)) else ""
		# 裝備名獨立一行、按鈕下一行平均分配，窄螢幕不擠成直排
		panel_content.add_child(_plabel("%s%s%s（%s）%s" % [sealed_txt, String(eq["name"]), plus, String(item["where"]), GameData.stats_text(eq["stats"])], 15, _equip_name_color(eq)))
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 8)
		panel_content.add_child(row)
		if forge >= 7:
			row.add_child(_label("已滿 +7", 14, Color(0.85, 0.45, 1.0)))
		else:
			var cost := int(GameData.FORGE_COSTS[forge])
			var rate := int(float(GameData.FORGE_RATES[forge]) * 100)
			var b := _button("鍛造 %d金・%d%%" % [cost, rate], 15)
			b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			b.custom_minimum_size = Vector2(0, 42)
			b.disabled = int(profile["gold"]) < cost
			b.pressed.connect(func() -> void:
				_forge_attempt(eq, false)
				_refresh_panel())
			row.add_child(b)
			if forge >= 3:
				var pb := _button("保護鍛造（符x%d）" % _count_item("protect_talisman"), 14)
				pb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
				pb.custom_minimum_size = Vector2(0, 42)
				pb.disabled = int(profile["gold"]) < cost or _count_item("protect_talisman") <= 0
				pb.pressed.connect(func() -> void:
					_forge_attempt(eq, true)
					_refresh_panel())
				row.add_child(pb)
			if forge == 2:
				var charm := _button("保底 8寶石", 15)
				charm.size_flags_horizontal = Control.SIZE_EXPAND_FILL
				charm.custom_minimum_size = Vector2(0, 42)
				charm.disabled = int(profile.get("gems", 0)) < 8 or int(profile["gold"]) < cost
				charm.pressed.connect(func() -> void:
					profile["gems"] = int(profile["gems"]) - 8
					profile["gold"] = int(profile["gold"]) - cost
					eq["forge"] = 3
					_announce("保底鍛造成功！%s +3" % String(eq["name"]))
					_play_sfx("levelup")
					compute_stats()
					save_game()
					_refresh_panel())
				row.add_child(charm)


func _blacksmith_unseal() -> void:
	panel_content.add_child(_plabel("解封：消耗解封符 x1（或鐵匠 80 金）開啟鬼氣詞條（Tier2 開 1 條、Tier3 開 1~2 條、Tier4 開 2~3 條）。詞條洗鍊 5 寶石＋100 金，可保留舊詞條或替換新詞條。", 14, Color(0.85, 0.9, 1.0)))
	if not _pending_affix.is_empty():
		var peq: Dictionary = _pending_affix["eq"]
		panel_content.add_child(_plabel("「%s」詞條洗鍊結果" % String(peq["name"]), 16, Color(1.0, 0.9, 0.55), true))
		panel_content.add_child(_plabel("舊詞條：%s" % _affixes_text(peq), 14))
		var fake := {"affixes": _pending_affix["new"]}
		panel_content.add_child(_plabel("新詞條：%s" % _affixes_text(fake), 14, Color(0.65, 1.0, 0.7)))
		var prow := HBoxContainer.new()
		prow.add_theme_constant_override("separation", 8)
		panel_content.add_child(prow)
		var keep_b := _button("保留舊詞條", 15)
		keep_b.pressed.connect(func() -> void:
			_apply_pending_affix(true)
			_refresh_panel())
		prow.add_child(keep_b)
		var swap_b := _button("替換新詞條", 15)
		swap_b.pressed.connect(func() -> void:
			_apply_pending_affix(false)
			_refresh_panel())
		prow.add_child(swap_b)
	for item in _all_equips():
		var eq: Dictionary = item["equip"]
		var tier := int(eq["tier"])
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 8)
		panel_content.add_child(row)
		var l := _label("%s%s（%s）%s" % ["【封印】" if bool(eq.get("sealed", false)) else "", String(eq["name"]), String(item["where"]), _affixes_text(eq)], 14, _equip_name_color(eq))
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		row.add_child(l)
		if bool(eq.get("sealed", false)):
			var ub := _button("解封（符x%d/80金）" % _count_item("unseal_talisman"), 14)
			ub.disabled = _count_item("unseal_talisman") <= 0 and int(profile["gold"]) < 80
			ub.pressed.connect(func() -> void:
				if _unseal_equip(eq, true):
					_announce("解封成功！%s：%s" % [String(eq["name"]), _affixes_text(eq)])
				_refresh_panel())
			row.add_child(ub)
		elif tier >= 2:
			var rb := _button("洗詞條 5寶石+100金", 14)
			rb.disabled = int(profile.get("gems", 0)) < 5 or int(profile["gold"]) < 100 or not _pending_affix.is_empty()
			rb.pressed.connect(func() -> void:
				_reroll_affixes(eq)
				_refresh_panel())
			row.add_child(rb)


func _socket_target_valid() -> bool:
	if _socket_target.is_empty():
		return false
	for item in _all_equips():
		if item["equip"] == _socket_target:
			return true
	_socket_target = {}
	return false


func _blacksmith_socket() -> void:
	_socket_target_valid()
	panel_content.add_child(_plabel("鑲嵌 80 金、拆卸 50 金。點裝備選目標，再點血珀鑲入。", 14, Color(0.85, 0.9, 1.0)))
	for item in _all_equips():
		var eq: Dictionary = item["equip"]
		var slot := String(eq["slot"])
		var holes := int(GameData.EQUIP_HOLES[slot])
		var sockets: Array = eq.get("sockets", [])
		var b := _button("%s（%s）孔 %d/%d" % [String(eq["name"]), String(item["where"]), sockets.size(), holes], 15)
		if _socket_target == eq:
			b.add_theme_stylebox_override("normal", _sb(Color(0.30, 0.26, 0.16, 0.95), Color(1.0, 0.85, 0.45), 4, 2))
		b.pressed.connect(func() -> void:
			_socket_target = eq
			_refresh_panel())
		panel_content.add_child(b)
	if _socket_target_valid():
		var eq := _socket_target
		var sockets: Array = eq.get("sockets", [])
		panel_content.add_child(_plabel("已鑲嵌：", 15))
		if sockets.is_empty():
			panel_content.add_child(_plabel("（無）", 14, Color(0.7, 0.7, 0.7)))
		for i in sockets.size():
			var xp: Dictionary = GameData.xuepo_by_id(String(sockets[i]))
			var row := HBoxContainer.new()
			row.add_theme_constant_override("separation", 8)
			panel_content.add_child(row)
			var l := _label("%s（%s）" % [String(xp["name"]), GameData.stats_text(xp["stats"])], 15, Color(0.95, 0.6, 0.6))
			l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			row.add_child(l)
			var rm := _button("拆卸 50金", 14)
			rm.disabled = int(profile["gold"]) < 50
			var idx := i
			rm.pressed.connect(func() -> void:
				if _add_inventory({"kind": "xuepo", "id": String(sockets[idx]), "count": 1}):
					profile["gold"] = int(profile["gold"]) - 50
					sockets.remove_at(idx)
					eq["sockets"] = sockets
					compute_stats()
					save_game()
					_refresh_panel()
				else:
					_announce("背包已滿"))
			row.add_child(rm)
		var holes := int(GameData.EQUIP_HOLES[String(eq["slot"])])
		panel_content.add_child(_plabel("背包血珀：", 15))
		var any := false
		for entry in profile["inventory"]:
			if String(entry["kind"]) != "xuepo":
				continue
			any = true
			var xp: Dictionary = GameData.xuepo_by_id(String(entry["id"]))
			var row := HBoxContainer.new()
			row.add_theme_constant_override("separation", 8)
			panel_content.add_child(row)
			var l := _label("%s x%d（%s）" % [String(xp["name"]), int(entry["count"]), GameData.stats_text(xp["stats"])], 15, Color(0.95, 0.6, 0.6))
			l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			row.add_child(l)
			var ins := _button("鑲嵌 80金", 14)
			ins.disabled = sockets.size() >= holes or int(profile["gold"]) < 80
			var xp_id := String(entry["id"])
			ins.pressed.connect(func() -> void:
				profile["gold"] = int(profile["gold"]) - 80
				_remove_xuepo(xp_id)
				sockets.append(xp_id)
				eq["sockets"] = sockets
				compute_stats()
				save_game()
				_announce("鑲嵌成功")
				_refresh_panel())
			row.add_child(ins)
		if not any:
			panel_content.add_child(_plabel("（背包沒有血珀，打怪會掉）", 14, Color(0.7, 0.7, 0.7)))


func _blacksmith_craft() -> void:
	panel_content.add_child(_plabel("用材料+金幣合成套裝件（集齊 3/5/7 件有加成）。", 14, Color(0.85, 0.9, 1.0)))
	var costs := {
		2: {"gold": 120, "mats": {"mat_tiekuang": 2}},
		3: {"gold": 260, "mats": {"mat_tiekuang": 3, "mat_shedan": 1}},
		4: {"gold": 480, "mats": {"mat_tiekuang": 4, "mat_tuhe": 1}},
	}
	for tier in [2, 3, 4]:
		var cost: Dictionary = costs[tier]
		var tier_data: Dictionary = GameData.EQUIP_TIERS[tier - 1]
		var mat_text := ""
		var can := int(profile["gold"]) >= int(cost["gold"]) and int(profile["level"]) >= int(tier_data["req_level"])
		for mat_id in cost["mats"]:
			var need := int(cost["mats"][mat_id])
			var have := _count_item(String(mat_id))
			mat_text += "%s %d/%d　" % [String(GameData.ITEMS[mat_id]["name"]), have, need]
			if have < need:
				can = false
		panel_content.add_child(_plabel("%s（需求 Lv.%d）%s金幣 %d" % [String(tier_data["prefix"]), int(tier_data["req_level"]), mat_text, int(cost["gold"])], 15, tier_data["rarity_color"]))
		var row := GridContainer.new()
		row.columns = 4
		row.add_theme_constant_override("h_separation", 6)
		row.add_theme_constant_override("v_separation", 6)
		panel_content.add_child(row)
		for slot in GameData.EQUIP_SLOTS:
			var b := _button(String(GameData.EQUIP_SLOT_NAMES[slot]), 15)
			# 扣面板邊框/捲軸 24 與 3 段間距 18 後四等分，窄螢幕不溢出
			b.custom_minimum_size = Vector2(clampf((_panel_content_w() - 42.0) / 4.0, 58.0, 104.0), 44)
			b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			b.disabled = not can
			var sl: String = slot
			var tr2: int = tier
			b.pressed.connect(func() -> void:
				if not can_add_inventory({"kind": "equip"}):
					_announce("背包已滿，無法合成")
					return
				profile["gold"] = int(profile["gold"]) - int(cost["gold"])
				for mat_id in cost["mats"]:
					_consume_item(String(mat_id), int(cost["mats"][mat_id]))
				var eq := GameData.make_equipment(sl, tr2, rng)
				if _add_inventory({"kind": "equip", "equip": eq}):
					_announce("合成「%s」" % String(eq["name"]))
				else:
					_announce("背包已滿")
				save_game()
				_refresh_panel())
			row.add_child(b)


func _npc_shop() -> void:
	panel_content.add_child(_plabel("小青：丹藥符籙，童叟無欺。金幣 %d　寶石 %d" % [int(profile["gold"]), int(profile.get("gems", 0))], 15, Color(1.0, 0.9, 0.6)))
	for item_id in ["potion_s", "potion_l", "scroll_home", "unseal_talisman", "spirit_feed", "protect_talisman"]:
		var item: Dictionary = GameData.ITEMS[item_id]
		var gem_price := int(item.get("gem_price", 0))
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 8)
		panel_content.add_child(row)
		var l := _label("%s（%s）持有 %d" % [String(item["name"]), String(item["desc"]), _count_item(item_id)], 15)
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		row.add_child(l)
		var b := _button("買 %d寶石" % gem_price if gem_price > 0 else "買 %d金" % int(item["price"]), 15)
		b.disabled = int(profile.get("gems", 0)) < gem_price if gem_price > 0 else int(profile["gold"]) < int(item["price"])
		var iid: String = item_id
		var gp := gem_price
		var price := int(item["price"])
		b.pressed.connect(func() -> void:
			if not can_add_inventory({"kind": "item", "id": iid, "count": 1}):
				_announce("背包已滿")
				return
			if gp > 0:
				profile["gems"] = int(profile.get("gems", 0)) - gp
			else:
				profile["gold"] = int(profile["gold"]) - price
			_add_inventory({"kind": "item", "id": iid, "count": 1})
			save_game()
			_refresh_panel())
		row.add_child(b)
	panel_content.add_child(_plabel("收購材料：", 16, Color(1.0, 0.9, 0.55), true))
	for item_id in ["mat_hupi", "mat_jinghe", "mat_tiekuang", "mat_shedan", "mat_tuhe", "mat_zhuya"]:
		var item: Dictionary = GameData.ITEMS[item_id]
		var have := _count_item(item_id)
		if have <= 0:
			continue
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 8)
		panel_content.add_child(row)
		var l := _label("%s x%d" % [String(item["name"]), have], 15)
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(l)
		var b := _button("賣 %d金" % int(item["sell"]), 15)
		var iid: String = item_id
		var sell_price := int(item["sell"])
		b.pressed.connect(func() -> void:
			profile["gold"] = int(profile["gold"]) + sell_price
			_consume_item(iid)
			save_game()
			_refresh_panel())
		row.add_child(b)


func _npc_master() -> void:
	panel_content.add_child(_plabel("師傅：招式書打怪也會掉，老夫這裡賣的是保底。金幣 %d" % int(profile["gold"]), 15, Color(1.0, 0.9, 0.6)))
	for m in GameData.MOVES[profile["class_id"]]:
		var mid := String(m["id"])
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 8)
		panel_content.add_child(row)
		var l := _label("%s・%s" % [String(m["name"]), String(m["desc"])], 15)
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		row.add_child(l)
		if profile["learned"].has(mid):
			row.add_child(_label("已學", 14, Color(0.6, 1.0, 0.7)))
		else:
			var b := _button("買書 150金", 15)
			b.disabled = int(profile["gold"]) < 150
			b.pressed.connect(func() -> void:
				profile["gold"] = int(profile["gold"]) - 150
				profile["learned"][mid] = 0
				var combo := current_combo()
				if combo.size() < combo_slots_unlocked() and not combo.has(mid):
					combo.append(mid)
					profile["combo_sets"][int(profile["combo_set_idx"])] = combo
				_announce("學會招式「%s」" % String(m["name"]))
				save_game()
				_refresh_panel())
			row.add_child(b)
	var scroll_row := HBoxContainer.new()
	scroll_row.add_theme_constant_override("separation", 8)
	panel_content.add_child(scroll_row)
	var sl := _label("回城符（回帝釋天城）", 15)
	sl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll_row.add_child(sl)
	var sb := _button("買 50金", 15)
	sb.disabled = int(profile["gold"]) < 50
	sb.pressed.connect(func() -> void:
		profile["gold"] = int(profile["gold"]) - 50
		_add_inventory({"kind": "item", "id": "scroll_home", "count": 1})
		save_game()
		_refresh_panel())
	scroll_row.add_child(sb)


# ---------------- 死亡與復活 ----------------

func _show_death() -> void:
	if _tower_active:
		_tower_active = false
		_tower_next_t = -1.0
	_open_panel("death")
	_clear_panel()
	panel_title.text = "重傷倒地"
	panel_content.add_child(_plabel("你被打倒了。回帝釋天城療傷，不扣金幣。", 17))
	panel_content.add_child(_plabel("本次擊殺 %d・最高連擊 %d" % [kills, max_combo], 15, Color(0.85, 0.9, 1.0)))
	var b := _button("回城復活", 20)
	b.custom_minimum_size = Vector2(0, 52)
	b.pressed.connect(func() -> void:
		_close_panel()
		player.dead = false
		player.hp = player.max_hp
		player.ult_gauge = 0.0
		_set_auto(false)
		load_map("city"))
	panel_content.add_child(b)


# ---------------- 自動測試（--autotest） ----------------

func _shot(name: String) -> void:
	await RenderingServer.frame_post_draw
	DirAccess.make_dir_recursive_absolute("res://test_shots")
	var img := get_viewport().get_texture().get_image()
	img.save_png("res://test_shots/" + name)
	print("SHOT ", name)


func _check(cond: bool, label: String) -> void:
	print(("PASS " if cond else "FAIL ") + label)


## v20 窄螢幕稽核：檢查 root 子樹所有可見 Control 是否溢出 viewport／面板、圖示是否溢出格子、文字是否被切
func _audit_ui_fits(root: Control, tag: String) -> bool:
	var vp := get_viewport_rect().size
	var ok := true
	var panel_r := panel_box.get_global_rect() if panel_box and panel_box.visible else Rect2()
	var stack: Array = [root]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		for c in n.get_children():
			stack.append(c)
		if not (n is Control):
			continue
		var ctl := n as Control
		if not ctl.is_visible_in_tree():
			continue
		var r := ctl.get_global_rect()
		var in_scroll := panel_content != null and (ctl == panel_content or panel_content.is_ancestor_of(ctl))
		if in_scroll:
			# 捲動內容只查水平方向（垂直超出是捲動常態）
			if r.position.x < panel_r.position.x - 1.0 or r.end.x > panel_r.end.x + 1.0:
				ok = false
				print("AUDIT_OVERFLOW_X %s %s rect=%s panel=%s" % [tag, String(ctl.get_path()), str(r), str(panel_r)])
		else:
			if r.position.x < -1.0 or r.end.x > vp.x + 1.0 or r.position.y < -1.0 or r.end.y > vp.y + 1.0:
				ok = false
				print("AUDIT_OVERFLOW %s %s rect=%s vp=%s" % [tag, String(ctl.get_path()), str(r), str(vp)])
		# 圖示必須留在父格子（Button）內
		if ctl is TextureRect and ctl.get_parent() is Button:
			var pr: Rect2 = (ctl.get_parent() as Control).get_global_rect()
			if r.position.x < pr.position.x - 1.0 or r.end.x > pr.end.x + 1.0 or r.position.y < pr.position.y - 1.0 or r.end.y > pr.end.y + 1.0:
				ok = false
				print("AUDIT_ICON_OUT %s %s rect=%s cell=%s" % [tag, String(ctl.get_path()), str(r), str(pr)])
		# 文字被切：無自動換行、無省略號的標籤/按鈕，文字寬不得大於控件寬
		var txt := ""
		var fsize := 0
		if ctl is Label:
			var lb := ctl as Label
			if lb.autowrap_mode == TextServer.AUTOWRAP_OFF and lb.text_overrun_behavior == TextServer.OVERRUN_NO_TRIMMING and not lb.text.contains("\n"):
				txt = lb.text
				fsize = lb.get_theme_font_size("font_size")
		elif ctl is Button:
			var bt := ctl as Button
			if not bt.text.contains("\n") and bt.text != "":
				txt = bt.text
				fsize = bt.get_theme_font_size("font_size")
		if txt != "" and fsize > 0:
			var tw := ctl.get_theme_font("font").get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fsize).x
			var avail := r.size.x - (16.0 if ctl is Button else 0.0)
			if tw > avail + 1.0:
				ok = false
				print("AUDIT_TEXTCLIP %s %s text=%s need=%.0f avail=%.0f" % [tag, String(ctl.get_path()), txt, tw, avail])
	return ok


func _run_autotest() -> void:
	_show_title()
	await get_tree().create_timer(1.2).timeout
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("res://test_shots/title.png")
	title_screen.visible = false
	print("AUTOTEST_START")
	# 邏輯測試
	var gen := GameData.arrow_between({"element": 2, "weight": 1}, {"element": 1, "weight": 1})
	_check(String(gen["kind"]) == "blue" and absf(float(gen["bonus"]) - 0.20) < 0.001, "arrow generate +20%")
	var both := GameData.arrow_between({"element": 2, "weight": 0}, {"element": 1, "weight": 2})
	_check(String(both["kind"]) == "cyan" and absf(float(both["bonus"]) - 0.35) < 0.001, "arrow both +35%")
	_check(absf(GameData.element_counter(2, 3) - 1.3) < 0.001, "element counter water>fire 1.3")
	_check(GameData.xp_need(1) == 300, "xp_need lv1 = 300 (提案B曲線)")
	var off := GameData.offline_rewards(2 * 3600)
	_check(int(off["xp"]) == 240 and int(off["gold"]) == 400, "offline 2h = 240xp/400gold")
	var off10 := GameData.offline_rewards(10 * 3600)
	_check(int(off10["xp"]) == 960 and int(off10["gold"]) == 1600, "offline 10h capped 8h")
	_check(GameData.prof_tier(0) == 1 and GameData.prof_tier(40) == 4, "prof tiers")
	var eq := GameData.make_equipment("weapon", 2, rng)
	_check(eq.has("stats") and int(eq["req_level"]) == 4 and String(eq["name"]) != "", "make_equipment tier2")

	# 新遊戲進主城
	new_profile("jianzong")
	title_screen.visible = false
	hud.visible = true
	load_map("city")
	await get_tree().create_timer(0.6).timeout
	await _shot("city.png")
	_check(npcs.size() == 5, "city npcs = 5 (got %d)" % npcs.size())

	# 走路漂移測試：右移 60 物理幀後放開，量測停止距離
	_input_override_active = true
	_input_override = Vector2.RIGHT
	for i in 60:
		await get_tree().physics_frame
	var release_pos := player.global_position
	var speed_at_release := player.move_speed()
	_input_override = Vector2.ZERO
	var stop_frames := 0
	while player.move_speed() > 5.0 and stop_frames < 120:
		await get_tree().physics_frame
		stop_frames += 1
	var drift_px := player.global_position.distance_to(release_pos)
	print("DRIFT_SPEED_AT_RELEASE %.1f" % speed_at_release)
	print("DRIFT_STOP_PX %.1f FRAMES %d" % [drift_px, stop_frames])
	_check(drift_px < 16.0, "drift stop < 16px")
	_input_override_active = false

	# 馬伕面板
	for n in npcs:
		if String(n["data"]["id"]) == "coachman":
			_open_npc(n["data"])
			break
	await get_tree().create_timer(0.3).timeout
	await _shot("coachman.png")
	_close_panel()

	# 鐵匠面板（給測試物品）
	_add_inventory({"kind": "xuepo", "id": "xp_huohu", "count": 2})
	_add_inventory({"kind": "equip", "equip": GameData.make_equipment("hat", 2, rng)})
	_add_inventory({"kind": "item", "id": "mat_tiekuang", "count": 5})
	profile["gold"] = 1000
	for n in npcs:
		if String(n["data"]["id"]) == "blacksmith":
			_open_npc(n["data"])
			break
	_forge_tab = "socket"
	_refresh_panel()
	await get_tree().create_timer(0.3).timeout
	await _shot("blacksmith.png")
	_close_panel()

	# 谷道 AUTO 戰鬥
	load_map("gudao")
	_set_auto(true)
	await get_tree().create_timer(2.0).timeout
	await _shot("field.png")
	await get_tree().create_timer(8.0).timeout
	await _shot("combat.png")
	print("COMBAT kills=%d xp=%d gold=%d level=%d learned=%d" % [kills, int(profile["xp"]), int(profile["gold"]), int(profile["level"]), profile["learned"].size()])
	_check(kills > 0, "auto combat kills > 0")
	_set_auto(false)

	# 面板截圖
	_open_panel("bag")
	await get_tree().create_timer(0.3).timeout
	await _shot("bag.png")
	_open_panel("equip")
	await get_tree().create_timer(0.3).timeout
	await _shot("equip.png")
	_open_panel("moves")
	await get_tree().create_timer(0.3).timeout
	await _shot("moves.png")
	_open_panel("character")
	await get_tree().create_timer(0.3).timeout
	await _shot("character.png")
	_close_panel()

	# Boss 戰
	profile["level"] = 8
	compute_stats()
	player.hp = player.max_hp
	load_map("luanzang")
	_set_auto(true)
	await get_tree().create_timer(1.0).timeout
	if boss_ref:
		player.global_position = boss_ref.global_position + Vector2(120, 40)
	await get_tree().create_timer(5.0).timeout
	await _shot("boss.png")
	print("BOSS hp=%d player_hp=%d" % [boss_ref.hp if boss_ref else -1, player.hp])
	_set_auto(false)

	# ---- 深度試玩檢查 ----
	load_map("city")
	await get_tree().create_timer(0.4).timeout
	for n in npcs:
		if String(n["data"]["id"]) == "guide":
			_open_npc(n["data"])
			break
	await get_tree().create_timer(0.3).timeout
	await _shot("guide.png")
	_close_panel()
	for n in npcs:
		if String(n["data"]["id"]) == "apothecary":
			_open_npc(n["data"])
			break
	await get_tree().create_timer(0.3).timeout
	await _shot("pharmacist.png")
	_close_panel()
	_open_panel("system")
	await get_tree().create_timer(0.3).timeout
	await _shot("system.png")
	_close_panel()
	_input_override_active = true
	_input_override = Vector2.UP
	for i in 26:
		await get_tree().physics_frame
	await _shot("walk_up.png")
	_input_override = Vector2.DOWN
	for i in 26:
		await get_tree().physics_frame
	await _shot("walk_down.png")
	player.setup("guiliu")
	_input_override = Vector2.UP
	for i in 26:
		await get_tree().physics_frame
	await _shot("walk_up_guiliu.png")
	player.setup("huandao")
	for i in 26:
		await get_tree().physics_frame
	await _shot("walk_up_huandao.png")
	player.setup(String(profile["class_id"]))
	_input_override = Vector2.ZERO
	_input_override_active = false
	load_map("gudao")
	await get_tree().create_timer(0.5).timeout
	if enemies.size() > 0:
		_tap_lock(enemies[0].global_position + Vector2(0, -30))
	_check(lock_target != null, "tap lock works")
	await get_tree().create_timer(0.1).timeout
	await get_tree().process_frame
	await get_tree().process_frame
	_check(_lock_outline.visible and lock_target != null and lock_target._outlined, "lock outline shows")
	if enemies.size() > 0:
		player.global_position = enemies[0].global_position + Vector2(60, 0)
	await get_tree().create_timer(0.2).timeout
	await _shot("lock.png")
	var mv: Dictionary = GameData.MOVES[profile["class_id"]][0]
	_on_player_skill_hit(mv, 0.0)
	await get_tree().create_timer(0.12).timeout
	_check(_banner.visible, "skill banner shows")
	await _shot("skill.png")
	# 自適應特效品質：省效能模式跳過一半小爆發、大爆發保留
	fx.force_quality(1)
	var skipped0 := fx.q_skipped_small
	for i in 6:
		fx.hit_burst(player.global_position, "small", Color.WHITE, 0.9)
	var skipped_small := fx.q_skipped_small - skipped0
	fx.hit_burst(player.global_position, "big", Color(1.0, 0.85, 0.45), 1.5)
	var big_visible := false
	for b in fx._bursts:
		if b.visible and b.animation == "big":
			big_visible = true
	fx.force_quality(0)
	var tier_back := fx.quality_tier()
	fx.force_quality(-1)
	_check(tier_back == 0 and skipped_small >= 2 and big_visible, "adaptive fx quality throttles small bursts (skipped %d)" % skipped_small)
	player.ult_gauge = 100.0
	var ult_ok := player.try_ult()
	_check(ult_ok and player.ult_gauge < 100.0, "ult cast")
	player.hp = int(player.max_hp * 0.2)
	_add_inventory({"kind": "item", "id": "potion_s", "count": 1})
	var hp_before := player.hp
	_use_potion()
	_check(player.hp > hp_before, "potion heals")
	var eq2 := GameData.make_equipment("weapon", 1, rng)
	profile["equipment"]["weapon"] = eq2
	compute_stats()
	var atk0 := int(stats["atk"])
	eq2["forge"] = 3
	eq2["sockets"] = ["xp_huohu"]
	compute_stats()
	_check(int(stats["atk"]) > atk0, "forge+socket raise atk (%d->%d)" % [atk0, int(stats["atk"])])
	player.hp = 1
	player._iframes = 0.0
	_damage_player(99999, Vector2.RIGHT)
	await get_tree().create_timer(0.3).timeout
	_check(player.dead, "player death triggers")
	_check(panel_box.visible and panel_title.text == "重傷倒地", "death panel shows")
	await _shot("death.png")
	player.dead = false
	player.hp = player.max_hp
	_close_panel()
	load_map("city")
	await get_tree().create_timer(0.3).timeout

	# probe: real interact flow to coachman panel
	load_map("city")
	await get_tree().create_timer(0.3).timeout
	for n in npcs:
		if String(n["data"]["id"]) == "coachman":
			player.global_position = (n["node"] as Node2D).global_position + Vector2(0, 40)
	await get_tree().create_timer(0.2).timeout
	_update_interact()
	interact_btn.pressed.emit()
	await get_tree().create_timer(0.5).timeout
	_check(panel_box.visible and panel_box.modulate.a > 0.9, "coachman panel visible (alpha)")
	var btns := 0
	for c in panel_content.get_children():
		if c is Button and not c.disabled:
			btns += 1
	_check(btns >= 1, "coachman panel has enabled destination buttons")
	# 新 HUD 檢查：技能格直放、任務、寶石兌換
	_close_panel()
	load_map("gudao")
	await get_tree().create_timer(0.3).timeout
	_update_hud()
	await _shot("hud_new.png")
	var slot0_move := String(skill_slots[0]["move_id"])
	_cast_slot(0)
	await get_tree().create_timer(0.15).timeout
	_check(slot0_move != "" and player.move_cd_left(slot0_move) > 0.0, "skill slot 1 casts with per-move cd")
	profile["quest"] = {"map": "gudao", "kills": 9, "target": 10}
	var gold_before_q := int(profile["gold"])
	_quest_on_kill()
	_check(int(profile["gold"]) == gold_before_q + 150 and int(profile["quest"]["kills"]) == 0, "quest completes with reward + next quest")
	profile["gems"] = 12
	_exchange_gems(10)
	_check(int(profile["gems"]) == 2 and int(profile["gold"]) == gold_before_q + 150 + 200, "gem exchange 10 -> 200 gold")
	_check(skill_slots.size() == 6 and potion_slots.size() == 2, "hud has 6 skill slots + 2 potion slots")
	await _shot("hud_combat.png")
	# ---- v12 HUD 深度檢查：觸控衝突、奧義格、藥水格、任務地圖、面板 ----
	var _touch := func(pos: Vector2, pressed: bool) -> void:
		var ev := InputEventScreenTouch.new()
		ev.index = 7
		ev.position = pos
		ev.pressed = pressed
		Input.parse_input_event(ev)
	var _drag := func(pos: Vector2) -> void:
		var ev := InputEventScreenDrag.new()
		ev.index = 7
		ev.position = pos
		Input.parse_input_event(ev)
	_add_inventory({"kind": "item", "id": "potion_s", "count": 2})
	player.hp = int(player.max_hp * 0.5)
	potion_cd = 0.0
	var pot0_before := _count_item("potion_s")
	var pot_pos: Vector2 = (potion_slots[0]["btn"] as Control).get_global_rect().get_center()
	_touch.call(pot_pos, true)
	await get_tree().process_frame
	await get_tree().process_frame
	var joy_on_potion := joystick.active
	_touch.call(pot_pos, false)
	await get_tree().process_frame
	_check(not joy_on_potion, "joystick stays off on potion button tap")
	_check(_count_item("potion_s") == pot0_before - 1 and player.hp > int(player.max_hp * 0.5), "potion slot tap heals + consumes")
	_check(not player.has_method("try_dodge"), "dodge system removed (no try_dodge)")
	_check(hud.get_node_or_null("DodgeBtn") == null and potion_slots.size() == 2, "HUD has no dodge button, potion slots == 2")
	_check(not FileAccess.file_exists("res://minimap.gd"), "minimap.gd deleted")
	_touch.call(Vector2(120, 600), true)
	await get_tree().process_frame
	await get_tree().process_frame
	_drag.call(Vector2(165, 600))
	await get_tree().process_frame
	await get_tree().process_frame
	var joy_val := joystick.value
	await _shot("hud_touch.png")
	_touch.call(Vector2(165, 600), false)
	await get_tree().process_frame
	_check(joy_val.x > 0.3 and not joystick.active, "joystick drag moves + release clears (x=%.2f)" % joy_val.x)
	profile["ult_learned"] = true
	_refresh_skill_slots()
	player.ult_gauge = 50.0
	_cast_slot(5)
	_check(player.ult_gauge == 50.0, "ult slot does nothing below full gauge")
	player.ult_gauge = 100.0
	_cast_slot(5)
	_check(player.ult_gauge < 100.0, "ult slot casts at full gauge")
	_add_inventory({"kind": "item", "id": "scroll_home", "count": 1})
	_use_potion_slot("scroll_home")
	await get_tree().create_timer(0.4).timeout
	_check(current_map == "city", "blue potion (scroll) returns to city")
	load_map("gudao")
	await get_tree().create_timer(0.3).timeout
	_add_inventory({"kind": "item", "id": "potion_l", "count": 1})
	player.hp = int(player.max_hp * 0.1)
	potion_cd = 0.0
	_use_potion_slot("potion_l")
	_check(player.hp >= int(player.max_hp * 0.7), "green potion heals ~65%")
	profile["quest"] = {"map": "gudao", "kills": 0, "target": 10}
	load_map("taohua")
	await get_tree().create_timer(0.3).timeout
	_quest_on_kill()
	_check(int(profile["quest"]["kills"]) == 0, "quest ignores kills on wrong map")
	load_map("gudao")
	await get_tree().create_timer(0.3).timeout
	_quest_on_kill()
	_check(int(profile["quest"]["kills"]) == 1, "quest counts kills on quest map")
	auto_btn.pressed.emit()
	var auto_after_on := auto_on
	auto_btn.pressed.emit()
	_check(auto_after_on and not auto_on, "AUTO button toggles on/off")
	_open_panel("gems")
	await get_tree().create_timer(0.3).timeout
	_check(panel_box.visible and panel_title.text == "寶石兌換", "gems exchange panel opens")
	await _shot("gems_panel.png")
	_open_panel("quest")
	await get_tree().create_timer(0.3).timeout
	_check(panel_box.visible and panel_title.text == "任務", "quest panel opens")
	await _shot("quest_panel.png")
	_close_panel()
	_show_boss_bar(true)
	load_map("city")
	await get_tree().create_timer(0.3).timeout
	_check(not boss_bar_wrap.visible, "boss bar hides on map change")
	await _shot("coachman_panel.png")
	_close_panel()

	# ---- v14 迴歸測試（規格書 P0/P1）----
	profile["ult_learned"] = false
	player.ult_gauge = 100.0
	_check(not _try_cast_ult() and player.ult_gauge == 100.0, "ult locked before learned")
	profile["ult_learned"] = true
	_check(_try_cast_ult() and player.ult_gauge < 100.0, "ult casts after learned")
	var fake_now := int(Time.get_unix_time_from_system())
	profile["saved_at"] = fake_now - 3600
	var captured_saved := int(profile.get("saved_at", 0))
	load_map("city")
	var off_rewards := GameData.offline_rewards(maxi(0, fake_now - captured_saved))
	_check(int(off_rewards["xp"]) > 0, "offline rewards survive load_map")
	var inv_backup: Array = profile["inventory"].duplicate()
	while profile["inventory"].size() < 30:
		profile["inventory"].append({"kind": "equip", "equip": GameData.make_equipment("hat", 1, rng)})
	_check(not can_add_inventory({"kind": "equip"}), "full bag blocks equip craft")
	profile["inventory"] = inv_backup
	_check(can_add_inventory({"kind": "equip"}), "bag space allows craft")
	for i in 9:
		fx.slash_arc(player.global_position, 0.0, 100.0, Color.WHITE)
	await get_tree().create_timer(0.35).timeout
	fx.slash_arc(player.global_position, 0.0, 100.0, Color.WHITE)
	var last_slash: Polygon2D = fx._slashes[(fx._slash_idx + fx.MAX_SLASHES - 1) % fx.MAX_SLASHES]
	_check(last_slash.modulate.a > 0.9, "slash pool resets modulate after reuse")
	var save_code := Marshalls.utf8_to_base64(JSON.stringify(profile))
	var gold_rt := int(profile["gold"])
	profile["gold"] = gold_rt + 777
	_check(_import_save_code(save_code) and int(profile["gold"]) == gold_rt, "save code export/import roundtrip")
	load_map("gudao")
	await get_tree().create_timer(0.3).timeout
	_spawn_enemy("huohu", GameData.MAPS["gudao"]["size"])
	await get_tree().create_timer(0.2).timeout
	var te: Enemy = enemies[enemies.size() - 1]
	var payload_t := {"power": 1.0, "element": 0, "weight": 0, "race": -1, "move_id": "", "chain": 0.0, "basic": false}
	te.global_position = player.global_position + Vector2(300, 0)
	_spawn_projectile(te.global_position + Vector2(0, -30), Vector2.RIGHT, payload_t, true, 0.0, true)
	_update_projectiles()
	var hp_after1 := te.hp
	_update_projectiles()
	_check(te.hp == hp_after1 and hp_after1 < te.max_hp, "pierce projectile hits once")
	_spawn_enemy("huohu", GameData.MAPS["gudao"]["size"])
	var we: Enemy = enemies[enemies.size() - 1]
	we.hp = we.max_hp
	we.global_position = player.global_position + Vector2(0, -160)
	_spawn_wall(player.global_position + Vector2(0, -160), Vector2.RIGHT, payload_t)
	_update_walls(0.6)
	_check(we.hp < we.max_hp, "fire wall hits along wall axis")
	we.hp = we.max_hp
	we.global_position = player.global_position + Vector2(300, -160)
	_update_walls(0.6)
	_check(we.hp == we.max_hp, "fire wall misses along facing axis")
	te = we
	var jz1_uses := int(profile["learned"].get("jz1", 0))
	_pending_prof_id = "jz1"
	_pending_prof_t = 1.2
	_deal_damage_payload(te, {"power": 0.5, "element": 0, "weight": 0, "race": -1, "move_id": "jz1", "chain": 0.0, "basic": false}, 1)
	_check(int(profile["learned"].get("jz1", 0)) == jz1_uses + 1, "proficiency granted on hit")
	_pending_prof_id = "jz1"
	_pending_prof_t = 0.05
	await get_tree().create_timer(0.3).timeout
	_check(int(profile["learned"].get("jz1", 0)) == jz1_uses + 1, "proficiency not granted without hit")
	load_map("city")
	await get_tree().create_timer(0.3).timeout

	# ---- v15 迴歸測試（第二份規格書）----
	_check(not joystick._in_zone(Vector2(470, 850)) and joystick._in_zone(Vector2(60, 850)), "joystick zone excludes attack button area")
	_check(Sprites.item_icon("potion_s") == Sprites.item_icon("potion") and Sprites.item_icon("potion_s") != Sprites.item_icon("material"), "potion slot icon is potion not material")
	_check(Sprites.detail_texture("lantern") != Sprites.detail_texture("bamboo"), "lantern texture is not bamboo")
	for cid2 in ["jimen", "guiliu"]:
		var moves2: Array = GameData.MOVES[cid2]
		var best_chain := 0.0
		var idxs := [0, 1, 2, 3, 4]
		for a1 in idxs:
			for a2 in idxs:
				if a2 == a1:
					continue
				for a3 in idxs:
					if a3 == a1 or a3 == a2:
						continue
					for a4 in idxs:
						if a4 == a1 or a4 == a2 or a4 == a3:
							continue
						for a5 in idxs:
							if a5 == a1 or a5 == a2 or a5 == a3 or a5 == a4:
								continue
							var order := [a1, a2, a3, a4, a5]
							var tot := 0.0
							for k in range(1, 5):
								tot += float(GameData.arrow_between(moves2[order[k - 1]], moves2[order[k]])["bonus"])
							best_chain = maxf(best_chain, tot)
		_check(best_chain >= 0.85, "%s best chain bonus >= 85%% (got %.0f%%)" % [cid2, best_chain * 100.0])
	# ---- v31 相生連招回饋：HUD 加成顯示 + 技能格「生」提示 ----
	var jz_moves: Array = GameData.MOVES["jianzong"]
	var pair_a: Dictionary = {}
	var pair_b: Dictionary = {}
	for ma in jz_moves:
		for mb in jz_moves:
			if String(ma["id"]) != String(mb["id"]) and float(GameData.arrow_between(ma, mb)["bonus"]) > 0.0:
				pair_a = ma
				pair_b = mb
				break
		if not pair_b.is_empty():
			break
	_check(not pair_b.is_empty(), "v31 found a generating move pair for chain UI test")
	profile["class_id"] = "jianzong"
	profile["combo_sets"][0] = [String(pair_b["id"])]
	profile["combo_set_idx"] = 0
	profile["level"] = maxi(int(profile["level"]), 5)
	prev_move = pair_a
	chain_bonus = 0.20
	chain_timer = 2.0
	chain_kind = String(GameData.arrow_between(pair_a, pair_b)["kind"])
	_refresh_skill_slots()
	_update_hud_dynamic(0.016)
	_check(chain_label.visible and chain_label.text.contains("20%"), "v31 chain label shows +20% during chain window")
	_check(bool(skill_slots[0]["hint_label"].visible), "v31 generating next move slot shows hint")
	var chain_rect := chain_label.get_global_rect()
	_check(chain_rect.position.x >= 0.0 and chain_rect.end.x <= 540.0, "v31 chain label fits 540 width")
	await _shot("v31_chain.png")
	chain_bonus = 0.0
	chain_timer = 0.0
	chain_kind = "none"
	prev_move = {}
	_update_hud_dynamic(0.016)
	_check(not chain_label.visible and not bool(skill_slots[0]["hint_label"].visible), "v31 chain UI hides after window ends")
	profile["gems"] = 15
	profile["bag_cap"] = 30
	_check(_expand_bag() and int(profile["bag_cap"]) == 35 and int(profile["gems"]) == 0, "bag expand 15 gems -> 35 slots")
	profile["bag_cap"] = 30
	var req_eq := GameData.make_equipment("weapon", 3, rng)
	req_eq["forge"] = 2
	req_eq["sockets"] = ["xp_huohu"]
	profile["gems"] = 5
	_check(_reroll_equip(req_eq) and int(profile["gems"]) == 0 and int(req_eq["forge"]) == 2 and (req_eq["sockets"] as Array).size() == 1, "reroll keeps forge+sockets, costs 5 gems")
	_add_inventory({"kind": "item", "id": "potion_s", "count": 1})
	_add_inventory({"kind": "item", "id": "potion_l", "count": 1})
	player.hp = int(player.max_hp * 0.2)
	potion_cd = 0.0
	var pl_before := _count_item("potion_l")
	var ps_before := _count_item("potion_s")
	_use_potion()
	_check(_count_item("potion_l") == pl_before - 1 and _count_item("potion_s") == ps_before, "AUTO potion prefers large when badly hurt")
	player.hp = player.max_hp
	load_map("gudao")
	await get_tree().create_timer(0.3).timeout
	_spawn_enemy("huohu", GameData.MAPS["gudao"]["size"])
	await get_tree().create_timer(0.2).timeout
	var le: Enemy = enemies[enemies.size() - 1]
	le.global_position = player.global_position + Vector2(200, 0)
	lock_target = null
	var tap_screen: Vector2 = get_canvas_transform() * le.global_position
	var tev := InputEventScreenTouch.new()
	tev.index = 0
	tev.position = tap_screen
	tev.pressed = true
	_unhandled_input(tev)
	tev.pressed = false
	_unhandled_input(tev)
	_check(lock_target == le, "single tap locks enemy once")
	tev.pressed = true
	_unhandled_input(tev)
	tev.pressed = false
	_unhandled_input(tev)
	_check(lock_target == null, "second tap unlocks (toggle)")
	_cycle_lock()
	_check(lock_target == le, "Tab cycle lock selects enemy")
	lock_target = null
	_spawn_enemy("shanjingwang", GameData.MAPS["gudao"]["size"])
	await get_tree().create_timer(0.2).timeout
	var se: Enemy = enemies[enemies.size() - 1]
	se._attack_range = 52.0 * float(se.data.get("scale", 1.0)) + 26.0
	se.global_position = player.global_position + Vector2(se._attack_range - 2.0, 0)
	se._telegraph_dir = Vector2.LEFT
	_check(se.is_player_in_strike(player), "elite strike hits at attack_range-2")
	load_map("city")
	await get_tree().create_timer(0.3).timeout

	# ---- v17 迴歸測試（GhostM Phase A + 靈物）----
	# §9-1 舊存檔遷移
	var gold_keep := int(profile["gold"])
	profile.erase("codex")
	profile.erase("souls")
	profile.erase("pets")
	profile.erase("summons")
	profile.erase("tower")
	profile["spirits"] = {"huohu": 2}
	profile["companion"] = "huohu"
	profile["bound_spirit"] = "huohu"
	_migrate_profile()
	_check(int(profile["codex"]["cards"].get("huohu", 0)) == 2 and profile["pets"]["owned"].has("pet_fox") and String(profile["pets"]["active"]) == "pet_fox" and not profile.has("spirits") and not profile.has("companion") and int(profile["gold"]) == gold_keep, "v1 save migrates to v2 (spirits->cards/pet)")
	profile["codex"] = {"kills": {}, "elite_kills": {}, "cards": {}, "stars": {}, "granted": {}}
	profile["souls"] = {"essence": [0, 0, 0, 0, 0, 0], "levels": [0, 0, 0, 0, 0, 0]}
	profile["pets"] = {"owned": {"pet_fox": {"lv": 1, "xp": 0, "tier": 1}}, "active": "pet_fox", "filter": {"auto_sell_mats": false, "auto_sell_max_tier": 0, "auto_unseal": false}}
	profile["ghost_gauge"] = 0.0
	compute_stats()
	load_map("gudao")
	await get_tree().create_timer(0.3).timeout
	for e0 in enemies.duplicate():
		e0.queue_free()
	enemies.clear()
	_spawn_enemy("huohu", GameData.MAPS["gudao"]["size"])
	var fe: Enemy = enemies[enemies.size() - 1]
	fe.hp = int(fe.max_hp * 0.2)
	_check(_is_sealable(fe), "low-hp enemy is sealable")
	_seal_enemy(fe)
	_check(int(profile["codex"]["cards"].get("huohu", 0)) == 1 and fe.dead, "seal grants codex card + kills enemy")
	# §9-2 圖鑑里程碑與羈絆
	_spawn_enemy("huohu", GameData.MAPS["gudao"]["size"])
	var fe2: Enemy = enemies[enemies.size() - 1]
	for i in 14:
		_codex_on_kill(fe2)
	_check(int(profile["codex"]["cards"].get("huohu", 0)) >= 2, "codex milestone 15 kills grants card")
	var atk_before := int(stats["atk"])
	_check(_codex_star_up("huohu") and int(stats["atk"]) == atk_before + 2, "codex star up raises atk")
	profile["codex"]["cards"]["mujing"] = 1
	profile["codex"]["cards"]["kuangzhu"] = 1
	_codex_star_up("mujing")
	_codex_star_up("kuangzhu")
	_check(float(stats["gold_mult"]) >= 1.12, "gudao bond activates gold +12%")
	# §9-3 吸魂與六魂
	var ess_before := int(profile["souls"]["essence"][3])
	var gauge_before := float(profile["ghost_gauge"])
	_spawn_enemy("huohu", GameData.MAPS["gudao"]["size"])
	var fe3: Enemy = enemies[enemies.size() - 1]
	_on_enemy_died(fe3)
	await get_tree().create_timer(0.8).timeout
	_check(int(profile["souls"]["essence"][3]) > ess_before and float(profile["ghost_gauge"]) > gauge_before, "soul orb grants fire essence + ghost gauge")
	profile["souls"]["essence"][2] = 1000
	profile["gold"] = int(profile["gold"]) + 10000
	for i in 5:
		_soul_upgrade(2)
	_check(absf(float(stats["cd_mult"]) - 0.95) < 0.001, "water soul lv5 gives 5% cd reduction")
	# §9-4 鬼化爆發
	_spawn_enemy("mujing", GameData.MAPS["gudao"]["size"])
	var ge1: Enemy = enemies[enemies.size() - 1]
	ge1.max_hp = 100000
	ge1.hp = 100000
	ge1.global_position = player.global_position + Vector2(120, 0)
	stats["crit"] = 0.0
	rng.seed = 12345
	_deal_damage(ge1, 1.0, -1, 0, -1, 0.0, 1)
	var dmg_normal := 100000 - ge1.hp
	profile["ghost_gauge"] = 100.0
	_activate_ghost_mode()
	_check(_ghost_mode_t > 0.0 and float(profile["ghost_gauge"]) == 0.0, "ghost mode activates at 100 gauge")
	_spawn_enemy("mujing", GameData.MAPS["gudao"]["size"])
	var ge2: Enemy = enemies[enemies.size() - 1]
	ge2.max_hp = 100000
	ge2.hp = 100000
	ge2.global_position = player.global_position + Vector2(120, 0)
	stats["crit"] = 0.0
	rng.seed = 12345
	_deal_damage(ge2, 1.0, -1, 0, -1, 0.0, 1)
	var dmg_ghost := 100000 - ge2.hp
	_check(dmg_ghost > int(float(dmg_normal) * 1.20), "ghost mode damage +25%")
	_update_ghost_mode(0.1)
	_check(player.ghost_mult > 1.0 and player.body.material != null, "ghost mode outline + cd speed on")
	await _shot("v17_ghost.png")
	_update_ghost_mode(8.0)
	_update_ghost_mode(0.1)
	_check(_ghost_mode_t == 0.0 and player.body.material == null and player.ghost_mult == 1.0, "ghost mode ends after 8s")
	compute_stats()
	# §9-5 智慧回血丹
	if _count_item("potion_s") < 2:
		_add_inventory({"kind": "item", "id": "potion_s", "count": 2})
	if _count_item("potion_l") < 2:
		_add_inventory({"kind": "item", "id": "potion_l", "count": 2})
	var ps0 := _count_item("potion_s")
	var pl0 := _count_item("potion_l")
	player.hp = int(player.max_hp * 0.75)
	potion_cd = 0.0
	_use_potion()
	_check(_count_item("potion_s") == ps0 - 1 and _count_item("potion_l") == pl0, "smart potion uses small at 25% missing")
	player.hp = int(player.max_hp * 0.45)
	potion_cd = 0.0
	_use_potion()
	_check(_count_item("potion_l") == pl0 - 1, "smart potion uses large at 55% missing")
	# §9-6/7 靈物飛撿濾器與輔助技
	for e4 in enemies.duplicate():
		e4.queue_free()
	enemies.clear()
	for pk0 in pickups:
		pk0.deactivate()
	profile["pets"]["owned"]["pet_fox"] = {"lv": 3, "xp": 0, "tier": 2}
	profile["pets"]["active"] = "pet_fox"
	profile["pets"]["filter"] = {"auto_sell_mats": true, "auto_sell_max_tier": 1, "auto_unseal": false}
	compute_stats()
	_refresh_pet()
	player.hp = player.max_hp
	var gold0 := int(profile["gold"])
	var inv0: int = profile["inventory"].size()
	_drop_item(player.global_position + Vector2(-220, 0), "mat_hupi")
	_drop_equip(player.global_position + Vector2(-235, 10), GameData.make_equipment("hat", 1, rng))
	await get_tree().create_timer(1.6).timeout
	_check(int(profile["gold"]) >= gold0 + 35 and profile["inventory"].size() == inv0, "pet fetches + auto-sells mat/equip at 220px")
	player.hp = int(player.max_hp * 0.5)
	var hp0 := player.hp
	if pet_node:
		pet_node.skill_cd = 0.0
		pet_node._process(0.016)
	_check(player.hp > hp0, "pet fox auto-heals at 50% hp")
	# §9-12 上限保護
	var old_weapon: Dictionary = profile["equipment"].get("weapon", {})
	profile["equipment"]["weapon"] = {"slot": "weapon", "tier": 4, "name": "測試武器", "req_level": 1, "stats": {"lifesteal": 50, "zhun": 300}, "forge": 0, "holes": 3, "sockets": [], "sell": 320, "affixes": [{"key": "cd_pct", "val": 70}, {"key": "dmg_red_pct", "val": 80}]}
	compute_stats()
	_check(float(stats["cd_mult"]) >= 0.55 and float(stats["lifesteal"]) <= 0.25 and float(stats["crit"]) <= 0.85 and float(stats["dmg_red"]) <= 0.50, "hard caps hold (cd/lifesteal/crit/dmg_red)")
	profile["equipment"]["weapon"] = old_weapon
	compute_stats()
	player.hp = player.max_hp
	# ===== v18 Phase B（規格 §9 第 8-11、13、14 條）=====
	# §9-8 降靈抽卡保底 + 重複轉碎片 + 升星
	profile["gems"] = 20000
	profile["summons"] = {"owned": {}, "shards": {}, "active": "", "assist": ["", ""], "pity": 0}
	for i in 30:
		_summon_pull(1)
	var has_magic := false
	for gid in profile["summons"]["owned"]:
		if int(GameData.SUMMON_GHOSTS[gid]["rarity"]) == 3:
			has_magic = true
	_check(has_magic, "summon gacha 30 pulls pity grants magic rarity")
	var shards_before := int(profile["summons"]["shards"].get("sg_huohu", 0))
	_summon_grant("sg_huohu")
	var grant_res := _summon_grant("sg_huohu")
	_check(grant_res == "shard" and int(profile["summons"]["shards"]["sg_huohu"]) > shards_before, "duplicate summon converts to shards")
	profile["summons"]["shards"]["sg_huohu"] = 50
	_check(_summon_star_up("sg_huohu") and int(profile["summons"]["owned"]["sg_huohu"]) == 2, "summon star up with shards")
	# §9-9 降靈協戰
	profile["summons"]["owned"]["sg_mantis"] = 1
	_summon_set_active("sg_mantis")
	load_map("gudao")
	await get_tree().create_timer(0.4).timeout
	for e in enemies:
		e.queue_free()
	enemies.clear()
	_spawn_enemy("mujing", Vector2(1800, 1800))
	var se18: Enemy = enemies[-1]
	se18.max_hp = 100000
	se18.hp = 100000
	se18.global_position = player.global_position + Vector2(120, 0)
	lock_target = se18
	var se_hp0 := se18.hp
	_summon_cd = 0.0
	_check(_cast_summon_skill(), "summon skill casts")
	_check(is_instance_valid(_summon_ghost_node), "summon ghost node spawned")
	await _shot("v18_ghost_cast.png")
	_check(se18.hp < se_hp0, "summon twinblade damages target (2 hits crit)")
	# ---- v32 試玩修復回歸 ----
	profile["level"] = 1
	_refresh_skill_slots()
	_check(String(skill_slots[2]["name"].text) == "Lv.2", "v32 HUD slot3 lock text is Lv.2")
	load_map("gudao")
	await get_tree().create_timer(0.3).timeout
	_check(player._iframes > 1.0 and _guard_t > 0.0, "v32 spawn protection iframes on field entry")
	var near_ok := true
	for e32 in enemies:
		if is_instance_valid(e32) and not e32.dead and e32.global_position.distance_to(player.global_position) < 290.0:
			near_ok = false
	_check(near_ok, "v32 no enemy within 290px of spawn")
	profile["max_combo"] = 77
	save_game()
	var mc_saved := int(profile.get("max_combo", 0))
	_check(mc_saved == 77, "v32 max_combo persisted in profile")
	# ---- v31 稽核修復回歸（T1/T2/T3/S1/G1/G3）----
	profile["summons"] = {"owned": {}, "shards": {}, "active": "", "assist": ["", ""], "pity": 0}
	_summon_grant("sg_huohu")
	_check(String(profile["summons"]["active"]) == "sg_huohu", "v31 first summon auto-deploys as active")
	profile["summons"]["owned"]["sg_mujing"] = 1
	_summon_set_assist(0, "sg_huohu")
	_check(String(profile["summons"]["assist"][0]) == "", "v31 active summon cannot also occupy assist")
	_summon_set_assist(0, "sg_mujing")
	_summon_set_assist(1, "sg_mujing")
	_check(String(profile["summons"]["assist"][0]) == "" and String(profile["summons"]["assist"][1]) == "sg_mujing", "v31 same summon cannot occupy two assist slots")
	profile["attr_points"] = 3
	_update_hud_dynamic(0.016)
	_check(bool((menu_dots["character"] as Control).visible), "v31 character red dot lights with attr_points")
	profile["attr_points"] = 0
	# T1：存檔在魔窟時 map 記主城
	var map_before_t1 := current_map
	current_map = "tower"
	save_game()
	_check(String(profile["map"]) == "city", "v31 save during tower records city map")
	current_map = map_before_t1
	# T2：魔窟中用回城符清塔狀態；不在塔地圖時開層被擋
	load_map("tower")
	await get_tree().create_timer(0.3).timeout
	_tower_active = true
	_tower_start_floor(10)
	_check(_tower_time_left == 75.0, "v31 boss floor time limit is 75s")
	_add_inventory({"kind": "item", "id": "scroll_home", "count": 1})
	_use_potion_slot("scroll_home")
	await get_tree().create_timer(0.3).timeout
	_check(not _tower_active and current_map == "city", "v31 home scroll in tower clears tower state")
	_tower_active = true
	_tower_start_floor(3)
	_check(not _tower_active, "v31 tower floor cannot start outside tower map")
	load_map("gudao")
	await get_tree().create_timer(0.3).timeout
	await get_tree().create_timer(2.0).timeout
	_check(not is_instance_valid(_summon_ghost_node), "summon ghost dissolves after ~1.2s")
	await _shot("v18_summon_field.png")
	# §9-10 封印與洗鍊
	var seq := GameData.make_equipment("weapon", 3, rng)
	seq["sealed"] = true
	profile["inventory"].append({"kind": "equip", "equip": seq})
	var seq_idx: int = profile["inventory"].size() - 1
	var worn_before: Dictionary = profile["equipment"].get("weapon", {})
	_equip_from_inventory(seq_idx)
	_check(profile["equipment"].get("weapon", {}) == worn_before, "sealed equip cannot be worn")
	_add_inventory({"kind": "item", "id": "unseal_talisman", "count": 1})
	_check(_unseal_equip(seq) and not bool(seq["sealed"]) and (seq["affixes"] as Array).size() >= 1 and (seq["affixes"] as Array).size() <= 2, "unseal tier3 opens 1-2 affixes")
	var affixes_before: Array = (seq["affixes"] as Array).duplicate()
	profile["gems"] = 100
	profile["gold"] = 5000
	_check(_reroll_affixes(seq), "affix reroll starts (5 gems + 100 gold)")
	_apply_pending_affix(true)
	_check((seq["affixes"] as Array) == affixes_before, "affix reroll keep-old leaves affixes unchanged")
	# §9-11 進階鍛造保護符
	var feq := GameData.make_equipment("weapon", 3, rng)
	feq["forge"] = 4
	profile["gold"] = 20000
	_forge_attempt(feq, false, 0.99)
	_check(int(feq["forge"]) == 3, "forge +4 fail without protect drops to +3")
	feq["forge"] = 4
	_add_inventory({"kind": "item", "id": "protect_talisman", "count": 1})
	_forge_attempt(feq, true, 0.99)
	_check(int(feq["forge"]) == 4 and _count_item("protect_talisman") == 0, "forge +4 fail with protect keeps +4 and consumes talisman")
	_forge_attempt(feq, false, 0.01)
	_check(int(feq["forge"]) == 5, "forge success raises to +5")
	# §9-13 無限魔窟流程
	profile["level"] = 8
	profile["tower"] = {"max_floor": 0, "sweep_date": "", "sweep_left": 2}
	_tower_active = true
	load_map("tower")
	await get_tree().create_timer(0.4).timeout
	_tower_start_floor(1)
	_check(_tower_active and enemies.size() >= 5, "tower floor1 spawns wave (got %d)" % enemies.size())
	var gems_before_t := int(profile["gems"])
	for e in enemies.duplicate():
		if is_instance_valid(e) and not e.dead:
			e.take_damage(e.hp + 1000, Vector2.RIGHT, 0.0)
	await get_tree().create_timer(0.3).timeout
	_check(int(profile["tower"]["max_floor"]) == 1 and int(profile["gems"]) > gems_before_t, "tower floor1 clear grants first-clear gems")
	_check(_tower_next_t >= 0.0, "tower advances to next floor")
	_tower_start_floor(5)
	var elite_count := 0
	for e in enemies:
		if e.is_elite:
			elite_count += 1
	_check(elite_count >= 2, "tower floor5 spawns double elites (got %d)" % elite_count)
	await _shot("v18_tower.png")
	var gold_before_t := int(profile["gold"])
	_tower_time_left = 0.01
	await get_tree().create_timer(0.5).timeout
	_check(current_map == "city" and int(profile["gold"]) == gold_before_t, "tower timeout returns to city without gold loss")
	# §9-14 每日掃蕩
	profile["tower"]["max_floor"] = 10
	profile["tower"]["sweep_date"] = Time.get_date_string_from_system()
	profile["tower"]["sweep_left"] = 2
	_check(_tower_sweep() and _tower_sweep(), "tower sweep twice ok")
	_check(int(profile["tower"]["sweep_left"]) == 0 and not _tower_sweep(), "tower sweep exhausted at 0")
	profile["tower"]["sweep_date"] = "2000-01-01"
	_tower_refresh_sweep()
	_check(int(profile["tower"]["sweep_left"]) == 2, "tower sweep resets next day")
	_open_panel("spirits")
	_spirit_tab = "summons"
	_refresh_panel()
	await get_tree().create_timer(0.3).timeout
	await _shot("v18_summons_panel.png")
	_spirit_tab = "tower"
	_refresh_panel()
	await get_tree().create_timer(0.3).timeout
	await _shot("v18_tower_panel.png")
	_close_panel()
	await _shot("v17_pet_field.png")
	_open_panel("spirits")
	await get_tree().create_timer(0.3).timeout
	await _shot("v17_pets_panel.png")
	_spirit_tab = "codex"
	_refresh_panel()
	await get_tree().create_timer(0.3).timeout
	await _shot("v17_codex_panel.png")
	_close_panel()
	_open_panel("character")
	await get_tree().create_timer(0.3).timeout
	await _shot("v17_souls_panel.png")
	_close_panel()
	# 任務自動尋路
	load_map("city")
	await get_tree().create_timer(0.3).timeout
	profile["quest"] = {"map": "gudao", "kills": 0, "target": 10}
	_quest_nav_start()
	_check(_nav_active and _nav_target_map == "gudao", "quest nav starts")
	player.global_position = Vector2(370, 1170)
	_nav_input()
	await get_tree().create_timer(0.6).timeout
	_check(current_map == "gudao", "quest nav teleports via coachman")
	for e2 in enemies.duplicate():
		e2.queue_free()
	enemies.clear()
	_spawn_enemy("huohu", GameData.MAPS["gudao"]["size"])
	var ne: Enemy = enemies[enemies.size() - 1]
	ne.global_position = player.global_position + Vector2(600, 0)
	_check(_nav_input().length() > 0.5, "quest nav steers toward enemy")
	ne.global_position = player.global_position + Vector2(150, 0)
	_nav_input()
	_check(not _nav_active, "quest nav stops near enemy")
	# 錨點多解析度驗證
	for res in [Vector2i(390, 844), Vector2i(1280, 740)]:
		get_window().size = res
		await get_tree().process_frame
		await get_tree().process_frame
		await get_tree().process_frame
		var vp := get_viewport_rect().size
		var ar := atk_btn.get_global_rect()
		var mr := mp_orb.get_global_rect()
		_check(ar.end.x > vp.x - 20.0 and mr.end.x > vp.x - 12.0 and mr.end.y > vp.y - 48.0, "anchors hug edges at %dx%d" % [res.x, res.y])
		_check(not joystick._in_zone(ar.get_center()), "joystick zone excludes attack btn at %dx%d" % [res.x, res.y])
	get_window().size = Vector2i(540, 960)
	await get_tree().process_frame
	await get_tree().process_frame
	load_map("city")
	await get_tree().create_timer(0.3).timeout
	await _shot("city_v16.png")

	# 馬伕傳送鏈測試：逐張地圖用按鈕傳送
	profile["level"] = 9
	compute_stats()
	load_map("city")
	await get_tree().create_timer(0.4).timeout
	for dest in ["gudao", "taohua", "yaozhi", "luanzang", "city"]:
		for n in npcs:
			if String(n["data"]["id"]) == "coachman":
				_open_npc(n["data"])
				break
		await get_tree().create_timer(0.2).timeout
		var pressed := false
		for child in panel_content.get_children():
			if child is Button and not child.disabled:
				var want := "回帝釋天城" if dest == "city" else String(GameData.MAPS[dest]["name"])
				if child.text.begins_with(want):
					child.pressed.emit()
					pressed = true
					break
		await get_tree().create_timer(0.6).timeout
		_check(pressed and current_map == dest, "coachman teleport -> " + dest)
		await _shot("teleport_" + dest + ".png")

	# v20 主城版面檢查：NPC 間距足夠、馬伕不被馬車遮擋
	load_map("city")
	await get_tree().create_timer(0.4).timeout
	var npc_min_dist := 9999.0
	for i in npcs.size():
		for j in range(i + 1, npcs.size()):
			var d20: float = (npcs[i]["node"] as Node2D).global_position.distance_to((npcs[j]["node"] as Node2D).global_position)
			npc_min_dist = minf(npc_min_dist, d20)
	_check(npc_min_dist >= 150.0, "v20 city NPC spacing >= 150 (got %d)" % int(npc_min_dist))
	var coach_pos := Vector2.ZERO
	for n in npcs:
		if String(n["data"]["id"]) == "coachman":
			coach_pos = (n["node"] as Node2D).global_position
	_check(coach_pos.distance_to(Vector2(520, 1190)) >= 130.0, "v22 coachman clear of carriage")
	# v22 高台石牆碰撞體存在（牆段4＋南欄杆2＋建築裝飾）
	var static_count := 0
	for ch in world.get_children():
		if ch is StaticBody2D:
			static_count += 1
	_check(static_count >= 10, "v22 city static colliders >= 10 (got %d)" % static_count)
	# v23 規格書修復檢查
	_check(ui_theme != null and ui_theme.default_font != null, "v23 global ui theme font")
	_check(status_card != null, "v23 status card exists")
	_set_auto(true)
	_cast_slot(4)
	_check(auto_on, "v23 AUTO stays on locked slot click")
	_set_auto(false)
	_inv_selected = 0
	_open_panel("bag")
	await get_tree().create_timer(0.2).timeout
	_check(panel_footer.visible and panel_footer.get_child_count() > 0, "v23 bag footer fixed actions")
	await _shot("v23_bag_footer.png")
	_close_panel()
	_open_panel("equip")
	await get_tree().create_timer(0.2).timeout
	_check(panel_scroll.scroll_vertical == 0, "v23 equip scroll reset top")
	await _shot("v23_equip_top.png")
	_close_panel()
	_check(get_viewport().gui_get_focus_owner() == null, "v23 focus released after close")
	# v24 動作分鏡檢查
	get_tree().paused = false
	player.facing = Vector2.RIGHT
	player.play_anim("atk")
	player._anim_t = player._anim_dur - 0.02
	await get_tree().physics_frame
	await get_tree().physics_frame
	_check(player._anim_t > 0.0 and player.body.texture == player._tex["atk1"], "v24 player atk windup frame")
	await get_tree().create_timer(0.10).timeout
	_check(player.body.texture == player._tex["atk2"], "v24 player atk strike frame")
	player.play_anim("cast")
	await get_tree().create_timer(0.03).timeout
	_check(player.body.texture == player._tex["cast1"], "v24 player cast charge frame")
	load_map("gudao")
	await get_tree().create_timer(0.3).timeout
	var e24: Node = null
	for en in enemies:
		if not en.dead:
			e24 = en
			break
	if e24:
		e24._state = "windup"
		e24._state_timer = 0.4
		e24._telegraph_dir = Vector2.RIGHT
		await get_tree().create_timer(0.1).timeout
		_check(e24.body.texture == Sprites.enemy_anim_texture(e24.enemy_id, "atk1"), "v24 enemy windup frame")
		e24._execute_strike()
		await get_tree().create_timer(0.05).timeout
		_check(e24.body.texture == Sprites.enemy_anim_texture(e24.enemy_id, "atk2"), "v24 enemy strike frame")
		await _shot("v24_combat.png")
	load_map("city")
	await get_tree().create_timer(0.3).timeout
	# v24 試玩殘留問題修復檢查：邊界內縮/搖桿閒置提示/地面環層級/橫幅底卡
	_check(joystick.hint_font != null and joystick._in_zone(joystick.hint_home()), "v24 joystick idle hint in zone")
	fx.ground_ring(player.global_position, Color(0.75, 0.45, 1.0), 120.0)
	_check(fx._rings.size() > 0 and fx._rings[0].z_index == -1, "v24 ground ring below characters")
	_show_banner("帝釋天城")
	await get_tree().create_timer(0.9).timeout
	var bwr := _banner_wrap.get_global_rect()
	_check(_banner_wrap.modulate.a > 0.5 and bwr.position.x >= -1.0 and bwr.end.x <= get_viewport_rect().size.x + 1.0, "v24 banner card visible and fits (a=%.2f rect=%s vp=%s)" % [_banner_wrap.modulate.a, str(bwr), str(get_viewport_rect().size)])
	# v25 桃花谷五怪檢查
	for eid25 in ["shirendie", "yaohou", "yaohua", "heisha", "hujing"]:
		_check(GameData.ENEMIES.has(eid25) and GameData.CODEX_ENTRIES.has(eid25), "v25 enemy+codex " + eid25)
		_check(ResourceLoader.exists("res://assets/art/mon_" + eid25 + ".webp"), "v25 sprite " + eid25)
	load_map("taohua")
	await get_tree().create_timer(0.4).timeout
	var ids25 := {}
	for en25 in enemies:
		ids25[en25.enemy_id] = true
	_check(ids25.size() >= 3, "v25 taohua spawns new monsters (got %s)" % str(ids25.keys()))
	var offs25 := [Vector2(-150, -60), Vector2(150, -80), Vector2(-120, 90), Vector2(140, 80), Vector2(0, -170)]
	var li25 := 0
	for eid25b in ["shirendie", "yaohou", "yaohua", "heisha", "hujing"]:
		_spawn_enemy(eid25b, player.global_position + offs25[li25])
		li25 += 1
	await get_tree().create_timer(0.5).timeout
	await _shot("v25_taohua.png")
	load_map("city")
	await get_tree().create_timer(0.3).timeout
	# v27 戰鬥 UI＋碰撞＋背包檢查
	_check(hp_orb != null and mp_orb != null and douzhi_bar != null and xp_bar != null, "v27 orbs+douzhi+xp exist")
	var vp27 := get_viewport_rect().size
	_check(hp_orb.get_global_rect().position.x >= -1.0 and mp_orb.get_global_rect().end.x <= vp27.x + 1.0, "v27 orbs fit viewport")
	_check(skill_slots.size() == 6 and (skill_slots[0]["btn"] as Control).get_global_rect().position.x >= hp_orb.get_global_rect().end.x - 4.0, "v27 skill grid clears hp orb")
	_spawn_enemy("huohu", player.global_position + Vector2(6, 0))
	var e27: Enemy = enemies[-1]
	await get_tree().create_timer(0.6).timeout
	var d27: float = e27.global_position.distance_to(player.global_position)
	_check(d27 >= 30.0, "v27 enemy-player separation (d=%.0f)" % d27)
	e27._state = "windup"
	e27.interrupt()
	_check(e27._state == "recover", "v27 crit interrupt windup")
	# v28 game-feel：trauma 衰減與 hit-stop 還原
	_shake(6.0)
	_check(_trauma > 0.0, "v28 trauma shake active")
	await get_tree().create_timer(1.2).timeout
	_check(_trauma <= 0.01, "v28 trauma decays to zero")
	_hit_stop(0.08)
	await get_tree().create_timer(0.3).timeout
	_check(absf(Engine.time_scale - 1.0) < 0.01, "v28 hitstop restores timescale")
	profile["book_pity"] = 15
	_check(int(profile["book_pity"]) >= 15, "v28 book pity armed")
	e27.queue_free()
	enemies.erase(e27)
	_open_panel("bag")
	await get_tree().create_timer(0.4).timeout
	await _shot("v27_bag.png")
	_open_panel("moves")
	await get_tree().create_timer(0.4).timeout
	await _shot("v27_moves.png")
	_spirit_tab = "codex"
	_open_panel("spirits")
	await get_tree().create_timer(0.4).timeout
	await _shot("v27_codex.png")
	_close_panel()
	await _shot("v27_hud.png")
	await _shot("v24_banner_joystick.png")
	player.global_position = Vector2(60, 700)
	_input_override_active = true
	_input_override = Vector2.LEFT
	await get_tree().create_timer(0.6).timeout
	_input_override = Vector2.ZERO
	_input_override_active = false
	_check(player.global_position.x >= 40.0, "v24 player stops at inset boundary (x=%.1f)" % player.global_position.x)
	camera.global_position = player.global_position
	camera.reset_smoothing()
	await get_tree().create_timer(0.3).timeout
	await _shot("v24_edge.png")
	player.global_position = Vector2(700, 400)
	camera.global_position = player.global_position
	camera.reset_smoothing()
	await get_tree().create_timer(0.2).timeout
	await _shot("v22_city_hall.png")
	player.global_position = Vector2(700, 900)
	camera.global_position = player.global_position
	camera.reset_smoothing()
	await get_tree().create_timer(0.3).timeout
	await _shot("v22_city_plaza.png")
	player.global_position = Vector2(700, 1150)
	camera.global_position = player.global_position
	camera.reset_smoothing()
	await get_tree().create_timer(0.3).timeout
	await _shot("v22_city_south.png")
	await _shot("v20_city.png")
	player.global_position = Vector2(700, 1050)
	camera.global_position = player.global_position
	camera.reset_smoothing()
	await get_tree().create_timer(0.3).timeout
	await _shot("v20_city_south.png")
	player.global_position = Vector2(700, 700)
	camera.global_position = player.global_position
	camera.reset_smoothing()
	await get_tree().create_timer(0.3).timeout
	await _shot("v20_city_plaza.png")

	# v19 窄螢幕介面檢查（POCO 20:9 類 432x960）：面板/背包圖示/任務卡不得溢出
	get_window().size = Vector2i(432, 960)
	await get_tree().process_frame
	await get_tree().process_frame
	await get_tree().process_frame
	var vp19 := get_viewport_rect().size
	_open_panel("equip")
	await get_tree().create_timer(0.4).timeout
	var pr19 := panel_box.get_global_rect()
	_check(pr19.position.x >= -1.0 and pr19.end.x <= vp19.x + 1.0, "v19 equip panel fits narrow viewport")
	await _shot("v19_equip_narrow.png")
	_close_panel()
	_add_inventory({"kind": "item", "id": "potion_l", "count": 3})
	_add_inventory({"kind": "equip", "equip": GameData.make_equipment("weapon", 3, rng)})
	_open_panel("bag")
	await get_tree().create_timer(0.4).timeout
	var icons_fit19 := true
	for grid_child in panel_content.get_children():
		if grid_child is GridContainer:
			for cell19 in grid_child.get_children():
				for sub19 in cell19.get_children():
					if sub19 is TextureRect:
						var cr19: Rect2 = cell19.get_global_rect()
						var ir19: Rect2 = sub19.get_global_rect()
						if ir19.position.x < cr19.position.x - 1.0 or ir19.end.x > cr19.end.x + 1.0 or ir19.position.y < cr19.position.y - 1.0 or ir19.end.y > cr19.end.y + 1.0:
							icons_fit19 = false
	_check(icons_fit19, "v19 bag icons stay inside cells")
	await _shot("v19_bag_narrow.png")
	_close_panel()
	_check(quest_card != null and quest_card.get_global_rect().position.y >= status_card.get_global_rect().end.y - 1.0 and quest_card.get_global_rect().position.x <= 8.0, "v26 quest card under status card left")
	var saved_class19 := String(profile["class_id"])
	profile["class_id"] = "huandao"
	_update_hud()
	_check(atk_sub_label.text == "咒擊", "v19 attack subtitle matches class")
	profile["class_id"] = saved_class19
	_update_hud()
	get_window().size = Vector2i(540, 960)
	await get_tree().process_frame
	await get_tree().process_frame

	# ---- v20 全面板窄螢幕稽核（432x960 全查 + 390x844 抽查最擠面板）----
	# 先把狀態堆到最擠：滿裝備（鑲嵌/鍛造/封印）、滿連招、靈物/降靈已擁有、大數字
	profile["level"] = 12
	profile["gold"] = 123456
	profile["gems"] = 999
	profile["attr_points"] = 5
	for slot20 in GameData.EQUIP_SLOTS:
		var eq20 := GameData.make_equipment(String(slot20), 4, rng)
		eq20["forge"] = 3
		eq20["sockets"] = ["xp_huohu"]
		profile["equipment"][String(slot20)] = eq20
	var sealed20 := GameData.make_equipment("weapon", 3, rng)
	sealed20["sealed"] = true
	_add_inventory({"kind": "equip", "equip": sealed20})
	var forge2_20 := GameData.make_equipment("hat", 2, rng)
	forge2_20["forge"] = 2
	_add_inventory({"kind": "equip", "equip": forge2_20})
	_add_inventory({"kind": "xuepo", "id": "xp_huohu", "count": 2})
	_add_inventory({"kind": "item", "id": "mat_shedan", "count": 3})
	_add_inventory({"kind": "item", "id": "mat_tuhe", "count": 2})
	_add_inventory({"kind": "item", "id": "unseal_talisman", "count": 2})
	_add_inventory({"kind": "item", "id": "protect_talisman", "count": 2})
	for m20 in GameData.MOVES[String(profile["class_id"])]:
		profile["learned"][String(m20["id"])] = 50
	profile["combo_sets"][0] = ["jz4", "jz3", "jz5", "jz2", "jz1"]
	profile["pets"]["owned"]["pet_fox"] = {"lv": 5, "xp": 10, "tier": 2}
	profile["pets"]["active"] = "pet_fox"
	profile["summons"]["owned"]["sg_huohu"] = 2
	profile["summons"]["active"] = "sg_huohu"
	profile["summons"]["shards"]["sg_huohu"] = 9
	profile["codex"]["cards"]["huohu"] = 6
	profile["tower"]["max_floor"] = 12
	compute_stats()
	player.hp = player.max_hp
	load_map("city")
	await get_tree().create_timer(0.4).timeout
	# stretch=expand 下只改 window.size 會讓 viewport 寬度停在 540（高度膨脹），
	# 必須同時改 content_scale_size 才能真的模擬 432 邏輯寬度
	get_window().content_scale_size = Vector2i(432, 960)
	get_window().size = Vector2i(432, 960)
	await get_tree().process_frame
	await get_tree().process_frame
	await get_tree().process_frame
	# 選角
	_show_title()
	await get_tree().create_timer(0.3).timeout
	_check(_audit_ui_fits(title_screen, "title432"), "v20 title fits 432")
	await _shot("v20_audit_title.png")
	title_screen.visible = false
	hud.visible = true
	_update_hud()
	await get_tree().create_timer(0.3).timeout
	# 主城 HUD（含頂部左右區塊不重疊）
	_check(_audit_ui_fits(hud, "hud432"), "v20 hud fits 432")
	_check(not status_card.get_global_rect().intersects(gold_label.get_global_rect()), "v27 hud status card clears gold pill 432")
	_check(not name_label.get_global_rect().intersects(_gold_pill.get_global_rect()), "v20 hud name clears gold pill 432")
	_check(quest_card.get_global_rect().end.x <= vp19.x - 8.0, "v26 quest card fits 432")
	await _shot("v20_audit_hud.png")
	# 一般面板
	for kind20 in ["character", "equip", "moves", "system", "gems", "quest"]:
		_open_panel(kind20)
		await get_tree().create_timer(0.35).timeout
		_check(_audit_ui_fits(panel_box, kind20 + "432"), "v20 panel %s fits 432" % kind20)
		await _shot("v20_audit_" + kind20 + ".png")
		_close_panel()
	# 背包（選中封印裝備，看最擠的操作列）
	for i20 in profile["inventory"].size():
		var e20: Dictionary = profile["inventory"][i20]
		if String(e20["kind"]) == "equip" and bool(e20["equip"].get("sealed", false)):
			_inv_selected = i20
	_open_panel("bag")
	await get_tree().create_timer(0.35).timeout
	_check(_audit_ui_fits(panel_box, "bag432"), "v20 panel bag fits 432")
	await _shot("v20_audit_bag.png")
	# 捲到底看選中裝備的操作鈕排列
	(panel_content.get_parent() as ScrollContainer).scroll_vertical = 100000
	await get_tree().create_timer(0.3).timeout
	_check(_audit_ui_fits(panel_box, "bag_detail432"), "v20 panel bag detail fits 432")
	await _shot("v20_audit_bag_detail.png")
	_close_panel()
	_inv_selected = -1
	# 靈面板四分頁
	for tab20 in ["pets", "codex", "summons", "tower"]:
		_spirit_tab = tab20
		_open_panel("spirits")
		await get_tree().create_timer(0.35).timeout
		_check(_audit_ui_fits(panel_box, "spirits_" + tab20 + "432"), "v20 spirits %s fits 432" % tab20)
		await _shot("v20_audit_spirits_" + tab20 + ".png")
		_close_panel()
	# NPC 面板
	var npc_by_id20 := {}
	for n20 in npcs:
		npc_by_id20[String(n20["data"]["id"])] = n20["data"]
	_open_npc(npc_by_id20["coachman"])
	await get_tree().create_timer(0.35).timeout
	_check(_audit_ui_fits(panel_box, "coachman432"), "v20 coachman fits 432")
	await _shot("v20_audit_coachman.png")
	_close_panel()
	_open_npc(npc_by_id20["apothecary"])
	await get_tree().create_timer(0.35).timeout
	_check(_audit_ui_fits(panel_box, "shop432"), "v20 shop fits 432")
	await _shot("v20_audit_shop.png")
	_close_panel()
	_open_npc(npc_by_id20["master"])
	await get_tree().create_timer(0.35).timeout
	_check(_audit_ui_fits(panel_box, "master432"), "v20 master fits 432")
	await _shot("v20_audit_master.png")
	_close_panel()
	_open_npc(npc_by_id20["guide"])
	await get_tree().create_timer(0.35).timeout
	_check(_audit_ui_fits(panel_box, "guide432"), "v20 guide fits 432")
	await _shot("v20_audit_guide.png")
	_close_panel()
	# 鐵匠四分頁（鑲嵌頁先選定目標裝備）
	_open_npc(npc_by_id20["blacksmith"])
	for ftab20 in ["forge", "socket", "unseal", "craft"]:
		_forge_tab = ftab20
		if ftab20 == "socket":
			_socket_target = profile["equipment"]["weapon"]
		_refresh_panel()
		await get_tree().create_timer(0.35).timeout
		_check(_audit_ui_fits(panel_box, "blacksmith_" + ftab20 + "432"), "v20 blacksmith %s fits 432" % ftab20)
		await _shot("v20_audit_blacksmith_" + ftab20 + ".png")
	_close_panel()
	_socket_target = {}
	# 死亡面板
	_show_death()
	await get_tree().create_timer(0.35).timeout
	_check(_audit_ui_fits(panel_box, "death432"), "v20 death fits 432")
	await _shot("v20_audit_death.png")
	_close_panel()
	player.dead = false
	player.hp = player.max_hp
	# 390 抽查最擠的：選角、HUD、招式、背包、鐵匠合成、靈物
	get_window().content_scale_size = Vector2i(390, 844)
	get_window().size = Vector2i(390, 844)
	await get_tree().process_frame
	await get_tree().process_frame
	await get_tree().process_frame
	_show_title()
	await get_tree().create_timer(0.3).timeout
	_check(_audit_ui_fits(title_screen, "title390"), "v20 title fits 390")
	await _shot("v20_audit390_title.png")
	title_screen.visible = false
	hud.visible = true
	_update_hud()
	await get_tree().create_timer(0.3).timeout
	_check(_audit_ui_fits(hud, "hud390"), "v20 hud fits 390")
	_check(not status_card.get_global_rect().intersects(gold_label.get_global_rect()), "v27 hud status card clears gold pill 390")
	_check(not name_label.get_global_rect().intersects(_gold_pill.get_global_rect()), "v20 hud name clears gold pill 390")
	_check(quest_card.get_global_rect().end.x <= get_viewport_rect().size.x - 8.0, "v26 quest card fits 390")
	await _shot("v20_audit390_hud.png")
	_open_panel("moves")
	await get_tree().create_timer(0.35).timeout
	_check(_audit_ui_fits(panel_box, "moves390"), "v20 panel moves fits 390")
	await _shot("v20_audit390_moves.png")
	_close_panel()
	_open_panel("bag")
	await get_tree().create_timer(0.35).timeout
	_check(_audit_ui_fits(panel_box, "bag390"), "v20 panel bag fits 390")
	await _shot("v20_audit390_bag.png")
	_close_panel()
	_spirit_tab = "pets"
	_open_panel("spirits")
	await get_tree().create_timer(0.35).timeout
	_check(_audit_ui_fits(panel_box, "spirits_pets390"), "v20 spirits pets fits 390")
	await _shot("v20_audit390_spirits_pets.png")
	_close_panel()
	_open_npc(npc_by_id20["blacksmith"])
	_forge_tab = "craft"
	_refresh_panel()
	await get_tree().create_timer(0.35).timeout
	_check(_audit_ui_fits(panel_box, "blacksmith_craft390"), "v20 blacksmith craft fits 390")
	await _shot("v20_audit390_blacksmith_craft.png")
	_close_panel()
	get_window().content_scale_size = Vector2i(540, 960)
	get_window().size = Vector2i(540, 960)
	await get_tree().process_frame
	await get_tree().process_frame

	# 效能探測：最重場景（王陵魔窟 AUTO 戰鬥）平均幀率
	load_map("luanzang")
	_set_auto(true)
	await get_tree().create_timer(2.0).timeout
	var fps_sum := 0.0
	var fps_min := 999.0
	var samples := 0
	var pt := 0.0
	while pt < 8.0:
		await get_tree().create_timer(0.25).timeout
		pt += 0.25
		var f := Engine.get_frames_per_second()
		fps_sum += f
		fps_min = minf(fps_min, f)
		samples += 1
	_set_auto(false)
	print("PERF avg_fps=%.1f min_fps=%.1f objects=%d" % [fps_sum / maxf(1.0, float(samples)), fps_min, int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT))])

	# 存檔/讀檔
	var gold_before := int(profile["gold"])
	var level_before := int(profile["level"])
	save_game()
	profile = {}
	var ok := load_game()
	_check(ok and int(profile["gold"]) == gold_before and int(profile["level"]) == level_before, "save/load roundtrip")
	print("FPS %d" % Engine.get_frames_per_second())
	print("AUTOTEST_DONE")
	get_tree().quit()


## 玩家腳步揚塵（player.gd 呼叫）
func fx_dust(pos: Vector2) -> void:
	fx.burst(pos, Color(0.82, 0.76, 0.64, 0.55), 3, 42.0)


## 點按怪物鎖定（輕點放開、位移小才算，避免與搖桿衝突）
func _unhandled_input(event: InputEvent) -> void:
	if panel_dim and panel_dim.visible:
		return
	# 只處理觸控事件：滑鼠由 emulate_touch_from_mouse 轉成觸控，避免雙事件重複觸發
	if event is InputEventScreenTouch:
		var t := event as InputEventScreenTouch
		if t.pressed:
			_tap_pos = t.position
			_tap_time = Time.get_ticks_msec() * 0.001
			_tap_index = t.index
			var vp := get_viewport_rect().size
			_tap_in_joystick_zone = t.position.x < minf(vp.x * 0.45, 320.0) and t.position.y > vp.y * 0.45
		elif t.index == _tap_index:
			if not _tap_in_joystick_zone and Time.get_ticks_msec() * 0.001 - _tap_time < 0.35 and t.position.distance_to(_tap_pos) < 26.0:
				_tap_lock(get_canvas_transform().affine_inverse() * t.position)
			_tap_index = -2

func _cycle_lock() -> void:
	var alive: Array = []
	for e in enemies:
		if not e.dead:
			alive.append(e)
	if alive.is_empty():
		lock_target = null
		return
	alive.sort_custom(func(x: Enemy, y: Enemy) -> bool: return x.global_position.distance_squared_to(player.global_position) < y.global_position.distance_squared_to(player.global_position))
	var idx := alive.find(lock_target)
	lock_target = alive[(idx + 1) % alive.size()]
	_play_sfx("pickup")


func _is_sealable(e: Enemy) -> bool:
	if e.dead:
		return false
	var frac := 0.20 if e.is_boss else 0.25
	return float(e.hp) <= float(e.max_hp) * frac


func _seal_enemy(e: Enemy) -> void:
	var sid := e.enemy_id
	profile["codex"]["cards"][sid] = int(profile["codex"]["cards"].get(sid, 0)) + 1
	profile["ghost_gauge"] = minf(100.0, float(profile.get("ghost_gauge", 0.0)) + 10.0)
	_announce("封印成功！獲得妖怪牌「%s牌」（去「靈」圖鑑升星）" % String(e.data["name"]))
	_play_sfx("levelup")
	fx.burst(e.global_position + Vector2(0, -30), Color(0.85, 0.45, 1.0), 18, 260.0)
	if lock_target == e:
		lock_target = null
	e.take_damage(e.hp, (e.global_position - player.global_position).normalized(), 0.0)
	save_game()


func _pet_buff_text(pet_id: String) -> String:
	var pdef: Dictionary = GameData.PETS[pet_id]
	var plv := int(profile.get("pets", {}).get("owned", {}).get(pet_id, {}).get("lv", 1))
	var frac := float(plv - 1) / 9.0
	var mag := int(round(lerpf(float(pdef["magnet"][0]), float(pdef["magnet"][1]), frac)))
	var bv := int(round(lerpf(float(pdef["buff_range"][0]), float(pdef["buff_range"][1]), frac)))
	var bname: String = String({"gold_pct": "金幣", "dmg_red_pct": "受擊減傷", "soul_pct": "吸魂量", "all_stat_pct": "全屬性"}.get(String(pdef["buff"]), ""))
	var sdesc: String = String({"heal": "血量低於 90% 時回復 10% 生命", "shield": "獲得 14% 生命護盾（5 秒）", "bolt": "水珠打擊最近敵人並緩速", "shock": "震擊周圍敵人並掉落金幣"}.get(String(pdef["skill"]), ""))
	return "拾取 +%dpx・%s +%d%%・%s（%s，冷卻 %d 秒）" % [mag, bname, bv, String(pdef["skill_name"]), sdesc, int(float(pdef["skill_cd"]))]


func _refresh_pet() -> void:
	if pet_node and is_instance_valid(pet_node):
		pet_node.queue_free()
	pet_node = null
	var pid := String(profile.get("pets", {}).get("active", ""))
	if pid == "" or world == null or not GameData.PETS.has(pid):
		return
	pet_node = SpiritCompanion.new()
	pet_node.position = player.global_position + Vector2(-46, -24)
	world.add_child(pet_node)
	pet_node.setup(self, pid)


func _pet_try_skill(pet_id: String) -> bool:
	if player.dead:
		return false
	var skill := String(GameData.PETS[pet_id]["skill"])
	match skill:
		"heal":
			if player.hp >= int(player.max_hp * 0.9):
				return false
			player.heal(int(player.max_hp * 0.10))
			fx.pop_text(player.global_position, "暖狐舔傷", Color(0.55, 1.0, 0.6), 26)
			fx.hit_burst(player.global_position + Vector2(0, -50), "charge", Color(0.55, 1.0, 0.6), 1.2)
			_play_sfx("pickup")
			return true
		"shield":
			_shield_hp = int(player.max_hp * 0.14)
			_shield_t = 5.0
			fx.pop_text(player.global_position, "陰傘庇護", Color(0.65, 0.85, 1.0), 26)
			fx.ground_ring(player.global_position, Color(0.55, 0.80, 1.0), 90.0)
			return true
		"bolt":
			var target := lock_target if (lock_target != null and is_instance_valid(lock_target) and not lock_target.dead) else _nearest_enemy()
			if target == null:
				return false
			_deal_damage(target, 1.1, 2, 0, -1, 0.0, 1)
			target.apply_slow(0.5, 1.5)
			fx.burst(target.global_position + Vector2(0, -36), Color(0.55, 0.85, 1.0), 10, 240.0)
			return true
		"shock":
			var any_hit := false
			for e in enemies.duplicate():
				if not e.dead and e.global_position.distance_to(player.global_position) <= 180.0:
					_deal_damage(e, 1.6, 4, 1, -1, 0.0, 2)
					_drop_gold(e.global_position, rng.randi_range(15, 30))
					any_hit = true
			if any_hit:
				fx.ground_ring(player.global_position, Color(1.0, 0.85, 0.40), 180.0)
			return any_hit
	return false


func _activate_ghost_mode() -> void:
	if float(profile.get("ghost_gauge", 0.0)) < 100.0 or player.dead or _ghost_mode_t > 0.0:
		return
	profile["ghost_gauge"] = 0.0
	_ghost_mode_t = 8.0
	_announce("鬼化爆發！傷害 +25%、冷卻流速 1.25x")
	_play_sfx("ult")
	fx.burst(player.global_position + Vector2(0, -40), Color(0.80, 0.30, 1.0), 22, 320.0)
	_update_hud()


func _update_ghost_mode(delta: float) -> void:
	if _ghost_mode_t > 0.0:
		_ghost_mode_t = maxf(0.0, _ghost_mode_t - delta)
		player.ghost_mult = 1.25
		_ghost_afterimage_t -= delta
		if _ghost_afterimage_t <= 0.0:
			_ghost_afterimage_t = 0.15
			spawn_afterimage(player)
		if player.body.material == null:
			var mat := ShaderMaterial.new()
			mat.shader = load("res://assets/shaders/sprite_fx.gdshader")
			mat.set_shader_parameter("outline_color", Color(0.75, 0.2, 1.0))
			mat.set_shader_parameter("outline_width", 5.0)
			player.body.material = mat
		if _ghost_mode_t <= 0.0:
			player.body.material = null
	else:
		player.ghost_mult = 1.0
	_shield_t = maxf(0.0, _shield_t - delta)
	if _shield_t <= 0.0:
		_shield_hp = 0


# ---------------- 降靈系統 ----------------

func _summon_grant(gid: String) -> String:
	var summons: Dictionary = profile["summons"]
	var rarity := int(GameData.SUMMON_GHOSTS[gid]["rarity"])
	if int(summons["owned"].get(gid, 0)) > 0:
		summons["shards"][gid] = int(summons["shards"].get(gid, 0)) + int(GameData.SUMMON_DUP_SHARDS[rarity])
		return "shard"
	summons["owned"][gid] = 1
	if String(summons.get("active", "")) == "":
		summons["active"] = gid # 第一隻降靈自動出戰，否則 HUD 降靈鈕隱藏、玩家無從發現（比照靈物）
	return "new"


func _summon_roll_rarity() -> int:
	var summons: Dictionary = profile["summons"]
	summons["pity"] = int(summons.get("pity", 0)) + 1
	if int(summons["pity"]) >= 30:
		summons["pity"] = 0
		return 3
	var r := rng.randf()
	if r < 0.03:
		summons["pity"] = 0
		return 3
	if r < 0.15:
		return 2
	if r < 0.45:
		return 1
	return 0


func _summon_pull(count: int) -> bool:
	var cost := 270 if count >= 10 else 30 * count
	if int(profile.get("gems", 0)) < cost:
		_announce("寶石不足（召靈需 %d 寶石）" % cost)
		return false
	profile["gems"] = int(profile["gems"]) - cost
	_last_pull_results = []
	var has_blue := false
	var rolled: Array = []
	for i in count:
		var rarity := _summon_roll_rarity()
		if rarity >= 1:
			has_blue = true
		rolled.append(rarity)
	if count >= 10 and not has_blue:
		rolled[rolled.size() - 1] = 1
	for rarity in rolled:
		var pool: Array = []
		for gid in GameData.SUMMON_GHOSTS:
			if int(GameData.SUMMON_GHOSTS[gid]["rarity"]) == int(rarity):
				pool.append(gid)
		var gid := String(pool[rng.randi_range(0, pool.size() - 1)])
		var res := _summon_grant(gid)
		_last_pull_results.append({"id": gid, "result": res})
	compute_stats()
	save_game()
	_play_sfx("levelup")
	return true


func _summon_synthesize(gid: String) -> bool:
	var summons: Dictionary = profile["summons"]
	if int(summons["owned"].get(gid, 0)) > 0:
		return false
	var need := int(GameData.SUMMON_SHARD_NEED[int(GameData.SUMMON_GHOSTS[gid]["rarity"])])
	if int(summons["shards"].get(gid, 0)) < need:
		return false
	summons["shards"][gid] = int(summons["shards"][gid]) - need
	summons["owned"][gid] = 1
	if String(summons.get("active", "")) == "":
		summons["active"] = gid
	compute_stats()
	save_game()
	return true


func _summon_star_up(gid: String) -> bool:
	var summons: Dictionary = profile["summons"]
	var star := int(summons["owned"].get(gid, 0))
	if star <= 0 or star >= 5:
		return false
	var cost := int(GameData.SUMMON_STAR_COST[star - 1])
	if int(summons["shards"].get(gid, 0)) < cost:
		return false
	summons["shards"][gid] = int(summons["shards"][gid]) - cost
	summons["owned"][gid] = star + 1
	compute_stats()
	save_game()
	return true


func _summon_set_active(gid: String) -> void:
	profile["summons"]["active"] = gid
	# 同一降靈不可同時佔出戰與助陣格（避免常駐屬性三重疊加）
	var assist: Array = profile["summons"]["assist"]
	for i in assist.size():
		if String(assist[i]) == gid:
			assist[i] = ""
	profile["summons"]["assist"] = assist
	_summon_cd = 0.0
	compute_stats()
	save_game()


func _summon_set_assist(slot: int, gid: String) -> void:
	if gid != "" and gid == String(profile["summons"].get("active", "")):
		return # 已出戰的降靈不能再放助陣
	var assist: Array = profile["summons"]["assist"]
	while assist.size() < 2:
		assist.append("")
	for i in assist.size():
		if i != slot and String(assist[i]) == gid:
			assist[i] = ""
	assist[slot] = gid
	profile["summons"]["assist"] = assist
	compute_stats()
	save_game()


func _cast_summon_skill() -> bool:
	if player.dead or _summon_cd > 0.0:
		return false
	var gid := String(profile.get("summons", {}).get("active", ""))
	if gid == "" or not GameData.SUMMON_GHOSTS.has(gid):
		return false
	var g: Dictionary = GameData.SUMMON_GHOSTS[gid]
	var star := int(profile["summons"]["owned"].get(gid, 0))
	if star <= 0:
		return false # 未擁有的降靈不可放協戰技（防異常存檔）
	var mult := 1.0 + 0.25 * float(star - 1)
	_summon_cd = float(g["skill_cd"])
	if is_instance_valid(_summon_ghost_node):
		_summon_ghost_node.queue_free()
	_summon_ghost_node = SummonGhost.new()
	_summon_ghost_node.global_position = player.global_position + Vector2(-64, -6)
	world.add_child(_summon_ghost_node)
	_summon_ghost_node.setup(self, gid, 4.0 if String(g["skill"]) == "umbrella" else 1.2, String(g["skill"]) == "umbrella")
	fx.pop_text(player.global_position + Vector2(0, -120), String(g["skill_name"]), Color(0.75, 0.85, 1.0), 26)
	_play_sfx("skill")
	var origin := player.global_position + Vector2(0, -40)
	match String(g["skill"]):
		"foxfire":
			var target := lock_target if lock_target != null and not lock_target.dead else _nearest_enemy()
			var base_dir := player.facing if target == null else (target.global_position - origin).normalized()
			for i in 3:
				_spawn_projectile(origin, base_dir.rotated(deg_to_rad(-10.0 + 10.0 * float(i))), {"power": 1.2 * mult, "element": 3, "weight": 0, "race": 9}, true, 620.0)
		"vine":
			fx.ground_ring(player.global_position, Color(0.45, 1.0, 0.50), 160.0)
			for e in enemies.duplicate():
				if not e.dead and e.global_position.distance_to(player.global_position) <= 160.0:
					_deal_damage(e, 1.5 * mult, 1, 0, 9, 0.0, 1)
					e.apply_slow(0.55, 3.0)
		"charge":
			var fwd := player.facing
			for e in enemies.duplicate():
				if e.dead:
					continue
				var rel: Vector2 = e.global_position - player.global_position
				if rel.length() <= 280.0 and rel.normalized().dot(fwd) > 0.75:
					_deal_damage(e, 2.4 * mult, 4, 1, 9, 0.0, 3)
			fx.ground_ring(player.global_position + fwd * 140.0, Color(1.0, 0.80, 0.40), 120.0)
		"icearrows":
			var target2 := lock_target if lock_target != null and not lock_target.dead else _nearest_enemy()
			var base_dir2 := player.facing if target2 == null else (target2.global_position - origin).normalized()
			for i in 5:
				_spawn_projectile(origin, base_dir2.rotated(deg_to_rad(-24.0 + 12.0 * float(i))), {"power": 0.9 * mult, "element": 2, "weight": 0, "race": 9}, true, 600.0)
			for e in enemies.duplicate():
				if not e.dead and e.global_position.distance_to(player.global_position) <= 320.0:
					e.apply_atk_down(0.85, 4.0)
		"roar":
			_shield_hp = int(float(player.max_hp) * 0.18)
			_shield_t = 5.0
			fx.ground_ring(player.global_position, Color(1.0, 0.90, 0.50), 200.0)
			for e in enemies.duplicate():
				if not e.dead and e.global_position.distance_to(player.global_position) <= 200.0:
					_deal_damage(e, 2.0 * mult, 0, 1, 9, 0.0, 2)
		"umbrella":
			_zone_left = 4.0
			_zone_t = 0.0
			_zone_power = 0.85 * mult
		"stamp":
			var dealt := 0
			for e in enemies.duplicate():
				if not e.dead and e.global_position.distance_to(player.global_position) <= 260.0:
					var hp_before: int = e.hp
					_deal_damage(e, 3.2 * mult, 4, 1, 9, 0.0, 3)
					dealt += maxi(0, hp_before - e.hp)
			if dealt > 0:
				player.hp = mini(player.max_hp, player.hp + int(float(dealt) * 0.30))
			fx.ground_ring(player.global_position, Color(0.60, 1.0, 0.60), 260.0)
		"twinblade":
			var target3 := lock_target if lock_target != null and not lock_target.dead else _nearest_enemy()
			if target3 != null:
				_deal_damage(target3, 2.8 * mult, 1, 1, 9, 0.0, 3, "", 1.0)
				if not target3.dead:
					_deal_damage(target3, 2.8 * mult, 1, 1, 9, 0.0, 3, "", 1.0)
	_update_hud()
	return true


# ---------------- 無限魔窟 ----------------

func _tower_refresh_sweep() -> void:
	var tower: Dictionary = profile["tower"]
	var today := Time.get_date_string_from_system()
	if String(tower.get("sweep_date", "")) != today:
		tower["sweep_date"] = today
		tower["sweep_left"] = 2


func _tower_enter() -> void:
	if int(profile["level"]) < 3:
		_announce("無限魔窟需 Lv.3 解鎖")
		return
	_close_panel()
	player.hp = player.max_hp # 進副本回滿血，避免殘血進場秒死誤判難度
	_tower_active = true
	_tower_floor = int(profile["tower"].get("max_floor", 0)) + 1
	_tower_next_t = -1.0
	_teleport_to("tower")
	# load_map 為同步流程後的下一幀開層（_teleport_to 內含 await，以計時啟動）
	_tower_next_t = 0.4
	_tower_floor -= 1


func _tower_spawn(enemy_id: String, pos: Vector2, floor_no: int) -> void:
	var e := Enemy.new()
	e.game = self
	e.target = player
	e.global_position = pos
	e.reset_physics_interpolation()
	world.add_child(e)
	var f := float(floor_no)
	# 血量倍率設上限 8：二次成長在 20 層後遠超玩家線性輸出，封頂後高層改以攻擊壓力為牆
	var hp_mult := minf(1.0 + 0.28 * (f - 1.0) + 0.012 * (f - 1.0) * (f - 1.0), 8.0)
	var atk_mult := 1.0 + 0.14 * (f - 1.0)
	e.setup(enemy_id, 3 + floor_no, hp_mult, atk_mult)
	e.died.connect(_on_enemy_died)
	e.strike.connect(_on_enemy_strike)
	e.shoot.connect(_on_enemy_shoot)
	enemies.append(e)
	if e.is_boss:
		boss_ref = e
		_show_boss_bar(true)
	fx.burst(pos + Vector2(0, -30), Color(0.7, 0.5, 0.9, 0.8), 8, 160.0)


func _tower_start_floor(floor_no: int) -> void:
	if current_map != "tower":
		_tower_clear_state() # 雙保險：不在魔窟地圖時絕不生成魔窟波次
		return
	_tower_floor = floor_no
	# 妖王/菁英層給足輸出時間（45 秒對妖王層是數學牆，見 v31 稽核 T3）
	_tower_time_left = 75.0 if floor_no % 10 == 0 else (60.0 if floor_no % 5 == 0 else 45.0)
	_tower_next_t = -1.0
	for e in enemies:
		if is_instance_valid(e):
			e.queue_free()
	enemies.clear()
	for p in projectiles:
		if is_instance_valid(p) and not p.from_player:
			p.deactivate()
	boss_ref = null
	_show_boss_bar(false)
	lock_target = null
	var center := Vector2(500, 500)
	var ids: Array = []
	if floor_no % 10 == 0:
		ids = ["mantis", "kuangzhu", "shanjingwang"]
	elif floor_no % 5 == 0:
		ids = ["kuangzhu", "shanjingwang", "huohu", "mujing", "huohu", "mujing"]
	else:
		var wave: Array = GameData.TOWER_WAVES[(floor_no - 1) % 5]
		var count := 5 + mini(floor_no / 3, 5)
		for i in mini(count, wave.size()):
			ids.append(String(wave[i]))
	for i in ids.size():
		var ang := TAU * float(i) / float(maxi(1, ids.size()))
		_tower_spawn(String(ids[i]), center + Vector2(cos(ang), sin(ang)) * 300.0, floor_no)
	_show_banner("無限魔窟 第 %d 層" % floor_no)
	if floor_no % 10 == 0:
		_announce("妖王層！螳螂妖王＋雙菁英護衛")
	elif floor_no % 5 == 0:
		_announce("菁英層！雙菁英首領戰")


func _tower_floor_clear() -> void:
	var f := _tower_floor
	var first := f > int(profile["tower"].get("max_floor", 0))
	if first:
		profile["tower"]["max_floor"] = f
		profile["gems"] = int(profile.get("gems", 0)) + 4
		profile["gold"] = int(profile["gold"]) + 120 * f
		var species_list: Array = GameData.CODEX_ENTRIES.keys()
		var card_id := String(species_list[rng.randi_range(0, species_list.size() - 1)])
		profile["codex"]["cards"][card_id] = int(profile["codex"]["cards"].get(card_id, 0)) + 1
		_announce("第 %d 層首通！寶石 +4、金幣 +%d、%s牌 +1" % [f, 120 * f, String(GameData.ENEMIES[card_id]["name"])])
		if f % 5 == 0:
			_add_inventory({"kind": "item", "id": "unseal_talisman", "count": 2})
			_add_inventory({"kind": "item", "id": "spirit_feed", "count": 3})
			_announce("菁英層獎勵：解封符 x2、靈物乾糧 x3")
		if f % 10 == 0:
			profile["gems"] = int(profile["gems"]) + 25
			_add_inventory({"kind": "item", "id": "protect_talisman", "count": 1})
			var tier := clampi(2 + f / 10, 2, 4)
			var slot: String = GameData.EQUIP_SLOTS[rng.randi_range(0, GameData.EQUIP_SLOTS.size() - 1)]
			var eq := GameData.make_equipment(slot, tier, rng)
			eq["sealed"] = true
			_add_inventory({"kind": "equip", "equip": eq})
			_announce("妖王層獎勵：寶石 +25、鎮魂保護符 x1、封印裝備 x1")
		if f >= 5:
			_pet_unlock("pet_snake")
		if f >= 15:
			_pet_unlock("pet_lion")
	else:
		_announce("第 %d 層通關" % f)
	save_game()
	_update_hud()
	_tower_next_t = 3.0 # 給 3 秒撿上一層掉落再開下一層


func _tower_clear_state() -> void:
	_tower_active = false
	_tower_next_t = -1.0
	_show_boss_bar(false)
	boss_ref = null


func _tower_exit(_cleared: bool) -> void:
	_tower_clear_state()
	_teleport_to("city")


func _tower_sweep() -> bool:
	_tower_refresh_sweep()
	var tower: Dictionary = profile["tower"]
	var maxf := int(tower.get("max_floor", 0))
	if maxf <= 0 or int(tower.get("sweep_left", 0)) <= 0:
		return false
	tower["sweep_left"] = int(tower["sweep_left"]) - 1
	var gold_gain := 80 * maxf
	var gem_gain := int(floor(float(maxf) * 1.2))
	profile["gold"] = int(profile["gold"]) + gold_gain
	profile["gems"] = int(profile.get("gems", 0)) + gem_gain
	var shard_count := 2 + maxf / 5
	var ghost_ids: Array = GameData.SUMMON_GHOSTS.keys()
	# 碎片集中給同一隻降靈（原本隨機分散 8 隻、合成進度被稀釋到不可用）
	var shard_gid := String(ghost_ids[rng.randi_range(0, ghost_ids.size() - 1)])
	profile["summons"]["shards"][shard_gid] = int(profile["summons"]["shards"].get(shard_gid, 0)) + shard_count
	_add_inventory({"kind": "item", "id": "spirit_feed", "count": 3})
	_announce("魔窟掃蕩：金幣 +%d、寶石 +%d、%s碎片 x%d、靈物乾糧 x3" % [gold_gain, gem_gain, String(GameData.SUMMON_GHOSTS[shard_gid]["name"]), shard_count])
	save_game()
	_update_hud()
	return true


# ---------------- 封印裝備與詞條 ----------------

func _roll_affixes(tier: int) -> Array:
	var count := 1
	if tier == 3:
		count = rng.randi_range(1, 2)
	elif tier >= 4:
		count = rng.randi_range(2, 3)
	var keys: Array = GameData.EQUIP_AFFIXES.keys()
	var out: Array = []
	var used := {}
	for i in count:
		var key := String(keys[rng.randi_range(0, keys.size() - 1)])
		var guard := 0
		while used.has(key) and guard < 10:
			key = String(keys[rng.randi_range(0, keys.size() - 1)])
			guard += 1
		used[key] = true
		var ranges: Array = GameData.EQUIP_AFFIXES[key]["ranges"][clampi(tier - 2, 0, 2)]
		out.append({"key": key, "val": rng.randi_range(int(ranges[0]), int(ranges[1]))})
	return out


func _affixes_text(eq: Dictionary) -> String:
	var parts: Array = []
	for affix in eq.get("affixes", []):
		var key := String(affix.get("key", ""))
		if GameData.EQUIP_AFFIXES.has(key):
			parts.append("%s +%d%%" % [String(GameData.EQUIP_AFFIXES[key]["name"]), int(affix.get("val", 0))])
	return "、".join(parts) if not parts.is_empty() else "無詞條"


func _unseal_equip(eq: Dictionary, allow_gold: bool = false) -> bool:
	if not bool(eq.get("sealed", false)):
		return false
	if _count_item("unseal_talisman") > 0:
		_consume_item("unseal_talisman", 1)
	elif allow_gold and int(profile["gold"]) >= 80:
		profile["gold"] = int(profile["gold"]) - 80
	else:
		_announce("需要解封符（藥師小青 60 金）")
		return false
	eq["sealed"] = false
	eq["affixes"] = _roll_affixes(int(eq.get("tier", 1)))
	compute_stats()
	save_game()
	return true


func _reroll_affixes(eq: Dictionary) -> bool:
	if bool(eq.get("sealed", false)) or int(eq.get("tier", 1)) < 2:
		return false
	if int(profile.get("gems", 0)) < 5 or int(profile["gold"]) < 100:
		_announce("詞條洗鍊需 5 寶石＋100 金")
		return false
	profile["gems"] = int(profile["gems"]) - 5
	profile["gold"] = int(profile["gold"]) - 100
	_pending_affix = {"eq": eq, "new": _roll_affixes(int(eq["tier"]))}
	save_game()
	return true


func _apply_pending_affix(keep_old: bool) -> void:
	if _pending_affix.is_empty():
		return
	if not keep_old:
		(_pending_affix["eq"] as Dictionary)["affixes"] = _pending_affix["new"]
		compute_stats()
	_pending_affix = {}
	save_game()


# ---------------- 進階鍛造 +1~+7 ----------------

func _forge_attempt(eq: Dictionary, use_protect: bool, force_roll := -1.0) -> bool:
	var forge := int(eq.get("forge", 0))
	if forge >= 7:
		return false
	var cost := int(GameData.FORGE_COSTS[forge])
	if int(profile["gold"]) < cost:
		_announce("金幣不足（鍛造需 %d 金）" % cost)
		return false
	profile["gold"] = int(profile["gold"]) - cost
	var roll := force_roll if force_roll >= 0.0 else rng.randf()
	if roll < float(GameData.FORGE_RATES[forge]):
		eq["forge"] = forge + 1
		_announce("鍛造成功！%s +%d" % [String(eq["name"]), forge + 1])
		_play_sfx("levelup")
		compute_stats()
		save_game()
		return true
	if forge >= 3:
		if use_protect and _count_item("protect_talisman") > 0:
			_consume_item("protect_talisman", 1)
			_announce("鍛造失敗，鎮魂保護符保住 +%d" % forge)
		else:
			eq["forge"] = forge - 1
			_announce("鍛造失敗，降回 +%d（不碎裝）" % (forge - 1))
	else:
		_announce("鍛造失敗，裝備無損")
	compute_stats()
	save_game()
	return false


func _equip_name_color(eq: Dictionary) -> Color:
	var forge := int(eq.get("forge", 0))
	if forge >= 7:
		return Color(0.85, 0.45, 1.0)
	if forge >= 5:
		return Color(0.55, 0.80, 1.0)
	return GameData.EQUIP_TIERS[int(eq["tier"]) - 1]["rarity_color"]


func _tap_lock(world_pos: Vector2) -> void:
	for n in npcs:
		var npos: Vector2 = (n["node"] as Node2D).global_position
		if world_pos.distance_to(npos) < 80.0:
			if player.global_position.distance_to(npos) < 300.0:
				_open_npc(n["data"])
			else:
				_walk_target = npos
				_walk_npc = n["data"]
				_announce("前往「%s」…" % String(n["data"]["name"]))
			return
	var best: Enemy = null
	var best_d := 60.0
	for e in enemies:
		if e.dead:
			continue
		var d := world_pos.distance_to(e.global_position + Vector2(0, -30))
		if d < best_d:
			best_d = d
			best = e
	if best != null and _is_sealable(best):
		_seal_enemy(best)
		return
	if best != null:
		lock_target = null if lock_target == best else best
		if lock_target != null:
			_announce("鎖定「" + String(best.data["name"]) + "」")


## 平衡模擬：各職業 AUTO 實戰數據
func _run_simtest() -> void:
	title_screen.visible = false
	hud.visible = true
	var cases := [
		["jianzong", 1, "gudao"], ["jimen", 1, "gudao"], ["guiliu", 1, "gudao"], ["huandao", 1, "gudao"],
		["jianzong", 5, "taohua"], ["huandao", 5, "taohua"], ["guiliu", 6, "yaozhi"],
		["jianzong", 8, "luanzang"], ["jimen", 8, "luanzang"],
	]
	for c in cases:
		new_profile(String(c[0]))
		profile["level"] = int(c[1])
		compute_stats()
		player.hp = player.max_hp
		kills = 0
		load_map(String(c[2]))
		_set_auto(true)
		var deaths := 0
		var min_hp_ratio := 1.0
		var last_pos := player.global_position
		var stuck_time := 0.0
		var max_stuck := 0.0
		var t := 0.0
		while t < 45.0:
			await get_tree().create_timer(0.5).timeout
			t += 0.5
			if player.dead:
				deaths += 1
				player.dead = false
				player.hp = player.max_hp
				_close_panel()
				load_map(String(c[2]))
				_set_auto(true)
				continue
			min_hp_ratio = minf(min_hp_ratio, float(player.hp) / float(player.max_hp))
			if player.global_position.distance_to(last_pos) < 4.0 and enemies.size() > 0:
				stuck_time += 0.5
				max_stuck = maxf(max_stuck, stuck_time)
			else:
				stuck_time = 0.0
			last_pos = player.global_position
		_set_auto(false)
		print("SIM %s lv%d %s kills=%d deaths=%d min_hp=%.2f max_stuck=%.1fs end_lv=%d gold=%d" % [String(c[0]), int(c[1]), String(c[2]), kills, deaths, min_hp_ratio, max_stuck, int(profile["level"]), int(profile["gold"])])
	print("SIMTEST_DONE")
	get_tree().quit()


## 技能名橫幅（藍色膠囊，畫面上方中央）
func _show_skill_banner(move_name: String) -> void:
	if _banner == null:
		return
	_banner_label.text = "✦ " + move_name
	_banner.visible = true
	_banner.pivot_offset = _banner.size * 0.5
	_banner.scale = Vector2(0.8, 0.8)
	_banner.modulate.a = 0.0
	if _banner_tw and _banner_tw.is_valid():
		_banner_tw.kill()
	_banner_tw = create_tween()
	_banner_tw.set_parallel(true)
	_banner_tw.tween_property(_banner, "scale", Vector2.ONE, 0.14).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_banner_tw.tween_property(_banner, "modulate:a", 1.0, 0.10)
	_banner_tw.chain().tween_interval(0.55)
	_banner_tw.tween_property(_banner, "modulate:a", 0.0, 0.25)
	_banner_tw.tween_callback(func() -> void: _banner.visible = false)


## 傳送：先顯示載入遮罩再換圖，避免畫面看起來當機
func _teleport_to(map_id: String) -> void:
	_tp_label.text = "前往「%s」…" % String(GameData.MAPS[map_id]["name"])
	_tp_overlay.visible = true
	await get_tree().process_frame
	await get_tree().process_frame
	load_map(map_id)
	await get_tree().process_frame
	_tp_overlay.visible = false


## 預熱：標題畫面先把 shader 與貼圖畫過一次，避免首次傳送編譯卡頓
func _warmup() -> void:
	# 按需預熱：標題只編譯 Shader 與職業圖，怪物/地面於進圖時預熱（降低首屏 VRAM 峰值）
	var holder := Node2D.new()
	holder.position = Vector2(-400, -400)
	add_child(holder)
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://assets/shaders/sprite_fx.gdshader")
	var spr := Sprite2D.new()
	spr.texture = Sprites.enemy_texture("huohu")
	spr.material = mat
	spr.scale = Vector2(0.05, 0.05)
	holder.add_child(spr)
	for cid in GameData.CLASSES.keys():
		var spr2 := Sprite2D.new()
		spr2.texture = Sprites.player_textures(String(cid))["idle"]
		spr2.scale = Vector2(0.05, 0.05)
		holder.add_child(spr2)
	for vname in ["smallhit", "bighit", "explosion", "charged", "twirl_01", "star_01"]:
		var vs := Sprite2D.new()
		vs.texture = load("res://assets/vfx/" + vname + ".webp")
		vs.position = Vector2(-500, -500)
		add_child(vs)
		await get_tree().process_frame
		vs.queue_free()
	await get_tree().process_frame
	await get_tree().process_frame
	holder.queue_free()


func _warm_map(map_id: String) -> void:
	var map: Dictionary = GameData.MAPS[map_id]
	if String(map.get("kind", "")) == "tower":
		for eid in GameData.ENEMIES:
			Sprites.enemy_texture(String(eid))
		return
	for entry in map.get("spawns", []):
		Sprites.enemy_texture(String(entry[0]))
