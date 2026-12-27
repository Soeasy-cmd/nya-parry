class_name BossProjectile
extends Node3D
## Deflectable 3D projectile orb/blade! Perfect parry sends it screaming back at the Boss for huge posture damage.

signal resolved

var velocity: Vector3 = Vector3.ZERO
var damage: float = 14.0
var posture_damage: float = 18.0
var parry_posture_reward: float = 20.0
var color: Color = Color(0.3, 0.85, 1.0)
var target_player: Node3D
var source_boss: Node3D
var deflected: bool = false
var lifetime: float = 4.5

var _ring_mesh: MeshInstance3D
var _core_mesh: MeshInstance3D


func setup(origin: Vector3, target: Node3D, boss: Node3D, speed: float, dmg: float, p_dmg: float, p_reward: float, tint: Color) -> void:
	global_position = origin
	target_player = target
	source_boss = boss
	damage = dmg
	posture_damage = p_dmg
	parry_posture_reward = p_reward
	color = tint

	var aim := target.global_position + Vector3(0, 1.25, 0)
	velocity = (aim - origin).normalized() * speed
	_build_visual()


func _build_visual() -> void:
	_core_mesh = MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.24
	sm.height = 0.48
	_core_mesh.mesh = sm
	var cmat := StandardMaterial3D.new()
	cmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	cmat.albedo_color = Color(color.r * 1.5, color.g * 1.5, color.b * 1.5, 1.0)
	_core_mesh.material_override = cmat
	add_child(_core_mesh)

	_ring_mesh = MeshInstance3D.new()
	var qm := QuadMesh.new()
	qm.size = Vector2(1.05, 1.05)
	_ring_mesh.mesh = qm
	var rmat := StandardMaterial3D.new()
	rmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	rmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	rmat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	rmat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	rmat.cull_mode = BaseMaterial3D.CULL_DISABLED
	rmat.albedo_color = Color(color.r * 1.4, color.g * 1.4, color.b * 1.4, 0.92)
	rmat.albedo_texture = GameConfig.load_texture_safe("res://assets/sprites/vfx/vfx_magic_ring.png")
	_ring_mesh.material_override = rmat
	add_child(_ring_mesh)


func _process(delta: float) -> void:
	lifetime -= delta
	if lifetime <= 0.0:
		queue_free()
		return

	global_position += velocity * delta
	if _ring_mesh:
		_ring_mesh.rotate_z(delta * 8.0)

	if not deflected and is_instance_valid(target_player):
		var player_center := target_player.global_position + Vector3(0, 1.2, 0)
		var dist := global_position.distance_to(player_center)
		if dist <= 1.25:
			var outcome: String = target_player.receive_boss_attack(damage, posture_damage, parry_posture_reward, false, "none", 0.0, global_position)
			if outcome == "parry":
				# Reflect back to Boss!
				deflected = true
				lifetime = 2.5
				var boss_center := source_boss.global_position + Vector3(0, 1.5, 0) if is_instance_valid(source_boss) else global_position - velocity
				velocity = (boss_center - global_position).normalized() * 24.0
				if _core_mesh and _core_mesh.material_override is StandardMaterial3D:
					(_core_mesh.material_override as StandardMaterial3D).albedo_color = Color(1.5, 1.25, 0.45, 1.0)
				return
			elif outcome == "dodged":
				# Pass cleanly through invulnerable player without destroying immediately
				return
			else:
				SlashVfx3D.spawn_parry_sparks(get_parent(), global_position, false, color)
				resolved.emit()
				queue_free()
				return

	elif deflected and is_instance_valid(source_boss):
		var boss_center := source_boss.global_position + Vector3(0, 1.5, 0)
		if global_position.distance_to(boss_center) <= 1.35:
			source_boss.receive_player_hit(damage * 0.9, parry_posture_reward * 1.35, true)
			SlashVfx3D.spawn_parry_sparks(get_parent(), global_position, true, Color(1.0, 0.85, 0.35))
			resolved.emit()
			queue_free()
