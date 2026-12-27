class_name SlashVfx3D
extends Node3D
## High-impact Sekiro 3D VFX: Curved Slash Arcs, Blazing Golden Parry Spark Fountain,
## Charge Iai Flash, Footstep Dust Puffs, and Z-Lunge Afterimages.

static var _slash_tex: Texture2D
static var _ring_tex: Texture2D
static var _cached_arc_mesh: ArrayMesh
static var _cached_spark_mesh: BoxMesh
static var _cached_beam_mesh: BoxMesh
static var _cached_ember_mesh: SphereMesh
static var _cached_ring_quad: QuadMesh
static var _is_web: bool = false


static func _ensure_assets() -> void:
	_is_web = OS.has_feature("web")
	if _slash_tex == null:
		_slash_tex = GameConfig.load_texture_safe("res://assets/sprites/vfx/vfx_slash_arc.png")
	if _ring_tex == null:
		_ring_tex = GameConfig.load_texture_safe("res://assets/sprites/vfx/vfx_magic_ring.png")
	if _cached_arc_mesh == null:
		_cached_arc_mesh = _build_curved_arc_mesh(2.65, 1.65, 195.0, 18 if _is_web else 26)
	if _cached_spark_mesh == null:
		_cached_spark_mesh = BoxMesh.new()
		# Realistic razor-thin steel spark needle filament (like real welding/katana grinding sparks!)
		_cached_spark_mesh.size = Vector3(0.018, 0.018, 0.62)
	if _cached_beam_mesh == null:
		_cached_beam_mesh = BoxMesh.new()
		_cached_beam_mesh.size = Vector3(1.0, 1.0, 1.0)
	if _cached_ember_mesh == null:
		_cached_ember_mesh = SphereMesh.new()
		_cached_ember_mesh.radius = 0.08
		_cached_ember_mesh.height = 0.16
	if _cached_ring_quad == null:
		_cached_ring_quad = QuadMesh.new()
		_cached_ring_quad.size = Vector2(1.8, 1.8)


static func prewarm(parent: Node) -> void:
	_ensure_assets()
	var hidden_pos := Vector3(0.0, -40.0, 0.0)
	spawn_slash(parent, hidden_pos, Vector3.FORWARD, Color(1, 1, 1), 0.0, 0.01)
	spawn_parry_sparks(parent, hidden_pos, false, Color(1, 1, 1))
	spawn_ground_shockwave(parent, hidden_pos, Color(1, 1, 1), 0.1)
	spawn_footstep_dust(parent, hidden_pos)


static func _build_curved_arc_mesh(radius: float = 2.4, width: float = 1.35, arc_deg: float = 170.0, segs: int = 20) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)

	var half_rad := deg_to_rad(arc_deg) * 0.5
	var inner_r := maxf(0.25, radius - width)

	for i in range(segs):
		var t0 := float(i) / float(segs)
		var t1 := float(i + 1) / float(segs)
		var a0 := lerpf(-half_rad, half_rad, t0)
		var a1 := lerpf(-half_rad, half_rad, t1)

		var p0_in := Vector3(sin(a0) * inner_r, 0.0, cos(a0) * inner_r)
		var p0_out := Vector3(sin(a0) * radius, 0.0, cos(a0) * radius)
		var p1_in := Vector3(sin(a1) * inner_r, 0.0, cos(a1) * inner_r)
		var p1_out := Vector3(sin(a1) * radius, 0.0, cos(a1) * radius)

		st.set_uv(Vector2(t0, 1.0))
		st.add_vertex(p0_in)
		st.set_uv(Vector2(t0, 0.0))
		st.add_vertex(p0_out)
		st.set_uv(Vector2(t1, 0.0))
		st.add_vertex(p1_out)

		st.set_uv(Vector2(t0, 1.0))
		st.add_vertex(p0_in)
		st.set_uv(Vector2(t1, 0.0))
		st.add_vertex(p1_out)
		st.set_uv(Vector2(t1, 1.0))
		st.add_vertex(p1_in)

	st.generate_normals()
	return st.commit()


static func spawn_slash(
	parent: Node,
	world_pos: Vector3,
	forward_dir: Vector3,
	color: Color = Color(0.75, 0.92, 1.0),
	tilt_deg: float = -20.0,
	scale_mult: float = 1.0,
	reverse_sweep: bool = false,
	duration_scale: float = 1.0
) -> void:
	## Readable, sweeping dual-layer anime slash arc with lingering elemental afterglow & drifting spark motes!
	_ensure_assets()
	var root := Node3D.new()
	parent.add_child(root)
	root.global_position = world_pos

	var flat_fwd := Vector3(forward_dir.x, 0.0, forward_dir.z)
	if flat_fwd.length_squared() < 0.001:
		flat_fwd = Vector3.FORWARD
	else:
		flat_fwd = flat_fwd.normalized()

	root.look_at(world_pos + flat_fwd, Vector3.UP)
	root.rotate_object_local(Vector3.FORWARD, deg_to_rad(tilt_deg))
	var base_scale := Vector3(-scale_mult if reverse_sweep else scale_mult, scale_mult, scale_mult)
	root.scale = base_scale * 0.78

	# 1. Outer vibrant elemental arc
	var mi := MeshInstance3D.new()
	mi.mesh = _cached_arc_mesh
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.albedo_color = Color(color.r * 1.65, color.g * 1.65, color.b * 1.65, 0.98)
	if _slash_tex:
		mat.albedo_texture = _slash_tex
	mi.material_override = mat
	mi.rotation_degrees.y = -78.0
	root.add_child(mi)

	# 2. Inner white-hot blade edge core (makes every swing super crisp & legible!)
	var core := MeshInstance3D.new()
	core.mesh = _cached_arc_mesh
	core.scale = Vector3(0.86, 1.0, 0.86)
	core.position.y = 0.03
	var cmat := StandardMaterial3D.new()
	cmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	cmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	cmat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	cmat.cull_mode = BaseMaterial3D.CULL_DISABLED
	cmat.albedo_color = Color(2.2, 2.15, 2.05, 0.94)
	if _slash_tex:
		cmat.albedo_texture = _slash_tex
	core.material_override = cmat
	core.rotation_degrees.y = -78.0
	root.add_child(core)

	var d := maxf(0.65, duration_scale)
	var sweep_dur := 0.25 * d
	var hold_delay := 0.16 * d
	var fade_dur := 0.34 * d

	var tw := root.create_tween().set_parallel(true)
	tw.tween_property(mi, "rotation_degrees:y", 88.0, sweep_dur).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.tween_property(core, "rotation_degrees:y", 92.0, sweep_dur * 0.92).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.tween_property(root, "scale", base_scale * 1.38, sweep_dur * 1.15).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_property(cmat, "albedo_color:a", 0.0, fade_dur * 0.72).set_delay(hold_delay * 0.65)
	tw.tween_property(mat, "albedo_color:a", 0.0, fade_dur).set_delay(hold_delay)

	# 3. Drifting luminous motes along the blade arc so the swing path remains readable in mid-air
	if scale_mult >= 0.5:
		var mote_n := 5 if _is_web else 9
		var mmat := StandardMaterial3D.new()
		mmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mmat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		mmat.albedo_color = Color(color.r * 1.9, color.g * 1.9, color.b * 2.0, 0.92)
		for i in range(mote_n):
			var sp := MeshInstance3D.new()
			sp.mesh = _cached_ember_mesh
			sp.material_override = mmat
			var ang := lerpf(-1.35, 1.35, float(i) / maxf(1.0, float(mote_n - 1)))
			var r := randf_range(1.6, 2.55)
			var p0 := Vector3(sin(ang) * r, randf_range(-0.12, 0.12), cos(ang) * r)
			sp.position = p0
			sp.scale = Vector3.ONE * randf_range(0.32, 0.62)
			root.add_child(sp)
			tw.tween_property(sp, "position", p0 * 1.35 + Vector3(0, randf_range(0.15, 0.45), 0), fade_dur + hold_delay).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
			tw.tween_property(sp, "scale", Vector3.ONE * 0.04, fade_dur + hold_delay)
		tw.tween_property(mmat, "albedo_color:a", 0.0, fade_dur + hold_delay)

	tw.chain().tween_callback(root.queue_free)


static func spawn_thrust_lance(
	parent: Node,
	world_pos: Vector3,
	forward_dir: Vector3,
	color: Color = Color(1.0, 0.35, 0.42),
	length_m: float = 5.4,
	duration_scale: float = 1.0
) -> void:
	## Piercing 3D thrust spear-beam + expanding concentric sonic rings (distinct from slashes!)
	_ensure_assets()
	var root := Node3D.new()
	parent.add_child(root)
	root.global_position = world_pos

	var flat_fwd := Vector3(forward_dir.x, 0.0, forward_dir.z)
	flat_fwd = flat_fwd.normalized() if flat_fwd.length_squared() > 0.001 else Vector3.FORWARD
	root.look_at(world_pos + flat_fwd, Vector3.UP)

	var d := maxf(0.7, duration_scale)
	var tw := root.create_tween().set_parallel(true)

	# Outer elemental lance beam
	var lance := MeshInstance3D.new()
	lance.mesh = _cached_beam_mesh
	lance.position = Vector3(0.0, 0.0, -length_m * 0.42)
	lance.scale = Vector3(0.34, 0.34, 0.25)
	var lmat := StandardMaterial3D.new()
	lmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	lmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	lmat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	lmat.albedo_color = Color(color.r * 1.85, color.g * 1.75, color.b * 1.85, 0.95)
	lance.material_override = lmat
	root.add_child(lance)

	# White-hot inner piercing core
	var core := MeshInstance3D.new()
	core.mesh = _cached_beam_mesh
	core.position = Vector3(0.0, 0.0, -length_m * 0.44)
	core.scale = Vector3(0.14, 0.14, 0.25)
	var cmat := StandardMaterial3D.new()
	cmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	cmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	cmat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	cmat.albedo_color = Color(2.4, 2.3, 2.1, 0.98)
	core.material_override = cmat
	root.add_child(core)

	tw.tween_property(lance, "scale", Vector3(0.58, 0.58, length_m), 0.16 * d).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
	tw.tween_property(core, "scale", Vector3(0.22, 0.22, length_m * 1.04), 0.14 * d).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
	tw.tween_property(lmat, "albedo_color:a", 0.0, 0.36 * d).set_delay(0.16 * d)
	tw.tween_property(cmat, "albedo_color:a", 0.0, 0.28 * d).set_delay(0.12 * d)

	# 2 Concentric sonic shock rings bursting around the piercing thrust!
	for i in range(2):
		var ring := MeshInstance3D.new()
		ring.mesh = _cached_ring_quad
		ring.position = Vector3(0.0, 0.0, -(1.1 + float(i) * 1.65))
		ring.scale = Vector3.ONE * 0.28
		var rmat := StandardMaterial3D.new()
		rmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		rmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		rmat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		rmat.cull_mode = BaseMaterial3D.CULL_DISABLED
		rmat.albedo_texture = _ring_tex
		rmat.albedo_color = Color(color.r * 1.9, color.g * 1.8, color.b * 1.9, 0.92)
		ring.material_override = rmat
		root.add_child(ring)
		var del := float(i) * 0.055 * d
		tw.tween_property(ring, "scale", Vector3.ONE * (1.85 + float(i) * 0.55), 0.38 * d).set_delay(del).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
		tw.tween_property(rmat, "albedo_color:a", 0.0, 0.38 * d).set_delay(del + 0.08 * d)

	tw.chain().tween_callback(root.queue_free)


static func spawn_windup_charge(
	parent: Node,
	world_pos: Vector3,
	color: Color = Color(1.0, 0.85, 0.45),
	charge_dur: float = 0.44,
	is_perilous: bool = false
) -> void:
	## Visible converging elemental charge aura during Boss windup so the player clearly reads incoming attacks!
	_ensure_assets()
	var root := Node3D.new()
	parent.add_child(root)
	root.global_position = world_pos

	var ring := MeshInstance3D.new()
	ring.mesh = _cached_ring_quad
	ring.scale = Vector3.ONE * (2.65 if is_perilous else 2.05)
	var rmat := StandardMaterial3D.new()
	rmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	rmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	rmat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	rmat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	rmat.cull_mode = BaseMaterial3D.CULL_DISABLED
	rmat.albedo_texture = _ring_tex
	var col := Color(1.0, 0.18, 0.24) if is_perilous else color
	rmat.albedo_color = Color(col.r * 1.7, col.g * 1.6, col.b * 1.7, 0.0)
	ring.material_override = rmat
	root.add_child(ring)

	var d := maxf(0.24, charge_dur)
	var tw := root.create_tween().set_parallel(true)
	tw.tween_property(rmat, "albedo_color:a", 0.88 if is_perilous else 0.72, d * 0.28)
	tw.tween_property(ring, "scale", Vector3.ONE * 0.38, d * 0.85).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.tween_property(rmat, "albedo_color:a", 0.0, d * 0.28).set_delay(d * 0.74)

	# Inward-converging energy motes
	var cnt := 5 if _is_web else 8
	var mmat := StandardMaterial3D.new()
	mmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mmat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	mmat.albedo_color = Color(col.r * 2.0, col.g * 1.9, col.b * 2.0, 0.92)
	for i in range(cnt):
		var m := MeshInstance3D.new()
		m.mesh = _cached_ember_mesh
		m.material_override = mmat
		var ang := TAU * float(i) / float(cnt) + randf_range(-0.2, 0.2)
		var rad := randf_range(1.4, 2.2)
		m.position = Vector3(cos(ang) * rad, randf_range(-0.6, 0.9), sin(ang) * rad)
		m.scale = Vector3.ONE * randf_range(0.35, 0.65)
		root.add_child(m)
		tw.tween_property(m, "position", Vector3.ZERO, d * 0.88).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		tw.tween_property(m, "scale", Vector3.ONE * 0.08, d * 0.88)
	tw.tween_property(mmat, "albedo_color:a", 0.0, d * 0.25).set_delay(d * 0.75)
	tw.chain().tween_callback(root.queue_free)


static func spawn_danger_lane(
	parent: Node,
	start_floor_pos: Vector3,
	forward_dir: Vector3,
	length_m: float = 6.2,
	duration_sec: float = 0.62
) -> void:
	## Floor red warning corridor for perilous Thrust attacks so players immediately distinguish Thrust vs Low Sweep!
	_ensure_assets()
	var root := Node3D.new()
	parent.add_child(root)
	root.global_position = Vector3(start_floor_pos.x, 0.07, start_floor_pos.z)
	var flat_fwd := Vector3(forward_dir.x, 0.0, forward_dir.z)
	flat_fwd = flat_fwd.normalized() if flat_fwd.length_squared() > 0.001 else Vector3.FORWARD
	root.look_at(root.global_position + flat_fwd, Vector3.UP)

	var lane := MeshInstance3D.new()
	var qm := QuadMesh.new()
	qm.size = Vector2(1.45, length_m)
	lane.mesh = qm
	lane.rotation_degrees.x = -90.0
	lane.position = Vector3(0.0, 0.0, -length_m * 0.5)
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.albedo_color = Color(1.0, 0.14, 0.20, 0.0)
	lane.material_override = mat
	root.add_child(lane)

	var d := maxf(0.32, duration_sec)
	var tw := root.create_tween().set_parallel(true)
	tw.tween_property(mat, "albedo_color:a", 0.56, d * 0.28)
	tw.tween_property(lane, "scale:x", 1.18, d * 0.65).set_trans(Tween.TRANS_SINE)
	tw.tween_property(mat, "albedo_color:a", 0.0, d * 0.35).set_delay(d * 0.68)
	tw.chain().tween_callback(root.queue_free)


static func spawn_boss_slam_pillar(
	parent: Node,
	floor_pos: Vector3,
	color: Color = Color(0.55, 0.85, 1.0),
	scale_mult: float = 1.0
) -> void:
	## Spectacular Boss heavy slam / shockwave VFX: double concentric floor shockwaves + skyward elemental light pillar!
	_ensure_assets()
	spawn_ground_shockwave(parent, floor_pos, color, 6.2 * scale_mult)
	spawn_ground_shockwave(parent, floor_pos + Vector3(0.0, 0.04, 0.0), Color(1.0, 0.94, 0.78), 4.1 * scale_mult)

	var root := Node3D.new()
	parent.add_child(root)
	root.global_position = Vector3(floor_pos.x, 0.05, floor_pos.z)

	var pillar := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = 1.35 * scale_mult
	cyl.bottom_radius = 0.55 * scale_mult
	cyl.height = 8.5 * scale_mult
	cyl.radial_segments = 16
	pillar.mesh = cyl
	pillar.position.y = cyl.height * 0.48
	pillar.scale = Vector3(0.35, 0.15, 0.35)
	var pmat := StandardMaterial3D.new()
	pmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	pmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	pmat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	pmat.cull_mode = BaseMaterial3D.CULL_DISABLED
	pmat.albedo_color = Color(color.r * 1.85, color.g * 1.80, color.b * 1.95, 0.82)
	pillar.material_override = pmat
	root.add_child(pillar)

	var tw := root.create_tween().set_parallel(true)
	tw.tween_property(pillar, "scale", Vector3(1.45, 1.15, 1.45), 0.24).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
	tw.tween_property(pmat, "albedo_color:a", 0.0, 0.56).set_delay(0.18)

	# Rising burst of fiery/cosmic elemental shards from impact crater
	var shard_n := 8 if _is_web else 14
	var smat := StandardMaterial3D.new()
	smat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	smat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	smat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	smat.albedo_color = Color(color.r * 2.1, color.g * 2.0, color.b * 2.2, 0.96)
	for i in range(shard_n):
		var em := MeshInstance3D.new()
		em.mesh = _cached_ember_mesh
		em.material_override = smat
		var ang := TAU * float(i) / float(shard_n) + randf_range(-0.2, 0.2)
		var r0 := randf_range(0.4, 1.5)
		em.position = Vector3(cos(ang) * r0, 0.2, sin(ang) * r0)
		em.scale = Vector3.ONE * randf_range(0.45, 0.95)
		root.add_child(em)
		var r1 := randf_range(2.8, 5.4) * scale_mult
		tw.tween_property(em, "position", Vector3(cos(ang) * r1, randf_range(1.6, 4.4), sin(ang) * r1), 0.65).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		tw.tween_property(em, "scale", Vector3.ONE * 0.05, 0.65)
	tw.tween_property(smat, "albedo_color:a", 0.0, 0.65)
	tw.chain().tween_callback(root.queue_free)


static func spawn_boss_sweep_wave(
	parent: Node,
	floor_pos: Vector3,
	forward_dir: Vector3,
	color: Color = Color(1.0, 0.22, 0.30)
) -> void:
	## Dramatic low-ankle 360° crimson sweep wave + wide crescent so Perilous Sweeps look epic & unmistakably jumpable!
	_ensure_assets()
	spawn_ground_shockwave(parent, floor_pos, color, 6.4)
	spawn_slash(parent, floor_pos + Vector3(0.0, 0.42, 0.0), forward_dir, color, 2.0, 1.85, false, 1.85)
	spawn_slash(parent, floor_pos + Vector3(0.0, 0.56, 0.0), forward_dir, Color(1.0, 0.78, 0.35), -2.0, 1.55, true, 1.65)


static func spawn_boss_cast_seal(
	parent: Node,
	world_pos: Vector3,
	forward_dir: Vector3,
	color: Color = Color(0.45, 0.82, 1.0)
) -> void:
	## Luminous vertical casting magic seal right in front of Boss when firing projectile salvos!
	_ensure_assets()
	var seal := MeshInstance3D.new()
	seal.mesh = _cached_ring_quad
	seal.scale = Vector3.ONE * 0.35
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.albedo_texture = _ring_tex
	mat.albedo_color = Color(color.r * 1.9, color.g * 1.85, color.b * 2.0, 0.92)
	seal.material_override = mat
	parent.add_child(seal)
	seal.global_position = world_pos
	var flat_fwd := Vector3(forward_dir.x, 0.0, forward_dir.z)
	flat_fwd = flat_fwd.normalized() if flat_fwd.length_squared() > 0.001 else Vector3.FORWARD
	seal.look_at(world_pos + flat_fwd, Vector3.UP)

	var tw := seal.create_tween().set_parallel(true)
	tw.tween_property(seal, "scale", Vector3.ONE * 2.15, 0.28).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
	tw.tween_property(seal, "rotation_degrees:z", 140.0, 0.65)
	tw.tween_property(mat, "albedo_color:a", 0.0, 0.42).set_delay(0.24)
	tw.chain().tween_callback(seal.queue_free)


static func spawn_parry_sparks(parent: Node, world_pos: Vector3, is_perfect: bool = true, tint: Color = Color(1.0, 0.58, 0.16)) -> void:
	## Realistic hot-steel welding/katana parry sparks: crisp pinpoint flash + fine white-amber-orange filaments!
	_ensure_assets()
	var root := Node3D.new()
	parent.add_child(root)
	root.global_position = world_pos

	# 1. Tight white-hot pinpoint blade clash flash (compact, never a giant yellow magic circle!)
	var core := MeshInstance3D.new()
	core.mesh = _cached_ring_quad
	core.scale = Vector3.ONE * (0.55 if is_perfect else 0.30)
	var cmat := StandardMaterial3D.new()
	cmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	cmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	cmat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	cmat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	cmat.cull_mode = BaseMaterial3D.CULL_DISABLED
	cmat.no_depth_test = true
	cmat.albedo_color = Color(2.4, 2.0, 1.35, 0.95) if is_perfect else Color(1.1, 1.15, 1.3, 0.75)
	if _ring_tex:
		cmat.albedo_texture = _ring_tex
	core.material_override = cmat
	root.add_child(core)

	var tw_core := root.create_tween().set_parallel(true)
	tw_core.tween_property(core, "scale", Vector3.ONE * (1.45 if is_perfect else 0.75), 0.18).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
	tw_core.tween_property(cmat, "albedo_color:a", 0.0, 0.18)

	# 2. Realistic fine steel spark filaments spraying outward with natural gravity arc!
	var streak_count := (16 if _is_web else 26) if is_perfect else (5 if _is_web else 8)
	var smat_white := StandardMaterial3D.new()
	smat_white.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	smat_white.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	smat_white.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	smat_white.no_depth_test = is_perfect
	smat_white.albedo_color = Color(2.6, 2.35, 1.75, 1.0) # White-hot iron core

	var smat_amber := StandardMaterial3D.new()
	smat_amber.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	smat_amber.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	smat_amber.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	smat_amber.no_depth_test = is_perfect
	smat_amber.albedo_color = Color(2.4, 1.15, 0.22, 1.0) if is_perfect else Color(1.1, 1.15, 1.3, 0.85) # Hot amber-orange steel spark

	var tw := root.create_tween().set_parallel(true)
	for i in range(streak_count):
		var sp := MeshInstance3D.new()
		sp.mesh = _cached_spark_mesh
		sp.material_override = smat_white if (i % 3 == 0 and is_perfect) else smat_amber
		var len_mul := randf_range(0.65, 1.45) if is_perfect else randf_range(0.35, 0.65)
		sp.scale = Vector3(1.0, 1.0, len_mul)
		root.add_child(sp)

		var dir := Vector3(randf_range(-1.0, 1.0), randf_range(0.05, 1.15), randf_range(-1.0, 1.0)).normalized()
		if dir.length_squared() < 0.01:
			dir = Vector3.UP
		sp.look_at(world_pos + dir, Vector3.UP)
		var dist := randf_range(1.8, 4.4) if is_perfect else randf_range(0.7, 1.6)
		var dur := randf_range(0.28, 0.54) if is_perfect else randf_range(0.14, 0.24)
		var end_pos := dir * dist + Vector3(0.0, -1.35 if is_perfect else -0.45, 0.0)
		tw.tween_property(sp, "position", end_pos, dur).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		tw.tween_property(sp, "scale", Vector3(0.35, 0.35, 0.12), dur)

	# 3. Tiny lingering incandescent spark specks falling under gravity
	if is_perfect:
		var speck_count := 8 if _is_web else 14
		for j in range(speck_count):
			var em := MeshInstance3D.new()
			em.mesh = _cached_ember_mesh
			em.scale = Vector3.ONE * 0.32
			em.material_override = smat_amber
			root.add_child(em)
			var edir := Vector3(randf_range(-1.0, 1.0), randf_range(0.2, 1.2), randf_range(-1.0, 1.0)).normalized()
			var edur := randf_range(0.42, 0.72)
			tw.tween_property(em, "position", edir * randf_range(1.2, 3.2) + Vector3(0, -1.75, 0), edur).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
			tw.tween_property(em, "scale", Vector3.ONE * 0.04, edur)

	var max_dur := 0.68 if is_perfect else 0.26
	tw.tween_property(smat_amber, "albedo_color:a", 0.0, max_dur)
	tw.tween_property(smat_white, "albedo_color:a", 0.0, max_dur * 0.65)
	tw.chain().tween_callback(root.queue_free)


static func spawn_footstep_dust(parent: Node, world_pos: Vector3, tint: Color = Color(0.75, 0.82, 0.96, 0.36)) -> void:
	_ensure_assets()
	var puff := MeshInstance3D.new()
	puff.mesh = _cached_ember_mesh
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_color = tint
	puff.material_override = mat
	parent.add_child(puff)
	puff.global_position = world_pos + Vector3(randf_range(-0.22, 0.22), 0.1, randf_range(-0.22, 0.22))
	puff.scale = Vector3(1.8, 0.8, 1.8)

	var tw := puff.create_tween().set_parallel(true)
	tw.tween_property(puff, "position", puff.position + Vector3(0.0, 0.45, 0.0), 0.34).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_property(puff, "scale", Vector3(3.6, 1.4, 3.6), 0.34)
	tw.tween_property(mat, "albedo_color:a", 0.0, 0.34)
	tw.chain().tween_callback(puff.queue_free)


static func spawn_starlight_domain(parent: Node, center_pos: Vector3, duration_sec: float = 3.1) -> void:
	## Dramatic anime-ultimate spinning double Starlight Magic Seal + rising stardust particles!
	_ensure_assets()
	var root := Node3D.new()
	parent.add_child(root)
	root.global_position = Vector3(center_pos.x, 0.06, center_pos.z)

	# Outer giant spinning magic ring
	var outer := MeshInstance3D.new()
	outer.mesh = _cached_ring_quad
	outer.rotation_degrees.x = -90.0
	outer.scale = Vector3.ONE * 0.5
	var omat := StandardMaterial3D.new()
	omat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	omat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	omat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	omat.cull_mode = BaseMaterial3D.CULL_DISABLED
	omat.albedo_texture = _ring_tex
	omat.albedo_color = Color(0.85, 0.45, 1.4, 0.0)
	outer.material_override = omat
	root.add_child(outer)

	# Inner counter-spinning golden ring
	var inner := MeshInstance3D.new()
	inner.mesh = _cached_ring_quad
	inner.rotation_degrees.x = -90.0
	inner.position.y = 0.02
	inner.scale = Vector3.ONE * 0.3
	var imat := StandardMaterial3D.new()
	imat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	imat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	imat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	imat.cull_mode = BaseMaterial3D.CULL_DISABLED
	imat.albedo_texture = _ring_tex
	imat.albedo_color = Color(1.4, 1.05, 0.42, 0.0)
	inner.material_override = imat
	root.add_child(inner)

	var tw := root.create_tween().set_parallel(true)
	tw.tween_property(outer, "scale", Vector3.ONE * 6.4, 0.42).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
	tw.tween_property(inner, "scale", Vector3.ONE * 3.8, 0.38).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
	tw.tween_property(omat, "albedo_color:a", 0.78, 0.25)
	tw.tween_property(imat, "albedo_color:a", 0.85, 0.25)
	tw.tween_property(outer, "rotation_degrees:y", 180.0, duration_sec)
	tw.tween_property(inner, "rotation_degrees:y", -270.0, duration_sec)

	# Rising glowing stardust motes floating upward inside the domain!
	var mote_count := 16 if _is_web else 28
	var mmat := StandardMaterial3D.new()
	mmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mmat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	mmat.albedo_color = Color(1.5, 1.15, 2.2, 0.92)
	for i in range(mote_count):
		var m := MeshInstance3D.new()
		m.mesh = _cached_ember_mesh
		var s := randf_range(0.32, 0.75)
		m.scale = Vector3.ONE * s
		m.material_override = mmat
		var ang := randf_range(0.0, TAU)
		var rad := randf_range(1.2, 5.2)
		m.position = Vector3(cos(ang) * rad, randf_range(0.1, 0.8), sin(ang) * rad)
		root.add_child(m)
		tw.tween_property(m, "position:y", m.position.y + randf_range(2.6, 5.2), duration_sec * 0.88).set_trans(Tween.TRANS_SINE)

	tw.tween_property(omat, "albedo_color:a", 0.0, 0.45).set_delay(maxf(0.2, duration_sec - 0.45))
	tw.tween_property(imat, "albedo_color:a", 0.0, 0.45).set_delay(maxf(0.2, duration_sec - 0.45))
	tw.tween_property(mmat, "albedo_color:a", 0.0, 0.45).set_delay(maxf(0.2, duration_sec - 0.45))
	tw.chain().tween_callback(root.queue_free)


static func spawn_ground_shockwave(parent: Node, floor_pos: Vector3, color: Color = Color(0.88, 0.55, 1.0), max_scale: float = 5.2) -> void:
	## Expanding 3D floor shockwave ring for aerial slam & final detonation!
	_ensure_assets()
	var ring := MeshInstance3D.new()
	ring.mesh = _cached_ring_quad
	ring.rotation_degrees.x = -90.0
	ring.scale = Vector3.ONE * 0.45
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.albedo_texture = _ring_tex
	mat.albedo_color = Color(color.r * 1.8, color.g * 1.6, color.b * 1.9, 0.95)
	ring.material_override = mat
	parent.add_child(ring)
	ring.global_position = Vector3(floor_pos.x, 0.09, floor_pos.z)

	var tw := ring.create_tween().set_parallel(true)
	tw.tween_property(ring, "scale", Vector3.ONE * max_scale, 0.42).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
	tw.tween_property(mat, "albedo_color:a", 0.0, 0.42)
	tw.chain().tween_callback(ring.queue_free)


static func spawn_crescent_trail(
	parent: Node,
	start_pos: Vector3,
	end_pos: Vector3,
	color: Color = Color(0.75, 0.55, 1.0),
	tilt_deg: float = -22.0,
	scale_mult: float = 2.0,
	reverse: bool = false
) -> void:
	## Rich curved anime slash ribbon + scattered glowing stardust along a high-speed flash-step!
	_ensure_assets()
	var diff := end_pos - start_pos
	var flat_dir := Vector3(diff.x, 0.0, diff.z)
	if flat_dir.length_squared() < 0.01:
		flat_dir = Vector3.FORWARD
	else:
		flat_dir = flat_dir.normalized()

	var mid := (start_pos + end_pos) * 0.5
	# Primary giant curved starlight crescent
	spawn_slash(parent, mid, flat_dir, color, tilt_deg, scale_mult, reverse)
	# Secondary tighter white-gold core crescent for layered anime richness
	spawn_slash(parent, mid + Vector3(0.0, 0.12, 0.0), flat_dir, Color(1.0, 0.92, 0.65), tilt_deg * 0.65, scale_mult * 0.72, not reverse)

	# Scattered glowing starlight dust along the dash trajectory
	var root := Node3D.new()
	parent.add_child(root)
	var smat := StandardMaterial3D.new()
	smat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	smat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	smat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	smat.albedo_color = Color(color.r * 1.9, color.g * 1.7, color.b * 2.1, 0.95)
	var tw := root.create_tween().set_parallel(true)
	var count := 8 if _is_web else 14
	for i in range(count):
		var sp := MeshInstance3D.new()
		sp.mesh = _cached_ember_mesh
		sp.material_override = smat
		var t := randf_range(0.05, 0.95)
		var p := start_pos.lerp(end_pos, t) + Vector3(randf_range(-0.45, 0.45), randf_range(-0.35, 0.45), randf_range(-0.45, 0.45))
		sp.position = p
		sp.scale = Vector3.ONE * randf_range(0.25, 0.65)
		root.add_child(sp)
		tw.tween_property(sp, "position", p + Vector3(randf_range(-0.6, 0.6), randf_range(0.2, 1.1), randf_range(-0.6, 0.6)), 0.55).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		tw.tween_property(sp, "scale", Vector3.ONE * 0.04, 0.55)
	tw.tween_property(smat, "albedo_color:a", 0.0, 0.55)
	tw.chain().tween_callback(root.queue_free)


static func spawn_afterimage(parent: Node, world_pos: Vector3, texture: Texture2D, height_m: float, tint: Color = Color(0.55, 0.45, 1.0, 0.55)) -> void:
	if texture == null:
		return
	var ghost := Sprite3D.new()
	ghost.texture = texture
	ghost.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
	ghost.centered = false
	var tex_size := texture.get_size()
	var px_size := height_m / maxf(1.0, tex_size.y)
	ghost.pixel_size = px_size
	ghost.offset = Vector2(-tex_size.x * 0.5, 0.0)
	ghost.modulate = tint
	ghost.shaded = false
	ghost.double_sided = true
	parent.add_child(ghost)
	ghost.global_position = world_pos

	var tw := ghost.create_tween().set_parallel(true)
	tw.tween_property(ghost, "modulate:a", 0.0, 0.26).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_property(ghost, "scale", Vector3(1.12, 1.06, 1.0), 0.26)
	tw.chain().tween_callback(ghost.queue_free)
