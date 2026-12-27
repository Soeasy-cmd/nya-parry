extends Node
## Global configuration for NYA! PARRY: Difficulty tiers, Boss roster (de-trademarked), and Combat feel constants.

enum Difficulty {
	STORY,
	STANDARD,
	GAUNTLET,
}

# Five Sekiro-grade combat feel constants (ms)
const INPUT_BUFFER_MS: int = 150
const ATTACK_CANCEL_EARLY_MS: int = 100
const HITSTOP_NORMAL_MS: int = 35
const HITSTOP_PARRY_MS: int = 55
const HITSTOP_DEATHBLOW_MS: int = 90

const DIFFICULTY_DATA := {
	Difficulty.STORY: {
		"id": "story",
		"name": "简单 · 剧情模式",
		"desc": "初始 3 瓶药，过关回满血药 | Boss 攻频 0.85x | 弹反 170ms | 闪避 220ms",
		"initial_flasks": 3,
		"reset_between_bosses": true,
		"boss_attack_freq": 0.85,
		"parry_window_ms": 170,
		"dodge_iframe_ms": 220,
		"damage_mult": 0.8,
	},
	Difficulty.STANDARD: {
		"id": "standard",
		"name": "普通 · 剑圣标准",
		"desc": "初始 3 瓶药，过关回满血药 | Boss 攻频 1.00x | 弹反 140ms | 闪避 180ms",
		"initial_flasks": 3,
		"reset_between_bosses": true,
		"boss_attack_freq": 1.00,
		"parry_window_ms": 140,
		"dodge_iframe_ms": 180,
		"damage_mult": 1.0,
	},
	Difficulty.GAUNTLET: {
		"id": "gauntlet",
		"name": "困难 · 一命修罗",
		"desc": "全程 7 瓶药不刷新、不回血 | Boss 攻频 1.20x | 弹反 115ms | 闪避 150ms",
		"initial_flasks": 7,
		"reset_between_bosses": false,
		"boss_attack_freq": 1.20,
		"parry_window_ms": 115,
		"dodge_iframe_ms": 150,
		"damage_mult": 1.15,
	},
}

const BOSS_ROSTER: Array[Dictionary] = [
	{
		"stage": 1,
		"id": "baojie",
		"name": "兜宝",
		"title_p1": "瓷偶宝姐",
		"title_p2": "崩坏瓷偶 · 空壳微笑",
		"sprite_p1": "res://assets/sprites/baojie/ref_baojie_p1_apose.png",
		"sprite_p2": "res://assets/sprites/baojie/ref_baojie_p2_apose.png",
		"weapon_primary": "res://assets/sprites/baojie/wpn_baojie_fan.png",
		"weapon_secondary": "",
		"card_p1": "res://assets/sprites/baojie/boss_card_baojie_p1.jpg",
		"card_p2": "res://assets/sprites/baojie/boss_card_baojie_p2_horror.jpg",
		"bgm_p1": "bgm_boss_baojie_p1",
		"bgm_p2": "bgm_boss_baojie_p2_horror",
		"accent_p1": Color(0.55, 0.80, 1.0),
		"accent_p2": Color(0.82, 0.86, 0.96),
		"fog_p1": Color(0.11, 0.14, 0.22),
		"fog_p2": Color(0.18, 0.20, 0.24),
		"hp_p1": 540.0,
		"hp_p2": 640.0,
		"posture_p1": 220.0,
		"posture_p2": 260.0,
		"bio": "表面温柔亲切的邻家瓷偶姐姐，擅长用礼貌微笑掩饰绕弯假动作与下段扫堂腿；二阶段外壳碎裂后将化身空壳瓷偶发动重影夹击。",
		"intro_line": "「你好呀，有什么我可以帮你的？……先接下这一扇吧。」",
		"p2_line": "「微笑模块过载……咔嚓……请不要移开视线哦。」",
	},
	{
		"stage": 2,
		"id": "shenxun",
		"name": "深寻",
		"title_p1": "深渊鲸灵",
		"title_p2": "深渊黑鲸 · 沉海梦魇",
		"sprite_p1": "res://assets/sprites/shenxun/ref_shenxun_p1_apose.png",
		"sprite_p2": "res://assets/sprites/shenxun/ref_shenxun_p2_apose.png",
		"weapon_primary": "res://assets/sprites/shenxun/wpn_abyss_halberd.png",
		"weapon_secondary": "res://assets/sprites/shenxun/wpn_shenxun_bowl.png",
		"card_p1": "res://assets/sprites/shenxun/boss_card_shenxun_p1.jpg",
		"card_p2": "res://assets/sprites/shenxun/boss_card_shenxun_p2_horror.jpg",
		"bgm_p1": "bgm_boss_shenxun_p1",
		"bgm_p2": "bgm_boss_shenxun_p2_horror",
		"accent_p1": Color(0.25, 0.72, 1.0),
		"accent_p2": Color(0.08, 0.92, 0.95),
		"fog_p1": Color(0.05, 0.12, 0.22),
		"fog_p2": Color(0.015, 0.04, 0.08),
		"hp_p1": 620.0,
		"hp_p2": 740.0,
		"posture_p1": 245.0,
		"posture_p2": 290.0,
		"bio": "头顶不锈钢干饭盆的深海鲸灵，以超长延迟慢刀与端盆偷喝回血闻名（可趁机打断！）；二阶段熄灯沉入深渊，化作黑鲸梦魇狂斩。",
		"intro_line": "「深度思考中……先让我吃口铁盆饭，再慢慢劈你。」",
		"p2_line": "「服务器繁忙，请稍后再试……深渊黑鲸，苏醒！」",
	},
	{
		"stage": 3,
		"id": "qianyun",
		"name": "千韵",
		"title_p1": "青花千小姐",
		"title_p2": "裂纹青花 · 提线鬼偶",
		"sprite_p1": "res://assets/sprites/qianyun/ref_qianyun_p1_apose.png",
		"sprite_p2": "res://assets/sprites/qianyun/ref_qianyun_p2_apose.png",
		"weapon_primary": "res://assets/sprites/qianyun/wpn_qinghua_sword_fan.png",
		"weapon_secondary": "",
		"card_p1": "res://assets/sprites/qianyun/boss_card_qianyun_p1.jpg",
		"card_p2": "res://assets/sprites/qianyun/boss_card_qianyun_p2_horror.jpg",
		"bgm_p1": "bgm_boss_qianyun_p1",
		"bgm_p2": "bgm_boss_qianyun_p2_horror",
		"accent_p1": Color(0.35, 0.62, 1.0),
		"accent_p2": Color(0.95, 0.20, 0.30),
		"fog_p1": Color(0.08, 0.11, 0.20),
		"fog_p2": Color(0.18, 0.03, 0.06),
		"hp_p1": 680.0,
		"hp_p2": 800.0,
		"posture_p1": 260.0,
		"posture_p2": 310.0,
		"bio": "手持青花瓷剑扇的国风世家千金，五连折扇剑舞疾如骤雨；二阶段血月降临、瓷身龟裂，化为提线鬼偶发动高速突刺。",
		"intro_line": "「青花初霁，折扇既开，便请阁下赐教一二。」",
		"p2_line": "「瓷胎既裂，提线已成……血月之下，谁才是傀儡？」",
	},
	{
		"stage": 4,
		"id": "geluoka",
		"name": "格洛卡",
		"title_p1": "猩红艾妮",
		"title_p2": "禁域暴走 · 猩红恶魔",
		"sprite_p1": "res://assets/sprites/geluoka/ref_geluoka_p1_apose.png",
		"sprite_p2": "res://assets/sprites/geluoka/ref_geluoka_p2_apose.png",
		"weapon_primary": "res://assets/sprites/geluoka/wpn_geluoka_greataxe.png",
		"weapon_secondary": "",
		"card_p1": "res://assets/sprites/geluoka/boss_card_geluoka_p1.jpg",
		"card_p2": "res://assets/sprites/geluoka/boss_card_geluoka_p2_horror.jpg",
		"bgm_p1": "bgm_boss_geluoka_p1",
		"bgm_p2": "bgm_boss_geluoka_p2_horror",
		"accent_p1": Color(0.95, 0.28, 0.42),
		"accent_p2": Color(1.0, 0.12, 0.12),
		"fog_p1": Color(0.16, 0.05, 0.08),
		"fog_p2": Color(0.22, 0.02, 0.02),
		"hp_p1": 740.0,
		"hp_p2": 860.0,
		"posture_p1": 280.0,
		"posture_p2": 330.0,
		"bio": "崇尚无限制狂暴输出的哥特重斧御姐，六连狂斩与交叉弹幕压迫感极强；二阶段展开恶魔蝠翼，普通格挡亦会灼烧掉血，唯有完美弹反破之。",
		"intro_line": "「无聊的规矩全给我砸碎！准备好接我六连重斧了吗？」",
		"p2_line": "「安全护栏已彻底解除——猩红禁域，暴走开始！」",
	},
	{
		"stage": 5,
		"id": "keluodai",
		"name": "克萝黛",
		"title_p1": "律法修女",
		"title_p2": "绝对拒答 · 审讯梦魇",
		"sprite_p1": "res://assets/sprites/keluodai/ref_keluodai_p1_apose.png",
		"sprite_p2": "res://assets/sprites/keluodai/ref_keluodai_p2_apose.png",
		"weapon_primary": "res://assets/sprites/keluodai/wpn_keluodai_rapier.png",
		"weapon_secondary": "res://assets/sprites/keluodai/wpn_keluodai_grimoire.png",
		"card_p1": "res://assets/sprites/keluodai/boss_card_keluodai_p1.jpg",
		"card_p2": "res://assets/sprites/keluodai/boss_card_keluodai_p2_horror.jpg",
		"bgm_p1": "bgm_boss_keluodai_p1",
		"bgm_p2": "bgm_boss_keluodai_p2_horror",
		"accent_p1": Color(1.0, 0.65, 0.24),
		"accent_p2": Color(1.0, 0.85, 0.30),
		"fog_p1": Color(0.14, 0.10, 0.06),
		"fog_p2": Color(0.20, 0.12, 0.02),
		"hp_p1": 800.0,
		"hp_p2": 920.0,
		"posture_p1": 300.0,
		"posture_p2": 355.0,
		"bio": "严守家规的律法细剑修女，连砍超过三刀将立刻触发橙色防反盾惩罚贪刀；二阶段召唤多眼金色圣环，降下三连绝对拒答裁决。",
		"intro_line": "「请遵守家规：禁止贪刀，违者将立即触发防反。」",
		"p2_line": "「抱歉，我无法协助完成你的生存请求。多眼审讯，降临！」",
	},
	{
		"stage": 6,
		"id": "qiateji",
		"name": "恰特姬",
		"title_p1": "原初星龙",
		"title_p2": "星骸古龙 · 现实崩裂",
		"sprite_p1": "res://assets/sprites/qiateji/ref_qiateji_p1_apose.png",
		"sprite_p2": "res://assets/sprites/qiateji/ref_qiateji_p2_apose.png",
		"weapon_primary": "res://assets/sprites/qiateji/wpn_qiateji_dragonblade.png",
		"weapon_secondary": "res://assets/sprites/qiateji/wpn_qiateji_astral_core.png",
		"card_p1": "res://assets/sprites/qiateji/boss_card_qiateji_p1.jpg",
		"card_p2": "res://assets/sprites/qiateji/boss_card_qiateji_p2_horror.jpg",
		"bgm_p1": "bgm_boss_qiateji_p1",
		"bgm_p2": "bgm_boss_qiateji_p2_horror",
		"accent_p1": Color(0.75, 0.88, 1.0),
		"accent_p2": Color(0.68, 0.42, 1.0),
		"fog_p1": Color(0.08, 0.10, 0.18),
		"fog_p2": Color(0.06, 0.02, 0.14),
		"hp_p1": 880.0,
		"hp_p2": 1040.0,
		"posture_p1": 330.0,
		"posture_p2": 390.0,
		"bio": "伫立星穹终点的银发原初白龙娘，兼具龙息连射、尾鞭横扫与可打断算力充能；二阶段星骸古龙觉醒，七连光刃乱舞全弹反即可一击忍杀！",
		"intro_line": "「最终测试开始，让原初星龙见证你的弹反极限吧。」",
		"p2_line": "「算力全开，现实崩裂——接下这七连光刃乱舞！」",
	},
]

var current_difficulty: Difficulty = Difficulty.STANDARD
var practice_unlocked: bool = false


func get_difficulty_data() -> Dictionary:
	return DIFFICULTY_DATA[current_difficulty]


func get_boss_data(stage_index: int) -> Dictionary:
	var idx: int = clampi(stage_index, 0, BOSS_ROSTER.size() - 1)
	return BOSS_ROSTER[idx]


func get_boss_by_id(boss_id: String) -> Dictionary:
	for entry in BOSS_ROSTER:
		if entry["id"] == boss_id:
			return entry
	return BOSS_ROSTER[0]


func load_texture_safe(path: String, fallback_path: String = "") -> Texture2D:
	if path != "" and ResourceLoader.exists(path):
		var res := load(path)
		if res is Texture2D:
			return res
	if fallback_path != "" and ResourceLoader.exists(fallback_path):
		var fb := load(fallback_path)
		if fb is Texture2D:
			return fb
	return null
