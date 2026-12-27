class_name PlayerController
extends Node3D
## Hakimi (Starlight Katana Catgirl) — Over-the-shoulder 3D arena controller implementing all 5 Sekiro feel laws.

signal stats_updated(hp: float, max_hp: float, posture: float, max_posture: float, flasks: int)
signal parry_triggered(is_perfect: bool, world_pos: Vector3)
signal deathblow_triggered(world_pos: Vector3)
signal deathblow_detonated(world_pos: Vector3)
signal combat_callout(text: String, color: Color)
signal player_died

enum State {
	IDLE_MOVE,
	CHARGE_IAI,
	ATTACK_STARTUP,
	ATTACK_ACTIVE,
	ATTACK_RECOVERY,
	DODGE,
	HEAL,
	STUNNED,
	DEATHBLOW,
	DEAD,
}

const ARENA_RADIUS: float = 12.2
const MIN_BOSS_DIST: float = 2.35
const MOVE_SPEED: float = 6.8
const DODGE_SPEED: float = 14.8
const JUMP_VELOCITY: float = 10.6
const GRAVITY: float = 29.0
const MAX_POSTURE: float = 100.0

var boss_target: Node3D
var camera_ref: Camera3D
var controls_locked: bool = false

var hp: float = GameManager.PLAYER_MAX_HP
var max_hp: float = GameManager.PLAYER_MAX_HP
var posture: float = 0.0
var flasks: int = 3

var state: State = State.IDLE_MOVE
var _state_timer: float = 0.0
var _state_elapsed_ms: int = 0
var _combo_step: int = 0
var _combo_reset_timer: float = 0.0
var _attack_hit_done: bool = false

# Vertical physics (jump & head stomp)
var _vel_y: float = 0.0
var _is_airborne: bool = false
var _stomp_used_this_jump: bool = false

# Dodge & Guard/Parry windows (ms timestamps)
var _dodge_dir: Vector3 = Vector3.RIGHT
var _iframe_end_msec: int = 0
var _parry_window_end_msec: int = 0
var _last_parry_press_msec: int = 0
var _parry_spam_level: int = 0
var _parry_chain_count: int = 0
var _parry_chain_expire_msec: int = 0
var _is_guarding: bool = false
var _afterimage_cd: float = 0.0
var _heal_applied: bool = false
var _clash_knockback_vel: Vector3 = Vector3.ZERO

# 150ms Input Buffer
var _buffered_action: String = ""
var _buffered_expire_msec: int = 0

# Visual layered Billboard rig
var _body_mesh: MeshInstance3D
var _body_mat: ShaderMaterial
var _weapon_pivot: Node3D
var _weapon_sprite: Sprite3D
var _guard_ring: MeshInstance3D

var _tex_idle: Texture2D
var _tex_walk_01: Texture2D
var _tex_walk_02: Texture2D
var _tex_run_fwd_01: Texture2D
var _tex_run_fwd_02: Texture2D
var _tex_run_back_01: Texture2D
var _tex_run_back_02: Texture2D
var _tex_strafe_left: Texture2D
var _tex_strafe_left_02: Texture2D
var _tex_strafe_right: Texture2D
var _tex_strafe_right_02: Texture2D
var _tex_parry: Texture2D
var _tex_heal: Texture2D
var _tex_attack: Texture2D
var _tex_attack_02: Texture2D
var _tex_attack_03: Texture2D
var _tex_hurt: Texture2D
var _tex_dodge: Texture2D
var _tex_jump: Texture2D
var _tex_deathblow: Texture2D
var _tex_victory_turn: Texture2D
var _tex_weapon: Texture2D
var _counter_window_end_msec: int = 0
var _stun_immune_until_msec: int = 0
var _is_counter_slash: bool = false
var _is_iai_heavy: bool = false
var _attack_hold_time: float = 0.0
var _walk_step_timer: float = 0.0
var _walk_frame_idx: int = 0
var _deathblow_stage: int = 0
var _deathblow_origin_pos: Vector3 = Vector3.ZERO
var _deathblow_boss_pos: Vector3 = Vector3.ZERO
var _db_dash_start: Vector3 = Vector3.ZERO
var _db_dash_end: Vector3 = Vector3.ZERO
var _db_dash_t: float = 1.0
var _db_dash_dur: float = 0.18
var _db_ghost_cd: float = 0.0
var _db_dash_tint: Color = Color(0.75, 0.55, 1.0, 0.72)
var _last_strafe_input: float = 0.0
var _last_fwd_input: float = 0.0
var _move_flip_x: float = 1.0
var _greedy_stun_lock_ms: int = 0
var _current_tex: Texture2D
var _flash_amount: float = 0.0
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
var _walk_phase: float = 0.0
var _walk_amount: float = 0.0
var _cur_vel_sway: float = 0.0
var _hit_shake: float = 0.0
var _lunge_vel: Vector3 = Vector3.ZERO
var _move_vel: Vector3 = Vector3.ZERO


func _ready() -> void:
	_load_textures()
	_build_visual_rig()


func init_for_stage(boss: Node3D, cam: Camera3D) -> void:
	boss_target = boss
	camera_ref = cam
	hp = GameManager.player_hp
	flasks = GameManager.player_flasks
	posture = 0.0
	state = State.IDLE_MOVE
	controls_locked = false
	_state_timer = 0.0
	_state_elapsed_ms = 0
	_vel_y = 0.0
	_move_vel = Vector3.ZERO
	_lunge_vel = Vector3.ZERO
	_clash_knockback_vel = Vector3.ZERO
	_is_airborne = false
	_stomp_used_this_jump = false
	_is_guarding = false
	_is_iai_heavy = false
	_is_counter_slash = false
	_attack_hold_time = 0.0
	_parry_window_end_msec = 0
	_iframe_end_msec = 0
	_counter_window_end_msec = 0
	_stun_immune_until_msec = 0
	_combo_step = 0
	_buffered_action = ""
	_set_body_texture(_tex_idle)
	stats_updated.emit(hp, max_hp, posture, MAX_POSTURE, flasks)


func _load_textures() -> void:
	_tex_idle = GameConfig.load_texture_safe("res://assets/sprites/hakimi/ref_hakimi_ots_idle.png", "res://assets/sprites/hakimi/ref_hakimi_back_apose.png")
	_tex_walk_01 = GameConfig.load_texture_safe("res://assets/sprites/hakimi/act_hakimi_walk_01.png")
	_tex_walk_02 = GameConfig.load_texture_safe("res://assets/sprites/hakimi/act_hakimi_walk_02.png")
	# Pre-wired dedicated straight-forward (rear view) & straight-backward (front view) sprint frames!
	_tex_run_fwd_01 = GameConfig.load_texture_safe("res://assets/sprites/hakimi/act_hakimi_run_fwd_01.png")
	_tex_run_fwd_02 = GameConfig.load_texture_safe("res://assets/sprites/hakimi/act_hakimi_run_fwd_02.png")
	_tex_run_back_01 = GameConfig.load_texture_safe("res://assets/sprites/hakimi/act_hakimi_run_back_01.png")
	_tex_run_back_02 = GameConfig.load_texture_safe("res://assets/sprites/hakimi/act_hakimi_run_back_02.png")
	_tex_strafe_left = GameConfig.load_texture_safe("res://assets/sprites/hakimi/act_hakimi_strafe_left.png")
	_tex_strafe_left_02 = GameConfig.load_texture_safe("res://assets/sprites/hakimi/act_hakimi_strafe_left_02.png")
	_tex_strafe_right = GameConfig.load_texture_safe("res://assets/sprites/hakimi/act_hakimi_strafe_right.png")
	_tex_strafe_right_02 = GameConfig.load_texture_safe("res://assets/sprites/hakimi/act_hakimi_strafe_right_02.png")
	_tex_parry = GameConfig.load_texture_safe("res://assets/sprites/hakimi/act_hakimi_parry.png", "res://assets/sprites/hakimi/ref_hakimi_ots_idle.png")
	_tex_heal = GameConfig.load_texture_safe("res://assets/sprites/hakimi/act_hakimi_heal.png", "res://assets/sprites/hakimi/ref_hakimi_ots_idle.png")
	_tex_attack = GameConfig.load_texture_safe("res://assets/sprites/hakimi/act_hakimi_attack_01.png", "res://assets/sprites/hakimi/ref_hakimi_ots_idle.png")
	_tex_attack_02 = GameConfig.load_texture_safe("res://assets/sprites/hakimi/act_hakimi_attack_02.png", "res://assets/sprites/hakimi/act_hakimi_attack_01.png")
	# Pre-wired bonus frames (auto-activate the moment user drops act_hakimi_attack_03 / act_hakimi_hurt!)
	_tex_attack_03 = GameConfig.load_texture_safe("res://assets/sprites/hakimi/act_hakimi_attack_03.png", "res://assets/sprites/hakimi/act_hakimi_attack_01.png")
	_tex_hurt = GameConfig.load_texture_safe("res://assets/sprites/hakimi/act_hakimi_hurt.png", "res://assets/sprites/hakimi/act_hakimi_dodge.png")
	_tex_dodge = GameConfig.load_texture_safe("res://assets/sprites/hakimi/act_hakimi_dodge.png", "res://assets/sprites/hakimi/ref_hakimi_ots_idle.png")
	_tex_jump = GameConfig.load_texture_safe("res://assets/sprites/hakimi/act_hakimi_jump.png", "res://assets/sprites/hakimi/act_hakimi_dodge.png")
	_tex_deathblow = GameConfig.load_texture_safe("res://assets/sprites/hakimi/act_hakimi_deathblow.png", "res://assets/sprites/hakimi/act_hakimi_attack_01.png")
	# Dedicated smug turn-back pose (auto-loads act_hakimi_victory_turn.png once drawn, smoothly uses front ref_hakimi_apose.png right now!)
	_tex_victory_turn = GameConfig.load_texture_safe("res://assets/sprites/hakimi/act_hakimi_victory_turn.png", "res://assets/sprites/hakimi/ref_hakimi_apose.png")
	_tex_weapon = GameConfig.load_texture_safe("res://assets/sprites/hakimi/wpn_starlight_katana.png")


func _build_visual_rig() -> void:
	_body_mesh = MeshInstance3D.new()
	var qm := QuadMesh.new()
	var height_m := 2.35
	var aspect := 0.72
	if _tex_idle:
		var s := _tex_idle.get_size()
		aspect = s.x / maxf(1.0, s.y)
	qm.size = Vector2(height_m * aspect, height_m)
	qm.center_offset = Vector3(0.0, height_m * 0.5, 0.0)
	qm.subdivide_width = 16
	qm.subdivide_depth = 24
	_body_mesh.mesh = qm

	_body_mat = ShaderMaterial.new()
	_body_mat.shader = load("res://assets/shaders/billboard_combat.gdshader")
	_body_mat.render_priority = 1
	_body_mat.set_shader_parameter("albedo_tex", _tex_idle)
	_body_mat.set_shader_parameter("breathe_speed", 2.9)
	_body_mat.set_shader_parameter("breathe_amp", 0.026)
	_body_mat.set_shader_parameter("y_billboard", true)
	_body_mesh.material_override = _body_mat
	add_child(_body_mesh)
	_current_tex = _tex_idle

	# Independent Starlight Katana energy overlay for dynamic combo swings
	_weapon_pivot = Node3D.new()
	_weapon_pivot.position = Vector3(0.42, 1.28, -0.15)
	add_child(_weapon_pivot)

	_weapon_sprite = Sprite3D.new()
	_weapon_sprite.texture = _tex_weapon
	_weapon_sprite.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
	_weapon_sprite.pixel_size = 0.0022
	_weapon_sprite.modulate = Color(1.0, 0.92, 1.0, 0.0) # Fades in vibrantly during attack swings!
	_weapon_sprite.shaded = false
	_weapon_pivot.add_child(_weapon_sprite)

	# Ground shadow / position ring
	var shadow := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.62
	cm.bottom_radius = 0.62
	cm.height = 0.02
	shadow.mesh = cm
	var smat := StandardMaterial3D.new()
	smat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	smat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	smat.albedo_color = Color(0.05, 0.03, 0.12, 0.55)
	shadow.material_override = smat
	shadow.position = Vector3(0.0, 0.02, 0.0)
	add_child(shadow)

	# Guard stance subtle aura ring
	_guard_ring = MeshInstance3D.new()
	var gqm := QuadMesh.new()
	gqm.size = Vector2(1.6, 1.6)
	_guard_ring.mesh = gqm
	var gmat := StandardMaterial3D.new()
	gmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	gmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	gmat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	gmat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	gmat.albedo_texture = GameConfig.load_texture_safe("res://assets/sprites/vfx/vfx_magic_ring.png")
	gmat.albedo_color = Color(0.85, 0.65, 1.0, 0.0)
	_guard_ring.material_override = gmat
	_guard_ring.position = Vector3(0.0, 1.25, -0.3)
	add_child(_guard_ring)


func _set_body_texture(tex: Texture2D) -> void:
	if tex == null or tex == _current_tex:
		return
	_current_tex = tex
	if _body_mat:
		_body_mat.set_shader_parameter("albedo_tex", tex)
	if _body_mesh and _body_mesh.mesh is QuadMesh:
		var qm := _body_mesh.mesh as QuadMesh
		var s := tex.get_size()
		var aspect := s.x / maxf(1.0, s.y)
		var h := 2.35
		# Compensate cropped height for wide/low hunched 2D side-scroller sprint poses so head & torso stay 1:1 scale!
		var is_sprint_tex := (
			tex == _tex_walk_01 or tex == _tex_walk_02
			or tex == _tex_run_fwd_01 or tex == _tex_run_fwd_02
			or tex == _tex_run_back_01 or tex == _tex_run_back_02
			or tex == _tex_strafe_left or tex == _tex_strafe_left_02
			or tex == _tex_strafe_right or tex == _tex_strafe_right_02
		)
		if is_sprint_tex and aspect > 0.78:
			h = clampf(2.38 - (aspect - 0.72) * 0.92, 1.84, 2.22)
		qm.size = Vector2(h * aspect, h)
		qm.center_offset = Vector3(0.0, h * 0.5, 0.0)
	# Crisp organic pose-change micro-impulse so frame switches feel silky & alive!
	_cur_squash_y = lerpf(_cur_squash_y, 1.03, 0.45)


func _input(event: InputEvent) -> void:
	## Frame-0 priority combat input capture (zero UI latency!)
	if state == State.DEAD or controls_locked:
		return

	if event.is_action_pressed("parry"):
		_handle_parry_press()
	elif event.is_action_pressed("dodge"):
		_queue_or_execute("dodge")
	elif event.is_action_pressed("attack"):
		_queue_or_execute("attack")
	elif event.is_action_pressed("jump"):
		_queue_or_execute("jump")
	elif event.is_action_pressed("heal"):
		_queue_or_execute("heal")
	elif event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_Q:
		_queue_or_execute("iai_heavy")


func _handle_parry_press() -> void:
	var cfg := GameConfig.get_difficulty_data()
	var base_window_ms := int(cfg["parry_window_ms"])
	var now := Time.get_ticks_msec()
	# Sekiro parry spam decay: rapid blind mashing trims window, resets on clean rhythm or successful parry!
	if now - _last_parry_press_msec < 380:
		_parry_spam_level = mini(2, _parry_spam_level + 1)
	else:
		_parry_spam_level = 0
	_last_parry_press_msec = now
	var decay_mult := 1.0 if _parry_spam_level == 0 else (0.72 if _parry_spam_level == 1 else 0.52)
	var window_ms := int(round(float(base_window_ms) * decay_mult))

	# Rule 2: Zero-delay Parry cancel during first 100ms of attack startup, attack recovery, OR emergency out of hitstun!
	# (Respects _greedy_stun_lock_ms when punished by Boss's Perfect Deflect!)
	var stun_parry_ready := (state == State.STUNNED and _state_elapsed_ms >= maxi(50, _greedy_stun_lock_ms))
	var can_cancel_now := (
		state == State.IDLE_MOVE
		or (state == State.ATTACK_STARTUP and _state_elapsed_ms <= GameConfig.ATTACK_CANCEL_EARLY_MS)
		or state == State.ATTACK_RECOVERY
		or stun_parry_ready
	)
	if can_cancel_now:
		_cancel_to_parry(window_ms)
	else:
		_buffer_action("parry")


func _cancel_to_parry(window_ms: int) -> void:
	state = State.IDLE_MOVE
	_is_guarding = true
	_parry_window_end_msec = Time.get_ticks_msec() + window_ms
	_set_body_texture(_tex_parry)
	AudioManager.play_sfx("sword_swing_02", 0.08, -7.0)
	_set_shader_squash(1.06, -0.06)


func _queue_or_execute(action_name: String) -> void:
	if _try_execute_action(action_name):
		_buffered_action = ""
	else:
		_buffer_action(action_name)


func _buffer_action(action_name: String) -> void:
	_buffered_action = action_name
	_buffered_expire_msec = Time.get_ticks_msec() + GameConfig.INPUT_BUFFER_MS


func _try_execute_action(action_name: String) -> bool:
	var can_cancel_attack := (
		(state == State.ATTACK_STARTUP and _state_elapsed_ms <= GameConfig.ATTACK_CANCEL_EARLY_MS)
		or state == State.ATTACK_RECOVERY
		or (state == State.STUNNED and _state_elapsed_ms >= maxi(50, _greedy_stun_lock_ms + 80))
	)

	match action_name:
		"parry":
			if state == State.IDLE_MOVE or can_cancel_attack:
				_cancel_to_parry(int(GameConfig.get_difficulty_data()["parry_window_ms"]))
				return true
		"dodge":
			if state == State.IDLE_MOVE or can_cancel_attack or (state == State.HEAL and _state_elapsed_ms >= 200):
				_start_dodge()
				return true
		"attack":
			if state == State.IDLE_MOVE or state == State.ATTACK_RECOVERY:
				_start_attack()
				return true
		"iai_heavy":
			if state == State.IDLE_MOVE or state == State.ATTACK_RECOVERY:
				_start_iai_charge()
				return true
		"jump":
			if _is_airborne and not _stomp_used_this_jump and is_instance_valid(boss_target):
				var flat_dist := Vector2(global_position.x - boss_target.global_position.x, global_position.z - boss_target.global_position.z).length()
				if flat_dist <= 4.1:
					_execute_head_stomp()
					return true
			if not _is_airborne and (state == State.IDLE_MOVE or state == State.ATTACK_RECOVERY):
				_start_jump()
				return true
		"heal":
			if state == State.IDLE_MOVE and not _is_airborne and flasks > 0 and hp < max_hp - 0.5:
				_start_heal()
				return true
	return false


func _start_attack() -> void:
	# Check Posture Break Deathblow (忍杀处决)!
	if is_instance_valid(boss_target) and boss_target.has_method("is_deathblow_ready") and boss_target.is_deathblow_ready():
		var dist := global_position.distance_to(boss_target.global_position)
		if dist <= 4.8:
			_execute_deathblow()
			return

	_is_guarding = false
	_is_counter_slash = Time.get_ticks_msec() <= _counter_window_end_msec
	_counter_window_end_msec = 0
	if _is_counter_slash:
		_combo_step = 1
		state = State.ATTACK_STARTUP
		_state_timer = 0.08 # Crisp Sekiro Deflect Counter-Slash!
	else:
		# Clean, crisp 2-hit Left <-> Right alternating slash (never clutters screen or overshadows Boss!)
		_combo_step = 1 if _combo_step != 1 else 2
		state = State.ATTACK_STARTUP
		_state_timer = 0.145
	_combo_reset_timer = 0.90
	_state_elapsed_ms = 0
	_attack_hit_done = false
	# Crisp anticipation coil before bursting into wide katana slash!
	_set_body_texture(_tex_parry)
	_cur_squash_y = 0.95
	_target_squash_y = 0.96
	_target_crouch = -0.06
	_target_lean_x = 0.14 if _combo_step != 2 else -0.14
	_target_twist = -0.16 if _combo_step != 2 else 0.16
	AudioManager.play_sword_swing(_combo_step)


func _start_iai_charge() -> void:
	## Dedicated Heavy Skill: Starlight Iai Draw Slash (Press Q or Hold LMB!)
	_is_guarding = false
	_is_iai_heavy = true
	_is_counter_slash = false
	state = State.CHARGE_IAI
	_state_timer = 0.34
	_state_elapsed_ms = 0
	_set_body_texture(_tex_parry)
	_target_squash_y = 0.94
	_target_crouch = -0.10
	_target_lean_x = -0.12
	AudioManager.play_sfx("glint_telegraph", 0.04, 1.0)
	_flash_amount = 0.55
	if _body_mat:
		_body_mat.set_shader_parameter("flash_color", Color(0.82, 0.55, 1.0, 1.0))
	combat_callout.emit("星 光 居 合 · 蓄 势 !", Color(0.84, 0.65, 1.0))


func _execute_deathblow() -> void:
	## 7-Beat "Starlight Phantom Domain" Ultimate Execution (3.35s) — Smooth high-speed dashes,
	## spinning floor Starlight Seal, curved anime crescents, aerial Starfall slam, smug turn-back detonation!
	state = State.DEATHBLOW
	_state_timer = 3.35
	_state_elapsed_ms = 0
	_deathblow_stage = 0
	_db_dash_t = 1.0
	_is_guarding = false
	_deathblow_origin_pos = global_position
	_deathblow_boss_pos = boss_target.global_position if is_instance_valid(boss_target) else global_position + Vector3(0, 0, -2.5)
	_set_body_texture(_tex_deathblow)
	_set_shader_squash(1.03, 0.10)

	if is_instance_valid(boss_target):
		boss_target.ai_paused = true
		if boss_target.has_method("set_executing"):
			boss_target.set_executing(true)
		SlashVfx3D.spawn_afterimage(get_parent(), _deathblow_origin_pos, _tex_parry, 2.35, Color(0.65, 0.85, 1.0, 0.65))
		SlashVfx3D.spawn_starlight_domain(get_parent(), _deathblow_boss_pos, 3.2)

	Engine.time_scale = 0.86
	GameManager.total_deathblows += 1
	AudioManager.play_sfx("glint_telegraph", 0.02, 2.5)
	deathblow_triggered.emit(_deathblow_boss_pos + Vector3(0.0, 1.65, 0.0))
	combat_callout.emit("星 穹 绝 影 · 忍 殺 !", Color(0.85, 0.72, 1.0))


func _start_db_dash(from_p: Vector3, to_p: Vector3, dur: float, tex: Texture2D, tint: Color) -> void:
	global_position = from_p
	_db_dash_start = from_p
	_db_dash_end = to_p
	_db_dash_t = 0.0
	_db_dash_dur = maxf(0.08, dur)
	_db_ghost_cd = 0.0
	_db_dash_tint = tint
	_set_body_texture(tex)


func _start_dodge() -> void:
	_is_guarding = false
	state = State.DODGE
	_state_timer = 0.26
	_state_elapsed_ms = 0
	var iframe_ms := int(GameConfig.get_difficulty_data()["dodge_iframe_ms"])
	_iframe_end_msec = Time.get_ticks_msec() + iframe_ms

	var move_dir := _get_camera_projected_move_dir()
	if move_dir.length_squared() > 0.01:
		_dodge_dir = move_dir.normalized()
	else:
		# Default quick sidestep right relative to camera
		_dodge_dir = _get_camera_right_flat()

	_afterimage_cd = 0.0
	_set_body_texture(_tex_dodge)
	_target_squash_y = 0.96
	_target_crouch = -0.08
	_target_lean_x = 0.14
	_target_twist = 0.12
	AudioManager.play_sfx("dodge_whoosh", 0.07, -1.0)


func _start_jump() -> void:
	_is_guarding = false
	_is_airborne = true
	_stomp_used_this_jump = false
	_vel_y = JUMP_VELOCITY
	_set_body_texture(_tex_jump)
	_set_shader_squash(1.04, 0.0)
	AudioManager.play_sfx("dodge_whoosh", 0.12, -4.0)


func _execute_head_stomp() -> void:
	_stomp_used_this_jump = true
	_vel_y = JUMP_VELOCITY * 0.88
	var away := (global_position - boss_target.global_position)
	away.y = 0.0
	if away.length_squared() > 0.01:
		global_position += away.normalized() * 1.15
	AudioManager.play_sfx("stomp_kick", 0.05, 1.5)
	GameManager.trigger_hitstop(45, 0.05)

	var stomp_pos := boss_target.global_position + Vector3(0.0, 2.3, 0.0)
	SlashVfx3D.spawn_parry_sparks(get_parent(), stomp_pos, true, Color(0.85, 0.65, 1.0))
	boss_target.receive_player_hit(10.0, 32.0, true)
	combat_callout.emit("踩 头 踏 击 !", Color(0.75, 0.90, 1.0))


func _start_heal() -> void:
	_is_guarding = false
	state = State.HEAL
	_state_timer = 0.58
	_state_elapsed_ms = 0
	_heal_applied = false
	_set_body_texture(_tex_heal)
	AudioManager.play_sfx("heal_drink", 0.03, 0.5)


func _physics_process(delta: float) -> void:
	if state == State.DEAD:
		return
	if controls_locked:
		_update_visual_polish(delta)
		return

	_state_elapsed_ms += int(delta * 1000.0)
	_combo_reset_timer = maxf(0.0, _combo_reset_timer - delta)
	if _combo_reset_timer <= 0.0 and state == State.IDLE_MOVE:
		_combo_step = 0

	# Hold Left-Click for 0.32s during idle/recovery to trigger Starlight Iai Heavy Slash!
	if Input.is_action_pressed("attack") and (state == State.IDLE_MOVE or state == State.ATTACK_RECOVERY):
		_attack_hold_time += delta
		if _attack_hold_time >= 0.34:
			_attack_hold_time = 0.0
			_start_iai_charge()
	else:
		_attack_hold_time = 0.0

	# Damped clash micro-knockback & slash step-in velocity for tangible swordplay weight
	if _clash_knockback_vel.length_squared() > 0.001:
		global_position += _clash_knockback_vel * delta
		_clash_knockback_vel = _clash_knockback_vel.lerp(Vector3.ZERO, minf(1.0, delta * 15.0))
	if _lunge_vel.length_squared() > 0.001:
		global_position += _lunge_vel * delta
		_lunge_vel = _lunge_vel.lerp(Vector3.ZERO, minf(1.0, delta * 14.0))

	# Check buffered input (150ms)
	if _buffered_action != "":
		if Time.get_ticks_msec() <= _buffered_expire_msec:
			if _try_execute_action(_buffered_action):
				_buffered_action = ""
		else:
			_buffered_action = ""

	# Guard hold & crisp 4-directional locomotion (Forward charge / Backpedal / Left sprint / Right sprint!)
	if state == State.IDLE_MOVE:
		_is_guarding = Input.is_action_pressed("parry")
		if _is_airborne:
			_move_flip_x = 1.0
			_set_body_texture(_tex_jump)
		elif _is_guarding:
			_move_flip_x = 1.0
			_set_body_texture(_tex_parry)
		elif _walk_amount > 0.14:
			_walk_step_timer -= delta
			if _walk_step_timer <= 0.0:
				_walk_step_timer = 0.135
				_walk_frame_idx = (_walk_frame_idx + 1) % 2
				SlashVfx3D.spawn_footstep_dust(get_parent(), global_position)

			var w1 := _tex_walk_01 if _tex_walk_01 != null else _tex_idle
			var abs_s := absf(_last_strafe_input)
			var abs_f := absf(_last_fwd_input)

			if abs_s >= abs_f * 0.88 and _last_strafe_input < -0.35 and _tex_strafe_left != null:
				# Pure / diagonal LEFT: dedicated 2D side-scroller hunched left sprint!
				_move_flip_x = 1.0
				var sl2 := _tex_strafe_left_02 if _tex_strafe_left_02 != null else w1
				_set_body_texture(_tex_strafe_left if _walk_frame_idx == 0 else sl2)
			elif abs_s >= abs_f * 0.88 and _last_strafe_input > 0.35 and _tex_strafe_right != null:
				# Pure / diagonal RIGHT: dedicated 2D side-scroller hunched right sprint!
				_move_flip_x = 1.0
				var sr2 := _tex_strafe_right_02 if _tex_strafe_right_02 != null else w1
				_set_body_texture(_tex_strafe_right if _walk_frame_idx == 0 else sr2)
			elif _last_fwd_input < -0.25:
				# BACKWARD (S): Dedicated front-facing sprint toward camera once drawn, else clean non-flipping tactical backpedal!
				_move_flip_x = 1.0
				if _tex_run_back_01 != null:
					var rb2 := _tex_run_back_02 if _tex_run_back_02 != null else _tex_run_back_01
					_set_body_texture(_tex_run_back_01 if _walk_frame_idx == 0 else rb2)
				else:
					_set_body_texture(_tex_dodge if _walk_frame_idx == 0 else _tex_parry)
			else:
				# FORWARD (W): Dedicated pure rear-view sprint once drawn, else clean non-flipping walk_01 <-> walk_02 (no sword hand-swap!)
				_move_flip_x = 1.0
				if _tex_run_fwd_01 != null:
					var rf2 := _tex_run_fwd_02 if _tex_run_fwd_02 != null else _tex_run_fwd_01
					_set_body_texture(_tex_run_fwd_01 if _walk_frame_idx == 0 else rf2)
				else:
					var w2 := _tex_walk_02 if _tex_walk_02 != null else w1
					_set_body_texture(w1 if _walk_frame_idx == 0 else w2)
		else:
			_move_flip_x = 1.0
			_set_body_texture(_tex_idle)
	else:
		_is_guarding = false
		_move_flip_x = 1.0

	# Posture natural recovery (slower while guarding, faster when idle)
	var posture_regen := 10.0 if _is_guarding else 22.0
	if posture > 0.0:
		posture = maxf(0.0, posture - posture_regen * delta)
		stats_updated.emit(hp, max_hp, posture, MAX_POSTURE, flasks)

	# State machine update
	var move_spd := 0.0
	var strafe_val := 0.0
	match state:
		State.IDLE_MOVE:
			var mv := _process_movement(delta)
			move_spd = mv.x
			strafe_val = mv.y
			_target_squash_y = 0.96 if _is_guarding else 1.0
			_target_crouch = -0.06 if _is_guarding else 0.0
			_target_twist = -0.18 if _is_guarding else 0.0
			_target_lean_x = 0.0
			_target_roll_rad = 0.0
		State.CHARGE_IAI:
			_state_timer -= delta
			if _state_timer <= 0.0:
				_combo_step = 3
				_attack_hit_done = false
				_enter_attack_active()
		State.ATTACK_STARTUP:
			_state_timer -= delta
			if _state_timer <= 0.0:
				_enter_attack_active()
		State.ATTACK_ACTIVE:
			_state_timer -= delta
			if not _attack_hit_done:
				_attack_hit_done = true
				_perform_attack_hit()
			if _state_timer <= 0.0:
				_is_iai_heavy = false
				state = State.ATTACK_RECOVERY
				_state_timer = 0.28
				_state_elapsed_ms = 0
		State.ATTACK_RECOVERY:
			_state_timer -= delta
			_target_squash_y = 1.0
			_target_crouch = 0.0
			_target_twist = 0.0
			_target_lean_x = 0.0
			_target_roll_rad = 0.0
			if _state_timer <= 0.08:
				_set_body_texture(_tex_idle)
			if _state_timer <= 0.0:
				state = State.IDLE_MOVE
		State.DODGE:
			_state_timer -= delta
			global_position += _dodge_dir * DODGE_SPEED * delta
			move_spd = DODGE_SPEED
			strafe_val = _dodge_dir.dot(_get_camera_right_flat())
			_target_roll_rad = clampf(strafe_val * deg_to_rad(18.0), -0.34, 0.34)
			_target_crouch = -0.16
			_afterimage_cd -= delta
			if _afterimage_cd <= 0.0:
				_afterimage_cd = 0.052
				SlashVfx3D.spawn_afterimage(get_parent(), global_position, _current_tex, 2.35, Color(0.68, 0.45, 1.0, 0.55))
			if _state_timer <= 0.0:
				state = State.IDLE_MOVE
		State.HEAL:
			_state_timer -= delta
			if not _heal_applied and _state_elapsed_ms >= 380:
				_heal_applied = true
				flasks = maxi(0, flasks - 1)
				hp = minf(max_hp, hp + 55.0)
				GameManager.player_hp = hp
				GameManager.player_flasks = flasks
				_flash_amount = 0.55
				if _body_mat:
					_body_mat.set_shader_parameter("flash_color", Color(0.65, 0.92, 1.0, 1.0))
				combat_callout.emit("+55 HP", Color(0.55, 1.0, 0.78))
				stats_updated.emit(hp, max_hp, posture, MAX_POSTURE, flasks)
			if _state_timer <= 0.0:
				state = State.IDLE_MOVE
				_set_body_texture(_tex_idle)
		State.STUNNED:
			var real_dt := delta / maxf(0.05, Engine.time_scale)
			_state_timer -= real_dt
			if _state_timer <= 0.0:
				_greedy_stun_lock_ms = 0
				state = State.IDLE_MOVE
				_set_body_texture(_tex_idle)
		State.DEATHBLOW:
			# 7-Beat Starlight Phantom Ultimate Choreography (real-motion dashes + curved crescents + aerial slam + smug turn-back detonation!)
			var real_dt := delta / maxf(0.02, Engine.time_scale)
			_state_timer -= real_dt
			var real_ms := int((3.35 - _state_timer) * 1000.0)
			var b_pos := boss_target.global_position if is_instance_valid(boss_target) else _deathblow_boss_pos
			var base_dir := (_deathblow_origin_pos - b_pos)
			base_dir.y = 0.0
			base_dir = base_dir.normalized() if base_dir.length_squared() > 0.01 else Vector3.BACK
			var side_r := base_dir.cross(Vector3.UP).normalized()
			var chest := b_pos + Vector3(0.0, 1.62, 0.0)
			var r_dist := 3.45

			# Smooth real-motion dash interpolation + dense silk afterimage trail!
			if _db_dash_t < 1.0:
				_db_dash_t = minf(1.0, _db_dash_t + real_dt / _db_dash_dur)
				var ease_t := 1.0 - pow(1.0 - _db_dash_t, 3.0)
				global_position = _db_dash_start.lerp(_db_dash_end, ease_t)
				_db_ghost_cd -= real_dt
				if _db_ghost_cd <= 0.0:
					_db_ghost_cd = 0.036
					SlashVfx3D.spawn_afterimage(get_parent(), global_position, _current_tex, 2.35, _db_dash_tint)

			# Beat 1 (150ms): FRONT -> BACK high-speed flash-step crescent pierce!
			if _deathblow_stage == 0 and real_ms >= 150:
				_deathblow_stage = 1
				var p_start := b_pos + base_dir * r_dist
				var p_end := b_pos - base_dir * r_dist
				_start_db_dash(p_start, p_end, 0.19, _tex_deathblow, Color(0.55, 0.85, 1.0, 0.72))
				SlashVfx3D.spawn_crescent_trail(get_parent(), p_start + Vector3(0, 1.5, 0), p_end + Vector3(0, 1.6, 0), Color(0.52, 0.88, 1.0), -22.0, 2.15, false)
				SlashVfx3D.spawn_parry_sparks(get_parent(), chest, false, Color(1.0, 0.70, 0.25))
				if is_instance_valid(boss_target) and boss_target.has_method("trigger_deathblow_hit_reaction"):
					boss_target.trigger_deathblow_hit_reaction(false)
				AudioManager.play_sword_swing(1)
				AudioManager.play_sfx("parry_perfect_01", 0.04, 0.4)

			# Beat 2 (520ms): LEFT -> RIGHT sweeping starlight moon-crescent!
			elif _deathblow_stage == 1 and real_ms >= 520:
				_deathblow_stage = 2
				var p_start := b_pos - side_r * r_dist
				var p_end := b_pos + side_r * r_dist
				_start_db_dash(p_start, p_end, 0.19, _tex_attack, Color(0.82, 0.48, 1.0, 0.72))
				SlashVfx3D.spawn_crescent_trail(get_parent(), p_start + Vector3(0, 1.65, 0), p_end + Vector3(0, 1.45, 0), Color(0.84, 0.45, 1.0), 30.0, 2.25, true)
				SlashVfx3D.spawn_parry_sparks(get_parent(), chest, false, Color(1.0, 0.68, 0.22))
				if is_instance_valid(boss_target) and boss_target.has_method("trigger_deathblow_hit_reaction"):
					boss_target.trigger_deathblow_hit_reaction(false)
				AudioManager.play_sword_swing(2)
				AudioManager.play_sfx("parry_perfect_02", 0.04, 0.7)

			# Beat 3 (890ms): RIGHT -> LEFT reverse blazing golden slash!
			elif _deathblow_stage == 2 and real_ms >= 890:
				_deathblow_stage = 3
				var p_start := b_pos + side_r * r_dist
				var p_end := b_pos - side_r * r_dist
				_start_db_dash(p_start, p_end, 0.19, _tex_attack_02, Color(1.0, 0.78, 0.35, 0.74))
				SlashVfx3D.spawn_crescent_trail(get_parent(), p_start + Vector3(0, 1.45, 0), p_end + Vector3(0, 1.78, 0), Color(1.0, 0.80, 0.32), -34.0, 2.35, false)
				SlashVfx3D.spawn_parry_sparks(get_parent(), chest, false, Color(1.0, 0.72, 0.25))
				if is_instance_valid(boss_target) and boss_target.has_method("trigger_deathblow_hit_reaction"):
					boss_target.trigger_deathblow_hit_reaction(false)
				AudioManager.play_sword_swing(3)
				AudioManager.play_sfx("parry_perfect_03", 0.04, 1.0)

			# Beat 4 (1260ms): Aerial Starfall Leap Slam from above Boss + Floor Shockwave Ring!
			elif _deathblow_stage == 3 and real_ms >= 1260:
				_deathblow_stage = 4
				var sky_pos := b_pos - base_dir * 1.4 + Vector3(0.0, 2.85, 0.0)
				var land_pos := b_pos + base_dir * 1.9
				_start_db_dash(sky_pos, land_pos, 0.22, _tex_jump, Color(0.95, 0.38, 0.72, 0.78))
				SlashVfx3D.spawn_slash(get_parent(), chest + Vector3(0, 0.35, 0), base_dir, Color(0.95, 0.42, 1.0), 86.0, 2.55, false)
				SlashVfx3D.spawn_ground_shockwave(get_parent(), b_pos, Color(0.92, 0.50, 1.0), 5.6)
				SlashVfx3D.spawn_parry_sparks(get_parent(), chest, true, Color(1.0, 0.55, 0.20))
				if is_instance_valid(boss_target) and boss_target.has_method("trigger_deathblow_hit_reaction"):
					boss_target.trigger_deathblow_hit_reaction(true)
				AudioManager.play_sfx("stomp_kick", 0.03, 1.6)
				AudioManager.play_sfx("hit_flesh_01", 0.03, 1.8)

			# Beat 5 (1680ms): Flash-Step Return to Origin -> Heroic Front Close-Up Smug Cat Grin!
			elif _deathblow_stage == 4 and real_ms >= 1680:
				_deathblow_stage = 5
				_start_db_dash(global_position, _deathblow_origin_pos, 0.16, _tex_victory_turn, Color(0.88, 0.68, 1.0, 0.78))
				Engine.time_scale = 0.72
				AudioManager.play_sfx("glint_telegraph", 0.01, 2.4)

			# Beat 6 (2120ms): Anime Impact Frame + Screen-Tear Slash Detonation behind smiling Hakimi!
			elif _deathblow_stage == 5 and real_ms >= 2120:
				_deathblow_stage = 6
				_set_body_texture(_tex_victory_turn)
				AudioManager.play_sfx("deathblow_execute", 0.02, 4.0)
				GameManager.trigger_hitstop(140, 0.03, 0.82)
				combat_callout.emit("星  穹  忍  殺  ·  终  结 !", Color(1.0, 0.24, 0.28))
				SlashVfx3D.spawn_slash(get_parent(), chest, -base_dir, Color(1.0, 0.18, 0.30), -42.0, 2.85)
				SlashVfx3D.spawn_slash(get_parent(), chest, -base_dir, Color(1.0, 0.88, 0.35), 42.0, 2.80, true)
				SlashVfx3D.spawn_slash(get_parent(), chest, side_r, Color(0.72, 0.50, 1.0), 0.0, 2.65)
				SlashVfx3D.spawn_ground_shockwave(get_parent(), b_pos, Color(1.0, 0.45, 0.35), 7.2)
				SlashVfx3D.spawn_parry_sparks(get_parent(), chest, true, Color(1.0, 0.58, 0.18))
				if is_instance_valid(boss_target) and boss_target.has_method("trigger_deathblow_hit_reaction"):
					boss_target.trigger_deathblow_hit_reaction(true)
				deathblow_detonated.emit(chest)

			# End (3350ms): Return cleanly to free control; Boss enters smooth 2.6s breather before Phase 2 or next Stage!
			if _state_timer <= 0.0:
				Engine.time_scale = 1.0
				global_position = _deathblow_origin_pos
				global_position.y = 0.0
				_is_airborne = false
				state = State.IDLE_MOVE
				_set_body_texture(_tex_idle)
				if is_instance_valid(boss_target):
					if boss_target.has_method("set_executing"):
						boss_target.set_executing(false)
					boss_target.ai_paused = false
					boss_target.receive_deathblow()

	# Drive running footwork cycle & hair velocity sway
	var target_walk := clampf(move_spd / MOVE_SPEED, 0.0, 1.0) if not _is_airborne else 0.0
	_walk_amount = lerpf(_walk_amount, target_walk, minf(1.0, delta * 12.0))
	if _walk_amount > 0.02:
		_walk_phase += delta * (9.0 + _walk_amount * 8.0)
	_cur_vel_sway = lerpf(_cur_vel_sway, strafe_val * 0.65, minf(1.0, delta * 10.0))

	_process_vertical_physics(delta)
	_enforce_arena_and_boss_bounds()
	_update_visual_polish(delta)


func _enter_attack_active() -> void:
	state = State.ATTACK_ACTIVE
	_state_timer = 0.095
	_state_elapsed_ms = 0
	if _is_iai_heavy:
		_set_body_texture(_tex_attack_03 if _tex_attack_03 != null else _tex_attack)
	else:
		# Clean Left slash (attack_01) <-> Right slash (attack_02) alternating!
		_set_body_texture(_tex_attack_02 if _combo_step == 2 else _tex_attack)
	# Smooth kinematic forward lunge toward Boss!
	if is_instance_valid(boss_target):
		var to_boss := boss_target.global_position - global_position
		to_boss.y = 0.0
		if to_boss.length() > MIN_BOSS_DIST + 0.35:
			var lunge_spd := 18.0 if _is_iai_heavy else (13.0 if _is_counter_slash else 8.5)
			_lunge_vel = to_boss.normalized() * lunge_spd
	if _is_iai_heavy:
		SlashVfx3D.spawn_afterimage(get_parent(), global_position, _tex_attack, 2.35, Color(0.85, 0.45, 1.0, 0.72))
	_target_squash_y = 1.03
	_target_crouch = -0.02
	_target_lean_x = -0.14 if _combo_step != 2 else 0.14
	_target_twist = 0.16 if _combo_step != 2 else -0.16
	# Flash weapon blade swing
	if _weapon_sprite:
		_weapon_sprite.modulate.a = 0.92
		_weapon_pivot.rotation_degrees.z = -55.0 if _combo_step != 2 else 55.0
		var tw := create_tween().set_parallel(true)
		tw.tween_property(_weapon_pivot, "rotation_degrees:z", 75.0 if _combo_step != 2 else -75.0, 0.14)
		tw.tween_property(_weapon_sprite, "modulate:a", 0.0, 0.18)


func _perform_attack_hit() -> void:
	var fwd := Vector3.FORWARD
	if is_instance_valid(boss_target):
		var to_b := boss_target.global_position - global_position
		to_b.y = 0.0
		if to_b.length_squared() > 0.001:
			fwd = to_b.normalized()

	# Keep Hakimi's regular Left/Right slash VFX crisp & compact so Boss silhouettes & skills always shine!
	var tilt := -26.0 if _combo_step == 1 else 26.0
	var slash_scale := 1.48 if _is_iai_heavy else (1.08 if _is_counter_slash else 0.78)
	var slash_dur := 1.35 if _is_iai_heavy else (0.98 if _is_counter_slash else 0.78)
	var slash_col := Color(0.95, 0.55, 1.0) if _is_iai_heavy else (Color(1.0, 0.85, 0.35) if _is_counter_slash else Color(0.75, 0.55, 1.0))
	SlashVfx3D.spawn_slash(
		get_parent(),
		global_position + Vector3(0.0, 1.34, 0.0) + fwd * 0.88,
		fwd,
		slash_col,
		tilt,
		slash_scale,
		_combo_step == 2,
		slash_dur
	)
	if _is_iai_heavy:
		# Twin-arc reserved exclusively for Starlight Iai heavy skill (removed from normal light combo!)
		SlashVfx3D.spawn_slash(
			get_parent(),
			global_position + Vector3(0.0, 1.42, 0.0) + fwd * 1.08,
			fwd,
			Color(1.0, 0.88, 0.45),
			-tilt + 18.0,
			slash_scale * 0.88,
			true,
			slash_dur * 1.05
		)

	if not is_instance_valid(boss_target):
		return

	var dist := Vector2(global_position.x - boss_target.global_position.x, global_position.z - boss_target.global_position.z).length()
	var hit_reach := 5.4 if _is_iai_heavy else 4.45
	if dist <= hit_reach:
		# Deliberate Sekiro balance: Light Left/Right slashes deal modest chip (7 HP / 2.5 Posture) to hold posture pressure,
		# while Parries, Head-Stomps, Deflect-Counters, and Starlight Iai drive real posture breaks!
		var base_dmg := 28.0 if _is_iai_heavy else (18.0 if _is_counter_slash else 7.0)
		var base_posture := 20.0 if _is_iai_heavy else (14.0 if _is_counter_slash else 2.5)
		if _is_airborne:
			base_dmg *= 1.22
			base_posture *= 1.25
		if _is_iai_heavy:
			combat_callout.emit("星 光 居 合 斩 !", Color(0.92, 0.65, 1.0))
		elif _is_counter_slash:
			combat_callout.emit("见 切 反 击 斩 !", Color(1.0, 0.86, 0.32))
		var hit_result: Variant = boss_target.receive_player_hit(base_dmg, base_posture, _is_counter_slash or _is_iai_heavy)
		var res_str := str(hit_result) if hit_result != null else "hit"
		if res_str == "deflected":
			# Boss deflected our spam combo — crisp clash feedback!
			GameManager.trigger_hitstop(GameConfig.HITSTOP_PARRY_MS, 0.03)
		elif res_str == "guarded":
			AudioManager.play_guard_block()
			GameManager.trigger_hitstop(GameConfig.HITSTOP_NORMAL_MS, 0.05)
			SlashVfx3D.spawn_parry_sparks(get_parent(), boss_target.global_position + Vector3(0.0, 1.5, 0.0), false, Color(0.88, 0.90, 1.0))
		else:
			AudioManager.play_hit_flesh()
			GameManager.trigger_hitstop(GameConfig.HITSTOP_PARRY_MS if (_is_counter_slash or _is_iai_heavy) else GameConfig.HITSTOP_NORMAL_MS, 0.04)
			SlashVfx3D.spawn_parry_sparks(get_parent(), boss_target.global_position + Vector3(0.0, 1.5, 0.0), _is_counter_slash or _is_iai_heavy, slash_col)


func on_deflected_by_boss(boss_pos: Vector3, is_perfect_deflect: bool = true) -> void:
	## Triggered when Boss executes a Perfect Deflect against a greedy player combo!
	## Inflicts genuine greedy-punish stagger + posture penalty; emergency Parry unlocks right before Boss's counter lands!
	_combo_step = 0
	_is_iai_heavy = false
	_attack_hold_time = 0.0
	_lunge_vel = Vector3.ZERO
	_move_vel = Vector3.ZERO
	_buffered_action = ""
	state = State.STUNNED
	_state_elapsed_ms = 0
	if is_perfect_deflect:
		_state_timer = 0.34
		_greedy_stun_lock_ms = 210 # Real greedy-punish stagger! Stop mashing -> clutch Right-Click Parry opens at 210ms!
		posture = minf(MAX_POSTURE - 1.0, posture + 24.0)
		_set_body_texture(_tex_hurt if _tex_hurt != null else _tex_parry)
		_hit_shake = 0.16
		_flash_amount = 0.72
		if _body_mat:
			_body_mat.set_shader_parameter("flash_color", Color(1.0, 0.55, 0.16, 1.0))
		stats_updated.emit(hp, max_hp, posture, MAX_POSTURE, flasks)
		combat_callout.emit("被 Boss 完 美 弹 反 ! 贪 刀 硬 直 !", Color(1.0, 0.42, 0.18))
	else:
		_state_timer = 0.14
		_greedy_stun_lock_ms = 60
		_set_body_texture(_tex_parry)
		_flash_amount = 0.50
		combat_callout.emit("被 招 架 ! 快 按 右 键 弹 反 !", Color(1.0, 0.62, 0.22))

	var away := global_position - boss_pos
	away.y = 0.0
	if away.length_squared() > 0.001:
		_clash_knockback_vel = away.normalized() * (8.4 if is_perfect_deflect else 6.4)


func _process_movement(delta: float) -> Vector2:
	var dir := _get_camera_projected_move_dir()
	var max_spd := MOVE_SPEED * (0.58 if _is_guarding else 1.0)
	var target_vel := dir * max_spd
	var accel := 24.0 if dir.length_squared() > 0.05 else 18.0
	_move_vel = _move_vel.lerp(target_vel, minf(1.0, delta * accel))
	if _move_vel.length_squared() < 0.02 and dir.length_squared() < 0.05:
		_move_vel = Vector3.ZERO
	global_position += _move_vel * delta
	var cur_spd := _move_vel.length()
	if cur_spd > 0.25:
		var vel_dir := _move_vel / cur_spd
		var right := _get_camera_right_flat()
		var fwd := Vector3.FORWARD
		if is_instance_valid(camera_ref):
			fwd = -camera_ref.global_transform.basis.z
			fwd.y = 0.0
			fwd = fwd.normalized() if fwd.length_squared() > 0.001 else Vector3.FORWARD
		_last_strafe_input = vel_dir.dot(right)
		_last_fwd_input = vel_dir.dot(fwd)
		return Vector2(cur_spd, _last_strafe_input)
	_last_strafe_input = 0.0
	_last_fwd_input = 0.0
	return Vector2.ZERO


func _get_camera_projected_move_dir() -> Vector3:
	var ix := Input.get_axis("move_left", "move_right")
	var iz := Input.get_axis("move_forward", "move_back")
	if absf(ix) < 0.05 and absf(iz) < 0.05:
		return Vector3.ZERO

	var cam_fwd := Vector3.FORWARD
	var cam_right := Vector3.RIGHT
	if is_instance_valid(camera_ref):
		cam_fwd = -camera_ref.global_transform.basis.z
		cam_fwd.y = 0.0
		cam_fwd = cam_fwd.normalized() if cam_fwd.length_squared() > 0.001 else Vector3.FORWARD
		cam_right = camera_ref.global_transform.basis.x
		cam_right.y = 0.0
		cam_right = cam_right.normalized() if cam_right.length_squared() > 0.001 else Vector3.RIGHT

	var dir := (-iz * cam_fwd) + (ix * cam_right)
	return dir.normalized() if dir.length_squared() > 0.001 else Vector3.ZERO


func _get_camera_right_flat() -> Vector3:
	if is_instance_valid(camera_ref):
		var r := camera_ref.global_transform.basis.x
		r.y = 0.0
		if r.length_squared() > 0.001:
			return r.normalized()
	return Vector3.RIGHT


func _process_vertical_physics(delta: float) -> void:
	if _is_airborne or global_position.y > 0.001:
		_vel_y -= GRAVITY * delta
		global_position.y += _vel_y * delta
		if global_position.y <= 0.0:
			global_position.y = 0.0
			_vel_y = 0.0
			_is_airborne = false
			_set_shader_squash(0.88, 0.0)


func _enforce_arena_and_boss_bounds() -> void:
	# Circular arena clamp
	var flat := Vector2(global_position.x, global_position.z)
	if flat.length() > ARENA_RADIUS:
		flat = flat.normalized() * ARENA_RADIUS
		global_position.x = flat.x
		global_position.z = flat.y

	# Soft pushback from Boss to prevent billboard clipping
	if is_instance_valid(boss_target):
		var diff := Vector2(global_position.x - boss_target.global_position.x, global_position.z - boss_target.global_position.z)
		var d := diff.length()
		if d < MIN_BOSS_DIST:
			var push := diff.normalized() if d > 0.001 else Vector2(0.0, 1.0)
			global_position.x = boss_target.global_position.x + push.x * MIN_BOSS_DIST
			global_position.z = boss_target.global_position.z + push.y * MIN_BOSS_DIST


func receive_boss_attack(
	damage: float,
	posture_dmg: float,
	parry_posture_reward: float,
	is_perilous: bool,
	perilous_type: String,
	guard_chip: float,
	hit_pos: Vector3
) -> String:
	## Returns one of: "parry", "guard", "dodged", "jumped", "hit"
	if state == State.DEAD or state == State.DEATHBLOW or controls_locked:
		return "dodged"

	var now := Time.get_ticks_msec()

	# 1. Perilous low sweep jumped cleanly!
	if is_perilous and perilous_type == "sweep" and global_position.y >= 0.65:
		combat_callout.emit("跃 过 危 击!", Color(0.75, 0.95, 1.0))
		return "jumped"

	# 2. Dodge invulnerability frames
	if now <= _iframe_end_msec:
		_counter_window_end_msec = now + 380
		combat_callout.emit("极 限 闪 避!", Color(0.78, 0.58, 1.0))
		return "dodged"

	# 3. Perfect Parry window (cannot parry low sweep; can parry thrusts & all normal/projectile strikes!)
	var parryable := (not is_perilous) or (perilous_type == "thrust") or (perilous_type == "shockwave")
	if parryable and now <= _parry_window_end_msec:
		GameManager.total_parries += 1
		_parry_spam_level = 0
		_counter_window_end_msec = now + 420
		if now <= _parry_chain_expire_msec:
			_parry_chain_count += 1
		else:
			_parry_chain_count = 1
		_parry_chain_expire_msec = now + 2600
		GameManager.record_parry_streak(_parry_chain_count)

		posture = minf(MAX_POSTURE - 1.0, posture + posture_dmg * 0.26)
		AudioManager.play_parry_perfect(_parry_chain_count)
		# Deeper 85ms crisp Sekiro parry hitstop so every spark explosion is unmissably felt!
		GameManager.trigger_hitstop(85, 0.025)
		var spark_spot := hit_pos + Vector3(0.0, 0.28, 0.0)
		if is_instance_valid(boss_target):
			spark_spot = global_position.lerp(boss_target.global_position, 0.45) + Vector3(0.0, 1.55, 0.0)
		SlashVfx3D.spawn_parry_sparks(get_parent(), spark_spot, true, Color(1.0, 0.72, 0.16))

		# Tangible micro-knockback slide on blade clash
		if is_instance_valid(boss_target):
			var away := global_position - boss_target.global_position
			away.y = 0.0
			if away.length_squared() > 0.001:
				_clash_knockback_vel = away.normalized() * 5.2

		_flash_amount = 0.65
		if _body_mat:
			_body_mat.set_shader_parameter("flash_color", Color(1.0, 0.90, 0.45, 1.0))
		_set_shader_squash(1.10, -0.10)
		parry_triggered.emit(true, hit_pos)
		var callout := "完 美 弹 反 !" if _parry_chain_count <= 1 else ("完 美 弹 反 ×%d !" % _parry_chain_count)
		combat_callout.emit(callout, Color(1.0, 0.88, 0.30))
		stats_updated.emit(hp, max_hp, posture, MAX_POSTURE, flasks)
		return "parry"

	# 4. Normal Guard (only blocks non-perilous strikes)
	if not is_perilous and _is_guarding:
		GameManager.total_guards += 1
		posture += posture_dmg
		if guard_chip > 0.0:
			hp = maxf(1.0, hp - guard_chip)
			GameManager.player_hp = hp
		AudioManager.play_guard_block()
		GameManager.trigger_hitstop(GameConfig.HITSTOP_NORMAL_MS, 0.06)
		SlashVfx3D.spawn_parry_sparks(get_parent(), hit_pos, false, Color(0.85, 0.88, 1.0))
		parry_triggered.emit(false, hit_pos)
		if posture >= MAX_POSTURE:
			posture = 0.0
			state = State.STUNNED
			_state_timer = 0.30
			_state_elapsed_ms = 0
			_move_vel = Vector3.ZERO
			_lunge_vel = Vector3.ZERO
			_stun_immune_until_msec = now + 500
			AudioManager.play_sfx("posture_break", 0.05, -2.0)
			combat_callout.emit("架 势 崩 坏 !", Color(1.0, 0.45, 0.25))
		else:
			combat_callout.emit("格 挡", Color(0.82, 0.86, 0.95))
		stats_updated.emit(hp, max_hp, posture, MAX_POSTURE, flasks)
		return "guard"

	# 5. Direct Hit!
	var diff_mult := float(GameConfig.get_difficulty_data()["damage_mult"])
	var final_dmg := damage * diff_mult
	hp = maxf(0.0, hp - final_dmg)
	GameManager.player_hp = hp
	GameManager.total_hits_taken += 1
	posture = minf(MAX_POSTURE, posture + posture_dmg * 0.6)
	AudioManager.play_sfx("player_hurt", 0.05, 1.0)
	GameManager.trigger_hitstop(GameConfig.HITSTOP_NORMAL_MS, 0.06)

	_flash_amount = 0.85
	if _body_mat:
		_body_mat.set_shader_parameter("flash_color", Color(1.0, 0.20, 0.22, 1.0))
	_set_shader_squash(0.84, 0.18)

	if hp <= 0.0:
		state = State.DEAD
		stats_updated.emit(hp, max_hp, posture, MAX_POSTURE, flasks)
		player_died.emit()
	else:
		# Brief crisp flinch (0.13s) with 400ms anti-stunlock protection so combos never lock the player in place!
		if now > _stun_immune_until_msec:
			state = State.STUNNED
			_state_timer = 0.13
			_state_elapsed_ms = 0
			_move_vel = Vector3.ZERO
			_lunge_vel = Vector3.ZERO
			_is_guarding = false
			_is_iai_heavy = false
			_set_body_texture(_tex_hurt if _tex_hurt != null else _tex_dodge)
			_stun_immune_until_msec = now + 400
		stats_updated.emit(hp, max_hp, posture, MAX_POSTURE, flasks)
	return "hit"


func _spawn_pierce_afterimages(from_p: Vector3, to_p: Vector3, tex: Texture2D, tint: Color) -> void:
	# 3 clean high-contrast afterimages (lighter & smoother than 4 overlapping quads!)
	for i in range(3):
		var pos := from_p.lerp(to_p, float(i) / 2.0)
		var col := Color(tint.r, tint.g, tint.b, tint.a * (0.48 + 0.20 * float(i)))
		SlashVfx3D.spawn_afterimage(get_parent(), pos, tex, 2.35, col)


func _set_shader_squash(sq_y: float, lean: float) -> void:
	_cur_squash_y = sq_y
	_target_squash_y = sq_y
	_cur_lean_x = lean
	_target_lean_x = lean


func _update_visual_polish(delta: float) -> void:
	if _body_mat:
		var k := minf(1.0, delta * 14.0)
		_cur_squash_y = lerpf(_cur_squash_y, _target_squash_y, k)
		_cur_lean_x = lerpf(_cur_lean_x, _target_lean_x, k)
		_cur_crouch = lerpf(_cur_crouch, _target_crouch, k)
		_cur_twist = lerpf(_cur_twist, _target_twist, k)
		_cur_roll_rad = lerpf(_cur_roll_rad, _target_roll_rad, k)
		_hit_shake = maxf(0.0, _hit_shake - delta * 1.1)

		_body_mat.set_shader_parameter("walk_phase", _walk_phase)
		_body_mat.set_shader_parameter("walk_amount", _walk_amount)
		_body_mat.set_shader_parameter("squash_y", _cur_squash_y)
		_body_mat.set_shader_parameter("lean_x", _cur_lean_x)
		_body_mat.set_shader_parameter("crouch_offset", _cur_crouch)
		_body_mat.set_shader_parameter("torso_twist", _cur_twist)
		_body_mat.set_shader_parameter("roll_rad", _cur_roll_rad)
		_body_mat.set_shader_parameter("hover_y", _cur_hover_y)
		_body_mat.set_shader_parameter("flip_x", _move_flip_x)
		_body_mat.set_shader_parameter("vel_sway", _cur_vel_sway)
		_body_mat.set_shader_parameter("hit_shake", _hit_shake)
		_flash_amount = maxf(0.0, _flash_amount - delta * 4.5)
		_body_mat.set_shader_parameter("flash_amount", _flash_amount)

	if _guard_ring and _guard_ring.material_override is StandardMaterial3D:
		var gmat := _guard_ring.material_override as StandardMaterial3D
		var target_a := 0.38 if _is_guarding else 0.0
		gmat.albedo_color.a = lerpf(gmat.albedo_color.a, target_a, delta * 14.0)
		_guard_ring.rotate_z(delta * 2.5)
