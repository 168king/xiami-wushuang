class_name GameData
extends RefCounted
## 無雙江湖（Godot 版）靜態資料：職業、招式、敵人、波次、五行邏輯。

# 五行：0金 1木 2水 3火 4土
const ELEMENT_NAMES := ["金", "木", "水", "火", "土"]
const ELEMENT_COLORS := [
	Color(0.95, 0.85, 0.45), # 金
	Color(0.45, 0.85, 0.45), # 木
	Color(0.40, 0.65, 1.00), # 水
	Color(1.00, 0.45, 0.30), # 火
	Color(0.85, 0.65, 0.40), # 土
]
# 相生：水→木→火→土→金→水（GENERATES[a] = b 表示 a 生 b）
const GENERATES := {2: 1, 1: 3, 3: 4, 4: 0, 0: 2}
# 相剋：水>火>金>木>土>水（BEATS[a] = b 表示 a 剋 b）
const BEATS := {2: 3, 3: 0, 0: 1, 1: 4, 4: 2}

# 招式重量：0輕 1中 2重
const WEIGHT_NAMES := ["輕", "中", "重"]

const RACE_NAMES := ["獸", "精", "蟲", "靈", "怪"]

# 招式 type: melee（弧形近戰）/ dash（突進斬）/ spin（旋轉範圍）/ proj（投射物）/
# multi（多重投射）/ pierce（貫穿投射）/ snipe（狙擊）/ aoe（定點範圍）/
# spikes（地刺線）/ wall（火牆持續區）/ slow_aoe（範圍緩速）
# 每招：id, name, element, weight, power, cd, type, race（克制種族）, desc
const MOVES := {
	"jianzong": [
		{"id": "jz1", "name": "松風", "element": 1, "weight": 0, "power": 1.10, "cd": 2.5, "type": "melee", "race": 1, "desc": "快劍橫斬，克精"},
		{"id": "jz2", "name": "楓舞", "element": 3, "weight": 1, "power": 1.35, "cd": 4.0, "type": "melee", "race": 0, "desc": "大範圍橫斬，克獸"},
		{"id": "jz3", "name": "竹影", "element": 1, "weight": 1, "power": 1.25, "cd": 3.5, "type": "dash", "race": 2, "desc": "突進直劈，克蟲"},
		{"id": "jz4", "name": "柳擺", "element": 2, "weight": 0, "power": 1.00, "cd": 3.0, "type": "melee", "race": 3, "desc": "挑擊擊退，克靈"},
		{"id": "jz5", "name": "桑影飄蹤", "element": 3, "weight": 2, "power": 1.80, "cd": 6.0, "type": "spin", "race": 4, "desc": "桑葉飄舞火焰星芒多段連擊，克怪"},
	],
	"jimen": [
		{"id": "jm1", "name": "小雪", "element": 0, "weight": 0, "power": 1.15, "cd": 3.0, "type": "melee", "race": 1, "desc": "戟尖快刺，克精"},
		{"id": "jm2", "name": "大雪", "element": 2, "weight": 1, "power": 1.50, "cd": 5.0, "type": "melee", "race": 4, "desc": "橫掃緩速，克怪"},
		{"id": "jm3", "name": "地刺", "element": 1, "weight": 1, "power": 1.40, "cd": 5.0, "type": "spikes", "race": 2, "desc": "前方地刺排，克蟲"},
		{"id": "jm4", "name": "冰霧", "element": 2, "weight": 0, "power": 0.90, "cd": 4.0, "type": "slow_aoe", "race": 3, "desc": "冰霧緩速，克靈"},
		{"id": "jm5", "name": "裂土", "element": 4, "weight": 2, "power": 2.00, "cd": 7.0, "type": "aoe", "race": 0, "desc": "裂地重擊，克獸"},
	],
	"guiliu": [
		{"id": "gl1", "name": "鶴啄", "element": 0, "weight": 0, "power": 1.10, "cd": 2.2, "type": "proj", "race": 2, "desc": "飛鏢速射，克蟲"},
		{"id": "gl2", "name": "飛雁", "element": 2, "weight": 1, "power": 1.30, "cd": 3.5, "type": "multi", "race": 0, "desc": "三鏢齊發，克獸"},
		{"id": "gl3", "name": "赤雕", "element": 3, "weight": 1, "power": 1.45, "cd": 4.5, "type": "pierce", "race": 4, "desc": "貫穿火鏢，克怪"},
		{"id": "gl4", "name": "狙月", "element": 0, "weight": 2, "power": 2.20, "cd": 6.0, "type": "snipe", "race": 3, "desc": "遠距狙殺，克靈"},
		{"id": "gl5", "name": "影襲", "element": 1, "weight": 0, "power": 1.20, "cd": 5.0, "type": "dash", "race": 1, "desc": "閃至背後斬擊，克精"},
	],
	"huandao": [
		{"id": "hd1", "name": "火球咒", "element": 3, "weight": 0, "power": 1.20, "cd": 2.8, "type": "proj", "race": 0, "desc": "火球爆裂，克獸"},
		{"id": "hd2", "name": "冰刺咒", "element": 2, "weight": 1, "power": 1.35, "cd": 4.0, "type": "spikes", "race": 2, "desc": "冰刺突起，克蟲"},
		{"id": "hd3", "name": "雷鳴咒", "element": 0, "weight": 1, "power": 1.50, "cd": 4.5, "type": "aoe", "race": 3, "desc": "落雷範圍，克靈"},
		{"id": "hd4", "name": "火牆咒", "element": 3, "weight": 2, "power": 1.70, "cd": 7.0, "type": "wall", "race": 1, "desc": "火牆持續灼燒，克精"},
		{"id": "hd5", "name": "地裂咒", "element": 4, "weight": 2, "power": 1.90, "cd": 6.5, "type": "aoe", "race": 4, "desc": "大地震裂，克怪"},
	],
}

const ULTS := {
	"jianzong": {"name": "萬仞劍雨", "desc": "劍雨傾瀉周身，八段連擊"},
	"jimen": {"name": "冰封千里", "desc": "全場冰封重擊並大幅緩速"},
	"guiliu": {"name": "影殺絕命", "desc": "影分身五連必殺斬"},
	"huandao": {"name": "鳳凰冰雷訣", "desc": "鳳凰俯衝，冰雷六段爆發"},
}

const CLASSES := {
	"jianzong": {
		"name": "劍宗", "title": "快劍連擊", "hp": 340, "atk": 30, "speed": 278.0,
		"crit": 0.12, "ranged": false, "color": Color(0.30, 0.55, 1.00),
		"accent": Color(0.85, 0.25, 0.25), "desc": "快劍連段、突進斬，先天閃避高",
		"weapon": "sword",
	},
	"jimen": {
		"name": "戟門", "title": "重擊續戰", "hp": 435, "atk": 34, "speed": 238.0,
		"crit": 0.08, "ranged": false, "color": Color(0.55, 0.75, 0.95),
		"accent": Color(0.90, 0.92, 1.00), "desc": "大範圍橫掃、霸體重擊，血厚續戰",
		"weapon": "halberd",
	},
	"guiliu": {
		"name": "詭流", "title": "遠距狙殺", "hp": 292, "atk": 28, "speed": 288.0,
		"crit": 0.22, "ranged": true, "color": Color(0.35, 0.80, 0.55),
		"accent": Color(0.95, 0.80, 0.30), "desc": "飛鏢遠射、必殺爆發，保持距離",
		"weapon": "dart",
	},
	"huandao": {
		"name": "幻道", "title": "咒術重砲", "hp": 305, "atk": 36, "speed": 248.0,
		"crit": 0.10, "ranged": true, "color": Color(0.65, 0.45, 0.95),
		"accent": Color(0.45, 0.90, 0.85), "desc": "範圍咒術、火牆雷擊，火力最強",
		"weapon": "talisman",
	},
}

const CLASS_ORDER := ["jianzong", "jimen", "guiliu", "huandao"]

# 敵人：name, element, race, hp, atk, speed, xp, gold, ranged, scale, color
const ENEMIES := {
	"huohu": {"name": "狐火妖", "element": 3, "race": 0, "hp": 95, "atk": 9, "speed": 118.0, "xp": 20, "gold": 14, "ranged": false, "scale": 1.0, "color": Color(0.92, 0.45, 0.25)},
	"mujing": {"name": "木精妖", "element": 1, "race": 1, "hp": 115, "atk": 10, "speed": 104.0, "xp": 23, "gold": 16, "ranged": false, "scale": 1.05, "color": Color(0.40, 0.72, 0.38)},
	"jinshi": {"name": "石獅精", "element": 0, "race": 4, "hp": 175, "atk": 12, "speed": 82.0, "xp": 28, "gold": 22, "ranged": false, "scale": 1.2, "color": Color(0.80, 0.72, 0.45)},
	"shuishe": {"name": "蛇妖", "element": 2, "race": 3, "hp": 105, "atk": 11, "speed": 110.0, "xp": 25, "gold": 18, "ranged": true, "scale": 1.0, "color": Color(0.35, 0.60, 0.95)},
	"tukuilei": {"name": "傘妖", "element": 4, "race": 4, "hp": 190, "atk": 14, "speed": 88.0, "xp": 30, "gold": 24, "ranged": false, "scale": 1.25, "color": Color(0.72, 0.55, 0.38)},
	"shanjingwang": {"name": "殭屍王", "element": 4, "race": 1, "hp": 780, "atk": 22, "speed": 100.0, "xp": 120, "gold": 150, "ranged": false, "scale": 1.7, "color": Color(0.55, 0.62, 0.35), "elite": true},
	"mantis": {"name": "螳螂妖王", "element": 1, "race": 2, "hp": 2100, "atk": 30, "speed": 96.0, "xp": 300, "gold": 400, "ranged": false, "scale": 3.1, "color": Color(0.45, 0.75, 0.40), "boss": true},
	"kuangzhu": {"name": "豬妖", "element": 4, "race": 0, "hp": 420, "atk": 16, "speed": 128.0, "xp": 70, "gold": 80, "ranged": false, "scale": 1.5, "color": Color(0.62, 0.45, 0.38), "elite": true},
	"shirendie": {"name": "食人蝶妖", "element": 1, "race": 2, "hp": 130, "atk": 13, "speed": 122.0, "xp": 30, "gold": 20, "ranged": false, "scale": 1.05, "color": Color(0.45, 0.75, 0.35)},
	"yaohou": {"name": "妖猴", "element": 4, "race": 0, "hp": 165, "atk": 15, "speed": 112.0, "xp": 34, "gold": 22, "ranged": false, "scale": 1.1, "color": Color(0.60, 0.45, 0.30)},
	"yaohua": {"name": "妖花精", "element": 1, "race": 1, "hp": 150, "atk": 16, "speed": 96.0, "xp": 36, "gold": 24, "ranged": true, "scale": 1.1, "color": Color(0.55, 0.85, 0.45)},
	"heisha": {"name": "黑煞狼", "element": 0, "race": 0, "hp": 185, "atk": 17, "speed": 134.0, "xp": 40, "gold": 26, "ranged": false, "scale": 1.15, "color": Color(0.85, 0.30, 0.30)},
	"hujing": {"name": "虎精小王", "element": 3, "race": 0, "hp": 650, "atk": 24, "speed": 108.0, "xp": 160, "gold": 180, "ranged": false, "scale": 1.6, "color": Color(0.95, 0.55, 0.25), "elite": true},
}

# 波次：每波的敵人 id 列表；最後一波後出 Boss

# 血珀：怪物掉落、以怪物命名，鑲嵌進裝備孔（攻略網：武器/帽子/衣服/鞋子/首飾血珀）
# 效果鍵：hen 狠 / wen 穩 / zhi 智 / kuai 快 / zhun 準 / hp 命 / lifesteal 吸血% / critdmg 必殺傷% / race_dmg 對種族追加%
const XUEPO := [
	{"id": "xp_huohu", "name": "狐火妖血珀", "desc": "狠+2", "stats": {"hen": 2}, "from": "huohu"},
	{"id": "xp_mujing", "name": "木精妖血珀", "desc": "準+2", "stats": {"zhun": 2}, "from": "mujing"},
	{"id": "xp_jinshi", "name": "石獅血珀", "desc": "穩+3", "stats": {"wen": 3}, "from": "jinshi"},
	{"id": "xp_shuishe", "name": "蛇妖血珀", "desc": "快+2", "stats": {"kuai": 2}, "from": "shuishe"},
	{"id": "xp_tukuilei", "name": "傘妖血珀", "desc": "命+40", "stats": {"hp": 40}, "from": "tukuilei"},
	{"id": "xp_shanjing", "name": "殭屍血珀", "desc": "吸血4%", "stats": {"lifesteal": 4}, "from": "shanjingwang"},
	{"id": "xp_mantis", "name": "螳螂妖王血珀", "desc": "必殺傷+20%", "stats": {"critdmg": 20}, "from": "mantis"},
	{"id": "xp_kuangzhu", "name": "豬妖血珀", "desc": "狠+3", "stats": {"hen": 3}, "from": "kuangzhu"},
	{"id": "xp_shirendie", "name": "蝶妖血珀", "desc": "快+2", "stats": {"kuai": 2}, "from": "shirendie"},
	{"id": "xp_yaohou", "name": "猴妖血珀", "desc": "狠+3", "stats": {"hen": 3}, "from": "yaohou"},
	{"id": "xp_yaohua", "name": "花精血珀", "desc": "智+3", "stats": {"zhi": 3}, "from": "yaohua"},
	{"id": "xp_heisha", "name": "黑煞血珀", "desc": "準+3", "stats": {"zhun": 3}, "from": "heisha"},
	{"id": "xp_hujing", "name": "虎精血珀", "desc": "必殺傷+12%", "stats": {"critdmg": 12}, "from": "hujing"},
]

# 鍛造（攻略網：裝備可鍛造 3 次）
const FORGE_RATES := [1.00, 0.85, 0.70, 0.55, 0.45, 0.35, 0.25] # +1~+7
const FORGE_COSTS := [150, 320, 560, 900, 1400, 2100, 3200]
const FORGE_MULTS := [0.0, 0.15, 0.30, 0.45, 0.65, 0.90, 1.20, 1.60] # 依 forge 等級的屬性總倍率加成
const FORGE_BONUS := 0.15 # 保留相容（舊線性值，已改用 FORGE_MULTS）

# 鬼氣詞條池：ranges 依 Tier 2/3/4
const EQUIP_AFFIXES := {
	"cd_pct": {"name": "招式冷卻縮減", "ranges": [[3, 5], [5, 8], [8, 12]]},
	"boss_dmg_pct": {"name": "對妖王增傷", "ranges": [[5, 8], [8, 12], [12, 18]]},
	"soul_pct": {"name": "吸魂量提升", "ranges": [[10, 15], [15, 22], [22, 35]]},
	"critdmg": {"name": "必殺傷害", "ranges": [[6, 10], [10, 16], [16, 25]]},
	"lifesteal": {"name": "攻擊吸血", "ranges": [[1, 2], [2, 3], [3, 5]]},
	"dmg_red_pct": {"name": "受到傷害減免", "ranges": [[3, 5], [5, 8], [8, 12]]},
}

# 降靈：rarity 0凡 1靈 2妖 3魔；stats 為 1 星常駐（每升 1 星 +25%）
const SUMMON_RARITY_NAMES := ["凡", "靈", "妖", "魔"]
const SUMMON_RARITY_COLORS := [Color(0.55, 1.0, 0.55), Color(0.45, 0.75, 1.0), Color(0.80, 0.55, 1.0), Color(1.0, 0.82, 0.35)]
const SUMMON_SHARD_NEED := [20, 30, 40, 60] # 依稀有度合成所需碎片
const SUMMON_DUP_SHARDS := [5, 8, 12, 20] # 重複降靈轉碎片
const SUMMON_STAR_COST := [10, 20, 30, 40] # 升至 2/3/4/5 星碎片
const SUMMON_GHOSTS := {
	"sg_huohu": {"name": "赤焰狐靈", "rarity": 0, "species": "huohu", "stats": {"hen": 4, "speed": 8}, "skill": "foxfire", "skill_name": "狐火連彈", "skill_cd": 10.0, "skill_desc": "連射 3 顆火球（各 1.2x）"},
	"sg_mujing": {"name": "青木樹靈", "rarity": 0, "species": "mujing", "stats": {"zhun": 4, "hp": 60}, "skill": "vine", "skill_name": "藤蔓纏繞", "skill_cd": 12.0, "skill_desc": "周身 160px 1.5x＋緩速 45% 3 秒"},
	"sg_kuangzhu": {"name": "狂獠豬妖", "rarity": 1, "species": "kuangzhu", "stats": {"hen": 7, "hp": 100}, "skill": "charge", "skill_name": "野豬衝撞", "skill_cd": 11.0, "skill_desc": "直線衝鋒 2.4x 土傷＋擊退"},
	"sg_shuishe": {"name": "玄水蛇姬", "rarity": 1, "species": "shuishe", "stats": {"kuai": 6, "zhi": 6}, "skill": "icearrows", "skill_name": "寒毒水箭", "skill_cd": 9.0, "skill_desc": "扇形 5 發冰箭（各 0.9x）＋降敵攻 15% 4 秒"},
	"sg_jinshi": {"name": "鎮獄石獅", "rarity": 1, "species": "jinshi", "stats": {"wen": 10, "hp": 120}, "skill": "roar", "skill_name": "獅吼震懾", "skill_cd": 14.0, "skill_desc": "護盾 18% 生命 5 秒＋周身 2.0x"},
	"sg_tukuilei": {"name": "幽冥傘鬼", "rarity": 2, "species": "tukuilei", "stats": {"zhi": 12, "critdmg": 12}, "skill": "umbrella", "skill_name": "百鬼夜傘", "skill_cd": 12.0, "skill_desc": "旋轉傘陣 4 秒，每 0.5 秒 150px 0.85x"},
	"sg_shanjing": {"name": "千年殭屍王", "rarity": 2, "species": "shanjingwang", "stats": {"wen": 12, "lifesteal": 4}, "skill": "stamp", "skill_name": "屍王煞印", "skill_cd": 13.0, "skill_desc": "大範圍 3.2x 土傷＋傷害 30% 轉回血"},
	"sg_mantis": {"name": "血刃螳螂王", "rarity": 3, "species": "mantis", "stats": {"hen": 16, "crit": 6, "critdmg": 20}, "skill": "twinblade", "skill_name": "妖王絕斬", "skill_cd": 14.0, "skill_desc": "雙重鐮斬 2×2.8x 木傷，必暴擊"},
}

# 無限魔窟普通層波次（依 (F-1)%5 取用，取前 5+min(F/3,5) 隻）
const TOWER_WAVES := [
	["huohu", "huohu", "mujing", "huohu", "mujing", "kuangzhu", "huohu", "mujing", "huohu", "kuangzhu"],
	["mujing", "shuishe", "mujing", "shuishe", "huohu", "shuishe", "mujing", "huohu", "shuishe", "mujing"],
	["jinshi", "tukuilei", "jinshi", "huohu", "tukuilei", "jinshi", "shuishe", "tukuilei", "jinshi", "kuangzhu"],
	["tukuilei", "shuishe", "tukuilei", "jinshi", "shuishe", "tukuilei", "jinshi", "shuishe", "tukuilei", "jinshi"],
	["huohu", "jinshi", "shuishe", "tukuilei", "kuangzhu", "mujing", "jinshi", "shuishe", "tukuilei", "huohu"],
]

const PROF_TIERS := [0, 8, 20, 40] # 熟練階門檻（使用次數）

# 五屬性（攻略網用字）：狠=攻擊 穩=防禦/命 智=招式 快=速度 準=必殺
const ATTR_NAMES := {"hen": "狠", "wen": "穩", "zhi": "智", "kuai": "快", "zhun": "準", "hp": "命", "lifesteal": "吸血", "critdmg": "必殺傷"}

# 裝備欄 7 格（攻略網）：武器/帽子/衣服/鞋子/項鍊/手鐲/戒指；孔數：武器3 帽2 衣2 鞋1 首飾1
const EQUIP_SLOTS := ["weapon", "hat", "clothes", "shoes", "necklace", "bracelet", "ring"]
const EQUIP_SLOT_NAMES := {"weapon": "武器", "hat": "帽子", "clothes": "衣服", "shoes": "鞋子", "necklace": "項鍊", "bracelet": "手鐲", "ring": "戒指"}
const EQUIP_HOLES := {"weapon": 3, "hat": 2, "clothes": 2, "shoes": 1, "necklace": 1, "bracelet": 1, "ring": 1}
const EQUIP_SLOT_ICONS := {"weapon": "weapon", "hat": "hat", "clothes": "clothes", "shoes": "shoes", "necklace": "necklace", "bracelet": "bracelet", "ring": "ring"}

# 裝備套裝分階（依等級）：tier -> 名稱前綴與基礎屬性倍率
const EQUIP_TIERS := [
	{"tier": 1, "prefix": "粗布", "req_level": 1, "mult": 1.0, "rarity_color": Color(0.85, 0.85, 0.85)},
	{"tier": 2, "prefix": "青銅", "req_level": 4, "mult": 1.7, "rarity_color": Color(0.45, 0.85, 0.45)},
	{"tier": 3, "prefix": "玄鐵", "req_level": 7, "mult": 2.6, "rarity_color": Color(0.40, 0.65, 1.00)},
	{"tier": 4, "prefix": "游龍", "req_level": 10, "mult": 3.8, "rarity_color": Color(0.75, 0.50, 1.00)},
]

const EQUIP_BASE := {
	"weapon": {"hen": 6},
	"hat": {"wen": 2, "zhi": 2},
	"clothes": {"wen": 4, "hp": 20},
	"shoes": {"wen": 2, "kuai": 2},
	"necklace": {"kuai": 1, "zhun": 1},
	"bracelet": {"zhun": 1, "hen": 1},
	"ring": {"zhi": 1, "hen": 1},
}

# 套裝加成：同 tier 件數 -> 屬性
const SET_BONUS := {
	3: {"zhun": 2, "hp": 40},
	5: {"zhun": 3, "hp": 80, "lifesteal": 3},
	7: {"hen": 6, "zhun": 4, "hp": 150, "lifesteal": 5},
}

# 物品：type potion/scroll/material/book/xuepo/equip；stack 可堆疊
const ITEMS := {
	"potion_s": {"name": "小回血丹", "type": "potion", "heal": 0.30, "price": 30, "sell": 12, "desc": "回復 30% 生命"},
	"potion_l": {"name": "大回血丹", "type": "potion", "heal": 0.65, "price": 80, "sell": 32, "desc": "回復 65% 生命"},
	"scroll_home": {"name": "回城符", "type": "scroll", "price": 50, "sell": 20, "desc": "立刻回到帝釋天城"},
	"mat_hupi": {"name": "狐皮", "type": "material", "sell": 15, "desc": "狐火妖的皮毛，可賣錢或合成"},
	"mat_jinghe": {"name": "木精核", "type": "material", "sell": 22, "desc": "木精妖的核心，可賣錢或合成"},
	"mat_tiekuang": {"name": "鐵礦", "type": "material", "sell": 28, "desc": "鍛造材料"},
	"mat_shedan": {"name": "蛇膽", "type": "material", "sell": 35, "desc": "蛇妖的膽，可賣錢"},
	"mat_tuhe": {"name": "傘骨", "type": "material", "sell": 40, "desc": "傘妖的傘骨，可賣錢或合成"},
	"mat_zhuya": {"name": "豬牙", "type": "material", "sell": 18, "desc": "豬妖的獠牙，可賣錢"},
	"unseal_talisman": {"name": "解封符", "type": "talisman", "price": 60, "sell": 24, "desc": "鑑定 1 件封印裝備"},
	"spirit_feed": {"name": "靈物乾糧", "type": "feed", "price": 45, "sell": 18, "desc": "靈物經驗 +50"},
	"protect_talisman": {"name": "鎮魂保護符", "type": "talisman", "price": 0, "gem_price": 8, "sell": 0, "desc": "鍛造 +4~+7 失敗不降級"},
}

const ENEMY_MATERIALS := {
	"huohu": "mat_hupi", "mujing": "mat_jinghe", "jinshi": "mat_tiekuang",
	"shuishe": "mat_shedan", "tukuilei": "mat_tuhe", "kuangzhu": "mat_zhuya",
}

# 地圖（攻略網地名）：主城 + 野外；spawns: [enemy_id, count, respawn_sec]
const MAPS := {
	"city": {
		"name": "帝釋天城", "kind": "city", "size": Vector2(1400, 1400),
		"ground": "stone", "desc": "江湖主城，馬伕在此接送各地",
	},
	"gudao": {
		"name": "谷道", "kind": "field", "size": Vector2(1800, 1800),
		"ground": "grass", "req_level": 1, "desc": "新手練功地，豬妖盤踞掉招式書",
		"spawns": [["huohu", 5, 6.0], ["mujing", 4, 7.0], ["kuangzhu", 1, 25.0]],
	},
	"taohua": {
		"name": "世外桃源", "kind": "field", "size": Vector2(1800, 1800),
		"ground": "grass", "req_level": 3, "desc": "桃花谷妖魔盤踞，虎精小王坐鎮深處",
		"spawns": [["shirendie", 4, 6.0], ["yaohou", 4, 7.0], ["yaohua", 3, 7.0], ["heisha", 3, 8.0], ["hujing", 1, 45.0], ["shuishe", 2, 8.0]],
	},
	"yaozhi": {
		"name": "蛇魔谷", "kind": "field", "size": Vector2(2000, 2000),
		"ground": "forest", "req_level": 5, "desc": "樹精血珀出處，殭屍王坐鎮",
		"spawns": [["jinshi", 5, 7.0], ["tukuilei", 4, 8.0], ["shanjingwang", 1, 40.0]],
	},
	"luanzang": {
		"name": "王陵魔窟", "kind": "field", "size": Vector2(2000, 2000),
		"ground": "dark", "req_level": 7, "desc": "骷髏血珀之地，螳螂妖王巢穴",
		"spawns": [["tukuilei", 5, 7.0], ["shuishe", 4, 7.0], ["jinshi", 4, 8.0], ["mantis", 1, 60.0]],
	},
	"tower": {
		"name": "無限魔窟", "kind": "tower", "size": Vector2(1000, 1000),
		"ground": "dark", "req_level": 3, "desc": "無盡爬塔試煉，每 5 層菁英、每 10 層妖王",
		"spawns": [],
	},
}

const MAP_ORDER := ["gudao", "taohua", "yaozhi", "luanzang"]

# NPC（主城）：id, name, role, desc
const NPCS := [
	{"id": "coachman", "name": "馬伕老陳", "role": "coachman", "desc": "各地接送，包你平安抵達"},
	{"id": "blacksmith", "name": "鐵匠刀劍笑", "role": "blacksmith", "desc": "鍛造、鑲嵌、合成，樣樣精通"},
	{"id": "apothecary", "name": "藥師小青", "role": "shop", "desc": "丹藥齊全，也收購雜物"},
	{"id": "master", "name": "招式師傅", "role": "master", "desc": "出售基礎招式書與回城符"},
	{"id": "guide", "name": "小師妹", "role": "guide", "desc": "新手引導，江湖百事通"},
]


static func move_by_id(class_id: String, move_id: String) -> Dictionary:
	for m in MOVES.get(class_id, []):
		if m["id"] == move_id:
			return m
	return {}


static func prof_tier(uses: int) -> int:
	var tier := 1
	for i in range(PROF_TIERS.size()):
		if uses >= PROF_TIERS[i]:
			tier = i + 1
	return mini(tier, 4)


## 相鄰兩招的箭頭加成：回傳 {bonus: float, kind: String} kind=none/blue/yellow/cyan
static func arrow_between(prev: Dictionary, curr: Dictionary) -> Dictionary:
	if prev.is_empty() or curr.is_empty():
		return {"bonus": 0.0, "kind": "none"}
	var bonus := 0.0
	var gen := int(GENERATES.get(int(prev["element"]), -1)) == int(curr["element"])
	var light_heavy := int(prev["weight"]) < int(curr["weight"])
	if gen:
		bonus += 0.20
	if light_heavy:
		bonus += 0.15
	var kind := "none"
	if gen and light_heavy:
		kind = "cyan"
	elif gen:
		kind = "blue"
	elif light_heavy:
		kind = "yellow"
	return {"bonus": bonus, "kind": kind}


static func element_counter(move_element: int, enemy_element: int) -> float:
	return 1.30 if int(BEATS.get(move_element, -1)) == enemy_element else 1.0


static func xp_need(level: int) -> int:
	return int(300.0 * pow(float(level), 1.55))


static func offline_rewards(seconds: float) -> Dictionary:
	var hours := minf(seconds / 3600.0, 8.0)
	return {"xp": int(120.0 * hours), "gold": int(200.0 * hours), "hours": hours}


## 產生一件裝備（掉落/合成用）：slot, tier, 隨機浮動屬性
static func make_equipment(slot: String, tier: int, rng: RandomNumberGenerator) -> Dictionary:
	var tier_data: Dictionary = EQUIP_TIERS[clampi(tier - 1, 0, EQUIP_TIERS.size() - 1)]
	var base: Dictionary = EQUIP_BASE[slot]
	var stats := {}
	for k in base:
		var v := float(base[k]) * float(tier_data["mult"]) * rng.randf_range(0.9, 1.15)
		stats[k] = maxi(1, int(round(v)))
	# 高階裝備隨機多一條屬性
	if tier >= 3 and rng.randf() < 0.6:
		var extra_keys := ["hen", "zhun", "kuai", "zhi"]
		var ek: String = extra_keys[rng.randi_range(0, extra_keys.size() - 1)]
		stats[ek] = int(stats.get(ek, 0)) + rng.randi_range(1, 2)
	return {
		"slot": slot, "tier": tier,
		"name": String(tier_data["prefix"]) + EQUIP_SLOT_NAMES[slot],
		"req_level": int(tier_data["req_level"]),
		"stats": stats, "forge": 0, "holes": int(EQUIP_HOLES[slot]),
		"sockets": [], "sell": 20 * tier * tier,
		"sealed": false, "affixes": [],
	}


# 妖怪牌圖鑑：per_star 為累計加成（該星級總值），need 為升至該星需消耗牌數
const CODEX_ENTRIES := {
	"huohu": {"map": "gudao", "stat": "hen", "per_star": [1, 2, 3, 5, 8], "need": [1, 2, 4, 6, 10]},
	"mujing": {"map": "gudao", "stat": "zhun", "per_star": [1, 2, 3, 5, 8], "need": [1, 2, 4, 6, 10]},
	"kuangzhu": {"map": "gudao", "stat": "hp", "per_star": [25, 50, 85, 130, 200], "need": [1, 2, 3, 5, 8]},
	"shuishe": {"map": "taohua", "stat": "kuai", "per_star": [1, 2, 3, 5, 8], "need": [1, 2, 4, 6, 10]},
	"jinshi": {"map": "yaozhi", "stat": "wen", "per_star": [2, 4, 6, 9, 14], "need": [1, 2, 4, 6, 10]},
	"tukuilei": {"map": "yaozhi", "stat": "zhi", "per_star": [1, 2, 4, 6, 10], "need": [1, 2, 4, 6, 10]},
	"shanjingwang": {"map": "yaozhi", "stat": "lifesteal", "per_star": [1, 2, 3, 4, 6], "need": [1, 2, 3, 5, 8]},
	"mantis": {"map": "luanzang", "stat": "critdmg", "per_star": [5, 10, 16, 24, 35], "need": [1, 2, 3, 4, 6]},
	"shirendie": {"map": "taohua", "stat": "kuai", "per_star": [1, 2, 3, 5, 8], "need": [1, 2, 4, 6, 10]},
	"yaohou": {"map": "taohua", "stat": "hen", "per_star": [1, 2, 3, 5, 8], "need": [1, 2, 4, 6, 10]},
	"yaohua": {"map": "taohua", "stat": "zhi", "per_star": [1, 2, 4, 6, 10], "need": [1, 2, 4, 6, 10]},
	"heisha": {"map": "taohua", "stat": "zhun", "per_star": [1, 2, 3, 5, 8], "need": [1, 2, 4, 6, 10]},
	"hujing": {"map": "taohua", "stat": "hen", "per_star": [2, 4, 7, 11, 16], "need": [1, 2, 3, 5, 8]},
}
const CODEX_MILESTONES := [15, 50, 120, 250, 500]
const CODEX_ELITE_MILESTONES := [3, 8, 20, 40, 80]
const CODEX_BONDS := [
	{"id": "bond_gudao", "name": "谷道除妖錄", "ids": ["huohu", "mujing", "kuangzhu"], "req_star": 1, "bonus": {"gold_pct": 12, "kuai": 3}},
	{"id": "bond_taohua", "name": "桃源伏靈記", "ids": ["shirendie", "yaohua", "hujing"], "req_star": 2, "bonus": {"xp_pct": 15, "zhun": 4}},
	{"id": "bond_yaozhi", "name": "蛇魔鎮魂誌", "ids": ["jinshi", "tukuilei", "shanjingwang"], "req_star": 2, "bonus": {"wen": 8, "hp": 120}},
	{"id": "bond_luanzang", "name": "王陵破魔譜", "ids": ["tukuilei", "shuishe", "jinshi", "mantis"], "req_star": 3, "bonus": {"boss_dmg_pct": 15, "hen": 10}},
]
# 六魂：0金 1木 2水 3火 4土 5妖
const SOULS := [
	{"name": "金魂・鋒", "desc": "攻擊 +2/級"},
	{"name": "木魂・生", "desc": "最大生命 +18/級"},
	{"name": "水魂・流", "desc": "招式冷卻縮減 +1%/級"},
	{"name": "火魂・烈", "desc": "必殺傷害 +2%/級"},
	{"name": "土魂・磐", "desc": "防禦（穩）+1.5/級"},
	{"name": "妖魂・滅", "desc": "對菁英/Boss 增傷 +2%/級"},
]
# 靈物（隨行妖寵）
const PETS := {
	"pet_fox": {"name": "小火狐", "tex": "huohu", "unlock": "完成第 1 個任務", "magnet": [80, 200], "buff": "gold_pct", "buff_range": [8, 25], "skill": "heal", "skill_cd": 12.0, "skill_name": "暖狐舔傷"},
	"pet_umbrella": {"name": "小傘靈", "tex": "tukuilei", "unlock": "完成蛇魔谷任務或 80 寶石", "magnet": [100, 220], "buff": "dmg_red_pct", "buff_range": [4, 12], "skill": "shield", "skill_cd": 15.0, "skill_name": "陰傘庇護", "gem_price": 80},
	"pet_snake": {"name": "碧水靈蛇", "tex": "shuishe", "unlock": "無限魔窟通過第 5 層", "magnet": [100, 220], "buff": "soul_pct", "buff_range": [12, 35], "skill": "bolt", "skill_cd": 6.0, "skill_name": "靈蛇吐珠"},
	"pet_lion": {"name": "金毛幼獅", "tex": "jinshi", "unlock": "無限魔窟通過第 15 層或 180 寶石", "magnet": [120, 260], "buff": "all_stat_pct", "buff_range": [3, 12], "skill": "shock", "skill_cd": 14.0, "skill_name": "瑞獅招財", "gem_price": 180},
}


static func xuepo_by_id(xp_id: String) -> Dictionary:
	for x in XUEPO:
		if x["id"] == xp_id:
			return x
	return {}


static func stats_text(stats: Dictionary) -> String:
	var parts: Array[String] = []
	for k in stats:
		var label: String = ATTR_NAMES.get(k, k)
		var suffix := "%" if k in ["lifesteal", "critdmg"] else ""
		parts.append("%s+%d%s" % [label, int(stats[k]), suffix])
	return " ".join(parts)
