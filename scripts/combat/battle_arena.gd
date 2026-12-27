extends Node3D
## 3D Circular Arena + Over-the-Shoulder Auto-Lock Camera + Full Combat HUD + Boss Rush Progression.

const BASE_FOV: float = 58.0

var _camera: Camera3D
var _world_env: WorldEnvironment
var _env: Environment
var _key_light: DirectionalLight3D
var _boss_light: OmniLight3D
var _floor_ring: MeshInstance3D
var _floor_ring_inner: MeshInstance3D
var _arena_rim_mat: StandardMaterial3D
var _pillar_band_mat: StandardMaterial3D
var _sky_ring_a: MeshInstance3D
var _sky_ring_b: MeshInstance3D
var _sky_ring_mat: StandardMaterial3D
var _ambient_motes: Array[Dictionary] = []
var _ambient_mote_mat: StandardMaterial3D
var _ambient_p2_mode: bool = false

var _player: PlayerController
var _boss: BaseBossAI
var _boss_data: Dictionary = {}

# Camera & Cutscene state
var _cam_shake: float = 0.0
var _cam_fov_target: float = BASE_FOV
var _in_cutscene: bool = false
var _cutscene_serial: int = 0
var _in_deathblow_cam: bool = false
var _deathblow_cam_angle: float = 0.0
var _deathblow_cam_elapsed: float = 0.0
var _cutscene_skip_requested: bool = false
var _cutscene_cam_pos: Vector3 = Vector3.ZERO
var _cutscene_cam_look: Vector3 = Vector3.ZERO
var _cutscene_orbit_angle: float = 0.0

# HUD & Cutscene Nodes
var _hud_layer: CanvasLayer
var _letterbox_top: ColorRect
var _letterbox_bot: ColorRect
var _parry_flash_rect: ColorRect
var _fade_rect: ColorRect
var _cutscene_panel: Control
var _cutscene_card: TextureRect
var _cutscene_title: Label
var _cutscene_bio: Label
var _cutscene_quote: Label
var _cutscene_hint: Label
var _red_dot_reticle: Control
var _red_dot_lbl: Label

var _boss_name_lbl: Label
var _boss_hp_bar: ProgressBar
var _boss_posture_bar: ProgressBar
var _phase_dots_lbl: Label
var _move_banner_lbl: Label

var _player_hp_bar: ProgressBar
var _player_posture_bar: ProgressBar
var _flask_lbl: Label
var _diff_lbl: Label
var _callout_lbl: Label
var _callout_tween: Tween

var _overlay_panel: ColorRect
var _overlay_tex: TextureRect
var _overlay_grade_lbl: Label
var _overlay_title: Label
var _overlay_sub: Label
var _overlay_btn_primary: Button
var _overlay_btn_secondary: Button
var _overlay_btn_support: Button

var _pause_panel: ColorRect
var _pause_stats_lbl: Label
var _support_modal: PanelContainer
var _is_paused: bool = false

var _practice_panel: PanelContainer
var _fps_lbl: Label


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	DisplayServer.window_set_ime_active(false)
	_build_3d_arena()
	_build_hud()
	SlashVfx3D.prewarm(self)
	_load_current_stage()


func _exit_tree() -> void:
	get_tree().paused = false
	Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)


func _update_mouse_mode() -> void:
	## Keep cursor cleanly inside viewport during active combat so frantic clicks NEVER escape the window!
	var need_cursor := _is_paused or (_overlay_panel and _overlay_panel.visible) or (_practice_panel and _practice_panel.visible) or (_support_modal and _support_modal.visible)
	Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE if need_cursor else Input.MOUSE_MODE_CONFINED)


func _set_paused(paused: bool) -> void:
	if _overlay_panel and _overlay_panel.visible:
		return
	_is_paused = paused
	get_tree().paused = paused
	if _pause_panel:
		_pause_panel.visible = paused
	if paused and _pause_stats_lbl:
		_pause_stats_lbl.text = "当前：Stage %d %s  |  完美弹反 %d 次（最高连弹 %d）  |  耗时 %.0f 秒" % [
			int(_boss_data.get("stage", 1)),
			str(_boss_data.get("name", "")),
			GameManager.total_parries,
			GameManager.max_parry_streak,
			GameManager.run_elapsed_sec,
		]
	_update_mouse_mode()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("pause_game"):
		if _overlay_panel and _overlay_panel.visible:
			if _support_modal and _support_modal.visible:
				_support_modal.visible = false
			return
		AudioManager.play_sfx("ui_click")
		_set_paused(not _is_paused)
		return

	if _is_paused:
		return

	if _in_cutscene and (event.is_action_pressed("jump") or event.is_action_pressed("attack")):
		_cutscene_skip_requested = true
		return
	if event.is_action_pressed("toggle_practice"):
		GameConfig.practice_unlocked = not GameConfig.practice_unlocked
		if _practice_panel:
			_practice_panel.visible = GameConfig.practice_unlocked
		_update_mouse_mode()


func _build_3d_arena() -> void:
	# Environment & Atmospheric Fog (Compatibility renderer safe)
	_world_env = WorldEnvironment.new()
	_env = Environment.new()
	_env.background_mode = Environment.BG_COLOR
	_env.background_color = Color(0.03, 0.04, 0.08)
	_env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	_env.ambient_light_color = Color(0.32, 0.36, 0.48)
	_env.ambient_light_energy = 0.85
	_env.fog_enabled = true
	_env.fog_light_color = Color(0.06, 0.11, 0.20)
	_env.fog_density = 0.024
	_world_env.environment = _env
	add_child(_world_env)

	# Directional Key Light
	_key_light = DirectionalLight3D.new()
	_key_light.rotation_degrees = Vector3(-48.0, 32.0, 0.0)
	_key_light.light_energy = 1.35
	_key_light.light_color = Color(0.86, 0.92, 1.0)
	add_child(_key_light)

	# Dynamic Boss Accent Light
	_boss_light = OmniLight3D.new()
	_boss_light.omni_range = 16.0
	_boss_light.light_energy = 2.6
	_boss_light.position = Vector3(0.0, 3.2, -3.5)
	add_child(_boss_light)

	# Circular Obsidian Arena Floor
	var floor_mesh := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = 13.8
	cyl.bottom_radius = 14.4
	cyl.height = 0.8
	cyl.radial_segments = 48
	floor_mesh.mesh = cyl
	floor_mesh.position = Vector3(0.0, -0.4, 0.0)
	var fmat := StandardMaterial3D.new()
	fmat.albedo_color = Color(0.08, 0.09, 0.14)
	fmat.roughness = 0.42
	fmat.metallic = 0.28
	floor_mesh.material_override = fmat
	add_child(floor_mesh)

	# Arena Concentric Magic Distance Ring (helps 2.5D spatial range perception!)
	_floor_ring = MeshInstance3D.new()
	var rqm := QuadMesh.new()
	rqm.size = Vector2(24.0, 24.0)
	_floor_ring.mesh = rqm
	_floor_ring.rotation_degrees.x = -90.0
	_floor_ring.position = Vector3(0.0, 0.015, 0.0)
	var rmat := StandardMaterial3D.new()
	rmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	rmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	rmat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	rmat.albedo_texture = GameConfig.load_texture_safe("res://assets/sprites/vfx/vfx_magic_ring.png")
	rmat.albedo_color = Color(0.35, 0.62, 1.0, 0.13)
	rmat.render_priority = -3
	_floor_ring.material_override = rmat
	add_child(_floor_ring)

	# 12 Perimeter 3D Pillars for strong orbiting parallax!
	var pillar_mesh := BoxMesh.new()
	pillar_mesh.size = Vector3(0.85, 7.2, 0.85)
	var pmat := StandardMaterial3D.new()
	pmat.albedo_color = Color(0.11, 0.13, 0.20)
	pmat.roughness = 0.6

	var band_mesh := BoxMesh.new()
	band_mesh.size = Vector3(0.94, 0.34, 0.94)
	_pillar_band_mat = StandardMaterial3D.new()
	_pillar_band_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_pillar_band_mat.albedo_color = Color(0.65, 0.85, 1.0)

	for i in range(12):
		var angle := (TAU / 12.0) * float(i)
		var px := cos(angle) * 13.6
		var pz := sin(angle) * 13.6
		var pillar := MeshInstance3D.new()
		pillar.mesh = pillar_mesh
		pillar.material_override = pmat
		pillar.position = Vector3(px, 3.4, pz)
		pillar.rotation.y = -angle
		add_child(pillar)

		var band := MeshInstance3D.new()
		band.mesh = band_mesh
		band.material_override = _pillar_band_mat
		band.position = Vector3(0.0, 2.2, 0.0)
		pillar.add_child(band)

	# Glowing Outer Arena Rim Ring + Counter-Rotating Inner Sacred Circle
	var rim_mesh := TorusMesh.new()
	rim_mesh.inner_radius = 13.45
	rim_mesh.outer_radius = 13.85
	rim_mesh.rings = 48
	rim_mesh.ring_segments = 12
	_arena_rim_mat = StandardMaterial3D.new()
	_arena_rim_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_arena_rim_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_arena_rim_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	_arena_rim_mat.albedo_color = Color(0.45, 0.72, 1.0, 0.42)
	_arena_rim_mat.render_priority = -2
	var rim_node := MeshInstance3D.new()
	rim_node.mesh = rim_mesh
	rim_node.material_override = _arena_rim_mat
	rim_node.position = Vector3(0.0, 0.06, 0.0)
	add_child(rim_node)

	_floor_ring_inner = MeshInstance3D.new()
	var iqm := QuadMesh.new()
	iqm.size = Vector2(12.8, 12.8)
	_floor_ring_inner.mesh = iqm
	_floor_ring_inner.rotation_degrees.x = -90.0
	_floor_ring_inner.position = Vector3(0.0, 0.022, 0.0)
	var imat := StandardMaterial3D.new()
	imat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	imat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	imat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	imat.albedo_texture = GameConfig.load_texture_safe("res://assets/sprites/vfx/vfx_magic_ring.png")
	imat.albedo_color = Color(0.85, 0.75, 1.0, 0.11)
	imat.render_priority = -3
	_floor_ring_inner.material_override = imat
	add_child(_floor_ring_inner)

	# Giant Celestial Observatory Armillary Rings orbiting high above the arena!
	_sky_ring_mat = StandardMaterial3D.new()
	_sky_ring_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_sky_ring_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_sky_ring_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	_sky_ring_mat.albedo_color = Color(0.72, 0.80, 1.0, 0.34)

	var sky_t1 := TorusMesh.new()
	sky_t1.inner_radius = 24.5
	sky_t1.outer_radius = 25.0
	sky_t1.rings = 48
	sky_t1.ring_segments = 8
	_sky_ring_a = MeshInstance3D.new()
	_sky_ring_a.mesh = sky_t1
	_sky_ring_a.material_override = _sky_ring_mat
	_sky_ring_a.position = Vector3(0.0, 10.5, 0.0)
	_sky_ring_a.rotation_degrees = Vector3(26.0, 0.0, 18.0)
	add_child(_sky_ring_a)

	var sky_t2 := TorusMesh.new()
	sky_t2.inner_radius = 31.0
	sky_t2.outer_radius = 31.45
	sky_t2.rings = 48
	sky_t2.ring_segments = 8
	_sky_ring_b = MeshInstance3D.new()
	_sky_ring_b.mesh = sky_t2
	_sky_ring_b.material_override = _sky_ring_mat
	_sky_ring_b.position = Vector3(0.0, 12.0, 0.0)
	_sky_ring_b.rotation_degrees = Vector3(-32.0, 45.0, -14.0)
	add_child(_sky_ring_b)

	# Ambient Floating Starlight / Phase-2 Storm Motes around the arena!
	_ambient_mote_mat = StandardMaterial3D.new()
	_ambient_mote_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_ambient_mote_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_ambient_mote_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	_ambient_mote_mat.albedo_color = Color(0.85, 0.90, 1.0, 0.62)
	var mote_mesh := SphereMesh.new()
	mote_mesh.radius = 0.08
	mote_mesh.height = 0.16
	var mote_count := 18 if OS.has_feature("web") else 34
	_ambient_motes.clear()
	for i in range(mote_count):
		var m := MeshInstance3D.new()
		m.mesh = mote_mesh
		m.material_override = _ambient_mote_mat
		var ang := randf_range(0.0, TAU)
		var rad := randf_range(3.5, 13.2)
		var y := randf_range(0.4, 8.5)
		m.position = Vector3(cos(ang) * rad, y, sin(ang) * rad)
		var sc := randf_range(0.55, 1.35)
		m.scale = Vector3.ONE * sc
		add_child(m)
		_ambient_motes.append({
			"node": m,
			"angle": ang,
			"radius": rad,
			"y": y,
			"rise_spd": randf_range(0.45, 1.35),
			"orbit_spd": randf_range(-0.24, 0.24),
		})

	# Over-the-shoulder Camera
	_camera = Camera3D.new()
	_camera.fov = BASE_FOV
	_camera.near = 0.15
	_camera.far = 140.0
	add_child(_camera)
	_camera.make_current()

	# Player & Boss Nodes
	_player = PlayerController.new()
	_player.name = "HakimiPlayer"
	add_child(_player)

	_boss = BaseBossAI.new()
	_boss.name = "ActiveBoss"
	add_child(_boss)

	# Wire combat signals
	_player.stats_updated.connect(_on_player_stats_updated)
	_player.parry_triggered.connect(_on_parry_triggered)
	_player.deathblow_triggered.connect(_on_deathblow_triggered)
	_player.deathblow_detonated.connect(_on_deathblow_detonated)
	_player.combat_callout.connect(_show_callout)
	_player.player_died.connect(_on_player_died)

	_boss.boss_stats_changed.connect(_on_boss_stats_changed)
	_boss.move_announced.connect(_on_boss_move_announced)
	_boss.phase_two_pending.connect(_on_phase_two_pending)
	_boss.phase_two_started.connect(_on_phase_two_started)
	_boss.boss_defeated.connect(_on_boss_defeated)
	_boss.camera_kick_requested.connect(_apply_camera_kick)


func _load_current_stage() -> void:
	# Cancel any previous cutscene/hitstop/projectiles cleanly so switching stages never causes lockup!
	_cutscene_serial += 1
	_in_cutscene = false
	_in_deathblow_cam = false
	GameManager.clear_hitstop()
	for child in get_children():
		if child is BossProjectile:
			child.queue_free()

	_boss_data = GameConfig.get_boss_data(GameManager.current_stage_index)
	_overlay_panel.visible = false

	# Place Player & Boss face-to-face at tense Sekiro sword-clash range (5.0m)!
	_player.global_position = Vector3(0.0, 0.0, 3.2)
	_boss.global_position = Vector3(0.0, 0.0, -1.8)

	_player.init_for_stage(_boss, _camera)
	_boss.setup_boss(_boss_data, _player, _camera)

	# Apply Phase 1 atmosphere & BGM
	_ambient_p2_mode = false
	_apply_arena_atmosphere(_boss_data["fog_p1"], _boss_data["accent_p1"], 1.35)
	AudioManager.play_bgm(str(_boss_data["bgm_p1"]), 0.9)
	_update_mouse_mode()

	_boss_name_lbl.text = "STAGE %d  ·  %s —— %s" % [
		int(_boss_data["stage"]),
		str(_boss_data["name"]),
		str(_boss_data["title_p1"]),
	]
	var diff_cfg := GameConfig.get_difficulty_data()
	_diff_lbl.text = str(diff_cfg["name"])
	_snap_camera()
	_play_cinematic_cutscene(
		str(_boss_data["card_p1"]),
		"STAGE %d  ·  %s —— %s" % [int(_boss_data["stage"]), str(_boss_data["name"]), str(_boss_data["title_p1"])],
		str(_boss_data.get("bio", "")),
		str(_boss_data.get("intro_line", "")),
		_boss_data["accent_p1"],
		6.2,
		"对  决  开  始 !"
	)


func _apply_arena_atmosphere(fog_col: Color, accent_col: Color, key_energy: float) -> void:
	var tw := create_tween().set_parallel(true)
	tw.tween_property(_env, "background_color", fog_col * 0.55, 1.0)
	tw.tween_property(_env, "fog_light_color", fog_col, 1.0)
	tw.tween_property(_key_light, "light_energy", key_energy, 1.0)
	tw.tween_property(_boss_light, "light_color", accent_col, 1.0)
	if _floor_ring and _floor_ring.material_override is StandardMaterial3D:
		tw.tween_property(_floor_ring.material_override, "albedo_color", Color(accent_col.r, accent_col.g, accent_col.b, 0.14), 1.0)
	if _floor_ring_inner and _floor_ring_inner.material_override is StandardMaterial3D:
		tw.tween_property(_floor_ring_inner.material_override, "albedo_color", Color(accent_col.r * 1.1, accent_col.g * 1.1, accent_col.b * 1.1, 0.11), 1.0)
	if _arena_rim_mat:
		tw.tween_property(_arena_rim_mat, "albedo_color", Color(accent_col.r * 1.2, accent_col.g * 1.2, accent_col.b * 1.2, 0.42), 1.0)
	if _pillar_band_mat:
		tw.tween_property(_pillar_band_mat, "albedo_color", Color(accent_col.r * 1.4, accent_col.g * 1.4, accent_col.b * 1.4, 1.0), 1.0)
	if _sky_ring_mat:
		tw.tween_property(_sky_ring_mat, "albedo_color", Color(accent_col.r * 1.2, accent_col.g * 1.2, accent_col.b * 1.2, 0.36), 1.0)
	if _ambient_mote_mat:
		tw.tween_property(_ambient_mote_mat, "albedo_color", Color(accent_col.r * 1.5, accent_col.g * 1.5, accent_col.b * 1.5, 0.78 if _ambient_p2_mode else 0.55), 1.0)


func _process(delta: float) -> void:
	if get_tree().paused:
		return
	_update_over_the_shoulder_camera(delta)
	_update_deathblow_red_dot()
	if _boss_light and is_instance_valid(_boss):
		_boss_light.global_position = _boss.global_position + Vector3(0.0, 3.0, 0.0)
	var spin_mult := 2.4 if _ambient_p2_mode else 1.0
	if _floor_ring:
		_floor_ring.rotate_y(delta * 0.08 * spin_mult)
	if _floor_ring_inner:
		_floor_ring_inner.rotate_y(-delta * 0.16 * spin_mult)
	if _sky_ring_a:
		_sky_ring_a.rotate_y(delta * 0.06 * spin_mult)
	if _sky_ring_b:
		_sky_ring_b.rotate_y(-delta * 0.045 * spin_mult)
	# Drift celestial / Phase-2 storm motes smoothly
	for mdata in _ambient_motes:
		var node: MeshInstance3D = mdata["node"]
		var ang: float = float(mdata["angle"]) + delta * float(mdata["orbit_spd"]) * spin_mult
		var y: float = float(mdata["y"]) + delta * float(mdata["rise_spd"]) * (2.1 if _ambient_p2_mode else 1.0)
		if y > 9.0:
			y = 0.25
		mdata["angle"] = ang
		mdata["y"] = y
		var rad: float = float(mdata["radius"])
		node.position = Vector3(cos(ang) * rad, y, sin(ang) * rad)
	if _fps_lbl:
		_fps_lbl.text = "FPS %d" % Engine.get_frames_per_second()


func _update_deathblow_red_dot() -> void:
	## Iconic Sekiro giant pulsing crimson red dot — vanishes INSTANTLY the moment Deathblow starts!
	if _red_dot_reticle == null or not is_instance_valid(_boss) or not is_instance_valid(_camera):
		return
	var show_dot := _boss.is_deathblow_ready() and not _in_cutscene and not _in_deathblow_cam
	_red_dot_reticle.visible = show_dot
	if not show_dot:
		return
	var world_chest := _boss.global_position + Vector3(0.0, 1.45, 0.0)
	if _camera.is_position_behind(world_chest):
		_red_dot_reticle.visible = false
		return
	var screen_pt := _camera.unproject_position(world_chest)
	_red_dot_reticle.position = screen_pt - Vector2(60.0, 60.0)
	var pulse := 1.0 + 0.22 * sin(Time.get_ticks_msec() * 0.016)
	_red_dot_reticle.scale = Vector2.ONE * pulse
	var dist := _player.global_position.distance_to(_boss.global_position)
	_red_dot_lbl.text = "●\n忍殺 [左键]" if dist <= 4.8 else "●\n靠近处决"


func _snap_camera() -> void:
	var desired := _compute_camera_pose()
	_camera.global_position = desired[0]
	_camera.look_at(desired[1], Vector3.UP)


func _compute_camera_pose() -> Array[Vector3]:
	var p_pos := _player.global_position
	var b_pos := _boss.global_position
	var to_boss := b_pos - p_pos
	to_boss.y = 0.0
	var fwd := to_boss.normalized() if to_boss.length_squared() > 0.001 else Vector3.FORWARD
	var right := fwd.cross(Vector3.UP).normalized()

	# Classic over-the-shoulder right offset so Hakimi frames left-foreground and Boss stays dead-center!
	var cam_pos := p_pos - fwd * 4.55 + right * 1.15 + Vector3(0.0, 2.38 + p_pos.y * 0.35, 0.0)
	var look_target := b_pos + Vector3(0.0, 1.85, 0.0) + right * 0.15
	return [cam_pos, look_target]


func _update_over_the_shoulder_camera(delta: float) -> void:
	if not is_instance_valid(_player) or not is_instance_valid(_boss):
		return

	if _in_cutscene:
		_cutscene_orbit_angle += delta * 0.36
		var b_pos := _boss.global_position
		var cam_goal := b_pos + Vector3(sin(_cutscene_orbit_angle) * 5.2, 2.35, cos(_cutscene_orbit_angle) * 5.2)
		var look_goal := b_pos + Vector3(0.0, 2.0, 0.0)
		_camera.global_position = _camera.global_position.lerp(cam_goal, minf(1.0, delta * 5.5))
		_camera.look_at(look_goal, Vector3.UP)
		_camera.fov = lerpf(_camera.fov, 48.0, minf(1.0, delta * 6.0))
		return

	if _in_deathblow_cam:
		var real_dt := delta / maxf(0.02, Engine.time_scale)
		_deathblow_cam_elapsed += real_dt
		var b_pos := _boss.global_position
		var p_pos := _player.global_position
		if _deathblow_cam_elapsed < 1.68:
			# Phase A (0~1.68s): Dramatic wide oblique orbit capturing the Starlight Phantom cross-dashes & aerial slam!
			_deathblow_cam_angle += real_dt * 0.78
			var cam_goal := b_pos + Vector3(sin(_deathblow_cam_angle) * 7.2, 3.45, cos(_deathblow_cam_angle) * 7.2)
			var look_goal := b_pos + Vector3(0.0, 1.55, 0.0)
			_camera.global_position = _camera.global_position.lerp(cam_goal, minf(1.0, real_dt * 6.5))
			_camera.look_at(look_goal, Vector3.UP)
			_camera.fov = lerpf(_camera.fov, 54.0, minf(1.0, real_dt * 6.5))
		else:
			# Phase B (1.68~3.35s): Heroic front close-up on confident smiling Hakimi with Boss exploding behind!
			var to_boss := b_pos - p_pos
			to_boss.y = 0.0
			var fwd := to_boss.normalized() if to_boss.length_squared() > 0.01 else Vector3.FORWARD
			var right := fwd.cross(Vector3.UP).normalized()
			var hero_cam := p_pos - fwd * 3.05 + right * 0.55 + Vector3(0.0, 1.52, 0.0)
			var hero_look := p_pos.lerp(b_pos, 0.25) + Vector3(0.0, 1.48, 0.0)
			_camera.global_position = _camera.global_position.lerp(hero_cam, minf(1.0, real_dt * 8.0))
			_camera.look_at(hero_look, Vector3.UP)
			_camera.fov = lerpf(_camera.fov, 41.0, minf(1.0, real_dt * 8.0))
		return

	var desired := _compute_camera_pose()
	var cam_pos: Vector3 = desired[0]
	var look_target: Vector3 = desired[1]

	_camera.global_position = _camera.global_position.lerp(cam_pos, minf(1.0, delta * 10.5))

	if _cam_shake > 0.005:
		var offset := Vector3(
			randf_range(-_cam_shake, _cam_shake),
			randf_range(-_cam_shake, _cam_shake),
			0.0
		)
		_camera.global_position += offset
		_cam_shake = lerpf(_cam_shake, 0.0, minf(1.0, delta * 14.0))

	_camera.look_at(look_target, Vector3.UP)
	_cam_fov_target = lerpf(_cam_fov_target, BASE_FOV, minf(1.0, delta * 7.5))
	_camera.fov = lerpf(_camera.fov, _cam_fov_target, minf(1.0, delta * 14.0))


func _apply_camera_kick(intensity: float, fov_delta: float) -> void:
	_cam_shake = maxf(_cam_shake, intensity)
	_cam_fov_target = clampf(BASE_FOV + fov_delta, 46.0, 68.0)


func _on_parry_triggered(is_perfect: bool, _world_pos: Vector3) -> void:
	if is_perfect:
		_apply_camera_kick(0.28, -6.2)
		_flash_screen_tint(Color(1.0, 0.78, 0.25, 0.28), 0.22)
	else:
		_apply_camera_kick(0.12, -1.5)


func _on_deathblow_triggered(_world_pos: Vector3) -> void:
	_in_deathblow_cam = true
	_deathblow_cam_elapsed = 0.0
	var rel := _camera.global_position - _boss.global_position
	_deathblow_cam_angle = atan2(rel.x, rel.z)
	_apply_camera_kick(0.45, -8.0)
	_flash_screen_tint(Color(0.65, 0.45, 1.0, 0.28), 0.45)
	_set_letterbox(true, 0.18)

	# Darken arena into midnight Starlight Domain so crescents & magic seal pop dramatically!
	var prev_key := _key_light.light_energy
	var tw_dark := create_tween()
	tw_dark.tween_property(_key_light, "light_energy", 0.32, 0.28)

	get_tree().create_timer(3.30, true, false, true).timeout.connect(func():
		_in_deathblow_cam = false
		if is_inside_tree():
			var tw_restore := create_tween()
			tw_restore.tween_property(_key_light, "light_energy", prev_key, 0.35)
			if not _in_cutscene:
				_set_letterbox(false, 0.32)
	)


func _on_deathblow_detonated(_world_pos: Vector3) -> void:
	## 2D Anime Impact Frame + Screen-Tear Diagonal Slash Cuts behind smiling Hakimi!
	_apply_camera_kick(0.75, -14.0)
	_flash_screen_tint(Color(1.0, 0.96, 0.92, 0.72), 0.16)
	_spawn_screen_slash_cuts()


func _spawn_screen_slash_cuts() -> void:
	var vp_size := get_viewport().get_visible_rect().size
	var configs := [
		{"angle": -22.0, "y": vp_size.y * 0.42, "col": Color(1.0, 0.22, 0.35, 0.95), "h": 14.0},
		{"angle": 18.0, "y": vp_size.y * 0.56, "col": Color(1.0, 0.88, 0.38, 0.95), "h": 10.0},
		{"angle": -6.0, "y": vp_size.y * 0.50, "col": Color(0.88, 0.55, 1.0, 0.95), "h": 8.0},
	]
	for cfg in configs:
		var line := ColorRect.new()
		line.mouse_filter = Control.MOUSE_FILTER_IGNORE
		line.color = cfg["col"]
		line.size = Vector2(vp_size.x * 1.45, float(cfg["h"]))
		line.pivot_offset = Vector2(line.size.x * 0.5, line.size.y * 0.5)
		line.position = Vector2(-vp_size.x * 0.22, float(cfg["y"]))
		line.rotation_degrees = float(cfg["angle"])
		line.scale = Vector2(0.05, 1.4)
		_hud_layer.add_child(line)
		var tw := create_tween().set_parallel(true)
		tw.tween_property(line, "scale", Vector2(1.05, 0.15), 0.38).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
		tw.tween_property(line, "color:a", 0.0, 0.40).set_delay(0.08)
		tw.chain().tween_callback(line.queue_free)


func _on_player_stats_updated(hp: float, max_hp: float, posture: float, max_posture: float, flasks: int) -> void:
	_player_hp_bar.max_value = max_hp
	_player_hp_bar.value = hp
	_player_posture_bar.max_value = max_posture
	_player_posture_bar.value = posture
	_flask_lbl.text = "星光药瓶 [R]  × %d" % flasks


func _on_boss_stats_changed(hp: float, max_hp: float, posture: float, max_posture: float, phase: int, deathblow_ready: bool) -> void:
	_boss_hp_bar.max_value = max_hp
	_boss_hp_bar.value = hp
	_boss_posture_bar.max_value = max_posture
	_boss_posture_bar.value = posture
	_phase_dots_lbl.text = "● ●" if phase == 1 else "● ○"
	if deathblow_ready:
		_show_callout("忍 杀 机 会 ! 左 键 处 决 !", Color(1.0, 0.25, 0.30))


func _on_boss_move_announced(move_name: String, is_perilous: bool) -> void:
	_move_banner_lbl.text = ("【危】 " if is_perilous else "") + move_name
	_move_banner_lbl.add_theme_color_override("font_color", Color(1.0, 0.28, 0.30) if is_perilous else Color(0.88, 0.94, 1.0))


func _on_phase_two_pending(data: Dictionary) -> void:
	## 1. 2.6s FREE-ROAM breather while Boss stays collapsed in P1 stagger pose!
	_apply_arena_atmosphere(data["fog_p2"], data["accent_p2"], 0.72)
	_move_banner_lbl.text = "异变酝酿中……你可以自由走位或按 R 补血！"
	_move_banner_lbl.add_theme_color_override("font_color", data["accent_p2"])
	_show_callout("气息尚未消散……", data["accent_p2"])
	await get_tree().create_timer(2.6).timeout
	if not is_inside_tree() or not is_instance_valid(_boss):
		return

	## 2. Smooth black flash -> LAUNCH P2 CG CUTSCENE FIRST -> Swap 3D Boss behind CG so P2 model NEVER appears before CG!
	await _fade_screen(true, 0.30)
	if not is_inside_tree() or not is_instance_valid(_boss):
		return
	_boss.complete_phase_two_awakening()
	_boss_name_lbl.text = "STAGE %d  ·  %s —— %s" % [
		int(data["stage"]),
		str(data["name"]),
		str(data["title_p2"]),
	]
	_ambient_p2_mode = true
	_apply_arena_atmosphere(data["fog_p2"], data["accent_p2"], 0.62)
	_play_cinematic_cutscene(
		str(data["card_p2"]),
		"PHASE II 觉醒  ·  %s" % str(data["title_p2"]),
		"",
		str(data.get("p2_line", "")),
		data["accent_p2"],
		3.6,
		"第 二 阶 段 · 死 斗 开 始 !"
	)
	await _fade_screen(false, 0.35)


func _on_phase_two_started(_data: Dictionary) -> void:
	## Handled smoothly inside _on_phase_two_pending so CG always appears BEFORE revealing the P2 3D model!
	pass


func _on_boss_defeated(data: Dictionary) -> void:
	# 1. Brief dramatic dissolve slow-mo (0.85s)
	_flash_screen_tint(Color(1.0, 0.88, 0.48, 0.28), 0.65)
	_show_callout("讨  伐  完  成 !", Color(1.0, 0.88, 0.38))
	Engine.time_scale = 0.45
	await get_tree().create_timer(0.85, true, false, true).timeout
	Engine.time_scale = 1.0
	if not is_inside_tree():
		return

	var has_next := GameManager.on_stage_cleared()
	if has_next:
		# 2. 2.8s FREE-ROAM VICTORY BREATHER! Player can freely walk around empty arena while HP/flasks reset!
		_player.controls_locked = false
		_player.hp = GameManager.player_hp
		_player.flasks = GameManager.player_flasks
		_on_player_stats_updated(_player.hp, _player.max_hp, 0.0, PlayerController.MAX_POSTURE, _player.flasks)
		var next_boss := GameConfig.get_boss_data(GameManager.current_stage_index)
		_move_banner_lbl.text = "下一位对手即将登场：%s（可自由走动调整节奏）" % str(next_boss["name"])
		_move_banner_lbl.add_theme_color_override("font_color", Color(0.85, 0.94, 1.0))
		await get_tree().create_timer(2.8).timeout
		if not is_inside_tree():
			return

		# 3. Smooth cinematic black fade transition into Next Boss (zero jarring pop-in!)
		await _fade_screen(true, 0.45)
		if not is_inside_tree():
			return
		_load_current_stage()
		await _fade_screen(false, 0.45)
	else:
		await get_tree().create_timer(1.5).timeout
		if not is_inside_tree():
			return
		var grade_info := GameManager.compute_run_grade()
		var no_hit_badge := "  |  ★ 无伤剑圣" if bool(grade_info["no_hit"]) else ""
		_show_end_overlay(
			true,
			"全 关 讨 伐 完 成 !" if not GameManager.practice_single_stage else "练 习 讨 伐 完 成 !",
			"完美弹反 %d 次（弹反率 %d%% · 最高连弹 ×%d）\n受击 %d 次%s  |  用时 %.1f 秒  |  难度：%s" % [
				GameManager.total_parries,
				int(grade_info["parry_rate"]),
				GameManager.max_parry_streak,
				GameManager.total_hits_taken,
				no_hit_badge,
				GameManager.run_elapsed_sec,
				str(GameConfig.get_difficulty_data()["name"]),
			],
			"res://assets/cg/cg_victory_all.jpg",
			grade_info
		)
		AudioManager.play_bgm("bgm_victory", 0.8)


func _fade_screen(to_black: bool, dur: float = 0.42) -> void:
	if _fade_rect == null:
		return
	var tw := create_tween()
	tw.tween_property(_fade_rect, "color:a", 1.0 if to_black else 0.0, dur).set_trans(Tween.TRANS_SINE)
	await tw.finished


func _on_player_died() -> void:
	var defeat_cg := "res://assets/cg/cg_hakimi_defeat_01.jpg" if (randi() % 2 == 0) else "res://assets/cg/cg_defeat_hakimi_02.jpg"
	AudioManager.play_bgm("bgm_defeat", 0.6)
	_show_end_overlay(
		false,
		"死 · 败 北",
		"倒在 Stage %d [%s]  |  完美弹反 %d 次  |  0 秒重开回到第 1 关" % [
			int(_boss_data.get("stage", 1)),
			str(_boss_data.get("name", "")),
			GameManager.total_parries,
		],
		defeat_cg
	)


func _show_callout(text: String, color: Color) -> void:
	if _callout_lbl == null:
		return
	_callout_lbl.text = text
	_callout_lbl.add_theme_color_override("font_color", color)
	_callout_lbl.modulate.a = 1.0
	_callout_lbl.scale = Vector2(1.22, 1.22)
	if _callout_tween and _callout_tween.is_valid():
		_callout_tween.kill()
	_callout_tween = create_tween().set_parallel(true)
	_callout_tween.tween_property(_callout_lbl, "scale", Vector2.ONE, 0.18).set_trans(Tween.TRANS_BACK)
	_callout_tween.tween_property(_callout_lbl, "modulate:a", 0.0, 0.45).set_delay(0.55)


func _play_cinematic_cutscene(card_path: String, title_txt: String, bio_txt: String, quote_txt: String, accent: Color, duration_sec: float, finish_callout: String) -> void:
	_cutscene_serial += 1
	var my_serial := _cutscene_serial
	_in_cutscene = true
	_cutscene_skip_requested = false
	_cutscene_orbit_angle = -0.45
	_player.controls_locked = true
	_boss.ai_paused = true

	_set_letterbox(true, 0.35)
	_cutscene_card.texture = GameConfig.load_texture_safe(card_path)
	_cutscene_card.scale = Vector2(1.06, 1.06)
	_cutscene_title.text = title_txt
	_cutscene_title.add_theme_color_override("font_color", accent)
	_cutscene_bio.text = bio_txt
	_cutscene_bio.visible = (bio_txt != "")
	_cutscene_quote.text = quote_txt
	_cutscene_quote.visible_ratio = 0.0
	_cutscene_panel.visible = true
	_cutscene_panel.modulate.a = 0.0

	var tw_in := create_tween().set_parallel(true)
	tw_in.tween_property(_cutscene_panel, "modulate:a", 1.0, 0.38)
	tw_in.tween_property(_cutscene_card, "scale", Vector2(1.0, 1.0), duration_sec).set_trans(Tween.TRANS_SINE)
	tw_in.tween_property(_cutscene_quote, "visible_ratio", 1.0, minf(2.0, duration_sec * 0.50)).set_delay(0.30)

	var elapsed := 0.0
	while elapsed < duration_sec:
		await get_tree().process_frame
		if not is_inside_tree() or my_serial != _cutscene_serial:
			return
		elapsed += get_process_delta_time()
		if _cutscene_skip_requested and elapsed >= 0.55:
			break

	var tw_out := create_tween()
	tw_out.tween_property(_cutscene_panel, "modulate:a", 0.0, 0.28)
	await tw_out.finished
	if not is_inside_tree() or my_serial != _cutscene_serial:
		return
	_cutscene_panel.visible = false
	_set_letterbox(false, 0.28)
	_in_cutscene = false
	_player.controls_locked = false
	_boss.ai_paused = false
	_show_callout(finish_callout, accent)


func _set_letterbox(active: bool, dur: float = 0.25) -> void:
	if _letterbox_top == null or _letterbox_bot == null:
		return
	var target_h := 68.0 if active else 0.0
	var tw := create_tween().set_parallel(true)
	tw.tween_property(_letterbox_top, "offset_bottom", target_h, dur).set_trans(Tween.TRANS_SINE)
	tw.tween_property(_letterbox_bot, "offset_top", -target_h, dur).set_trans(Tween.TRANS_SINE)


func _flash_screen_tint(col: Color, dur: float) -> void:
	if _parry_flash_rect == null:
		return
	_parry_flash_rect.color = col
	var tw := create_tween()
	tw.tween_property(_parry_flash_rect, "color:a", 0.0, dur).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)


func _show_end_overlay(is_victory: bool, title_txt: String, sub_txt: String, cg_path: String, grade_info: Dictionary = {}) -> void:
	_overlay_panel.visible = true
	if _overlay_grade_lbl:
		if is_victory and not grade_info.is_empty():
			_overlay_grade_lbl.visible = true
			_overlay_grade_lbl.text = "评 级  %s   ·   %s" % [str(grade_info["grade"]), str(grade_info["title"])]
			_overlay_grade_lbl.add_theme_color_override("font_color", grade_info["color"])
		else:
			_overlay_grade_lbl.visible = false
	_overlay_title.text = title_txt
	_overlay_title.add_theme_color_override("font_color", Color(1.0, 0.88, 0.42) if is_victory else Color(1.0, 0.24, 0.28))
	_overlay_sub.text = sub_txt
	_overlay_tex.texture = GameConfig.load_texture_safe(cg_path)
	_overlay_btn_primary.text = "再来一局" if is_victory else "0 秒重开（回到第 1 关）"
	if _overlay_btn_support:
		_overlay_btn_support.visible = is_victory
	_update_mouse_mode()


func _build_hud() -> void:
	_hud_layer = CanvasLayer.new()
	add_child(_hud_layer)

	# --- TOP BOSS BAR ---
	var top_box := VBoxContainer.new()
	top_box.set_anchors_preset(Control.PRESET_TOP_WIDE)
	top_box.offset_left = 220
	top_box.offset_right = -220
	top_box.offset_top = 18
	top_box.add_theme_constant_override("separation", 5)
	_hud_layer.add_child(top_box)

	var title_row := HBoxContainer.new()
	top_box.add_child(title_row)

	_phase_dots_lbl = Label.new()
	_phase_dots_lbl.text = "● ●"
	_phase_dots_lbl.add_theme_color_override("font_color", Color(1.0, 0.22, 0.26))
	_phase_dots_lbl.add_theme_font_size_override("font_size", 20)
	title_row.add_child(_phase_dots_lbl)

	_boss_name_lbl = Label.new()
	_boss_name_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_boss_name_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_boss_name_lbl.add_theme_font_size_override("font_size", 22)
	title_row.add_child(_boss_name_lbl)

	_boss_hp_bar = _make_styled_bar(Color(0.84, 0.16, 0.22), Color(0.12, 0.08, 0.12, 0.85), 18)
	top_box.add_child(_boss_hp_bar)

	_boss_posture_bar = _make_styled_bar(Color(1.0, 0.78, 0.20), Color(0.14, 0.12, 0.08, 0.85), 10)
	top_box.add_child(_boss_posture_bar)

	_move_banner_lbl = Label.new()
	_move_banner_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_move_banner_lbl.add_theme_font_size_override("font_size", 18)
	top_box.add_child(_move_banner_lbl)

	# --- CENTER COMBAT CALLOUT ---
	_callout_lbl = Label.new()
	_callout_lbl.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_callout_lbl.position = Vector2(-240, 145)
	_callout_lbl.custom_minimum_size = Vector2(480, 48)
	_callout_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_callout_lbl.pivot_offset = Vector2(240, 24)
	_callout_lbl.add_theme_font_size_override("font_size", 32)
	_callout_lbl.modulate.a = 0.0
	_hud_layer.add_child(_callout_lbl)

	# --- BOTTOM-LEFT PLAYER HUD ---
	var bot_left := VBoxContainer.new()
	bot_left.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	bot_left.offset_left = 28
	bot_left.offset_right = 370
	bot_left.offset_top = -128
	bot_left.offset_bottom = -22
	bot_left.add_theme_constant_override("separation", 6)
	_hud_layer.add_child(bot_left)

	var p_hdr := HBoxContainer.new()
	bot_left.add_child(p_hdr)
	var p_name := Label.new()
	p_name.text = "哈基米 · 星光太刀"
	p_name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	p_name.add_theme_font_size_override("font_size", 17)
	p_hdr.add_child(p_name)

	_diff_lbl = Label.new()
	_diff_lbl.add_theme_color_override("font_color", Color(0.75, 0.82, 1.0))
	_diff_lbl.add_theme_font_size_override("font_size", 13)
	p_hdr.add_child(_diff_lbl)

	_player_hp_bar = _make_styled_bar(Color(0.28, 0.86, 0.56), Color(0.08, 0.12, 0.12, 0.85), 16)
	bot_left.add_child(_player_hp_bar)

	_player_posture_bar = _make_styled_bar(Color(0.98, 0.76, 0.25), Color(0.14, 0.12, 0.08, 0.85), 9)
	bot_left.add_child(_player_posture_bar)

	_flask_lbl = Label.new()
	_flask_lbl.text = "星光药瓶 [R]  × 3"
	_flask_lbl.add_theme_color_override("font_color", Color(0.78, 0.65, 1.0))
	_flask_lbl.add_theme_font_size_override("font_size", 16)
	bot_left.add_child(_flask_lbl)

	# --- BOTTOM-RIGHT CONTROLS & FPS ---
	var bot_right := VBoxContainer.new()
	bot_right.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	bot_right.offset_left = -480
	bot_right.offset_right = -24
	bot_right.offset_top = -78
	bot_right.offset_bottom = -18
	_hud_layer.add_child(bot_right)

	_fps_lbl = Label.new()
	_fps_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_fps_lbl.add_theme_color_override("font_color", Color(0.65, 0.92, 0.72))
	_fps_lbl.add_theme_font_size_override("font_size", 13)
	bot_right.add_child(_fps_lbl)

	var ctrl_lbl := Label.new()
	ctrl_lbl.text = "WASD 移动 | 左键 左右斩/忍杀 | Q/长按 居合 | 右键 弹反 | Shift 闪避 | Space 跳/踩头 | R 喝药 | ESC 暂停"
	ctrl_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	ctrl_lbl.add_theme_color_override("font_color", Color(0.78, 0.82, 0.92, 0.86))
	ctrl_lbl.add_theme_font_size_override("font_size", 12)
	bot_right.add_child(ctrl_lbl)

	# --- TOP-RIGHT PAUSE BUTTON ---
	var pause_btn := Button.new()
	pause_btn.text = "暂停 [ESC]"
	pause_btn.focus_mode = Control.FOCUS_NONE
	pause_btn.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	pause_btn.offset_left = -126
	pause_btn.offset_right = -20
	pause_btn.offset_top = 18
	pause_btn.offset_bottom = 52
	pause_btn.pressed.connect(func():
		AudioManager.play_sfx("ui_click")
		_set_paused(not _is_paused)
	)
	_hud_layer.add_child(pause_btn)

	# --- GOLDEN PARRY / DEATHBLOW SCREEN FLASH ---
	_parry_flash_rect = ColorRect.new()
	_parry_flash_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	_parry_flash_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_parry_flash_rect.color = Color(1.0, 0.85, 0.3, 0.0)
	_hud_layer.add_child(_parry_flash_rect)

	# --- CINEMATIC LETTERBOX BARS ---
	_letterbox_top = ColorRect.new()
	_letterbox_top.set_anchors_preset(Control.PRESET_TOP_WIDE)
	_letterbox_top.offset_bottom = 0.0
	_letterbox_top.color = Color(0.01, 0.01, 0.02, 0.96)
	_letterbox_top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hud_layer.add_child(_letterbox_top)

	_letterbox_bot = ColorRect.new()
	_letterbox_bot.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	_letterbox_bot.offset_top = 0.0
	_letterbox_bot.color = Color(0.01, 0.01, 0.02, 0.96)
	_letterbox_bot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hud_layer.add_child(_letterbox_bot)

	# --- CINEMATIC BOSS INTRO / PHASE 2 CUTSCENE OVERLAY (STRICT SPLIT LAYOUT: ZERO TEXT OVERLAP!) ---
	_cutscene_panel = Control.new()
	_cutscene_panel.set_anchors_preset(Control.PRESET_FULL_RECT)
	_cutscene_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_cutscene_panel.visible = false
	_hud_layer.add_child(_cutscene_panel)

	var cs_dim := ColorRect.new()
	cs_dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	cs_dim.color = Color(0.02, 0.02, 0.06, 0.52)
	cs_dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_cutscene_panel.add_child(cs_dim)

	var cs_margin := MarginContainer.new()
	cs_margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	cs_margin.add_theme_constant_override("margin_left", 56)
	cs_margin.add_theme_constant_override("margin_right", 56)
	cs_margin.add_theme_constant_override("margin_top", 92)
	cs_margin.add_theme_constant_override("margin_bottom", 92)
	_cutscene_panel.add_child(cs_margin)

	var cs_split := HBoxContainer.new()
	cs_split.add_theme_constant_override("separation", 36)
	cs_margin.add_child(cs_split)

	# Left 62%: Dark glass Bio & Quote Card (zero overlap with portrait!)
	var cs_left_card := PanelContainer.new()
	cs_left_card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cs_left_card.size_flags_stretch_ratio = 1.65
	cs_left_card.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var lsb := StyleBoxFlat.new()
	lsb.bg_color = Color(0.04, 0.05, 0.10, 0.86)
	lsb.border_width_left = 4
	lsb.border_color = Color(0.85, 0.72, 0.38, 0.9)
	lsb.corner_radius_top_left = 8
	lsb.corner_radius_top_right = 8
	lsb.corner_radius_bottom_left = 8
	lsb.corner_radius_bottom_right = 8
	lsb.content_margin_left = 28
	lsb.content_margin_right = 28
	lsb.content_margin_top = 24
	lsb.content_margin_bottom = 24
	cs_left_card.add_theme_stylebox_override("panel", lsb)
	cs_split.add_child(cs_left_card)

	var cs_text_box := VBoxContainer.new()
	cs_text_box.add_theme_constant_override("separation", 14)
	cs_left_card.add_child(cs_text_box)

	_cutscene_title = Label.new()
	_cutscene_title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_cutscene_title.add_theme_font_size_override("font_size", 32)
	cs_text_box.add_child(_cutscene_title)

	_cutscene_bio = Label.new()
	_cutscene_bio.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_cutscene_bio.add_theme_font_size_override("font_size", 18)
	_cutscene_bio.add_theme_color_override("font_color", Color(0.84, 0.88, 0.96))
	cs_text_box.add_child(_cutscene_bio)

	_cutscene_quote = Label.new()
	_cutscene_quote.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_cutscene_quote.add_theme_font_size_override("font_size", 22)
	_cutscene_quote.add_theme_color_override("font_color", Color(1.0, 0.94, 0.78))
	cs_text_box.add_child(_cutscene_quote)

	_cutscene_hint = Label.new()
	_cutscene_hint.text = "按 Space / 左键可跳过演出"
	_cutscene_hint.add_theme_font_size_override("font_size", 13)
	_cutscene_hint.add_theme_color_override("font_color", Color(0.72, 0.76, 0.86, 0.75))
	cs_text_box.add_child(_cutscene_hint)

	# Right 38%: Full Portrait Card with Clip so Ken-Burns scale never overflows!
	var cs_card_frame := PanelContainer.new()
	cs_card_frame.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cs_card_frame.size_flags_stretch_ratio = 1.0
	cs_card_frame.clip_contents = true
	cs_split.add_child(cs_card_frame)

	_cutscene_card = TextureRect.new()
	_cutscene_card.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_cutscene_card.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	cs_card_frame.add_child(_cutscene_card)

	# --- SEKIRO GIANT CRIMSON DEATHBLOW RED-DOT RETICLE ---
	_red_dot_reticle = Control.new()
	_red_dot_reticle.custom_minimum_size = Vector2(120, 120)
	_red_dot_reticle.pivot_offset = Vector2(60, 60)
	_red_dot_reticle.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_red_dot_reticle.visible = false
	_hud_layer.add_child(_red_dot_reticle)

	_red_dot_lbl = Label.new()
	_red_dot_lbl.custom_minimum_size = Vector2(120, 120)
	_red_dot_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_red_dot_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_red_dot_lbl.text = "●\n忍殺 [左键]"
	_red_dot_lbl.add_theme_font_size_override("font_size", 32)
	_red_dot_lbl.add_theme_color_override("font_color", Color(1.0, 0.14, 0.18))
	_red_dot_lbl.add_theme_color_override("font_outline_color", Color(0.05, 0.0, 0.0, 0.95))
	_red_dot_lbl.add_theme_constant_override("outline_size", 8)
	_red_dot_reticle.add_child(_red_dot_lbl)

	# --- F9 HIDDEN PRACTICE STAGE SELECTOR ---
	_practice_panel = PanelContainer.new()
	_practice_panel.set_anchors_preset(Control.PRESET_TOP_LEFT)
	_practice_panel.position = Vector2(24, 24)
	_practice_panel.visible = GameConfig.practice_unlocked
	_hud_layer.add_child(_practice_panel)

	var pbox := VBoxContainer.new()
	_practice_panel.add_child(pbox)
	var plbl := Label.new()
	plbl.text = "[F9] 练习选关"
	plbl.add_theme_color_override("font_color", Color(1.0, 0.85, 0.4))
	pbox.add_child(plbl)
	for i in range(GameConfig.BOSS_ROSTER.size()):
		var b := GameConfig.BOSS_ROSTER[i]
		var btn := Button.new()
		btn.text = "Stage %d: %s" % [int(b["stage"]), str(b["name"])]
		btn.focus_mode = Control.FOCUS_NONE
		var idx := i
		btn.pressed.connect(func():
			AudioManager.play_sfx("ui_confirm")
			GameManager.start_new_run(GameConfig.current_difficulty, idx, true)
			_load_current_stage()
		)
		pbox.add_child(btn)

	# --- SMOOTH STAGE TRANSITION BLACK FADE ---
	_fade_rect = ColorRect.new()
	_fade_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	_fade_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fade_rect.color = Color(0.0, 0.0, 0.0, 0.0)
	_hud_layer.add_child(_fade_rect)

	# --- DEFEAT / VICTORY CG OVERLAY ---
	_overlay_panel = ColorRect.new()
	_overlay_panel.set_anchors_preset(Control.PRESET_FULL_RECT)
	_overlay_panel.color = Color(0.02, 0.02, 0.05, 0.92)
	_overlay_panel.visible = false
	_hud_layer.add_child(_overlay_panel)

	_overlay_tex = TextureRect.new()
	_overlay_tex.set_anchors_preset(Control.PRESET_FULL_RECT)
	_overlay_tex.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_overlay_tex.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	_overlay_tex.modulate = Color(0.85, 0.85, 0.9, 0.65)
	_overlay_panel.add_child(_overlay_tex)

	var ov_box := VBoxContainer.new()
	ov_box.set_anchors_preset(Control.PRESET_CENTER)
	ov_box.offset_left = -380
	ov_box.offset_right = 380
	ov_box.offset_top = -180
	ov_box.offset_bottom = 180
	ov_box.alignment = BoxContainer.ALIGNMENT_CENTER
	ov_box.add_theme_constant_override("separation", 14)
	_overlay_panel.add_child(ov_box)

	_overlay_grade_lbl = Label.new()
	_overlay_grade_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_overlay_grade_lbl.add_theme_font_size_override("font_size", 30)
	_overlay_grade_lbl.add_theme_color_override("font_outline_color", Color(0.03, 0.02, 0.06, 0.95))
	_overlay_grade_lbl.add_theme_constant_override("outline_size", 6)
	_overlay_grade_lbl.visible = false
	ov_box.add_child(_overlay_grade_lbl)

	_overlay_title = Label.new()
	_overlay_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_overlay_title.add_theme_font_size_override("font_size", 52)
	_overlay_title.add_theme_color_override("font_outline_color", Color(0.03, 0.02, 0.06, 0.95))
	_overlay_title.add_theme_constant_override("outline_size", 7)
	ov_box.add_child(_overlay_title)

	_overlay_sub = Label.new()
	_overlay_sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_overlay_sub.add_theme_font_size_override("font_size", 19)
	_overlay_sub.add_theme_color_override("font_outline_color", Color(0.03, 0.02, 0.06, 0.92))
	_overlay_sub.add_theme_constant_override("outline_size", 4)
	ov_box.add_child(_overlay_sub)

	var btn_row := HBoxContainer.new()
	btn_row.alignment = BoxContainer.ALIGNMENT_CENTER
	btn_row.add_theme_constant_override("separation", 14)
	ov_box.add_child(btn_row)

	_overlay_btn_primary = Button.new()
	_overlay_btn_primary.focus_mode = Control.FOCUS_NONE
	_overlay_btn_primary.custom_minimum_size = Vector2(220, 48)
	_overlay_btn_primary.pressed.connect(func():
		AudioManager.play_sfx("ui_confirm")
		GameManager.restart_after_defeat()
		_load_current_stage()
	)
	btn_row.add_child(_overlay_btn_primary)

	_overlay_btn_secondary = Button.new()
	_overlay_btn_secondary.focus_mode = Control.FOCUS_NONE
	_overlay_btn_secondary.text = "返回标题界面"
	_overlay_btn_secondary.custom_minimum_size = Vector2(165, 48)
	_overlay_btn_secondary.pressed.connect(func():
		AudioManager.play_sfx("ui_click")
		GameManager.clear_hitstop()
		get_tree().change_scene_to_file("res://scenes/ui/title_screen.tscn")
	)
	btn_row.add_child(_overlay_btn_secondary)

	_overlay_btn_support = Button.new()
	_overlay_btn_support.focus_mode = Control.FOCUS_NONE
	_overlay_btn_support.text = "♥ 请哈基米吃罐头"
	_overlay_btn_support.custom_minimum_size = Vector2(195, 48)
	_overlay_btn_support.visible = false
	_overlay_btn_support.pressed.connect(func():
		AudioManager.play_sfx("ui_confirm")
		if _support_modal:
			_support_modal.visible = true
	)
	btn_row.add_child(_overlay_btn_support)

	# --- SUPPORT / DONATION MODAL (SOLID BACKING + AUTO-LOADED BG ART, ZERO TEXT BLEED!) ---
	_support_modal = PanelContainer.new()
	_support_modal.set_anchors_preset(Control.PRESET_CENTER)
	_support_modal.offset_left = -400
	_support_modal.offset_right = 400
	_support_modal.offset_top = -240
	_support_modal.offset_bottom = 240
	_support_modal.clip_contents = true
	_support_modal.visible = false
	var sup_sb := StyleBoxFlat.new()
	sup_sb.bg_color = Color(0.06, 0.05, 0.11, 0.98)
	sup_sb.border_width_left = 2
	sup_sb.border_width_right = 2
	sup_sb.border_width_top = 2
	sup_sb.border_width_bottom = 2
	sup_sb.border_color = Color(0.96, 0.80, 0.42, 0.90)
	sup_sb.corner_radius_top_left = 12
	sup_sb.corner_radius_top_right = 12
	sup_sb.corner_radius_bottom_left = 12
	sup_sb.corner_radius_bottom_right = 12
	_support_modal.add_theme_stylebox_override("panel", sup_sb)
	_hud_layer.add_child(_support_modal)

	var sup_bg_tex := GameConfig.load_texture_safe("res://assets/cg/bg_modal_support.jpg")
	if sup_bg_tex != null:
		var sup_bg := TextureRect.new()
		sup_bg.set_anchors_preset(Control.PRESET_FULL_RECT)
		sup_bg.texture = sup_bg_tex
		sup_bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		sup_bg.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		sup_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_support_modal.add_child(sup_bg)
		var sup_scrim := ColorRect.new()
		sup_scrim.set_anchors_preset(Control.PRESET_FULL_RECT)
		sup_scrim.color = Color(0.04, 0.03, 0.08, 0.68)
		sup_scrim.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_support_modal.add_child(sup_scrim)

	var sm := MarginContainer.new()
	sm.add_theme_constant_override("margin_left", 26)
	sm.add_theme_constant_override("margin_right", 26)
	sm.add_theme_constant_override("margin_top", 22)
	sm.add_theme_constant_override("margin_bottom", 22)
	_support_modal.add_child(sm)

	var svb := VBoxContainer.new()
	svb.add_theme_constant_override("separation", 12)
	sm.add_child(svb)

	var stitle := Label.new()
	stitle.text = "♥ 请哈基米吃一罐星光罐头！"
	stitle.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	stitle.add_theme_font_size_override("font_size", 24)
	stitle.add_theme_color_override("font_color", Color(1.0, 0.88, 0.45))
	svb.add_child(stitle)

	var ssplit := HBoxContainer.new()
	ssplit.add_theme_constant_override("separation", 18)
	svb.add_child(ssplit)

	var sbody := Label.new()
	sbody.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sbody.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	sbody.text = (
		"感谢通关 NYA! PARRY！本作本体 100% 免费、无广告、无内购。\n"
		+ "虽然制作中借助了 AI 辅助，但也倾注了作者大量的时间、心血与反复打磨。一个人坚持开发很不容易，如果你享受这场打铁对决，欢迎任意打赏支持作者继续更新：\n"
		+ "  • 新角色与隐藏第 7 位 Boss「算力奇点」\n"
		+ "  • 新招式、新主题场景、更细腻的动作与新时装！\n"
		+ "Thank you for playing! Optional tips help fuel future bosses, movesets, arenas & animations!"
	)
	ssplit.add_child(sbody)

	var qr_tex := GameConfig.load_texture_safe("res://assets/ui/support_qr.png")
	if qr_tex != null:
		var qr_rect := TextureRect.new()
		qr_rect.texture = qr_tex
		qr_rect.custom_minimum_size = Vector2(180, 210)
		qr_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		qr_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		ssplit.add_child(qr_rect)

	var sclose := Button.new()
	sclose.text = "谢谢猫猫，继续逛逛"
	sclose.focus_mode = Control.FOCUS_NONE
	sclose.custom_minimum_size = Vector2(200, 40)
	sclose.pressed.connect(func():
		AudioManager.play_sfx("ui_click")
		_support_modal.visible = false
	)
	svb.add_child(sclose)

	# --- FULL ESC PAUSE & REST MENU ---
	_pause_panel = ColorRect.new()
	_pause_panel.set_anchors_preset(Control.PRESET_FULL_RECT)
	_pause_panel.color = Color(0.02, 0.02, 0.06, 0.78)
	_pause_panel.visible = false
	_hud_layer.add_child(_pause_panel)

	var pcard := PanelContainer.new()
	pcard.set_anchors_preset(Control.PRESET_CENTER)
	pcard.offset_left = -310
	pcard.offset_right = 310
	pcard.offset_top = -240
	pcard.offset_bottom = 240
	var pcard_sb := StyleBoxFlat.new()
	pcard_sb.bg_color = Color(0.06, 0.05, 0.11, 0.97)
	pcard_sb.border_width_left = 2
	pcard_sb.border_width_right = 2
	pcard_sb.border_width_top = 2
	pcard_sb.border_width_bottom = 2
	pcard_sb.border_color = Color(0.88, 0.76, 0.42, 0.85)
	pcard_sb.corner_radius_top_left = 12
	pcard_sb.corner_radius_top_right = 12
	pcard_sb.corner_radius_bottom_left = 12
	pcard_sb.corner_radius_bottom_right = 12
	pcard.add_theme_stylebox_override("panel", pcard_sb)
	_pause_panel.add_child(pcard)

	var pm := MarginContainer.new()
	pm.add_theme_constant_override("margin_left", 28)
	pm.add_theme_constant_override("margin_right", 28)
	pm.add_theme_constant_override("margin_top", 24)
	pm.add_theme_constant_override("margin_bottom", 24)
	pcard.add_child(pm)

	var pvb := VBoxContainer.new()
	pvb.add_theme_constant_override("separation", 14)
	pm.add_child(pvb)

	var ptitle := Label.new()
	ptitle.text = "暂 停 休 息  ·  NYA! PARRY"
	ptitle.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	ptitle.add_theme_font_size_override("font_size", 28)
	ptitle.add_theme_color_override("font_color", Color(1.0, 0.92, 0.65))
	pvb.add_child(ptitle)

	_pause_stats_lbl = Label.new()
	_pause_stats_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_pause_stats_lbl.add_theme_font_size_override("font_size", 14)
	_pause_stats_lbl.add_theme_color_override("font_color", Color(0.78, 0.86, 0.98))
	pvb.add_child(_pause_stats_lbl)

	# BGM Volume Slider
	var bgm_row := HBoxContainer.new()
	bgm_row.add_theme_constant_override("separation", 12)
	pvb.add_child(bgm_row)
	var bgm_lbl := Label.new()
	bgm_lbl.text = "音乐音量 (BGM)"
	bgm_lbl.custom_minimum_size = Vector2(130, 0)
	bgm_row.add_child(bgm_lbl)
	var bgm_slider := HSlider.new()
	bgm_slider.min_value = 0.0
	bgm_slider.max_value = 1.0
	bgm_slider.step = 0.05
	bgm_slider.value = AudioManager.bgm_volume_linear
	bgm_slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bgm_slider.value_changed.connect(func(v: float):
		AudioManager.set_bgm_volume(v)
		GameManager.save_persistent_progress()
	)
	bgm_row.add_child(bgm_slider)

	# SFX Volume Slider
	var sfx_row := HBoxContainer.new()
	sfx_row.add_theme_constant_override("separation", 12)
	pvb.add_child(sfx_row)
	var sfx_lbl := Label.new()
	sfx_lbl.text = "打铁音效 (SFX)"
	sfx_lbl.custom_minimum_size = Vector2(130, 0)
	sfx_row.add_child(sfx_lbl)
	var sfx_slider := HSlider.new()
	sfx_slider.min_value = 0.0
	sfx_slider.max_value = 1.0
	sfx_slider.step = 0.05
	sfx_slider.value = AudioManager.sfx_volume_linear
	sfx_slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sfx_slider.value_changed.connect(func(v: float):
		AudioManager.set_sfx_volume(v)
		AudioManager.play_sfx("ui_click")
		GameManager.save_persistent_progress()
	)
	sfx_row.add_child(sfx_slider)

	var ptip := Label.new()
	ptip.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	ptip.text = "见招拆招技巧：平 A 2~3 刀压制 → 听见 Boss 招架弹开火花后立刻按【右键】弹反其反击斩！危下扫按【Space】跳起踩头！"
	ptip.add_theme_font_size_override("font_size", 13)
	ptip.add_theme_color_override("font_color", Color(0.84, 0.88, 0.96, 0.88))
	pvb.add_child(ptip)

	var btn_resume := Button.new()
	btn_resume.text = "继续战斗 [ESC]"
	btn_resume.focus_mode = Control.FOCUS_NONE
	btn_resume.custom_minimum_size = Vector2(0, 44)
	btn_resume.pressed.connect(func():
		AudioManager.play_sfx("ui_confirm")
		_set_paused(false)
	)
	pvb.add_child(btn_resume)

	var btn_retry := Button.new()
	btn_retry.text = "重新挑战本关"
	btn_retry.focus_mode = Control.FOCUS_NONE
	btn_retry.custom_minimum_size = Vector2(0, 42)
	btn_retry.pressed.connect(func():
		AudioManager.play_sfx("ui_confirm")
		_set_paused(false)
		var cfg := GameConfig.get_difficulty_data()
		GameManager.player_hp = GameManager.PLAYER_MAX_HP
		GameManager.player_flasks = int(cfg["initial_flasks"])
		_load_current_stage()
	)
	pvb.add_child(btn_retry)

	var btn_title := Button.new()
	btn_title.text = "返回标题界面"
	btn_title.focus_mode = Control.FOCUS_NONE
	btn_title.custom_minimum_size = Vector2(0, 42)
	btn_title.pressed.connect(func():
		AudioManager.play_sfx("ui_click")
		_set_paused(false)
		GameManager.clear_hitstop()
		get_tree().change_scene_to_file("res://scenes/ui/title_screen.tscn")
	)
	pvb.add_child(btn_title)


func _make_styled_bar(fill_col: Color, bg_col: Color, height_px: int) -> ProgressBar:
	var bar := ProgressBar.new()
	bar.custom_minimum_size = Vector2(0, height_px)
	bar.show_percentage = false
	var sb_bg := StyleBoxFlat.new()
	sb_bg.bg_color = bg_col
	sb_bg.corner_radius_top_left = 4
	sb_bg.corner_radius_top_right = 4
	sb_bg.corner_radius_bottom_left = 4
	sb_bg.corner_radius_bottom_right = 4
	var sb_fill := StyleBoxFlat.new()
	sb_fill.bg_color = fill_col
	sb_fill.corner_radius_top_left = 4
	sb_fill.corner_radius_top_right = 4
	sb_fill.corner_radius_bottom_left = 4
	sb_fill.corner_radius_bottom_right = 4
	bar.add_theme_stylebox_override("background", sb_bg)
	bar.add_theme_stylebox_override("fill", sb_fill)
	return bar
