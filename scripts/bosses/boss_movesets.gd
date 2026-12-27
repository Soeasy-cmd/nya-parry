class_name BossMovesets
extends RefCounted
## Rich 50-move dual-phase combat library across all 6 Bosses (8~9 unique rhythmic moves each!).


static func get_moves_for_boss(boss_id: String) -> Array[MoveData]:
	match boss_id:
		"baojie":
			return _baojie_moves()
		"shenxun":
			return _shenxun_moves()
		"qianyun":
			return _qianyun_moves()
		"geluoka":
			return _geluoka_moves()
		"keluodai":
			return _keluodai_moves()
		"qiateji":
			return _qiateji_moves()
		_:
			return _shenxun_moves()


static func _baojie_moves() -> Array[MoveData]:
	# Stage 1: 兜宝（瓷偶宝姐 -> 崩坏瓷偶） — 8 Moves (5 P1 + 3 P2)
	return [
		MoveData.create({
			"move_id": "baojie_feint_slash",
			"display_name": "假动作绕弯二连斩",
			"phase_min": 1, "cooldown_sec": 2.8,
			"startup_ms": 660, "active_ms": 120, "recovery_ms": 580,
			"damage": 15.0, "posture_damage": 20.0, "parry_posture_reward": 22.0,
			"multi_hit_offsets_ms": [0, 400],
			"lunge_distance": 3.0, "slash_angle_deg": -26.0, "slash_color": Color(0.62, 0.86, 1.0),
			"telegraph_pose": "raise",
		}),
		MoveData.create({
			"move_id": "baojie_bow_sweep",
			"display_name": "鞠躬滑跪 · 下段扫堂腿",
			"phase_min": 1, "cooldown_sec": 4.4,
			"startup_ms": 660, "active_ms": 140, "recovery_ms": 560,
			"damage": 24.0, "posture_damage": 34.0, "parry_posture_reward": 0.0,
			"is_perilous": true, "perilous_type": "sweep",
			"lunge_distance": 3.5, "slash_angle_deg": 4.0, "slash_scale": 1.25, "slash_color": Color(1.0, 0.25, 0.30),
			"telegraph_pose": "low_sweep",
		}),
		MoveData.create({
			"move_id": "baojie_scarf_blades",
			"display_name": "围巾三连飞刃",
			"phase_min": 1, "cooldown_sec": 7.2,
			"startup_ms": 520, "active_ms": 100, "recovery_ms": 440,
			"damage": 13.0, "posture_damage": 18.0, "parry_posture_reward": 22.0,
			"is_projectile": true, "projectile_count": 3, "projectile_interval_ms": 260,
			"lunge_distance": -1.2, "slash_color": Color(0.58, 0.84, 1.0),
			"telegraph_pose": "cast",
		}),
		MoveData.create({
			"move_id": "baojie_backstep_uppercut",
			"display_name": "后撤步上撩挑斩",
			"phase_min": 1, "cooldown_sec": 3.2,
			"startup_ms": 540, "active_ms": 120, "recovery_ms": 440,
			"damage": 18.0, "posture_damage": 24.0, "parry_posture_reward": 26.0,
			"lunge_distance": 3.2, "slash_angle_deg": 58.0, "slash_color": Color(0.75, 0.90, 1.0),
			"telegraph_pose": "raise",
		}),
		MoveData.create({
			"move_id": "baojie_smile_thrust",
			"display_name": "微笑延迟突刺（危·可弹反）",
			"phase_min": 1, "cooldown_sec": 4.8,
			"startup_ms": 740, "active_ms": 120, "recovery_ms": 520,
			"damage": 23.0, "posture_damage": 30.0, "parry_posture_reward": 34.0,
			"is_perilous": true, "perilous_type": "thrust",
			"lunge_distance": 4.4, "slash_angle_deg": 0.0, "slash_scale": 1.3, "slash_color": Color(1.0, 0.35, 0.42),
			"telegraph_pose": "thrust",
		}),
		# Phase 2 exclusives: 崩坏瓷偶
		MoveData.create({
			"move_id": "baojie_p2_mirror_flank",
			"display_name": "重影闪烁三连夹击",
			"phase_min": 2, "cooldown_sec": 5.0, "is_ultimate": true,
			"startup_ms": 640, "active_ms": 120, "recovery_ms": 620,
			"damage": 16.0, "posture_damage": 22.0, "parry_posture_reward": 22.0,
			"multi_hit_offsets_ms": [0, 380, 820],
			"lunge_distance": 3.9, "slash_angle_deg": -35.0, "slash_scale": 1.2, "slash_color": Color(0.88, 0.92, 1.0),
			"telegraph_pose": "thrust",
		}),
		MoveData.create({
			"move_id": "baojie_p2_porcelain_fan",
			"display_name": "碎瓷五连扇形弹幕",
			"phase_min": 2, "cooldown_sec": 7.5,
			"startup_ms": 480, "active_ms": 100, "recovery_ms": 440,
			"damage": 13.0, "posture_damage": 17.0, "parry_posture_reward": 20.0,
			"is_projectile": true, "projectile_count": 5, "projectile_interval_ms": 200,
			"lunge_distance": -1.0, "slash_color": Color(0.95, 0.95, 1.0),
			"telegraph_pose": "cast",
		}),
		MoveData.create({
			"move_id": "baojie_p2_offbeat_waltz",
			"display_name": "错拍瓷偶四连狂舞",
			"phase_min": 2, "cooldown_sec": 5.4, "is_ultimate": true,
			"startup_ms": 650, "active_ms": 120, "recovery_ms": 640,
			"damage": 15.0, "posture_damage": 20.0, "parry_posture_reward": 22.0,
			"multi_hit_offsets_ms": [0, 360, 820, 1200],
			"lunge_distance": 3.6, "slash_angle_deg": 32.0, "slash_scale": 1.22, "slash_color": Color(0.70, 0.96, 1.0),
			"telegraph_pose": "raise",
		}),
	]


static func _shenxun_moves() -> Array[MoveData]:
	# Stage 2: 深寻（深渊鲸灵 -> 深渊黑鲸梦魇） — 9 Moves (5 P1 + 4 P2)
	return [
		MoveData.create({
			"move_id": "shenxun_delayed_halberd",
			"display_name": "超长延迟慢刀",
			"phase_min": 1, "cooldown_sec": 3.0,
			"startup_ms": 880, "active_ms": 120, "recovery_ms": 480,
			"damage": 24.0, "posture_damage": 30.0, "parry_posture_reward": 32.0,
			"lunge_distance": 3.4, "slash_angle_deg": -18.0, "slash_scale": 1.3, "slash_color": Color(0.28, 0.78, 1.0),
			"telegraph_pose": "raise",
		}),
		MoveData.create({
			"move_id": "shenxun_5hit_danmaku",
			"display_name": "五连可弹反弹幕",
			"phase_min": 1, "cooldown_sec": 7.5,
			"startup_ms": 560, "active_ms": 100, "recovery_ms": 500,
			"damage": 12.0, "posture_damage": 16.0, "parry_posture_reward": 18.0,
			"is_projectile": true, "projectile_count": 5, "projectile_interval_ms": 250,
			"lunge_distance": -1.5, "slash_color": Color(0.22, 0.82, 1.0),
			"telegraph_pose": "cast",
		}),
		MoveData.create({
			"move_id": "shenxun_bowl_heal",
			"display_name": "端盆干饭回血（快打断！）",
			"phase_min": 1, "cooldown_sec": 9.5,
			"startup_ms": 400, "active_ms": 2200, "recovery_ms": 380,
			"damage": 0.0, "posture_damage": 0.0,
			"is_heal_interruptible": true, "heal_duration_ms": 2200, "heal_amount": 110.0,
			"lunge_distance": -1.8, "slash_color": Color(0.4, 1.0, 0.72),
			"telegraph_pose": "heal",
		}),
		MoveData.create({
			"move_id": "shenxun_whale_tail_sweep",
			"display_name": "鲸尾下段横扫（危·起跳踩头）",
			"phase_min": 1, "cooldown_sec": 4.6,
			"startup_ms": 680, "active_ms": 150, "recovery_ms": 560,
			"damage": 26.0, "posture_damage": 36.0, "parry_posture_reward": 0.0,
			"is_perilous": true, "perilous_type": "sweep",
			"lunge_distance": 3.6, "slash_angle_deg": 2.0, "slash_scale": 1.45, "slash_color": Color(1.0, 0.22, 0.28),
			"telegraph_pose": "low_sweep",
		}),
		MoveData.create({
			"move_id": "shenxun_water_uppercut",
			"display_name": "水柱上撩三连斩",
			"phase_min": 1, "cooldown_sec": 3.4,
			"startup_ms": 620, "active_ms": 120, "recovery_ms": 580,
			"damage": 16.0, "posture_damage": 20.0, "parry_posture_reward": 20.0,
			"multi_hit_offsets_ms": [0, 390, 820],
			"lunge_distance": 3.0, "slash_angle_deg": 62.0, "slash_scale": 1.15, "slash_color": Color(0.32, 0.85, 1.0),
			"telegraph_pose": "raise",
		}),
		# Phase 2 exclusives: 深渊黑鲸梦魇
		MoveData.create({
			"move_id": "shenxun_p2_whale_fall",
			"display_name": "跃空鲸落震荡（危）",
			"phase_min": 2, "cooldown_sec": 6.2, "is_ultimate": true,
			"startup_ms": 780, "active_ms": 160, "recovery_ms": 620,
			"damage": 30.0, "posture_damage": 40.0, "parry_posture_reward": 36.0,
			"is_perilous": true, "perilous_type": "shockwave",
			"lunge_distance": 4.4, "slash_angle_deg": 0.0, "slash_scale": 1.65, "slash_color": Color(0.08, 0.95, 1.0),
			"telegraph_pose": "slam",
		}),
		MoveData.create({
			"move_id": "shenxun_p2_abyss_4combo",
			"display_name": "深渊四连变奏狂斩",
			"phase_min": 2, "cooldown_sec": 5.0, "is_ultimate": true,
			"startup_ms": 640, "active_ms": 120, "recovery_ms": 640,
			"damage": 16.0, "posture_damage": 20.0, "parry_posture_reward": 22.0,
			"multi_hit_offsets_ms": [0, 360, 740, 1240],
			"lunge_distance": 3.8, "slash_angle_deg": -28.0, "slash_scale": 1.28, "slash_color": Color(0.10, 0.95, 0.98),
			"telegraph_pose": "raise",
		}),
		MoveData.create({
			"move_id": "shenxun_p2_blacktide_blades",
			"display_name": "黑潮六连追踪刃",
			"phase_min": 2, "cooldown_sec": 8.0,
			"startup_ms": 520, "active_ms": 100, "recovery_ms": 480,
			"damage": 12.0, "posture_damage": 15.0, "parry_posture_reward": 18.0,
			"is_projectile": true, "projectile_count": 6, "projectile_interval_ms": 200,
			"lunge_distance": -1.4, "slash_color": Color(0.06, 0.88, 1.0),
			"telegraph_pose": "cast",
		}),
		MoveData.create({
			"move_id": "shenxun_p2_frost_thrust",
			"display_name": "极寒慢快双拍突刺（危·可弹反）",
			"phase_min": 2, "cooldown_sec": 5.2,
			"startup_ms": 720, "active_ms": 120, "recovery_ms": 500,
			"damage": 24.0, "posture_damage": 30.0, "parry_posture_reward": 34.0,
			"is_perilous": true, "perilous_type": "thrust",
			"multi_hit_offsets_ms": [0, 320],
			"lunge_distance": 4.5, "slash_angle_deg": -6.0, "slash_scale": 1.35, "slash_color": Color(0.15, 0.98, 1.0),
			"telegraph_pose": "thrust",
		}),
	]


static func _qianyun_moves() -> Array[MoveData]:
	# Stage 3: 千韵（青花千小姐 -> 裂纹青花·提线鬼偶） — 8 Moves (5 P1 + 3 P2)
	return [
		MoveData.create({
			"move_id": "qianyun_fan_dance_5",
			"display_name": "五连折扇剑舞",
			"phase_min": 1, "cooldown_sec": 4.8,
			"startup_ms": 640, "active_ms": 120, "recovery_ms": 640,
			"damage": 14.0, "posture_damage": 18.0, "parry_posture_reward": 18.0,
			"multi_hit_offsets_ms": [0, 360, 720, 1120, 1560],
			"lunge_distance": 3.4, "slash_angle_deg": -22.0, "slash_color": Color(0.38, 0.68, 1.0),
			"telegraph_pose": "raise",
		}),
		MoveData.create({
			"move_id": "qianyun_star_array",
			"display_name": "延迟青花星阵重劈",
			"phase_min": 1, "cooldown_sec": 3.8,
			"startup_ms": 820, "active_ms": 120, "recovery_ms": 480,
			"damage": 23.0, "posture_damage": 28.0, "parry_posture_reward": 30.0,
			"lunge_distance": 3.2, "slash_angle_deg": 18.0, "slash_scale": 1.32, "slash_color": Color(0.45, 0.75, 1.0),
			"telegraph_pose": "raise",
		}),
		MoveData.create({
			"move_id": "qianyun_boomerang_fan",
			"display_name": "回旋三连飞扇",
			"phase_min": 1, "cooldown_sec": 7.2,
			"startup_ms": 520, "active_ms": 100, "recovery_ms": 440,
			"damage": 14.0, "posture_damage": 18.0, "parry_posture_reward": 22.0,
			"is_projectile": true, "projectile_count": 3, "projectile_interval_ms": 280,
			"lunge_distance": -1.2, "slash_color": Color(0.42, 0.72, 1.0),
			"telegraph_pose": "cast",
		}),
		MoveData.create({
			"move_id": "qianyun_pouch_flash",
			"display_name": "锦囊光刃快斩二连",
			"phase_min": 1, "cooldown_sec": 3.2,
			"startup_ms": 480, "active_ms": 110, "recovery_ms": 420,
			"damage": 16.0, "posture_damage": 22.0, "parry_posture_reward": 24.0,
			"multi_hit_offsets_ms": [0, 260],
			"lunge_distance": 3.6, "slash_angle_deg": 42.0, "slash_color": Color(0.55, 0.85, 1.0),
			"telegraph_pose": "thrust",
		}),
		MoveData.create({
			"move_id": "qianyun_skirt_sweep",
			"display_name": "青花下段扫裙（危·起跳踩头）",
			"phase_min": 1, "cooldown_sec": 4.8,
			"startup_ms": 660, "active_ms": 140, "recovery_ms": 540,
			"damage": 25.0, "posture_damage": 35.0,
			"is_perilous": true, "perilous_type": "sweep",
			"lunge_distance": 3.5, "slash_angle_deg": 3.0, "slash_scale": 1.38, "slash_color": Color(1.0, 0.22, 0.30),
			"telegraph_pose": "low_sweep",
		}),
		# Phase 2 exclusives
		MoveData.create({
			"move_id": "qianyun_p2_blood_thrust",
			"display_name": "血月高速突刺（危·可弹反）",
			"phase_min": 2, "cooldown_sec": 4.8, "is_ultimate": true,
			"startup_ms": 600, "active_ms": 130, "recovery_ms": 540,
			"damage": 28.0, "posture_damage": 36.0, "parry_posture_reward": 36.0,
			"is_perilous": true, "perilous_type": "thrust",
			"lunge_distance": 4.8, "slash_angle_deg": 0.0, "slash_scale": 1.4, "slash_color": Color(1.0, 0.18, 0.30),
			"telegraph_pose": "thrust",
		}),
		MoveData.create({
			"move_id": "qianyun_p2_shard_storm",
			"display_name": "悬浮碎瓷六连暗器",
			"phase_min": 2, "cooldown_sec": 7.8,
			"startup_ms": 500, "active_ms": 100, "recovery_ms": 460,
			"damage": 13.0, "posture_damage": 16.0, "parry_posture_reward": 18.0,
			"is_projectile": true, "projectile_count": 6, "projectile_interval_ms": 190,
			"lunge_distance": -1.2, "slash_color": Color(1.0, 0.30, 0.38),
			"telegraph_pose": "cast",
		}),
		MoveData.create({
			"move_id": "qianyun_p2_marionette_4",
			"display_name": "提线鬼偶错拍四连绞杀",
			"phase_min": 2, "cooldown_sec": 5.4, "is_ultimate": true,
			"startup_ms": 640, "active_ms": 120, "recovery_ms": 640,
			"damage": 17.0, "posture_damage": 22.0, "parry_posture_reward": 24.0,
			"multi_hit_offsets_ms": [0, 360, 820, 1200],
			"lunge_distance": 3.8, "slash_angle_deg": -38.0, "slash_scale": 1.32, "slash_color": Color(0.95, 0.18, 0.32),
			"telegraph_pose": "raise",
		}),
	]


static func _geluoka_moves() -> Array[MoveData]:
	# Stage 4: 格洛卡（猩红艾妮 -> 禁域暴走·猩红恶魔） — 8 Moves (5 P1 + 3 P2)
	return [
		MoveData.create({
			"move_id": "geluoka_axe_6combo",
			"display_name": "重斧六连狂斩",
			"phase_min": 1, "cooldown_sec": 5.5,
			"startup_ms": 660, "active_ms": 120, "recovery_ms": 660,
			"damage": 15.0, "posture_damage": 20.0, "parry_posture_reward": 18.0,
			"multi_hit_offsets_ms": [0, 360, 720, 1100, 1480, 1920],
			"lunge_distance": 3.6, "slash_angle_deg": -32.0, "slash_scale": 1.32, "slash_color": Color(1.0, 0.25, 0.38),
			"telegraph_pose": "raise",
		}),
		MoveData.create({
			"move_id": "geluoka_cross_barrage",
			"display_name": "高频交叉四连弹幕",
			"phase_min": 1, "cooldown_sec": 7.5,
			"startup_ms": 500, "active_ms": 100, "recovery_ms": 440,
			"damage": 13.0, "posture_damage": 17.0, "parry_posture_reward": 20.0,
			"is_projectile": true, "projectile_count": 4, "projectile_interval_ms": 210,
			"lunge_distance": -1.4, "slash_color": Color(1.0, 0.2, 0.35),
			"telegraph_pose": "cast",
		}),
		MoveData.create({
			"move_id": "geluoka_jump_slam",
			"display_name": "跳劈砸地重斧",
			"phase_min": 1, "cooldown_sec": 3.8,
			"startup_ms": 740, "active_ms": 130, "recovery_ms": 520,
			"damage": 25.0, "posture_damage": 32.0, "parry_posture_reward": 32.0,
			"lunge_distance": 4.0, "slash_angle_deg": 82.0, "slash_scale": 1.4, "slash_color": Color(1.0, 0.30, 0.25),
			"telegraph_pose": "slam",
		}),
		MoveData.create({
			"move_id": "geluoka_backhand_cleave",
			"display_name": "反手重斧撩斩二连",
			"phase_min": 1, "cooldown_sec": 3.2,
			"startup_ms": 500, "active_ms": 110, "recovery_ms": 440,
			"damage": 18.0, "posture_damage": 24.0, "parry_posture_reward": 25.0,
			"multi_hit_offsets_ms": [0, 310],
			"lunge_distance": 3.4, "slash_angle_deg": 52.0, "slash_scale": 1.25, "slash_color": Color(1.0, 0.28, 0.42),
			"telegraph_pose": "raise",
		}),
		MoveData.create({
			"move_id": "geluoka_demon_sweep",
			"display_name": "恶魔低掠横扫（危·起跳踩头）",
			"phase_min": 1, "cooldown_sec": 4.8,
			"startup_ms": 660, "active_ms": 140, "recovery_ms": 540,
			"damage": 26.0, "posture_damage": 36.0,
			"is_perilous": true, "perilous_type": "sweep",
			"lunge_distance": 3.8, "slash_angle_deg": 4.0, "slash_scale": 1.45, "slash_color": Color(1.0, 0.14, 0.20),
			"telegraph_pose": "low_sweep",
		}),
		# Phase 2 exclusives: 禁域暴走·猩红恶魔
		MoveData.create({
			"move_id": "geluoka_p2_blood_rush",
			"display_name": "猩红血刃冲刺（危·普通格挡掉血）",
			"phase_min": 2, "cooldown_sec": 5.2, "is_ultimate": true,
			"startup_ms": 620, "active_ms": 140, "recovery_ms": 540,
			"damage": 28.0, "posture_damage": 36.0, "parry_posture_reward": 36.0,
			"guard_chip_damage": 6.0,
			"is_perilous": true, "perilous_type": "thrust",
			"lunge_distance": 4.8, "slash_angle_deg": -5.0, "slash_scale": 1.48, "slash_color": Color(1.0, 0.08, 0.12),
			"telegraph_pose": "thrust",
		}),
		MoveData.create({
			"move_id": "geluoka_p2_erratic_5combo",
			"display_name": "神经刀变奏五连狂斩",
			"phase_min": 2, "cooldown_sec": 5.6, "is_ultimate": true,
			"startup_ms": 640, "active_ms": 120, "recovery_ms": 660,
			"damage": 16.0, "posture_damage": 22.0, "parry_posture_reward": 22.0,
			"guard_chip_damage": 4.0,
			"multi_hit_offsets_ms": [0, 360, 820, 1180, 1660],
			"lunge_distance": 4.0, "slash_angle_deg": -35.0, "slash_scale": 1.38, "slash_color": Color(1.0, 0.10, 0.15),
			"telegraph_pose": "raise",
		}),
		MoveData.create({
			"move_id": "geluoka_p2_hell_slam",
			"display_name": "炼狱烈焰跃空重砸（危）",
			"phase_min": 2, "cooldown_sec": 6.0, "is_ultimate": true,
			"startup_ms": 760, "active_ms": 160, "recovery_ms": 600,
			"damage": 32.0, "posture_damage": 42.0, "parry_posture_reward": 38.0,
			"is_perilous": true, "perilous_type": "shockwave",
			"lunge_distance": 4.5, "slash_angle_deg": 0.0, "slash_scale": 1.7, "slash_color": Color(1.0, 0.18, 0.08),
			"telegraph_pose": "slam",
		}),
	]


static func _keluodai_moves() -> Array[MoveData]:
	# Stage 5: 克萝黛（律法修女 -> 绝对拒答·审讯梦魇） — 8 Moves (5 P1 + 3 P2)
	return [
		MoveData.create({
			"move_id": "keluodai_rapier_3thrust",
			"display_name": "细剑三连刺击",
			"phase_min": 1, "cooldown_sec": 3.4,
			"startup_ms": 600, "active_ms": 120, "recovery_ms": 580,
			"damage": 16.0, "posture_damage": 21.0, "parry_posture_reward": 22.0,
			"multi_hit_offsets_ms": [0, 360, 760],
			"lunge_distance": 3.6, "slash_angle_deg": -8.0, "slash_color": Color(1.0, 0.72, 0.28),
			"telegraph_pose": "thrust",
		}),
		MoveData.create({
			"move_id": "keluodai_halo_throw",
			"display_name": "圣环三连投掷",
			"phase_min": 1, "cooldown_sec": 7.2,
			"startup_ms": 540, "active_ms": 100, "recovery_ms": 450,
			"damage": 15.0, "posture_damage": 18.0, "parry_posture_reward": 22.0,
			"is_projectile": true, "projectile_count": 3, "projectile_interval_ms": 270,
			"lunge_distance": -1.2, "slash_color": Color(1.0, 0.80, 0.30),
			"telegraph_pose": "cast",
		}),
		MoveData.create({
			"move_id": "keluodai_rule_sweep",
			"display_name": "戒律下段横扫（危·起跳踩头）",
			"phase_min": 1, "cooldown_sec": 4.6,
			"startup_ms": 660, "active_ms": 140, "recovery_ms": 540,
			"damage": 24.0, "posture_damage": 34.0,
			"is_perilous": true, "perilous_type": "sweep",
			"lunge_distance": 3.4, "slash_angle_deg": 4.0, "slash_scale": 1.38, "slash_color": Color(1.0, 0.25, 0.22),
			"telegraph_pose": "low_sweep",
		}),
		MoveData.create({
			"move_id": "keluodai_grimoire_cleave",
			"display_name": "律法典籍延迟光斩",
			"phase_min": 1, "cooldown_sec": 3.8,
			"startup_ms": 800, "active_ms": 120, "recovery_ms": 480,
			"damage": 23.0, "posture_damage": 28.0, "parry_posture_reward": 30.0,
			"lunge_distance": 3.4, "slash_angle_deg": 72.0, "slash_scale": 1.35, "slash_color": Color(1.0, 0.78, 0.25),
			"telegraph_pose": "raise",
		}),
		MoveData.create({
			"move_id": "keluodai_pierce_peril",
			"display_name": "律法贯穿突刺（危·可弹反）",
			"phase_min": 1, "cooldown_sec": 4.8,
			"startup_ms": 640, "active_ms": 120, "recovery_ms": 500,
			"damage": 26.0, "posture_damage": 34.0, "parry_posture_reward": 36.0,
			"is_perilous": true, "perilous_type": "thrust",
			"lunge_distance": 4.6, "slash_angle_deg": 0.0, "slash_scale": 1.35, "slash_color": Color(1.0, 0.55, 0.18),
			"telegraph_pose": "thrust",
		}),
		# Phase 2 exclusives: 绝对拒答·审讯梦魇
		MoveData.create({
			"move_id": "keluodai_p2_refusal_judgment",
			"display_name": "绝对拒答 · 三连终极裁决",
			"phase_min": 2, "cooldown_sec": 5.8, "is_ultimate": true,
			"startup_ms": 640, "active_ms": 120, "recovery_ms": 600,
			"damage": 22.0, "posture_damage": 28.0, "parry_posture_reward": 32.0,
			"guard_chip_damage": 5.0,
			"multi_hit_offsets_ms": [0, 340, 740],
			"lunge_distance": 4.2, "slash_angle_deg": 78.0, "slash_scale": 1.5, "slash_color": Color(1.0, 0.88, 0.35),
			"telegraph_pose": "slam",
		}),
		MoveData.create({
			"move_id": "keluodai_p2_ophanim_barrage",
			"display_name": "多眼金环六连审讯弹幕",
			"phase_min": 2, "cooldown_sec": 8.0,
			"startup_ms": 520, "active_ms": 100, "recovery_ms": 480,
			"damage": 14.0, "posture_damage": 18.0, "parry_posture_reward": 20.0,
			"is_projectile": true, "projectile_count": 6, "projectile_interval_ms": 195,
			"lunge_distance": -1.3, "slash_color": Color(1.0, 0.86, 0.25),
			"telegraph_pose": "cast",
		}),
		MoveData.create({
			"move_id": "keluodai_p2_cordon_5thrust",
			"display_name": "封禁警戒五连极速刺击",
			"phase_min": 2, "cooldown_sec": 5.4, "is_ultimate": true,
			"startup_ms": 620, "active_ms": 120, "recovery_ms": 640,
			"damage": 15.0, "posture_damage": 20.0, "parry_posture_reward": 22.0,
			"multi_hit_offsets_ms": [0, 340, 680, 1060, 1460],
			"lunge_distance": 4.0, "slash_angle_deg": -10.0, "slash_scale": 1.32, "slash_color": Color(1.0, 0.70, 0.18),
			"telegraph_pose": "thrust",
		}),
	]


static func _qiateji_moves() -> Array[MoveData]:
	# Stage 6 FINAL: 恰特姬（原初星龙 -> 星骸古龙觉醒） — 9 Moves (5 P1 + 4 P2)
	return [
		MoveData.create({
			"move_id": "qiateji_twin_cross",
			"display_name": "双刃交叉三连斩",
			"phase_min": 1, "cooldown_sec": 3.2,
			"startup_ms": 640, "active_ms": 120, "recovery_ms": 580,
			"damage": 18.0, "posture_damage": 24.0, "parry_posture_reward": 24.0,
			"multi_hit_offsets_ms": [0, 380, 780],
			"lunge_distance": 3.6, "slash_angle_deg": -36.0, "slash_scale": 1.28, "slash_color": Color(0.75, 0.90, 1.0),
			"telegraph_pose": "raise",
		}),
		MoveData.create({
			"move_id": "qiateji_tail_whip",
			"display_name": "星龙尾鞭横扫（危·起跳踩头）",
			"phase_min": 1, "cooldown_sec": 4.6,
			"startup_ms": 680, "active_ms": 140, "recovery_ms": 550,
			"damage": 26.0, "posture_damage": 36.0,
			"is_perilous": true, "perilous_type": "sweep",
			"lunge_distance": 3.8, "slash_angle_deg": 3.0, "slash_scale": 1.48, "slash_color": Color(1.0, 0.25, 0.35),
			"telegraph_pose": "low_sweep",
		}),
		MoveData.create({
			"move_id": "qiateji_dragon_breath",
			"display_name": "星光龙息五连射",
			"phase_min": 1, "cooldown_sec": 7.5,
			"startup_ms": 540, "active_ms": 100, "recovery_ms": 480,
			"damage": 14.0, "posture_damage": 18.0, "parry_posture_reward": 20.0,
			"is_projectile": true, "projectile_count": 5, "projectile_interval_ms": 220,
			"lunge_distance": -1.4, "slash_color": Color(0.70, 0.85, 1.0),
			"telegraph_pose": "cast",
		}),
		MoveData.create({
			"move_id": "qiateji_sky_dive",
			"display_name": "跃空龙翼下压",
			"phase_min": 1, "cooldown_sec": 4.2,
			"startup_ms": 760, "active_ms": 140, "recovery_ms": 520,
			"damage": 26.0, "posture_damage": 34.0, "parry_posture_reward": 32.0,
			"lunge_distance": 4.2, "slash_angle_deg": 84.0, "slash_scale": 1.45, "slash_color": Color(0.78, 0.88, 1.0),
			"telegraph_pose": "slam",
		}),
		MoveData.create({
			"move_id": "qiateji_core_recharge",
			"display_name": "算力核心充能（快打断！）",
			"phase_min": 1, "cooldown_sec": 10.0,
			"startup_ms": 420, "active_ms": 2200, "recovery_ms": 400,
			"damage": 0.0, "posture_damage": 0.0,
			"is_heal_interruptible": true, "heal_duration_ms": 2200, "heal_amount": 130.0,
			"lunge_distance": -1.8, "slash_color": Color(0.65, 0.90, 1.0),
			"telegraph_pose": "heal",
		}),
		# Phase 2 exclusives: 星骸古龙觉醒
		MoveData.create({
			"move_id": "qiateji_p2_7blade_flurry",
			"display_name": "七连光刃乱舞（全弹反可忍杀！）",
			"phase_min": 2, "cooldown_sec": 6.8, "is_ultimate": true,
			"startup_ms": 680, "active_ms": 120, "recovery_ms": 720,
			"damage": 15.0, "posture_damage": 18.0, "parry_posture_reward": 26.0,
			"multi_hit_offsets_ms": [0, 340, 680, 1040, 1400, 1780, 2240],
			"lunge_distance": 4.2, "slash_angle_deg": -24.0, "slash_scale": 1.45, "slash_color": Color(0.75, 0.50, 1.0),
			"telegraph_pose": "raise",
		}),
		MoveData.create({
			"move_id": "qiateji_p2_reality_shatter",
			"display_name": "现实崩裂震荡（危）",
			"phase_min": 2, "cooldown_sec": 6.4, "is_ultimate": true,
			"startup_ms": 800, "active_ms": 160, "recovery_ms": 620,
			"damage": 34.0, "posture_damage": 44.0, "parry_posture_reward": 40.0,
			"is_perilous": true, "perilous_type": "shockwave",
			"lunge_distance": 4.6, "slash_angle_deg": 0.0, "slash_scale": 1.75, "slash_color": Color(0.68, 0.35, 1.0),
			"telegraph_pose": "slam",
		}),
		MoveData.create({
			"move_id": "qiateji_p2_astral_pierce",
			"display_name": "星骸极速贯穿突刺（危·可弹反）",
			"phase_min": 2, "cooldown_sec": 5.2,
			"startup_ms": 620, "active_ms": 130, "recovery_ms": 520,
			"damage": 28.0, "posture_damage": 38.0, "parry_posture_reward": 38.0,
			"is_perilous": true, "perilous_type": "thrust",
			"lunge_distance": 5.0, "slash_angle_deg": 0.0, "slash_scale": 1.45, "slash_color": Color(0.85, 0.65, 1.0),
			"telegraph_pose": "thrust",
		}),
		MoveData.create({
			"move_id": "qiateji_p2_starburst_rain",
			"display_name": "星爆终结六连弹幕雨",
			"phase_min": 2, "cooldown_sec": 8.2,
			"startup_ms": 540, "active_ms": 100, "recovery_ms": 500,
			"damage": 15.0, "posture_damage": 18.0, "parry_posture_reward": 22.0,
			"is_projectile": true, "projectile_count": 6, "projectile_interval_ms": 185,
			"lunge_distance": -1.5, "slash_color": Color(0.72, 0.48, 1.0),
			"telegraph_pose": "cast",
		}),
	]
