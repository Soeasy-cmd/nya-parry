class_name MoveData
extends Resource
## Frame-accurate combat move definition strictly matching the design table.

@export var move_id: String = ""
@export var display_name: String = ""
@export var phase_min: int = 1
@export var cooldown_sec: float = 3.5
@export var is_ultimate: bool = false

# Millisecond frame timing table
@export var startup_ms: int = 550
@export var active_ms: int = 120
@export var recovery_ms: int = 480
@export var cancel_from_ms: int = 900

# Damage & posture
@export var damage: float = 18.0
@export var posture_damage: float = 24.0
@export var parry_posture_reward: float = 22.0
@export var guard_chip_damage: float = 0.0

# Perilous / special behaviors
@export var is_perilous: bool = false
@export var perilous_type: String = "none" # "none", "sweep" (jump+stomp!), "thrust" (parry/dodge), "shockwave" (jump/dodge)
@export var is_projectile: bool = false
@export var projectile_count: int = 1
@export var projectile_interval_ms: int = 240
@export var is_heal_interruptible: bool = false
@export var heal_duration_ms: int = 2200
@export var heal_amount: float = 120.0

# Multi-hit combos (relative offsets in ms from first hit, e.g. [0, 320, 620])
@export var multi_hit_offsets_ms: PackedInt32Array = PackedInt32Array([0])

# Visual choreography
@export var lunge_distance: float = 2.6
@export var slash_angle_deg: float = -22.0
@export var slash_scale: float = 1.0
@export var slash_color: Color = Color(0.65, 0.90, 1.0)
@export var telegraph_pose: String = "raise" # "raise", "low_sweep", "thrust", "cast", "heal", "slam"


static func create(cfg: Dictionary) -> MoveData:
	var m := MoveData.new()
	for k in cfg.keys():
		if k == "multi_hit_offsets_ms":
			var arr := PackedInt32Array()
			for v in cfg[k]:
				arr.append(int(v))
			m.multi_hit_offsets_ms = arr
		else:
			m.set(k, cfg[k])
	return m
