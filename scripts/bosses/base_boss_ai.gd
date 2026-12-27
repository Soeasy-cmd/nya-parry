class_name BaseBossAI
extends Node3D
## Dynamic Dual-Phase Boss AI — Aggressive melee swordplay, subdivided procedural limb/body animation,
## smooth Z-axis dash lunges with afterimages, billboard-aligned 3D weapon arcs, and parry recoil!

signal boss_stats_changed(hp: float, max_hp: float, posture: float, max_posture: float, phase: int, deathblow_ready: bool)
signal move_announced(move_name: String, is_perilous: bool)
signal phase_two_pending(boss_data: Dictionary)
signal phase_two_started(boss_data: Dictionary)
signal boss_defeated(boss_data: Dictionary)
signal camera_kick_requested(intensity: float, fov_delta: float)

enum State {
	IDLE_CIRCLE,
	APPROACH,
	WINDUP,
	DASH_STRIKE,
	ACTIVE_COMBO,
	HEAL_CHANNEL,
	RECOVERY,
	PARRY_RECOIL,
	STAGGERED,
	PHASE_TRANSITION,
	DEAD,
}

const ARENA_RADIUS: float = 11.6
const RUN_SPEED: float = 6.4
const CIRCLE_SPEED: float = 2.6
const MELEE_ENGAGE_DIST: float = 4.2
const BOSS_DAMAGE_BALANCE_SCALE: float = 0.45 # Deliberate Sekiro pacing: Boss hits hurt ~7~15 HP so duels last 2~3 min!

var boss_data: Dictionary = {}
var player_ref: PlayerController
var camera_ref: Camera3D
var moves_pool: Array[MoveData] = []
var ai_paused: bool = false
var is_being_executed: bool = false

var phase: int = 1
var hp: float = 500.0
var max_hp: float = 500.0
var posture: float = 0.0
var max_posture: float = 110.0

var state: State = State.IDLE_CIRCLE
var _state_timer: float = 0.75
var _current_move: MoveData
var _glint_fired: bool = false
var _circle_dir: float = 1.0

# Smooth dash / lunge kinematics (NEVER instant teleport!)
var _dash_vel: Vector3 = Vector3.ZERO
var _afterimage_timer: float = 0.0
var _jump_vel_y: float = 0.0

# Multi-hit & projectile scheduling
var _pending_hit_times: Array[float] = []
var _combo_elapsed: float = 0.0
var _combo_hit_index: int = 0
var _combo_recoiled_idx: int = -1
var _follow_through_timer: float = 0.0
var _strike_flip_x: float = 1.0
var _heal_elapsed: float = 0.0
var _consecutive_player_hits: int = 0
var _hit_combo_decay_timer: float = 0.0

# Cooldown + No-Repeat Queue (strictly prevents repeating within 2 other moves)
var _recent_move_ids: Array[String] = []
var _move_cooldowns: Dictionary = {}

# Subdivided Y-Billboard Body + Billboard-Aligned Weapon Rig
var _body_mesh: MeshInstance3D
var _body_mat: ShaderMaterial
var _weapon_billboard: Node3D
var _weapon_pivot: Node3D
var _weapon_sprite: Sprite3D
var _block_overlay_sprite: Sprite3D
var _block_overlay_tween: Tween
var _glint_sprite: Sprite3D
var _kanji_sprite: Sprite3D
var _deathblow_orb: MeshInstance3D
var _ground_ring: MeshInstance3D
var _sweep_warning_ring: MeshInstance3D

var _tex_p1: Texture2D
var _tex_p2: Texture2D
var _tex_wpn_primary: Texture2D
var _tex_wpn_secondary: Texture2D
var _active_tex: Texture2D
var _pose_textures_p1: Dictionary = {}
var _pose_textures_p2: Dictionary = {}
var _using_keyframe_pose: bool = false
var _allows_floating_weapon: bool = false
var _walk_step_timer: float = 0.0
var _walk_frame_idx: int = 0

# Smooth proportion-preserving animation state (NO goofy rubber stretching!)
var _flash_amount: float = 0.0
var _hit_shake: float = 0.0
var _walk_phase: float = 0.0
var _walk_amount: float = 0.0
var _cur_squash_y: float = 1.0
var _target_squash_y: float = 1.0
var _cur_lean_x: float = 0.0
var _target_lean_x: float = 0.0
var _cur_crouch: float = 0.0
var _target_crouch: float = 0.0
var _cur_twist: float = 0.0
var _target_twist: float = 0.0
var _cur_roll_rad: float = 0.0
var _target_roll_rad: float = 0.0
var _cur_hover_y: float = 0.0
var _target_hover_y: float = 0.0
var _cur_vel_sway: float = 0.0
var _p2_aura_timer: float = 0.0

# Fallback weapon target pose (placed cleanly beside right side, NEVER covering Boss torso!)
var _wpn_target_pos: Vector3 = Vector3(1.52, 1.55, -0.12)
var _wpn_target_rot_z: float = -18.0
var _wpn_target_scale: float = 0.88
var _wpn_lerp_speed: float = 12.0


func setup_boss(data: Dictionary, player: PlayerController, cam: Camera3D = null) -> void:
	boss_data = data
	player_ref = player
	camera_ref = cam
	moves_pool = BossMovesets.get_moves_for_boss(str(data["id"]))

	phase = 1
	max_hp = float(data["hp_p1"])
	hp = max_hp
	max_posture = float(data["posture_p1"])
	posture = 0.0
	_recent_move_ids.clear()
	_move_cooldowns.clear()
	_consecutive_player_hits = 0
	_dash_vel = Vector3.ZERO
	_jump_vel_y = 0.0
	_circle_dir = 1.0 if (randi() % 2 == 0) else -1.0

	_tex_p1 = GameConfig.load_texture_safe(str(data["sprite_p1"]))
	_tex_p2 = GameConfig.load_texture_safe(str(data["sprite_p2"]), str(data["sprite_p1"]))
	_tex_wpn_primary = GameConfig.load_texture_safe(str(data["weapon_primary"]))
	_tex_wpn_secondary = GameConfig.load_texture_safe(str(data["weapon_secondary"]))

	# Auto-load dedicated anime action keyframes whenever present (zero code change when user adds new art!)
	var bid := str(data["id"])
	# Only fan-wielding bosses (兜宝 & 千韵) allow floating orbital weapons; swords/halberds/axes/rapiers NEVER float!
	_allows_floating_weapon = (bid == "baojie" or bid == "qianyun")
	_pose_textures_p1.clear()
	_pose_textures_p2.clear()
	for pose_name in ["idle", "windup", "slash", "sweep", "stagger", "heal", "walk_01", "walk_02", "block"]:
		var p1_path := "res://assets/sprites/%s/act_%s_%s.png" % [bid, bid, pose_name]
		var p2_path := "res://assets/sprites/%s/act_%s_p2_%s.png" % [bid, bid, pose_name]
		var t1 := GameConfig.load_texture_safe(p1_path)
		var t2 := GameConfig.load_texture_safe(p2_path)
		if t1:
			_pose_textures_p1[pose_name] = t1
			GameManager.register_stage_resource(t1)
		if t2:
			_pose_textures_p2[pose_name] = t2
			GameManager.register_stage_resource(t2)

	GameManager.register_stage_resource(_tex_p1)
	GameManager.register_stage_resource(_tex_p2)
	GameManager.register_stage_resource(_tex_wpn_primary)
	GameManager.register_stage_resource(_tex_wpn_secondary)

	_build_visual_rig()
	state = State.IDLE_CIRCLE
	_state_timer = 0.65
	_set_idle_combat_stance()
	boss_stats_changed.emit(hp, max_hp, posture, max_posture, phase, false)


func _build_visual_rig() -> void:
	for c in get_children():
		c.queue_free()

	# 1. Subdivided Body Billboard Mesh (20x28 grid allows real limb/torso/stride vertex animation!)
	_body_mesh = MeshInstance3D.new()
	_body_mesh.mesh = _make_body_quad(_tex_p1, 3.45)

	_body_mat = ShaderMaterial.new()
	_body_mat.shader = load("res://assets/shaders/billboard_combat.gdshader")
	_body_mat.render_priority = 1
	_body_mat.set_shader_parameter("albedo_tex", _tex_p1)
	_body_mat.set_shader_parameter("breathe_speed", 2.6)
	_body_mat.set_shader_parameter("breathe_amp", 0.036)
	_body_mat.set_shader_parameter("y_billboard", true)
	_body_mat.set_shader_parameter("phase2_corruption", 0.0)
	_body_mat.set_shader_parameter("corruption_rim", boss_data["accent_p2"])
	_body_mesh.material_override = _body_mat
	add_child(_body_mesh)
	_active_tex = _tex_p1

	# 2. Camera-Facing Weapon Rig (ALWAYS cleanly oriented in front of Boss toward camera!)
	_weapon_billboard = Node3D.new()
	add_child(_weapon_billboard)

	_weapon_pivot = Node3D.new()
	_weapon_pivot.position = _wpn_target_pos
	_weapon_billboard.add_child(_weapon_pivot)

	_weapon_sprite = Sprite3D.new()
	_weapon_sprite.texture = _tex_wpn_primary
	_weapon_sprite.pixel_size = 0.0036
	_weapon_sprite.shaded = false
	_weapon_sprite.double_sided = true
	_weapon_sprite.render_priority = 0
	_weapon_sprite.visible = _allows_floating_weapon
	_weapon_pivot.add_child(_weapon_sprite)

	# 2b. Phase-2 Spectral Block Overlay (blends cutout act_<id>_block cleanly over dimmed P2 body on guard/deflect!)
	_block_overlay_sprite = Sprite3D.new()
	_block_overlay_sprite.centered = false
	_block_overlay_sprite.shaded = false
	_block_overlay_sprite.double_sided = true
	_block_overlay_sprite.render_priority = 2
	_block_overlay_sprite.position = Vector3(0.0, 0.0, 0.14)
	_block_overlay_sprite.visible = false
	_weapon_billboard.add_child(_block_overlay_sprite)

	# 3. Glint Telegraph Star (mounted right near weapon tip!)
	_glint_sprite = Sprite3D.new()
	_glint_sprite.texture = GameConfig.load_texture_safe("res://assets/sprites/vfx/vfx_magic_ring.png")
	_glint_sprite.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_glint_sprite.pixel_size = 0.0045
	_glint_sprite.position = Vector3(0.0, 0.55, 0.2)
	_glint_sprite.modulate = Color(1.0, 0.92, 0.45, 0.0)
	_glint_sprite.shaded = false
	_glint_sprite.render_priority = 4
	_weapon_pivot.add_child(_glint_sprite)

	# 4. Perilous "危" Calligraphy Floating Telegraph
	_kanji_sprite = Sprite3D.new()
	_kanji_sprite.texture = GameConfig.load_texture_safe("res://assets/ui/ui_kanji_wei.png")
	_kanji_sprite.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_kanji_sprite.pixel_size = 0.0036
	_kanji_sprite.position = Vector3(0.0, 3.85, 0.0)
	_kanji_sprite.modulate = Color(1.0, 0.16, 0.18, 0.0)
	_kanji_sprite.shaded = false
	_kanji_sprite.render_priority = 5
	add_child(_kanji_sprite)

	# 5. Deathblow crimson target orb (when posture broken)
	_deathblow_orb = MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.38
	sm.height = 0.76
	_deathblow_orb.mesh = sm
	var dmat := StandardMaterial3D.new()
	dmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	dmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	dmat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	dmat.albedo_color = Color(1.0, 0.12, 0.18, 0.0)
	_deathblow_orb.material_override = dmat
	_deathblow_orb.position = Vector3(0.0, 1.65, 0.45)
	_weapon_billboard.add_child(_deathblow_orb)

	# 6. Ground Distance Anchor Ring
	_ground_ring = MeshInstance3D.new()
	var gqm := QuadMesh.new()
	gqm.size = Vector2(3.8, 3.8)
	_ground_ring.mesh = gqm
	_ground_ring.rotation_degrees.x = -90.0
	_ground_ring.position = Vector3(0.0, 0.03, 0.0)
	var gmat := StandardMaterial3D.new()
	gmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	gmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	gmat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	gmat.albedo_texture = GameConfig.load_texture_safe("res://assets/sprites/vfx/vfx_magic_ring.png")
	var acc: Color = boss_data["accent_p1"]
	gmat.albedo_color = Color(acc.r, acc.g, acc.b, 0.24)
	gmat.render_priority = -2
	_ground_ring.material_override = gmat
	add_child(_ground_ring)

	# 7. Perilous Sweep Expanding Red Danger Ring on Floor (crystal clear Jump cue!)
	_sweep_warning_ring = MeshInstance3D.new()
	var sqm := QuadMesh.new()
	sqm.size = Vector2(9.2, 9.2)
	_sweep_warning_ring.mesh = sqm
	_sweep_warning_ring.rotation_degrees.x = -90.0
	_sweep_warning_ring.position = Vector3(0.0, 0.05, 0.0)
	var smat := StandardMaterial3D.new()
	smat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	smat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	smat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	smat.albedo_texture = GameConfig.load_texture_safe("res://assets/sprites/vfx/vfx_magic_ring.png")
	smat.albedo_color = Color(1.0, 0.16, 0.22, 0.0)
	smat.render_priority = -1
	_sweep_warning_ring.material_override = smat
	add_child(_sweep_warning_ring)


func _make_body_quad(tex: Texture2D, h: float) -> QuadMesh:
	var qm := QuadMesh.new()
	var aspect := 0.65
	if tex:
		var s := tex.get_size()
		aspect = s.x / maxf(1.0, s.y)
	qm.size = Vector2(h * aspect, h)
	qm.center_offset = Vector3(0.0, h * 0.5, 0.0)
	qm.subdivide_width = 8
	qm.subdivide_depth = 12
	return qm


func _set_boss_pose_sprite(pose_name: String) -> void:
	## Phase 1 uses P1 keyframes; Phase 2 strictly stays in Phase 2 dark form (uses P2 keyframes if present, NEVER reverts to P1!).
	var chosen: Texture2D = null
	if phase == 2:
		if _pose_textures_p2.has(pose_name):
			chosen = _pose_textures_p2[pose_name]
		elif pose_name == "heal" and _pose_textures_p1.has("heal"):
			chosen = _pose_textures_p1["heal"]
	elif _pose_textures_p1.has(pose_name):
		chosen = _pose_textures_p1[pose_name]

	if chosen == null and pose_name == "block":
		# Smoothly fall back to windup guard stance when dedicated block frame isn't drawn yet
		if phase == 2 and _pose_textures_p2.has("windup"):
			chosen = _pose_textures_p2["windup"]
		elif phase == 1 and _pose_textures_p1.has("windup"):
			chosen = _pose_textures_p1["windup"]

	if chosen != null:
		_using_keyframe_pose = true
		var pose_h := 3.45
		var c_size := chosen.get_size()
		var c_aspect := c_size.x / maxf(1.0, c_size.y)
		match pose_name:
			"slash":
				pose_h = 3.35
			"sweep":
				pose_h = 2.55
			"stagger":
				pose_h = 2.85
			"idle", "walk_01", "walk_02", "windup", "heal", "block":
				# Tall halberd/axe sprites (0.92..1.18) get height boost; ultra-wide winged sprites (>1.20) stay 3.55m!
				pose_h = 3.85 if (c_aspect > 0.92 and c_aspect <= 1.18) else (3.55 if c_aspect > 1.18 else 3.45)
		_apply_body_texture(chosen, pose_h)
		if _body_mat:
			_body_mat.set_shader_parameter("phase2_corruption", 0.18 if phase == 2 else 0.0)
		if _weapon_sprite:
			_weapon_sprite.visible = false
	else:
		_using_keyframe_pose = false
		var base_tex := _tex_p2 if (phase == 2 and _tex_p2 != null) else _tex_p1
		var base_h := 3.45
		if phase == 2 and base_tex != null:
			var s2 := base_tex.get_size()
			var asp2 := s2.x / maxf(1.0, s2.y)
			# Give winged/haloed P2 nightmare forms imposing stature & slight crouch on sweep/stagger
			base_h = 3.85 if asp2 > 0.82 else 3.65
			if pose_name == "sweep" or pose_name == "stagger":
				base_h *= 0.92
		_apply_body_texture(base_tex, base_h)
		if _body_mat:
			var p2_cor := (0.16 if (_tex_p2 != _tex_p1) else 0.78) if phase == 2 else 0.0
			_body_mat.set_shader_parameter("phase2_corruption", p2_cor)
		if _weapon_sprite:
			_weapon_sprite.visible = _allows_floating_weapon


func _apply_body_texture(tex: Texture2D, target_height: float = 3.45) -> void:
	if tex == null or tex == _active_tex:
		return
	_active_tex = tex
	if _body_mat:
		_body_mat.set_shader_parameter("albedo_tex", tex)
	if _body_mesh:
		_body_mesh.mesh = _make_body_quad(tex, target_height)
	# Subtle organic spring pop on pose transitions for fluid anime animation!
	_cur_squash_y = lerpf(_cur_squash_y, 1.035, 0.40)


func is_deathblow_ready() -> bool:
	return state == State.STAGGERED and not is_being_executed


func set_executing(active: bool) -> void:
	is_being_executed = active
	if active and _deathblow_orb and _deathblow_orb.material_override is StandardMaterial3D:
		(_deathblow_orb.material_override as StandardMaterial3D).albedo_color.a = 0.0


func trigger_deathblow_hit_reaction(heavy: bool = false) -> void:
	## Visible hit-flash, shake, and impact recoil during each beat of Hakimi's Starlight Execution!
	_flash_amount = 0.95 if heavy else 0.72
	_hit_shake = 0.20 if heavy else 0.14
	if _body_mat:
		_body_mat.set_shader_parameter("flash_color", Color(1.0, 0.28, 0.35, 1.0) if heavy else Color(1.0, 0.92, 0.85, 1.0))
	_cur_lean_x = -0.16 if (randi() % 2 == 0) else 0.16
	_cur_squash_y = 0.93 if heavy else 0.96


func _physics_process(delta: float) -> void:
	if state == State.DEAD:
		return
	if ai_paused:
		_walk_amount = lerpf(_walk_amount, 0.0, minf(1.0, delta * 10.0))
		_update_visual_rig(delta)
		return

	# Tick cooldowns & consecutive-hit counter decay
	for k in _move_cooldowns.keys():
		_move_cooldowns[k] = maxf(0.0, float(_move_cooldowns[k]) - delta)
	if _hit_combo_decay_timer > 0.0:
		_hit_combo_decay_timer -= delta
		if _hit_combo_decay_timer <= 0.0:
			_consecutive_player_hits = 0

	# Apply smooth kinematic dash velocity + trailing afterimages
	if _dash_vel.length_squared() > 0.05:
		global_position += _dash_vel * delta
		_dash_vel = _dash_vel.lerp(Vector3.ZERO, minf(1.0, delta * 9.5))
		_clamp_to_arena()
		_afterimage_timer -= delta
		if _afterimage_timer <= 0.0 and _dash_vel.length() > 4.2:
			_afterimage_timer = 0.048
			var tint: Color = _current_move.slash_color if _current_move else boss_data["accent_p1"]
			SlashVfx3D.spawn_afterimage(get_parent(), global_position, _active_tex, 3.45, Color(tint.r, tint.g, tint.b, 0.52))

	# Vertical leap physics (for aerial slams!)
	if global_position.y > 0.001 or _jump_vel_y > 0.0:
		_jump_vel_y -= 28.0 * delta
		global_position.y += _jump_vel_y * delta
		if global_position.y <= 0.0:
			global_position.y = 0.0
			_jump_vel_y = 0.0
			_target_squash_y = 0.84

	# Natural slow posture decay when not actively pressured
	if state == State.IDLE_CIRCLE or state == State.APPROACH:
		var hp_ratio := hp / maxf(1.0, max_hp)
		var decay := lerpf(2.2, 8.0, hp_ratio)
		if posture > 0.0:
			posture = maxf(0.0, posture - decay * delta)
			boss_stats_changed.emit(hp, max_hp, posture, max_posture, phase, false)

	var moving_speed := 0.0
	var lateral_sway := 0.0

	match state:
		State.IDLE_CIRCLE:
			moving_speed = _process_idle_circle(delta)
			lateral_sway = _circle_dir * 0.35
		State.APPROACH:
			moving_speed = _process_approach(delta)
			lateral_sway = 0.15
		State.WINDUP:
			_process_windup(delta)
		State.ACTIVE_COMBO:
			_process_active_combo(delta)
		State.HEAL_CHANNEL:
			_process_heal_channel(delta)
		State.RECOVERY, State.PARRY_RECOIL:
			_state_timer -= delta
			# Hold dramatic slash/sweep follow-through pose visibly before returning to combat idle!
			if _follow_through_timer > 0.0:
				_follow_through_timer -= delta
				if _follow_through_timer <= 0.0:
					_strike_flip_x = 1.0
					_set_idle_combat_stance()
			if _state_timer <= 0.0:
				state = State.IDLE_CIRCLE
				_circle_dir = 1.0 if (randi() % 2 == 0) else -1.0
				var freq := float(GameConfig.get_difficulty_data()["boss_attack_freq"])
				var base_gap := 1.25 if phase == 1 else 0.90
				_state_timer = maxf(0.55, base_gap / freq)
				_strike_flip_x = 1.0
				_set_idle_combat_stance()
		State.STAGGERED:
			_state_timer -= delta
			if _state_timer <= 0.0:
				posture = max_posture * 0.55
				state = State.IDLE_CIRCLE
				_state_timer = 0.45
				_set_idle_combat_stance()
				boss_stats_changed.emit(hp, max_hp, posture, max_posture, phase, false)
		State.PHASE_TRANSITION:
			_state_timer -= delta
			if _state_timer <= 0.0:
				state = State.IDLE_CIRCLE
				_state_timer = 0.5
				_set_idle_combat_stance()

	# Update locomotion walk cycle smoothly (auto-cycles walk_01 -> idle -> walk_02 -> idle when sprites exist!)
	var target_walk := clampf(moving_speed / RUN_SPEED, 0.0, 1.0)
	_walk_amount = lerpf(_walk_amount, target_walk, minf(1.0, delta * 10.0))
	if _walk_amount > 0.02:
		_walk_phase += delta * (7.5 + _walk_amount * 7.5)
	# Clean speed-synced alternating walk_01 <-> walk_02 stride (NEVER flashes wide-legged idle mid-stride!)
	if (state == State.IDLE_CIRCLE or state == State.APPROACH) and _walk_amount > 0.18:
		_walk_step_timer -= delta
		if _walk_step_timer <= 0.0:
			_walk_step_timer = clampf(1.22 / maxf(2.2, moving_speed), 0.15, 0.25)
			_walk_frame_idx = (_walk_frame_idx + 1) % 2
			SlashVfx3D.spawn_footstep_dust(get_parent(), global_position)
			var has_walk := _pose_textures_p1.has("walk_01") or _pose_textures_p1.has("walk_02") or _pose_textures_p2.has("walk_01")
			if has_walk:
				if _walk_frame_idx == 0:
					_set_boss_pose_sprite("walk_01")
				else:
					_set_boss_pose_sprite("walk_02" if (_pose_textures_p1.has("walk_02") or _pose_textures_p2.has("walk_02")) else "walk_01")
		if state == State.IDLE_CIRCLE:
			_target_roll_rad = deg_to_rad(3.2 * _circle_dir)
		else:
			_target_roll_rad = 0.0
	_cur_vel_sway = lerpf(_cur_vel_sway, lateral_sway + clampf(_dash_vel.length() * 0.08, 0.0, 0.8), minf(1.0, delta * 8.0))

	_update_visual_rig(delta)


func _process_idle_circle(delta: float) -> float:
	if not is_instance_valid(player_ref):
		return 0.0

	var to_p := player_ref.global_position - global_position
	to_p.y = 0.0
	var dist := to_p.length()
	var fwd := to_p.normalized() if dist > 0.01 else Vector3.BACK
	var right := fwd.cross(Vector3.UP).normalized()

	# Strafe menacingly around player while keeping close sword-clash distance!
	var move_vec := right * _circle_dir * CIRCLE_SPEED
	if dist > MELEE_ENGAGE_DIST + 0.8:
		move_vec += fwd * (RUN_SPEED * 0.72)
	elif dist < 3.0:
		move_vec -= fwd * 1.8

	global_position += move_vec * delta
	_clamp_to_arena()

	_state_timer -= delta
	if _state_timer <= 0.0:
		_pick_next_move_or_approach()
	return move_vec.length()


func _pick_next_move_or_approach() -> void:
	if not is_instance_valid(player_ref):
		return

	var dist := global_position.distance_to(player_ref.global_position)
	var chosen := _select_move_no_repeat(dist)
	if chosen == null:
		state = State.APPROACH
		_state_timer = 0.9
		return

	_current_move = chosen
	# Aggressively close distance into face-to-face melee range before swinging ANY melee move!
	if not chosen.is_projectile and not chosen.is_heal_interruptible and dist > MELEE_ENGAGE_DIST:
		state = State.APPROACH
		_state_timer = 2.6
		_set_sprint_stance()
		return

	_start_move_windup(chosen)


func _select_move_no_repeat(dist: float) -> MoveData:
	var candidates: Array[MoveData] = []
	for m in moves_pool:
		if m.phase_min > phase:
			continue
		if float(_move_cooldowns.get(m.move_id, 0.0)) > 0.0:
			continue
		if m.is_heal_interruptible and hp > max_hp * 0.72:
			continue
		if _recent_move_ids.has(m.move_id):
			continue
		candidates.append(m)

	if candidates.is_empty():
		for m in moves_pool:
			if m.phase_min > phase:
				continue
			if m.is_heal_interruptible and hp > max_hp * 0.72:
				continue
			if _recent_move_ids.size() > 0 and _recent_move_ids[-1] == m.move_id:
				continue
			candidates.append(m)

	if candidates.is_empty():
		return moves_pool[0] if not moves_pool.is_empty() else null

	# Distance-smart weighting:
	# - Far (> 6.4m): occasionally cast ranged skills (~35%), otherwise sprint in for melee!
	# - Close (<= 6.4m): heavily favor thrilling melee swordplay (85% melee / 15% ranged)!
	var weighted: Array[MoveData] = []
	var is_far := dist > 6.4
	for c in candidates:
		if c.is_projectile:
			weighted.append(c)
			if is_far:
				weighted.append(c)
		else:
			weighted.append(c)
			weighted.append(c)
			weighted.append(c)
			if not is_far and phase == 2 and c.phase_min == 2:
				weighted.append(c)

	var picked: MoveData = weighted[randi() % weighted.size()]
	_recent_move_ids.append(picked.move_id)
	while _recent_move_ids.size() > 2:
		_recent_move_ids.pop_front()
	var cd := maxf(picked.cooldown_sec, 6.8) if picked.is_projectile else picked.cooldown_sec
	_move_cooldowns[picked.move_id] = cd
	return picked


func _process_approach(delta: float) -> float:
	if not is_instance_valid(player_ref):
		return 0.0
	var to_p := player_ref.global_position - global_position
	to_p.y = 0.0
	var dist := to_p.length()
	_state_timer -= delta

	# ONLY launch melee once genuinely close face-to-face — NEVER swing melee at empty air from afar!
	if dist <= MELEE_ENGAGE_DIST:
		if _current_move != null:
			_start_move_windup(_current_move)
		else:
			state = State.IDLE_CIRCLE
			_state_timer = 0.2
		return 0.0

	if _state_timer <= 0.0:
		# If player kept running far away: occasionally switch to a ranged skill, or burst-dash closer!
		if dist > MELEE_ENGAGE_DIST + 1.0:
			var ranged_fallback := _find_ready_ranged_move()
			if ranged_fallback != null and randf() < 0.55:
				_current_move = ranged_fallback
				_move_cooldowns[ranged_fallback.move_id] = maxf(ranged_fallback.cooldown_sec, 6.8)
				_start_move_windup(ranged_fallback)
				return 0.0
			# Burst-dash forward to close gap instead of whiffing melee in mid-air!
			_dash_vel = to_p.normalized() * 14.5
			_state_timer = 1.15
			return RUN_SPEED * 1.4
		if _current_move != null:
			_start_move_windup(_current_move)
		else:
			state = State.IDLE_CIRCLE
		return 0.0

	var spd := RUN_SPEED * (1.28 if phase == 2 else 1.12)
	global_position += to_p.normalized() * spd * delta
	_clamp_to_arena()
	return spd


func _find_ready_ranged_move() -> MoveData:
	for m in moves_pool:
		if m.is_projectile and m.phase_min <= phase and float(_move_cooldowns.get(m.move_id, 0.0)) <= 0.0:
			return m
	return null


func _start_move_windup(m: MoveData) -> void:
	state = State.WINDUP
	var freq := float(GameConfig.get_difficulty_data()["boss_attack_freq"])
	var phase_speed := 1.05 if phase == 2 else 1.0
	_state_timer = maxf(0.58 if phase == 1 else 0.52, (float(m.startup_ms) / 1000.0) / (freq * phase_speed))
	_glint_fired = false
	_consecutive_player_hits = 0
	_follow_through_timer = 0.0
	_combo_recoiled_idx = -1
	_strike_flip_x = 1.0

	move_announced.emit(m.display_name, m.is_perilous)

	if m.is_heal_interruptible and _tex_wpn_secondary:
		_weapon_sprite.texture = _tex_wpn_secondary
	else:
		_weapon_sprite.texture = _tex_wpn_primary

	# Big-arc anticipation pull-back step + visible converging elemental charge aura!
	var to_p := Vector3.BACK
	if is_instance_valid(player_ref):
		to_p = player_ref.global_position - global_position
		to_p.y = 0.0
		to_p = to_p.normalized() if to_p.length_squared() > 0.001 else Vector3.BACK
	if not m.is_heal_interruptible:
		SlashVfx3D.spawn_windup_charge(
			get_parent(),
			global_position + Vector3(0.0, 2.05, 0.0),
			m.slash_color,
			clampf(_state_timer * 0.88, 0.34, 0.62),
			m.is_perilous
		)
		if not m.is_projectile and m.telegraph_pose in ["raise", "thrust", "slam"]:
			# Visibly coil/pull back slightly before bursting forward into the strike!
			_dash_vel = -to_p * 3.6
		if m.perilous_type == "thrust":
			SlashVfx3D.spawn_danger_lane(get_parent(), global_position, to_p, 7.2, _state_timer + 0.16)

	# Crisp, big-arc anticipation poses + dedicated keyframe swap (plus dynamic P2 hover/tilt!)
	_wpn_lerp_speed = 9.0
	var p2_rigid := (phase == 2 and not _pose_textures_p2.has("windup"))
	match m.telegraph_pose:
		"raise":
			_set_boss_pose_sprite("windup")
			_cur_squash_y = 1.05
			_target_squash_y = 1.04
			_target_crouch = 0.04
			_target_lean_x = -0.18
			_target_twist = -0.18
			_target_roll_rad = deg_to_rad(-18.0) if p2_rigid else deg_to_rad(-5.5)
			_target_hover_y = 0.55 if p2_rigid else 0.0
			_wpn_target_pos = Vector3(1.15, 2.85, 0.35)
			_wpn_target_rot_z = -72.0
			_wpn_target_scale = 1.24
		"low_sweep":
			_set_boss_pose_sprite("sweep")
			_cur_squash_y = 0.92
			_target_squash_y = 0.94
			_target_crouch = -0.16
			_target_lean_x = 0.18
			_target_twist = -0.20
			_target_roll_rad = deg_to_rad(22.0) if p2_rigid else deg_to_rad(6.0)
			_target_hover_y = -0.18 if p2_rigid else 0.0
			_wpn_target_pos = Vector3(1.60, 0.82, 0.45)
			_wpn_target_rot_z = -125.0
			_wpn_target_scale = 1.22
			_trigger_sweep_floor_warning()
		"thrust":
			_set_boss_pose_sprite("windup")
			_cur_squash_y = 0.94
			_target_squash_y = 0.95
			_target_crouch = -0.10
			_target_lean_x = -0.20
			_target_twist = -0.20
			_target_roll_rad = deg_to_rad(-20.0) if p2_rigid else deg_to_rad(-7.0)
			_target_hover_y = 0.32 if p2_rigid else 0.0
			_wpn_target_pos = Vector3(1.22, 1.60, -0.15)
			_wpn_target_rot_z = -92.0
			_wpn_target_scale = 1.16
		"slam":
			_set_boss_pose_sprite("windup")
			_cur_squash_y = 1.06
			_target_squash_y = 1.05
			_target_crouch = 0.08
			_target_lean_x = 0.0
			_target_twist = 0.0
			_target_roll_rad = deg_to_rad(-8.0) if p2_rigid else 0.0
			_target_hover_y = 0.85 if p2_rigid else 0.0
			_wpn_target_pos = Vector3(0.15, 3.35, 0.35)
			_wpn_target_rot_z = -12.0
			_wpn_target_scale = 1.35
			_jump_vel_y = 11.8
		"heal":
			_set_boss_pose_sprite("heal")
			_target_squash_y = 0.99
			_target_crouch = 0.0
			_target_lean_x = 0.0
			_target_twist = 0.0
			_target_roll_rad = 0.0
			_target_hover_y = 0.0
			_wpn_target_pos = Vector3(0.0, 2.05, 0.55)
			_wpn_target_rot_z = 0.0
			_wpn_target_scale = 1.05
		_:
			_set_boss_pose_sprite("windup")
			_cur_squash_y = 1.04
			_target_squash_y = 1.03
			_target_crouch = 0.03
			_target_lean_x = -0.14
			_target_twist = -0.14
			_target_roll_rad = deg_to_rad(-14.0) if p2_rigid else deg_to_rad(-4.0)
			_target_hover_y = 0.45 if p2_rigid else 0.0
			_wpn_target_pos = Vector3(1.20, 2.35, 0.42)
			_wpn_target_rot_z = -48.0
			_wpn_target_scale = 1.15

	if m.is_perilous:
		AudioManager.play_sfx("perilous_kanji", 0.03, 2.0)
		_trigger_kanji_flash()


func _process_windup(delta: float) -> void:
	_state_timer -= delta

	# Crisp Glint audio+visual timing anchor 360ms before strike for unmistakably readable Sekiro parry rhythm!
	if not _glint_fired and _state_timer <= 0.36 and _current_move != null and not _current_move.is_heal_interruptible:
		_glint_fired = true
		if not _current_move.is_perilous:
			AudioManager.play_sfx("glint_telegraph", 0.04, 0.8)
		_trigger_glint_flare(_current_move.slash_color)

	if _state_timer <= 0.0:
		_begin_move_active()


func _begin_move_active() -> void:
	if _current_move == null:
		state = State.IDLE_CIRCLE
		return

	if _current_move.is_heal_interruptible:
		state = State.HEAL_CHANNEL
		_heal_elapsed = 0.0
		AudioManager.play_sfx("heal_drink", 0.02, 0.0)
		return

	state = State.ACTIVE_COMBO
	_combo_elapsed = 0.0
	_combo_hit_index = 0
	_pending_hit_times.clear()

	if _current_move.is_projectile:
		for i in range(_current_move.projectile_count):
			_pending_hit_times.append(float(i * _current_move.projectile_interval_ms) / 1000.0)
	else:
		var freq := float(GameConfig.get_difficulty_data()["boss_attack_freq"])
		for off_ms in _current_move.multi_hit_offsets_ms:
			_pending_hit_times.append((float(off_ms) / 1000.0) / freq)


func _process_active_combo(delta: float) -> void:
	_combo_elapsed += delta
	# Big-arc anticipatory re-coil (windup pose + mirrored stance!) right before each subsequent combo hit!
	if _combo_hit_index > 0 and _combo_hit_index < _pending_hit_times.size() and _current_move != null and not _current_move.is_projectile:
		var time_to_next := _pending_hit_times[_combo_hit_index] - _combo_elapsed
		if time_to_next <= 0.23 and time_to_next > 0.04 and _combo_recoiled_idx != _combo_hit_index:
			_combo_recoiled_idx = _combo_hit_index
			var side := -1.0 if (_combo_hit_index % 2 == 1) else 1.0
			_strike_flip_x = side
			_set_boss_pose_sprite("windup")
			_cur_squash_y = 1.04
			_target_lean_x = -0.20 * side
			_target_twist = -0.18 * side
			_target_roll_rad = deg_to_rad(-6.5 * side)
			_wpn_target_pos = Vector3(1.15 * side, 2.55, 0.35)
			_wpn_target_rot_z = -65.0 * side
			# Delayed off-beat finisher glint cue!
			if _combo_hit_index == _pending_hit_times.size() - 1 and _pending_hit_times.size() >= 3:
				_trigger_glint_flare(_current_move.slash_color)

	while _combo_hit_index < _pending_hit_times.size() and _combo_elapsed >= _pending_hit_times[_combo_hit_index]:
		_execute_single_strike(_combo_hit_index)
		_combo_hit_index += 1

	if state == State.ACTIVE_COMBO and _combo_hit_index >= _pending_hit_times.size():
		state = State.RECOVERY
		_state_timer = maxf(0.54, float(_current_move.recovery_ms) / 1000.0)
		# CRITICAL: Hold the dramatic slash/sweep follow-through pose visibly instead of snapping back to idle on frame 0!
		_follow_through_timer = clampf(_state_timer * 0.68, 0.34, 0.52)


func _execute_single_strike(hit_idx: int) -> void:
	if not is_instance_valid(player_ref) or _current_move == null:
		return

	var to_p := player_ref.global_position - global_position
	to_p.y = 0.0
	var dist := to_p.length()
	var dir := to_p.normalized() if dist > 0.001 else Vector3.BACK

	# Projectile salvo
	if _current_move.is_projectile:
		AudioManager.play_sfx("sword_swing_02", 0.10, -1.5)
		_set_boss_pose_sprite("slash")
		var side := 1.0 if (hit_idx % 2 == 0) else -1.0
		_strike_flip_x = side
		_target_lean_x = 0.14 * side
		_target_twist = 0.14 * side
		_wpn_lerp_speed = 22.0
		_wpn_target_pos = Vector3(0.45 * side, 1.85, 0.72)
		_wpn_target_rot_z = 35.0 * side

		var proj := BossProjectile.new()
		get_parent().add_child(proj)
		var spawn_pos := global_position + Vector3(0.0, 1.85, 0.0) + dir * 0.9
		if hit_idx == 0:
			SlashVfx3D.spawn_boss_cast_seal(get_parent(), spawn_pos, dir, _current_move.slash_color)
		var speed := 11.5 if phase == 1 else 13.8
		proj.setup(spawn_pos, player_ref, self, speed, _current_move.damage * BOSS_DAMAGE_BALANCE_SCALE, _current_move.posture_damage * 0.78, _current_move.parry_posture_reward, _current_move.slash_color)
		if hit_idx == 0 and _current_move.lunge_distance < 0.0:
			_dash_vel = dir * (_current_move.lunge_distance * 4.2)
		return

	# Smooth high-velocity Z-axis lunge toward player (big-arc anime momentum!)
	if dist > 2.55:
		var lunge_spd := clampf(_current_move.lunge_distance * 6.8, 11.0, 24.5) * (1.0 if hit_idx == 0 else 0.72)
		_dash_vel = dir * lunge_spd
		_afterimage_timer = 0.0

	# Dramatic big-arc slash follow-through pose (alternating left/right horizontal mirror on combos!)
	var reverse := (hit_idx % 2 == 1)
	var sgn := -1.0 if reverse else 1.0
	_strike_flip_x = sgn
	_set_boss_pose_sprite("sweep" if (_current_move.perilous_type == "sweep" or _current_move.telegraph_pose == "slam") else "slash")
	_cur_squash_y = 0.94
	_target_squash_y = 0.97
	_target_crouch = -0.08
	_target_lean_x = 0.20 * sgn
	_target_twist = 0.18 * sgn
	if phase == 2 and not _using_keyframe_pose:
		_target_roll_rad = deg_to_rad(22.0 * sgn)
		_target_hover_y = 0.15
		SlashVfx3D.spawn_afterimage(get_parent(), global_position, _active_tex, 3.65, Color(_current_move.slash_color.r, _current_move.slash_color.g, _current_move.slash_color.b, 0.62))
	else:
		_target_roll_rad = deg_to_rad(7.5 * sgn)
		_target_hover_y = 0.0

	_wpn_lerp_speed = 26.0
	_wpn_target_pos = Vector3(-1.35 * sgn, 1.15, 0.85)
	_wpn_target_rot_z = 115.0 * sgn
	_wpn_target_scale = 1.32

	# Spawn bold, slow-sweeping, spectacular Boss VFX (makes Boss attacks unmistakably the star of the screen!)
	var is_heavy := _current_move.is_perilous or _current_move.is_ultimate or _pending_hit_times.size() == 1
	var vfx_dur := 1.95 if is_heavy else 1.60
	var slash_pos := global_position + Vector3(0.0, 1.52, 0.0) + dir * 1.55

	if _current_move.perilous_type == "thrust" or _current_move.telegraph_pose == "thrust":
		SlashVfx3D.spawn_thrust_lance(get_parent(), slash_pos, dir, _current_move.slash_color, 6.4, vfx_dur)
		SlashVfx3D.spawn_slash(get_parent(), slash_pos, dir, _current_move.slash_color, -8.0 * sgn, _current_move.slash_scale * 1.25, reverse, vfx_dur * 0.9)
	elif _current_move.perilous_type == "sweep":
		SlashVfx3D.spawn_boss_sweep_wave(get_parent(), global_position + dir * 0.9, dir, _current_move.slash_color)
	elif _current_move.perilous_type == "shockwave" or _current_move.telegraph_pose == "slam":
		SlashVfx3D.spawn_boss_slam_pillar(get_parent(), global_position + dir * 1.4, _current_move.slash_color, 1.15 if _current_move.perilous_type == "shockwave" else 0.92)
		SlashVfx3D.spawn_slash(get_parent(), slash_pos + Vector3(0, 0.35, 0), dir, _current_move.slash_color, 84.0 * sgn, _current_move.slash_scale * 1.52, reverse, vfx_dur)
	else:
		SlashVfx3D.spawn_slash(
			get_parent(),
			slash_pos,
			dir,
			_current_move.slash_color,
			_current_move.slash_angle_deg * sgn,
			_current_move.slash_scale * 1.52,
			reverse,
			vfx_dur
		)
		# Layered elemental resonance arc on Boss heavy / Phase-2 strikes so every Boss blow feels grand!
		if is_heavy or phase == 2:
			SlashVfx3D.spawn_slash(
				get_parent(),
				slash_pos + Vector3(0.0, 0.14, 0.0),
				dir,
				Color(1.0, 0.92, 0.72).lerp(_current_move.slash_color, 0.5),
				(_current_move.slash_angle_deg + 14.0) * sgn,
				_current_move.slash_scale * 1.20,
				not reverse,
				vfx_dur * 0.88
			)
	AudioManager.play_sword_swing((hit_idx % 3) + 1)

	# Hit check against player
	var reach := 4.85 if _current_move.perilous_type != "shockwave" else 6.4
	if dist <= reach:
		var hit_world := player_ref.global_position + Vector3(0.0, 1.35, 0.0) - dir * 0.45
		var outcome := player_ref.receive_boss_attack(
			_current_move.damage * BOSS_DAMAGE_BALANCE_SCALE,
			_current_move.posture_damage * 0.82,
			_current_move.parry_posture_reward,
			_current_move.is_perilous,
			_current_move.perilous_type,
			_current_move.guard_chip_damage * 0.7,
			hit_world
		)
		if outcome == "parry":
			_on_parried_by_player(dir)
			_apply_posture_damage(_current_move.parry_posture_reward)
			camera_kick_requested.emit(0.28, -4.8)
		elif outcome == "hit":
			camera_kick_requested.emit(0.35, 3.2)


func _on_parried_by_player(dir_to_player: Vector3) -> void:
	## Dramatic Sekiro blade deflection recoil!
	_dash_vel = -dir_to_player * 8.5
	_hit_shake = 0.14
	_set_boss_pose_sprite("stagger")
	_target_squash_y = 1.02
	_target_lean_x = -0.14
	_target_twist = -0.15
	_target_roll_rad = deg_to_rad(-22.0) if (phase == 2 and not _using_keyframe_pose) else deg_to_rad(-6.0)
	_target_hover_y = 0.0
	_wpn_lerp_speed = 28.0
	_wpn_target_pos = Vector3(1.45, 2.95, 0.10)
	_wpn_target_rot_z = -110.0
	if _pending_hit_times.size() <= 1:
		state = State.PARRY_RECOIL
		_state_timer = 0.42


func _process_heal_channel(delta: float) -> void:
	_heal_elapsed += delta
	_target_squash_y = 1.0 + 0.05 * sin(_heal_elapsed * 10.0)
	if _body_mat:
		_body_mat.set_shader_parameter("flash_color", Color(0.35, 1.0, 0.65, 1.0))
		_body_mat.set_shader_parameter("flash_amount", 0.25 + 0.18 * sin(_heal_elapsed * 14.0))

	if _heal_elapsed >= float(_current_move.heal_duration_ms) / 1000.0:
		hp = minf(max_hp, hp + _current_move.heal_amount)
		boss_stats_changed.emit(hp, max_hp, posture, max_posture, phase, false)
		move_announced.emit("端盆回血完成！(+%d HP)" % int(_current_move.heal_amount), false)
		state = State.RECOVERY
		_state_timer = 0.45
		_set_idle_combat_stance()


func receive_player_hit(damage: float, posture_dmg: float, from_special: bool) -> String:
	## Returns "hit", "guarded", or "deflected" — implements Sekiro-grade back-and-forth clash rhythm!
	if state == State.DEAD or state == State.PHASE_TRANSITION:
		return "hit"

	if state == State.HEAL_CHANNEL:
		state = State.PARRY_RECOIL
		_state_timer = 0.72
		_set_idle_combat_stance()
		AudioManager.play_sfx("posture_break", 0.06, -1.0)
		move_announced.emit("打 断 回 血 ! 架 势 大 损 !", false)
		hp = maxf(1.0, hp - damage * 1.4)
		_apply_posture_damage(posture_dmg * 2.2)
		camera_kick_requested.emit(0.34, -3.5)
		return "hit"

	# Universal Sekiro Anti-Spam Deflect-Counter System!
	# Prevents mindless LMB spam from stunlocking or filling Boss posture:
	# Hit 1 lands cleanly -> Hit 2 guarded (clang!) -> Hit 3 (or Hit 2 in P2 for Keluodai) triggers Deflect + Fast Counter-Slash!
	if not from_special and state != State.STAGGERED:
		_consecutive_player_hits += 1
		_hit_combo_decay_timer = 1.9
		var bid := str(boss_data.get("id", ""))
		var deflect_limit := 3
		if bid == "keluodai" and phase == 2:
			deflect_limit = 2

		# Trigger dramatic Boss Deflect + Guaranteed Fast Counter-Slash!
		if _consecutive_player_hits >= deflect_limit and state in [State.IDLE_CIRCLE, State.APPROACH, State.RECOVERY, State.PARRY_RECOIL]:
			_consecutive_player_hits = 0
			_hit_combo_decay_timer = 0.0
			_trigger_boss_deflect_counter()
			return "deflected"

		# On hit 2 while standing ready, Boss guards cleanly (reduced damage + steel clang + spectral block blend in P2!)
		if _consecutive_player_hits >= 2 and state in [State.IDLE_CIRCLE, State.APPROACH, State.RECOVERY]:
			_show_block_pose_feedback(false)
			_flash_amount = 0.35
			_hit_shake = 0.08
			if _body_mat:
				_body_mat.set_shader_parameter("flash_color", Color(0.92, 0.96, 1.0, 1.0))
			hp = maxf(1.0, hp - damage * 0.40)
			_apply_posture_damage(posture_dmg * 0.40)
			return "guarded"

	hp = maxf(0.0, hp - damage)
	_flash_amount = 0.76
	_hit_shake = 0.16
	if _body_mat:
		_body_mat.set_shader_parameter("flash_color", Color(1.0, 0.96, 0.88, 1.0))
	_cur_squash_y = 0.88
	_cur_lean_x = -0.22 if (randi() % 2 == 0) else 0.22

	if hp <= 0.0:
		_trigger_phase_or_defeat()
		return "hit"

	_apply_posture_damage(posture_dmg)
	return "hit"


func _trigger_boss_deflect_counter() -> void:
	## Boss PERFECT DEFLECT against greedy spam! Blazing golden-crimson sparks + 95ms hitstop + real player stagger + crisp counter-slash!
	AudioManager.play_parry_perfect(3)
	GameManager.trigger_hitstop(95, 0.025)
	var clash_pos := global_position + Vector3(0.0, 1.62, 0.0)
	if is_instance_valid(player_ref):
		clash_pos = global_position.lerp(player_ref.global_position, 0.48) + Vector3(0.0, 1.55, 0.0)
		if player_ref.has_method("on_deflected_by_boss"):
			player_ref.on_deflected_by_boss(global_position, true)
	SlashVfx3D.spawn_parry_sparks(get_parent(), clash_pos, true, Color(1.0, 0.42, 0.12))
	_show_block_pose_feedback(true)
	_flash_amount = 0.80
	if _body_mat:
		_body_mat.set_shader_parameter("flash_color", Color(1.0, 0.72, 0.24, 1.0))
	camera_kick_requested.emit(0.36, -4.8)

	# Crisp punish counter-slash (560ms windup): punishes greedy LMB-mashers while still clutch-parryable if player reacts!
	var acc: Color = boss_data.get("accent_p2" if phase == 2 else "accent_p1", Color(1.0, 0.65, 0.25))
	var counter_move := MoveData.create({
		"move_id": "boss_deflect_counter",
		"display_name": "【完 美 弹 反】 贪 刀 反 击 斩！（快 弹 反！）",
		"phase_min": 1, "cooldown_sec": 0.0,
		"startup_ms": 560, "active_ms": 120, "recovery_ms": 560,
		"damage": 24.0, "posture_damage": 30.0, "parry_posture_reward": 32.0,
		"lunge_distance": 3.6, "slash_angle_deg": -28.0, "slash_scale": 1.42, "slash_color": acc,
		"telegraph_pose": "raise",
	})
	_current_move = counter_move
	_start_move_windup(counter_move)
	_state_timer = 0.56 if phase == 1 else 0.52


func _show_block_pose_feedback(is_deflect: bool) -> void:
	## Phase 1 uses crisp dedicated act_<id>_block.png directly.
	## Phase 2 seamlessly blends the cutout act_<id>_block.png as a glowing translucent parry phantom
	## right over the slightly faded Phase 2 body (no jarring clothes swap, zero extra P2 block art needed!).
	if phase == 1 or _pose_textures_p2.has("block"):
		_set_boss_pose_sprite("block")
		return

	var block_tex: Texture2D = _pose_textures_p1.get("block", null)
	if block_tex == null or _block_overlay_sprite == null:
		_set_boss_pose_sprite("block")
		return

	var tex_size := block_tex.get_size()
	var target_h := 3.50
	_block_overlay_sprite.texture = block_tex
	_block_overlay_sprite.pixel_size = target_h / maxf(1.0, tex_size.y)
	_block_overlay_sprite.offset = Vector2(-tex_size.x * 0.5, 0.0)
	_block_overlay_sprite.visible = true
	_block_overlay_sprite.scale = Vector3.ONE * (1.06 if is_deflect else 1.02)

	var acc2: Color = boss_data.get("accent_p2", Color(0.85, 0.72, 1.0))
	var tint := Color(1.0, 0.92, 0.78).lerp(acc2, 0.58)
	_block_overlay_sprite.modulate = Color(tint.r * 1.25, tint.g * 1.25, tint.b * 1.25, 0.86 if is_deflect else 0.74)

	if _block_overlay_tween and _block_overlay_tween.is_valid():
		_block_overlay_tween.kill()
	if _body_mat:
		_body_mat.set_shader_parameter("alpha_mult", 0.58 if is_deflect else 0.68)

	var dur := 0.38 if is_deflect else 0.28
	_block_overlay_tween = create_tween().set_parallel(true)
	_block_overlay_tween.tween_property(_block_overlay_sprite, "modulate:a", 0.0, dur).set_delay(0.10)
	_block_overlay_tween.tween_property(_block_overlay_sprite, "scale", Vector3.ONE * 1.12, dur)
	if _body_mat:
		_block_overlay_tween.tween_property(_body_mat, "shader_parameter/alpha_mult", 1.0, dur).set_delay(0.08)
	_block_overlay_tween.chain().tween_callback(func():
		if is_instance_valid(_block_overlay_sprite):
			_block_overlay_sprite.visible = false
	)


func _apply_posture_damage(amount: float) -> void:
	if state == State.STAGGERED or state == State.PHASE_TRANSITION or state == State.DEAD:
		return
	posture = minf(max_posture, posture + amount)
	if posture >= max_posture:
		state = State.STAGGERED
		_state_timer = 4.8
		_dash_vel = Vector3.ZERO
		_pending_hit_times.clear() # Strictly abort any mid-combo strikes so Boss stays collapsed!
		_set_boss_pose_sprite("stagger")
		_target_squash_y = 0.94
		_target_crouch = -0.16
		_target_lean_x = 0.0
		_target_twist = 0.08
		# Clearly slump/collapse downward on posture break (especially dramatic when P2 has no kneel sprite yet!)
		_target_roll_rad = deg_to_rad(-26.0) if (phase == 2 and not _using_keyframe_pose) else deg_to_rad(-8.0)
		_target_hover_y = -0.32 if (phase == 2 and not _using_keyframe_pose) else 0.0
		_wpn_lerp_speed = 8.0
		_wpn_target_pos = Vector3(1.25, 0.65, 0.15)
		_wpn_target_rot_z = 65.0
		_wpn_target_scale = 0.92
		AudioManager.play_sfx("posture_break", 0.03, 1.8)
		move_announced.emit("架 势 崩 坏 ! 贴 身 左 键 【忍 杀 处 决】", true)
		camera_kick_requested.emit(0.45, -5.5)
		boss_stats_changed.emit(hp, max_hp, posture, max_posture, phase, true)
	else:
		boss_stats_changed.emit(hp, max_hp, posture, max_posture, phase, false)


func receive_deathblow() -> void:
	_trigger_phase_or_defeat()


func _trigger_phase_or_defeat() -> void:
	if phase == 1:
		# KEEP phase == 1 during the 2.6s free-roam breather so Boss stays KNEELING in P1 stagger art!
		# Do NOT switch to P2 model until BattleArena opens the P2 CG Cutscene!
		state = State.PHASE_TRANSITION
		ai_paused = true
		_dash_vel = Vector3.ZERO
		_pending_hit_times.clear()
		_set_boss_pose_sprite("stagger")
		_target_squash_y = 0.94
		_target_crouch = -0.18
		_target_roll_rad = deg_to_rad(-10.0)
		_target_hover_y = 0.0
		if _body_mat:
			_body_mat.set_shader_parameter("phase2_corruption", 0.55)
		AudioManager.play_sfx("phase_transition", 0.02, 1.5)
		boss_stats_changed.emit(0.0, max_hp, max_posture, max_posture, 1, false)
		phase_two_pending.emit(boss_data)
	else:
		state = State.DEAD
		ai_paused = true
		boss_stats_changed.emit(0.0, max_hp, max_posture, max_posture, phase, false)
		var tw := create_tween().set_parallel(true)
		if _body_mat:
			tw.tween_property(_body_mat, "shader_parameter/alpha_mult", 0.0, 1.05)
		if _weapon_sprite:
			tw.tween_property(_weapon_sprite, "modulate:a", 0.0, 0.8)
		if _ground_ring and _ground_ring.material_override is StandardMaterial3D:
			tw.tween_property(_ground_ring.material_override, "albedo_color:a", 0.0, 0.9)
		boss_defeated.emit(boss_data)


func complete_phase_two_awakening() -> void:
	## Called by BattleArena BEHIND the Phase 2 CG Cutscene so P2 model NEVER spoils the CG reveal!
	phase = 2
	max_hp = float(boss_data["hp_p2"])
	hp = max_hp
	max_posture = float(boss_data["posture_p2"])
	posture = 0.0
	_recent_move_ids.clear()
	_move_cooldowns.clear()
	_dash_vel = Vector3.ZERO
	_state_timer = 0.55

	_set_boss_pose_sprite("idle")
	_target_squash_y = 1.02
	_target_crouch = 0.0
	_target_lean_x = 0.0
	_target_roll_rad = 0.0
	_target_hover_y = 0.30

	AudioManager.play_bgm(str(boss_data["bgm_p2"]), 1.4)
	if _ground_ring and _ground_ring.material_override is StandardMaterial3D:
		var acc2: Color = boss_data["accent_p2"]
		(_ground_ring.material_override as StandardMaterial3D).albedo_color = Color(acc2.r, acc2.g, acc2.b, 0.36)

	camera_kick_requested.emit(0.45, 5.5)
	phase_two_started.emit(boss_data)
	boss_stats_changed.emit(hp, max_hp, posture, max_posture, phase, false)


func _set_idle_combat_stance() -> void:
	_set_boss_pose_sprite("idle")
	if _body_mat and state != State.DEAD:
		_body_mat.set_shader_parameter("alpha_mult", 1.0)
	if _weapon_sprite and _tex_wpn_primary:
		_weapon_sprite.texture = _tex_wpn_primary
	_target_squash_y = 1.0
	_target_crouch = 0.0
	_target_lean_x = 0.0
	_target_twist = -0.04
	_target_roll_rad = 0.0
	_target_hover_y = 0.28 if (phase == 2 and not _using_keyframe_pose) else 0.0
	_wpn_lerp_speed = 10.0
	_wpn_target_pos = Vector3(1.52, 1.55, -0.12)
	_wpn_target_rot_z = -18.0
	_wpn_target_scale = 0.88


func _set_sprint_stance() -> void:
	_set_boss_pose_sprite("idle")
	_target_squash_y = 0.98
	_target_crouch = -0.04
	_target_lean_x = 0.08
	_target_twist = -0.08
	_target_roll_rad = deg_to_rad(13.0 * _circle_dir) if (phase == 2 and not _using_keyframe_pose) else 0.0
	_target_hover_y = 0.36 if (phase == 2 and not _using_keyframe_pose) else 0.0
	_wpn_lerp_speed = 11.0
	_wpn_target_pos = Vector3(1.58, 1.38, -0.14)
	_wpn_target_rot_z = -38.0
	_wpn_target_scale = 0.88


func _trigger_glint_flare(tint: Color) -> void:
	if not _glint_sprite:
		return
	_glint_sprite.modulate = Color(tint.r * 1.85, tint.g * 1.85, tint.b * 1.85, 1.0)
	_glint_sprite.scale = Vector3.ONE * 0.65
	var tw := create_tween().set_parallel(true)
	tw.tween_property(_glint_sprite, "scale", Vector3.ONE * 2.85, 0.30).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
	tw.tween_property(_glint_sprite, "modulate:a", 0.0, 0.34).set_delay(0.08)


func _trigger_kanji_flash() -> void:
	if not _kanji_sprite:
		return
	_kanji_sprite.modulate = Color(1.0, 0.12, 0.14, 1.0)
	_kanji_sprite.scale = Vector3.ONE * 1.65
	var tw := create_tween().set_parallel(true)
	tw.tween_property(_kanji_sprite, "scale", Vector3.ONE * 0.95, 0.25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(_kanji_sprite, "modulate:a", 0.0, 0.45).set_delay(0.38)


func _trigger_sweep_floor_warning() -> void:
	if not _sweep_warning_ring or not (_sweep_warning_ring.material_override is StandardMaterial3D):
		return
	var smat := _sweep_warning_ring.material_override as StandardMaterial3D
	_sweep_warning_ring.scale = Vector3.ONE * 0.32
	smat.albedo_color.a = 0.85
	var tw := create_tween().set_parallel(true)
	tw.tween_property(_sweep_warning_ring, "scale", Vector3.ONE * 1.15, 0.62).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_property(smat, "albedo_color:a", 0.0, 0.35).set_delay(0.38)


func _clamp_to_arena() -> void:
	var flat := Vector2(global_position.x, global_position.z)
	if flat.length() > ARENA_RADIUS:
		flat = flat.normalized() * ARENA_RADIUS
		global_position.x = flat.x
		global_position.z = flat.y


func _update_visual_rig(delta: float) -> void:
	# Orient weapon rig cleanly to match Y-Billboard plane facing camera!
	var cam := camera_ref if is_instance_valid(camera_ref) else get_viewport().get_camera_3d()
	if _weapon_billboard and is_instance_valid(cam):
		var cam_flat := Vector3(cam.global_position.x, global_position.y, cam.global_position.z)
		if cam_flat.distance_squared_to(global_position) > 0.01:
			# look_at aligns -Z toward cam_flat; rotate 180° around Y so +Z points cleanly toward camera!
			_weapon_billboard.look_at(cam_flat, Vector3.UP)
			_weapon_billboard.rotate_y(PI)

	# Smoothly interpolate weapon position, rotation, scale + subtle living idle bob
	if _weapon_pivot:
		var bob := sin(Time.get_ticks_msec() * 0.0045) * 0.09
		var goal_pos := _wpn_target_pos + Vector3(0.0, bob, 0.0)
		var k := minf(1.0, delta * _wpn_lerp_speed)
		_weapon_pivot.position = _weapon_pivot.position.lerp(goal_pos, k)
		_weapon_pivot.rotation_degrees.z = lerpf(_weapon_pivot.rotation_degrees.z, _wpn_target_rot_z, k)
		var sc := lerpf(_weapon_pivot.scale.x, _wpn_target_scale, k)
		_weapon_pivot.scale = Vector3.ONE * sc

	# Smoothly push proportion-safe shader parameters + P2 supernatural hover/tilt kinematics!
	if _body_mat:
		var sk := minf(1.0, delta * 12.0)
		_cur_squash_y = lerpf(_cur_squash_y, _target_squash_y, sk)
		_cur_lean_x = lerpf(_cur_lean_x, _target_lean_x, sk)
		_cur_crouch = lerpf(_cur_crouch, _target_crouch, sk)
		_cur_twist = lerpf(_cur_twist, _target_twist, sk)

		# Live hovering bob & directional banking in Phase 2 (so P2 glides like a supernatural nightmare boss!)
		var dynamic_roll := _target_roll_rad
		var dynamic_hover := _target_hover_y
		if phase == 2 and not _using_keyframe_pose and state != State.STAGGERED and state != State.DEAD:
			dynamic_hover += sin(Time.get_ticks_msec() * 0.0042) * 0.14
			if state == State.IDLE_CIRCLE:
				dynamic_roll += deg_to_rad(8.5 * _circle_dir)
			_p2_aura_timer -= delta
			if _p2_aura_timer <= 0.0 and _walk_amount > 0.25:
				_p2_aura_timer = 0.28
				var acc2: Color = boss_data.get("accent_p2", Color(0.5, 0.2, 0.9))
				SlashVfx3D.spawn_afterimage(get_parent(), global_position + Vector3(0, dynamic_hover, 0), _active_tex, 3.65, Color(acc2.r, acc2.g, acc2.b, 0.34))

		_cur_roll_rad = lerpf(_cur_roll_rad, dynamic_roll, sk)
		_cur_hover_y = lerpf(_cur_hover_y, dynamic_hover, sk)
		_hit_shake = maxf(0.0, _hit_shake - delta * 1.1)

		_body_mat.set_shader_parameter("walk_phase", _walk_phase)
		_body_mat.set_shader_parameter("walk_amount", _walk_amount)
		_body_mat.set_shader_parameter("squash_y", _cur_squash_y)
		_body_mat.set_shader_parameter("lean_x", _cur_lean_x)
		_body_mat.set_shader_parameter("crouch_offset", _cur_crouch)
		_body_mat.set_shader_parameter("torso_twist", _cur_twist)
		_body_mat.set_shader_parameter("roll_rad", _cur_roll_rad)
		_body_mat.set_shader_parameter("hover_y", _cur_hover_y)
		_body_mat.set_shader_parameter("flip_x", _strike_flip_x)
		_body_mat.set_shader_parameter("vel_sway", _cur_vel_sway)
		_body_mat.set_shader_parameter("hit_shake", _hit_shake)

		if state != State.HEAL_CHANNEL:
			_flash_amount = maxf(0.0, _flash_amount - delta * 4.5)
			_body_mat.set_shader_parameter("flash_amount", _flash_amount)

	if _ground_ring:
		_ground_ring.rotate_y(delta * (0.45 if phase == 1 else 1.25))

	if _deathblow_orb and _deathblow_orb.material_override is StandardMaterial3D:
		var dmat := _deathblow_orb.material_override as StandardMaterial3D
		if is_deathblow_ready():
			dmat.albedo_color.a = 0.68 + 0.32 * sin(Time.get_ticks_msec() * 0.018)
			var s := 1.0 + 0.25 * sin(Time.get_ticks_msec() * 0.018)
			_deathblow_orb.scale = Vector3.ONE * s
		else:
			dmat.albedo_color.a = 0.0
