class_name Sprites
extends RefCounted
## 像素風精靈工廠：用字串像素圖即時生成 ImageTexture。
## 手工像素圖 + 深色描邊 + 有限色盤，避免向量色塊的塑料感。

const OUTLINE := Color(0.09, 0.08, 0.13)
const SKIN := Color(0.95, 0.77, 0.60)
const SKIN_SH := Color(0.85, 0.62, 0.43)
const GOLD := Color(0.91, 0.71, 0.30)
const BLADE := Color(0.88, 0.92, 0.96)
const BLADE_SH := Color(0.62, 0.71, 0.79)
const EYE := Color(0.07, 0.07, 0.11)


static func tex(rows: Array, palette: Dictionary) -> ImageTexture:
	var h := rows.size()
	var w := 0
	for r in rows:
		w = maxi(w, String(r).length())
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	for y in h:
		var row := String(rows[y])
		for x in w:
			if x >= row.length():
				continue
			var ch := row[x]
			if ch == "." or ch == " ":
				continue
			if palette.has(ch):
				img.set_pixel(x, y, palette[ch])
	return ImageTexture.create_from_image(img)


static func _base_palette() -> Dictionary:
	return {
		"K": OUTLINE, "S": SKIN, "s": SKIN_SH, "G": GOLD,
		"W": BLADE, "w": BLADE_SH, "E": EYE,
		"R": Color(0.79, 0.23, 0.19), "P": Color(0.96, 0.90, 0.77),
	}


# ---------------- 玩家 ----------------

const PLAYER_TORSO := [
	".....KKKKKKKK.....",
	"....KHHHHHHHHK....",
	"...KHHHHHHHHHHK...",
	"...KHHSSSSSSHHK...",
	"...KHSESSESSHK....",
	"....KSSSSSSSSK....",
	".....KSSSSSSK.....",
	"......KSSSSK......",
	"..KKKAAAAAAAAKKK..",
	".KAAABBBBBBBBAAAK.",
	".KABCCCCCCCCCCBAK.",
	".KABBBBBBBBBBBAK.",
	"..KAAAAAAAAAAAAK..",
	"...KAAABBBAAAK....",
	"...KAAAAAAAAAAK...",
	"...KAAKAAAAKAAK...",
	"...KAAK....KAAK...",
	"...KAAK....KAAK...",
]

const PLAYER_LEGS_A := [
	"...KKK......KKK...",
	"...KAK......KAK...",
	"...KAK......KAK...",
	"..KAAK......KAAK..",
	"..KKKK......KKKK..",
]

const PLAYER_LEGS_B := [
	"....KKK....KKK....",
	"....KAK....KAK....",
	"...KAK......KAK...",
	"..KAAK.......KAAK.",
	"..KKKK.......KKKK.",
]

const CLASS_PALETTES := {
	"jianzong": {"H": Color(0.17, 0.17, 0.23), "A": Color(0.18, 0.37, 0.75), "B": Color(0.11, 0.17, 0.30), "C": Color(0.79, 0.23, 0.19)},
	"jimen": {"H": Color(0.91, 0.93, 0.95), "A": Color(0.50, 0.66, 0.79), "B": Color(0.20, 0.31, 0.43), "C": Color(0.92, 0.96, 1.00)},
	"guiliu": {"H": Color(0.16, 0.23, 0.16), "A": Color(0.18, 0.49, 0.31), "B": Color(0.11, 0.25, 0.19), "C": Color(0.91, 0.71, 0.30)},
	"huandao": {"H": Color(0.29, 0.18, 0.43), "A": Color(0.42, 0.29, 0.62), "B": Color(0.24, 0.16, 0.37), "C": Color(0.34, 0.90, 0.85)},
}

const WEAPON_MAPS := {
	"sword": [
		"............KK",
		"...........KWW",
		"..........KWWK",
		".........KWWK.",
		"........KWWK..",
		".......KWWK...",
		"......KWWK....",
		".....KWWK.....",
		"....KWWK......",
		"...KWWK.......",
		"..KGGK........",
		".KBBBK........",
		"KBBBBK........",
	],
	"halberd": [
		"....KKKK....",
		"..KKWWWWKK..",
		".KWWKKKKWWK.",
		"KWWK.KK.KWWK",
		"KWWK.KK.KWWK",
		".KWWKKKKWWK.",
		"..KKKBBKKK..",
		".....BB.....",
		".....BB.....",
		".....BB.....",
		".....BB.....",
		".....BB.....",
		".....BB.....",
		".....BB.....",
		"....KBBK....",
	],
	"dart": [
		"....KK....",
		"...KWWK...",
		"....KK....",
		".KK.KK.KK.",
		"KWWKGGKWWK",
		".KK.KK.KK.",
		"....KK....",
		"...KWWK...",
		"....KK....",
	],
	"talisman": [
		".KKKKKK.",
		"KPPPPPPK",
		"KPRRRRPK",
		"KPPRPPPK",
		"KPRRRRPK",
		"KPPRPPPK",
		"KPPPPPPK",
		"KPPRRPPK",
		"KPPPPPPK",
		".KKKKKK.",
	],
}

# 武器握柄像素座標（旋轉支點）
const WEAPON_GRIPS := {
	"sword": Vector2(2, 11),
	"halberd": Vector2(6, 12),
	"dart": Vector2(5, 5),
	"talisman": Vector2(4, 2),
}


static var _art_cache := {}

static func _art(name: String) -> Texture2D:
	if _art_cache.has(name):
		return _art_cache[name]
	var t: Texture2D = load("res://assets/art/" + name + ".webp")
	if t == null:
		t = load("res://assets/art/" + name + ".png")
	if t == null:
		t = _transparent_tex()
	_art_cache[name] = t
	return t


static func head_texture(class_id: String) -> AtlasTexture:
	var atlas := _art("class_" + class_id)
	var at := AtlasTexture.new()
	at.atlas = atlas
	var w := atlas.get_width()
	at.region = Rect2(w * 0.22, 0, w * 0.56, 150)
	return at


static func _transparent_tex() -> ImageTexture:
	var img := Image.create(4, 4, false, Image.FORMAT_RGBA8)
	return ImageTexture.create_from_image(img)


static func player_textures(class_id: String) -> Dictionary:
	var t := _art("class_" + class_id)
	var back := _art("class_" + class_id + "_back") if ResourceLoader.exists("res://assets/art/class_" + class_id + "_back.webp") else t
	var back_a := _art("class_" + class_id + "_back_a") if ResourceLoader.exists("res://assets/art/class_" + class_id + "_back_a.webp") else _art("class_" + class_id + "_walk_a")
	var back_b := _art("class_" + class_id + "_back_b") if ResourceLoader.exists("res://assets/art/class_" + class_id + "_back_b.webp") else _art("class_" + class_id + "_walk_b")
	return {
		"idle": t,
		"walk_a": _art("class_" + class_id + "_walk_a"),
		"walk_b": _art("class_" + class_id + "_walk_b"),
		"back": back,
		"back_a": back_a,
		"back_b": back_b,
		"atk1": _art("class_" + class_id + "_atk1") if ResourceLoader.exists("res://assets/art/class_" + class_id + "_atk1.webp") else t,
		"atk2": _art("class_" + class_id + "_atk2") if ResourceLoader.exists("res://assets/art/class_" + class_id + "_atk2.webp") else t,
		"cast1": _art("class_" + class_id + "_cast1") if ResourceLoader.exists("res://assets/art/class_" + class_id + "_cast1.webp") else t,
		"cast2": _art("class_" + class_id + "_cast2") if ResourceLoader.exists("res://assets/art/class_" + class_id + "_cast2.webp") else t,
		"grip": Vector2(2, 2),
	}


# ---------------- 敵人 ----------------

const ENEMY_MAPS := {
	"huohu": [
		"..KK..............KK....",
		".KFFK............KFFK...",
		".KFFFK..........KFFFK...",
		"..KFFFFKKKKKKKKFFFFK....",
		"..KFFFFFFFFFFFFFFFK.....",
		"..KFEEFFFFFFFFEEFFK.....",
		"...KFFFFFFKKFFFFFFK.....",
		"....KFFFFFKKFFFFFK......",
		".....KFFFFFFFFFFK.......",
		"..KKKFFFFFFFFFFFFKKK....",
		".KFFFFFKFFFFFFFKFFFFFK..",
		"KFFYFFFKFFFFFFFKFFYFFK..",
		".KFFFFFKFFFFFFFKFFFFK...",
		"..KKKKKFFKFFKFFKKKKK....",
		"......KK.KK.KK.KK.......",
	],
	"mujing": [
		".....KKKKKKKK.....",
		"...KKLLLLLLLLKK...",
		"..KLLLlLLLLlLLLK..",
		".KLLLLLLLLLLLLLLK.",
		".KLLlLLLLLLlLLLLK.",
		"..KLLLLLLLLLLLLK..",
		"...KKLLLLLLLLKK...",
		"....KKTTTTTTKK....",
		"....KTTTTTTTTK....",
		"....KTETTTTETK....",
		"....KTTTTTTTTK....",
		"....KTTTKKTTTK....",
		"...KTTTTTTTTTTK...",
		"..KTTKTTTTTTKTTK..",
		"..KTK.KTTTTK.KTK..",
		"..KK..KTTTTK..KK..",
		"......KTTTTK......",
		".....KTTKTTK......",
		"....KTTK..KTTK....",
		"...KKKK....KKKK...",
	],
	"jinshi": [
		"....KKKKKKKKKK....",
		"..KKGGGGGGGGGGKK..",
		".KGgGGGGGGGGGGgGK.",
		".KGGKGGGGGGKGGGGK.",
		"KGGGGKYEYKGGKGGGGK",
		"KGGGGGGGGGGGGGGGGK",
		"KgGGKGGGGGGGGKGGgK",
		".KGGGGKGGGGKGGGGK.",
		".KGGGGGGGGGGGGGGK.",
		"..KGGKGGGGGGKGGK..",
		"..KGK.KGGGGK.KGK..",
		"..KK..KGGGGK..KK..",
		"......KGGGGK......",
		".....KGGKGGK......",
		"....KGGK..KGGK....",
		"...KKKK....KKKK...",
	],
	"shuishe": [
		".......KKKKKK.....",
		".....KKBBBBBBKK...",
		"....KBBEKBBEKBBK..",
		"....KBBBBBBBBBBK..",
		".....KBBKKKBBBK...",
		"......KBBBBBBK....",
		"...KKKBBBBBBKKK...",
		"..KBBBKBBBBKBBBK..",
		".KBBBKBBBBBBKBBBK.",
		".KBBKBBBBBBBBKBBK.",
		"..KBBKBBBBBBKBBK..",
		"...KBBKBBBBKBBK...",
		"....KKKBBBBKKK....",
		"......KKKKKK......",
	],
	"tukuilei": [
		"...KKKKKKKKKKKK...",
		"..KTTTTTTTTTTTTK..",
		".KTTtTTTTTTTTtTTK.",
		".KTTTKKEEKKEEKTTK.",
		"KTTTTTTTTTTTTTTTTK",
		"KTTtTTTTKKTTTTtTTK",
		"KTTTTTTTTTTTTTTTTK",
		".KTTKTTTTTTTTKTTK.",
		".KTK.KTTTTTTK.KTK.",
		".KK..KTTTTTTK..KK.",
		".....KTTTTTTK.....",
		"....KTTKTTKTTK....",
		"....KTK.KTK.KTK...",
		"....KK...KK..KK...",
	],
	"shanjingwang": [
		"..KK.....KK.....KK..",
		".KLLK...KLLK...KLLK.",
		".KLLLK.KLLLLK.KLLLK.",
		"..KLLLLLLLLLLLLLLK..",
		".KLLlLLLLLLLLLLlLLK.",
		"KLLLLLLLlLLlLLLLLLLK",
		"KLLlLLLLLLLLLLLLlLLK",
		".KLLLLLLLLLLLLLLLLK.",
		"..KKLLLLLLLLLLLLKK..",
		"....KKTTTTTTTTKK....",
		"....KTTTTTTTTTTK....",
		"....KTTETTTTETTK....",
		"....KTTTTTTTTTTK....",
		"...KTTTTKKKKTTTTK...",
		"..KTTTTTTTTTTTTTTK..",
		".KTTKTTTTTTTTTTKTTK.",
		"KTTK.KTTTTTTTTK.KTTK",
		"KTK..KTTKTTKTTK..KTK",
		"KK...KTTKTTKTTK...KK",
		".....KTTKTTKTTK.....",
		"....KTTK.KTK.KTTK...",
		"...KTTK..KTK..KTTK..",
		"..KKKK...KKK...KKKK.",
	],
	"mantis": [
		".........KKKKKK.........",
		".......KKMMMMMMKK.......",
		"......KMMKMMMMKMMK......",
		"......KMEEMMMMEEMK......",
		".......KMMMMMMMMK.......",
		"........KMMKKMMK........",
		".........KMMMMK.........",
		"....KK....KMMK....KK....",
		"..KKMMKK..KMMK..KKMMKK..",
		".KMMMMMMKKMMMMKKMMMMMMK.",
		"KMMKMMMMMMMMMMMMMMMMKMMK",
		"KMMK.KMMMMMMMMMMMMK.KMMK",
		".KMMK.KMMMMMMMMMMK.KMMK.",
		"..KMMKKMMMMMMMMMMKKMMK..",
		"...KMMMMMMMMMMMMMMMMK...",
		"....KMMKMMMMMMMMKMMK....",
		"....KMMK.KMMMMK.KMMK....",
		".....KK...KMMK...KK.....",
		"..........KMMK..........",
		".........KMMMMK.........",
		"........KMMMMMMK........",
		"........KMMKMMMK........",
		".......KMMK..KMMK.......",
		"......KMMK....KMMK......",
		".....KMMK......KMMK.....",
		"....KKKK........KKKK....",
	],
}

const ENEMY_PALETTES := {
	"huohu": {"F": Color(0.88, 0.42, 0.17), "Y": Color(1.0, 0.82, 0.24)},
	"mujing": {"L": Color(0.30, 0.65, 0.33), "l": Color(0.49, 0.77, 0.42), "T": Color(0.48, 0.32, 0.19)},
	"jinshi": {"G": Color(0.55, 0.58, 0.65), "g": Color(0.42, 0.45, 0.52), "Y": Color(1.0, 0.82, 0.24)},
	"shuishe": {"B": Color(0.25, 0.50, 0.82)},
	"tukuilei": {"T": Color(0.65, 0.49, 0.31), "t": Color(0.77, 0.60, 0.40)},
	"shanjingwang": {"L": Color(0.34, 0.50, 0.22), "l": Color(0.49, 0.64, 0.30), "T": Color(0.42, 0.29, 0.17)},
	"mantis": {"M": Color(0.38, 0.66, 0.28)},
}


const ENEMY_ART := {
	"huohu": "huohu", "mujing": "mon_mujing", "jinshi": "mon_jinshi",
	"shuishe": "mon_shuishe", "tukuilei": "mon_tukui",
	"shanjingwang": "mon_shanjing", "mantis": "mon_mantis",
	"shirendie": "mon_shirendie", "yaohou": "mon_yaohou", "yaohua": "mon_yaohua",
	"heisha": "mon_heisha", "hujing": "mon_hujing",
}


static func enemy_texture(enemy_id: String) -> Texture2D:
	return _art(String(ENEMY_ART.get(enemy_id, "huohu")))


static func enemy_anim_texture(enemy_id: String, frame: String) -> Texture2D:
	var path := "res://assets/art/mon_" + enemy_id + "_" + frame + ".webp"
	if ResourceLoader.exists(path):
		return _art("mon_" + enemy_id + "_" + frame)
	return enemy_texture(enemy_id)


# ---------------- 圖示與場景裝飾 ----------------

const ICON_MAPS := [
	# 金：金錠
	[
		"................",
		"....KKKKKKKK....",
		"..KKGGGGGGGGKK..",
		".KGGGGGGGGGGGGK.",
		"KGGGKKKKKKKKGGGK",
		"KGGKGGGGGGGGKGGK",
		".KGGGGGGGGGGGGK.",
		"..KKGGGGGGGGKK..",
		"....KKKKKKKK....",
		"................",
	],
	# 木：葉
	[
		"................",
		".......KKK......",
		".....KKLLLKK....",
		"....KLLLLLLLK...",
		"...KLLlLLLLLLK..",
		"...KLLLLLLLLK...",
		"....KLLLLLLK....",
		".....KLLLK......",
		"......KTK.......",
		".......K........",
	],
	# 水：水滴
	[
		"................",
		".......KK.......",
		"......KBBK......",
		"......KBBK......",
		".....KBBBBK.....",
		"....KBBBBBBK....",
		"...KBBWBBBBBK...",
		"...KBBBBBBBBK...",
		"....KBBBBBBK....",
		".....KKKKKK.....",
	],
	# 火：火焰
	[
		"................",
		".......KK.......",
		"......KFFK......",
		"......KFFFK.....",
		".....KFFFFK.....",
		"....KFFYYFFK....",
		"...KFFYYYYFFK...",
		"...KFYYYYYYFK...",
		"....KFFFFFFK....",
		".....KKKKKK.....",
	],
	# 土：山
	[
		"................",
		".......KK.......",
		"......KTTK......",
		".....KTTTTK.....",
		"....KTTttTTK....",
		"...KTTTTTTTTK...",
		"..KTTtTTTTtTTK..",
		".KTTTTTTTTTTTTK.",
		"KTTTTTTTTTTTTTTK",
		"KKKKKKKKKKKKKKKK",
	],
]

const ICON_PALETTES := [
	{"G": GOLD},
	{"L": Color(0.35, 0.72, 0.35), "l": Color(0.55, 0.85, 0.45), "T": Color(0.48, 0.32, 0.19)},
	{"B": Color(0.30, 0.58, 0.95)},
	{"F": Color(0.92, 0.42, 0.20), "Y": Color(1.0, 0.82, 0.24)},
	{"T": Color(0.65, 0.49, 0.31), "t": Color(0.80, 0.63, 0.42)},
]


static func icon_texture(element: int) -> ImageTexture:
	var pal := _base_palette()
	var ip: Dictionary = ICON_PALETTES[element]
	for k in ip:
		pal[k] = ip[k]
	return _cached_tex("elem_%d" % element, ICON_MAPS[element], pal)


const DETAIL_MAPS := {
	"grass": [
		"..K....K....K...",
		".KLK..KLK..KLK..",
		".KLLK.KLLK.KLLK.",
		"..KLLKKLLKKLLK..",
		"...KLLLLLLLLK...",
		"....KKKKKKKK....",
	],
	"pebble": [
		"...KKKKKK...",
		"..KGGGGGGK..",
		".KGgGGGGgGK.",
		".KGGGGGGGGK.",
		"..KKKKKKKK..",
	],
	"bamboo": [
		"...KKK....",
		"..KLLLK...",
		"..KLLLK.K.",
		"..KLLLKLK.",
		"..KLLLK...",
		"..KKKKK...",
		"..KLLLK...",
		"..KLLLK...",
		"..KLLLK...",
		"..KKKKK...",
		"..KLLLK...",
		"..KLLLK...",
		"..KLLLK...",
		"..KKKKK...",
	],
	"lantern": [
		"....KKKK....",
		"...KGGGGK...",
		"..KGGGGGGK..",
		"..KKKKKKKK..",
		"..KYYYYYYK..",
		"..KYWYYWYK..",
		"..KYYYYYYK..",
		"..KKKKKKKK..",
		"....KGGK....",
		"....KGGK....",
		"...KGGGGK...",
		"..KGGGGGGK..",
		"..KKKKKKKK..",
	],
}


static func detail_texture(kind: String) -> Texture2D:
	if kind == "bamboo":
		return _art("deco_bamboo")
	var pal := _base_palette()
	pal["L"] = Color(0.35, 0.62, 0.32)
	pal["G"] = Color(0.50, 0.53, 0.58)
	pal["g"] = Color(0.38, 0.40, 0.45)
	pal["Y"] = Color(1.0, 0.85, 0.40)
	return _cached_tex("detail_" + kind, DETAIL_MAPS[kind], pal)


# ---------------- 狂豬 / NPC / 建築 / 物品圖示 ----------------

const KUANGZHU_MAP := [
	"..KK................KK..",
	".KPPK..............KPPK.",
	".KPPPK....KKKK....KPPPK.",
	"..KPPPPKKPPPPPPKKPPPPK..",
	"...KPPPPPPPPPPPPPPPPK...",
	"..KPPKEEPPPPPPKEEPPPK...",
	"..KPPPPPPPPPPPPPPPPPK...",
	"...KPPPPPKKKKKKPPPPK....",
	"...KPPPPKPPPPPPKPPPK....",
	"....KPPPKPPPPPPKPPPK....",
	"..KKPPPPKPPPPPPKPPPPKK..",
	".KPPPPPPKPPPPPPKPPPPPPK.",
	"KPPPPPPPPPPPPPPPPPPPPPPK",
	"KPPKPPPPPPPPPPPPPPPPKPPK",
	".KPPKPPPPPPPPPPPPPPKPPK.",
	"..KKKPPKPPPPPPKPPKKKK...",
	"....KK.KK....KK.KK......",
]


static func kuangzhu_texture() -> Texture2D:
	return _art("kuangzhu")


const NPC_MAPS := {
	"coachman": [
		"....KKKKKKKK....",
		"...KYYYYYYYYK...",
		"..KYYYYYYYYYYK..",
		"....KSSSSSSK....",
		"....KSESSESK....",
		"....KSSSSSSK....",
		"...KKAAAAAAKK...",
		"..KAAABBBBAAAK.",
		"..KABBBBBBBBAK..",
		"..KABKKKKKKBAK..",
		"...KAAAAAAAAK...",
		"...KAAKAAKAAK...",
		"...KAK....KAK...",
		"...KAK....KAK...",
		"..KKKK....KKKK..",
	],
	"blacksmith": [
		".....KKKKKK.....",
		"....KSSSSSSK....",
		"....KSESSESK....",
		"....KSSSSSSK....",
		"...KKSSSSSSKK...",
		"..KAAABBBBBBAAK.",
		".KAAABBBBBBBBAAAK",
		".KABKBBBBBBKBAK.",
		".KABKBBBBBBKBAK.",
		"..KABBBBBBBBAK..",
		"...KAAAAAAAAK...",
		"...KAAKAAKAAK...",
		"...KAK....KAK...",
		"...KAK....KAK...",
		"..KKKK....KKKK..",
	],
	"apothecary": [
		".....KKKKKK.....",
		"....KHHHHHHK....",
		"...KHHSSSSHHK...",
		"...KHSESSESHK...",
		"....KSSSSSSK....",
		"...KKAAAAAAKK...",
		"..KAAABBBBAAAK..",
		"..KABCCCCCCBAK..",
		"..KABBBBBBBBAK..",
		"...KAAAAAAAAK...",
		"...KAAKAAKAAK...",
		"...KAK....KAK...",
		"...KAK....KAK...",
		"..KKKK....KKKK..",
	],
	"master": [
		".....KKKKKK.....",
		"....KWWWWWWK....",
		"....KSSSSSSK....",
		"....KSESSESK....",
		"....KSWWWWWSK...",
		"...KKWWWWWWKK...",
		"..KAAABBBBBBAAK.",
		"..KABBBBBBBBBAK.",
		"..KABKBBBBBKBAK.",
		"...KABBBBBBAK...",
		"...KAAAAAAAAK...",
		"...KAAKAAKAAK...",
		"...KAK....KAK...",
		"...KAK....KAK...",
		"..KKKK....KKKK..",
	],
	"guide": [
		"....KKKKKKKK....",
		"...KHHHHHHHHK...",
		"...KHSSSSSSHK...",
		"...KHSESSESHK...",
		"....KSSSSSSK....",
		"...KKAAAAAAKK...",
		"..KAAABBBBAAAK..",
		"..KABKBBBBKBAK..",
		"..KABBBBBBBBAK..",
		"...KAAAAAAAAK...",
		"...KAAKAAKAAK...",
		"...KAK....KAK...",
		"...KAK....KAK...",
		"..KKKK....KKKK..",
	],
}

const NPC_PALETTES := {
	"coachman": {"Y": Color(0.85, 0.70, 0.35), "A": Color(0.45, 0.38, 0.28), "B": Color(0.30, 0.25, 0.18)},
	"blacksmith": {"A": Color(0.55, 0.35, 0.22), "B": Color(0.25, 0.22, 0.25)},
	"apothecary": {"H": Color(0.20, 0.35, 0.25), "A": Color(0.75, 0.85, 0.70), "B": Color(0.45, 0.60, 0.45), "C": Color(0.85, 0.40, 0.35)},
	"master": {"A": Color(0.30, 0.32, 0.45), "B": Color(0.20, 0.22, 0.32)},
	"guide": {"H": Color(0.30, 0.18, 0.12), "A": Color(0.85, 0.55, 0.60), "B": Color(0.70, 0.38, 0.45)},
}


const NPC_ART := {
	"coachman": "npc_mafu", "blacksmith": "npc_tiejiang",
	"apothecary": "npc_yaoshi", "master": "npc_shifu", "guide": "npc_shimei",
}


static func npc_texture(npc_id: String) -> Texture2D:
	return _art(String(NPC_ART.get(npc_id, "npc_mafu")))


const CARRIAGE_MAP := [
	"......KKKKKKKKKKKK......",
	"....KKRRRRRRRRRRRRKK....",
	"...KRRRRRRRRRRRRRRRRK...",
	"..KRKRRRRRRRRRRRRRKRK...",
	"..KRK.KKKKKKKKKKKK.KRK..",
	"..KRK.KTTTTTTTTTTK.KRK..",
	"..KRK.KTKKTTTTKKTK.KRK..",
	"..KRK.KTTTTTTTTTTK.KRK..",
	"..KRK.KKKKKKKKKKKK.KRK..",
	"...KRRRRRRRRRRRRRRK.....",
	"....KKTTTTTTTTTTKK......",
	".....KTTTTTTTTTTK.......",
	"..KKK.KTTTTTTTTK.KKK....",
	".KGGGK.KTTTTTTK.KGGGK...",
	".KGKKGK.KKKKKK.KGKKGK...",
	".KGGGK........KGGGK.....",
	"..KKK..........KKK......",
]


static func carriage_texture() -> Texture2D:
	return _art("deco_carriage")


static func orb_ring_texture(red: bool) -> Texture2D:
	return _art("orb_ring_red" if red else "orb_ring_blue")


func statue_texture() -> Texture2D:
	return _art("deco_statue")


static func hall_texture() -> Texture2D:
	return _art("deco_hall")


static func pavilion_texture() -> Texture2D:
	return _art("deco_pavilion")


static func burner_texture() -> Texture2D:
	return _art("deco_burner")


static func target_texture() -> Texture2D:
	return _art("deco_target")


static func dummy_texture() -> Texture2D:
	return _art("deco_dummy")


static func rack_texture() -> Texture2D:
	return _art("deco_rack")


static func pine_texture() -> Texture2D:
	return _art("deco_pine")


const HOUSE_MAP := [
	"..........KKKK..........",
	"........KKTTTTKK........",
	"......KKTTTTTTTTKK......",
	"....KKTTTTTTTTTTTTKK....",
	"..KKTTTTTTTTTTTTTTTTKK..",
	"KKTTTTTTTTTTTTTTTTTTTTKK",
	"KTTTTTTTTTTTTTTTTTTTTTTK",
	".KKKKKKKKKKKKKKKKKKKKKK.",
	"..KWWWWWWWWWWWWWWWWWWK..",
	"..KWWKWWWWWWWWWWWWKWWK..",
	"..KWWKWWKKKKKKKKWWKWWK..",
	"..KWWKWWKDDDDDDKWWKWWK..",
	"..KWWKWWKDDDDDDKWWKWWK..",
	"..KWWKWWKDDDDDDKWWKWWK..",
	"..KWWKWWKDDDDDDKWWKWWK..",
	"..KWWWWWWKDDDDKWWWWWWK..",
	"..KWWWWWWKDDDDKWWWWWWK..",
	"..KKKKKKKKKKKKKKKKKKKK..",
]


static func house_texture(roof: Color) -> Texture2D:
	return _art("deco_house")


const STALL_MAP := [
	"..KKKKKKKKKKKKKKKK..",
	".KRRWWRRWWRRWWRRWWK.",
	"KRRWWRRWWRRWWRRWWRRK",
	".KKKKKKKKKKKKKKKKKK.",
	"..KTK..........KTK..",
	"..KTK.KKKKKKKK.KTK..",
	"..KTKKTTTTTTTTKKTK..",
	"..KTKTTTTTTTTTTKTK..",
	"..KTK.KKKKKKKK.KTK..",
	"..KTK..........KTK..",
	"..KKK..........KKK..",
]


static func stall_texture() -> Texture2D:
	return _art("deco_stall")


const ITEM_ICON_MAPS := {
	"potion": [
		".....KKKK.....",
		"....KTTTTK....",
		".....KTTK.....",
		"....KKKKKK....",
		"...KRRRRRRK...",
		"..KRRWRRRRRK..",
		"..KRRRRRRRRK..",
		"..KRRRRRRRRK..",
		"...KRRRRRRK...",
		"....KKKKKK....",
	],
	"book": [
		"...KKKKKKKK...",
		"..KPPPPPPPPK..",
		"..KPKPPPPKPK..",
		"..KPKPPPPKPK..",
		"..KPKPPPPKPK..",
		"..KPKPPPPKPK..",
		"..KPPPPPPPPK..",
		"..KKKKKKKKKK..",
	],
	"gem": [
		"....KKKKKK....",
		"..KKRRRRRRKK..",
		".KRRWRRRRRRRK.",
		".KRRRRRRRRRRK.",
		"..KRRRRRRRRK..",
		"...KRRRRRRK...",
		"....KRRRRK....",
		".....KRRK.....",
		"......KK......",
	],
	"material": [
		"....KKKKKK....",
		"..KKTTTTTTKK..",
		".KTTtTTTTtTTK.",
		".KTTTTTTTTTTK.",
		".KTTtTTTTtTTK.",
		"..KKTTTTTTKK..",
		"....KKKKKK....",
	],
	"scroll": [
		"..KKKKKKKKKK..",
		".KPPPPPPPPPPK.",
		".KPRRPPPPRRPK.",
		".KPPPPPPPPPPK.",
		".KPPPRRRRPPPK.",
		".KPPPPPPPPPPK.",
		".KPPPPPPPPPPK.",
		"..KKKKKKKKKK..",
	],
	"weapon": [
		"..........KK..",
		".........KWWK.",
		"........KWWK..",
		".......KWWK...",
		"......KWWK....",
		".....KWWK.....",
		"....KWWK......",
		"...KWWK.......",
		"..KGGK........",
		".KBBBK........",
	],
	"hat": [
		"....KKKKKK....",
		"..KKAAAAAAKK..",
		".KAAABBBBAAAK.",
		".KAAAAAAAAAAK.",
		"KAAAAAAAAAAAAK",
		"KKKKKKKKKKKKKK",
	],
	"clothes": [
		"..KKK....KKK..",
		".KAAAKKKKAAAK.",
		"KAAABBBBBBAAAK",
		"KABBBBBBBBBBAK",
		".KABBBBBBBBAK.",
		".KAAAAAAAAAAK.",
		"..KAAKAAKAAK..",
		"..KKK.KK.KKK..",
	],
	"shoes": [
		"...KKK..KKK...",
		"...KAK..KAK...",
		"...KAK..KAK...",
		"..KAAK..KAAK..",
		".KAAAK.KAAAK..",
		"KAAAAKKAAAAAK.",
		"KKKKKKKKKKKKK.",
	],
	"necklace": [
		"..KK......KK..",
		".KGGK....KGGK.",
		".KGGK....KGGK.",
		"..KGGK..KGGK..",
		"...KGGKKGGK...",
		"....KGGGGK....",
		".....KRRK.....",
		"....KRRRRK....",
		".....KRRK.....",
		"......KK......",
	],
	"bracelet": [
		"....KKKKKK....",
		"..KKGGGGGGKK..",
		".KGGK....KGGK.",
		".KGK......KGK.",
		".KGK......KGK.",
		".KGGK....KGGK.",
		"..KKGGGGGGKK..",
		"....KKKKKK....",
	],
	"ring": [
		".....KKKK.....",
		"....KRRRRK....",
		"....KRRRRK....",
		".....KKKK.....",
		"...KKGGGGKK...",
		"..KGGK..KGGK..",
		"..KGK....KGK..",
		"..KGGK..KGGK..",
		"...KKGGGGKK...",
	],
}


static var _proc_cache := {}


static func _cached_tex(key: String, rows: Array, pal: Dictionary) -> Texture2D:
	if _proc_cache.has(key):
		return _proc_cache[key]
	var t := tex(rows, pal)
	_proc_cache[key] = t
	return t


static func lock_icon() -> Texture2D:
	var pal := _base_palette()
	pal["G"] = Color(0.95, 0.78, 0.30)
	pal["g"] = Color(0.70, 0.55, 0.18)
	return _cached_tex("lock", [
		"....KKKKKK....",
		"...KGGGGGGK...",
		"..KGKKKKKKGK..",
		"..KGK....KGK..",
		"..KGK....KGK..",
		".KGGGGGGGGGGK.",
		".KGggggggggGK.",
		".KGgggKKgggGK.",
		".KGgggKKgggGK.",
		".KGggggggggGK.",
		".KGGGGGGGGGGK.",
		"..KKKKKKKKKK..",
	], pal)


static func item_icon(kind: String) -> Texture2D:
	if kind in ["potion", "potion_s", "potion_l"]:
		return _art("icon_potion")
	if kind == "scroll_home":
		kind = "scroll"
	if kind == "gem":
		return _art("icon_bloodamber")
	var pal := _base_palette()
	pal["T"] = Color(0.55, 0.40, 0.25)
	pal["t"] = Color(0.70, 0.54, 0.36)
	pal["A"] = Color(0.45, 0.52, 0.65)
	pal["B"] = Color(0.28, 0.33, 0.45)
	return _cached_tex("item_" + kind, ITEM_ICON_MAPS.get(kind, ITEM_ICON_MAPS["material"]), pal)


static var _dot_cache: Texture2D

## 柔邊圓點貼圖（粒子/光暈用）
static func soft_dot() -> Texture2D:
	if _dot_cache:
		return _dot_cache
	var img := Image.create(32, 32, false, Image.FORMAT_RGBA8)
	for y in 32:
		for x in 32:
			var d := Vector2(x - 16, y - 16).length() / 16.0
			var a := clampf(1.0 - d, 0.0, 1.0)
			img.set_pixel(x, y, Color(1, 1, 1, a * a))
	_dot_cache = ImageTexture.create_from_image(img)
	return _dot_cache
