extends Node
## Manages Boss Rush run state, hitstop time-dilation, arcade 0s restart, and explicit stage resource release.

signal run_stats_changed

const PLAYER_MAX_HP: float = 100.0
const SAVE_PATH: String = "user://nya_parry_save.cfg"

var current_stage_index: int = 0
var player_hp: float = PLAYER_MAX_HP
var player_flasks: int = 3
var practice_single_stage: bool = false

var total_parries: int = 0
var total_guards: int = 0
var total_hits_taken: int = 0
var max_parry_streak: int = 0
var total_deathblows: int = 0
var run_elapsed_sec: float = 0.0
var is_run_active: bool = false

var unlocked_boss_ids: Array[String] = []
var cleared_full_rush: bool = false
var best_grade: String = ""

var _hitstop_end_msec: int = 0
var _in_hitstop: bool = false
var _hitstop_restore_scale: float = 1.0
var _stage_resource_refs: Array[Resource] = []


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	load_persistent_progress()


func _unhandled_key_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_F11 or (event.keycode == KEY_ENTER and event.alt_pressed):
			var win := get_window()
			if win.mode == Window.MODE_FULLSCREEN or win.mode == Window.MODE_EXCLUSIVE_FULLSCREEN:
				win.mode = Window.MODE_WINDOWED
			else:
				win.mode = Window.MODE_FULLSCREEN


func _process(delta: float) -> void:
	if _in_hitstop:
		if Time.get_ticks_msec() >= _hitstop_end_msec:
			Engine.time_scale = _hitstop_restore_scale
			_in_hitstop = false
	if is_run_active and not get_tree().paused:
		run_elapsed_sec += delta


func load_persistent_progress() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(SAVE_PATH) != OK:
		return
	var saved_ids: Variant = cfg.get_value("gallery", "unlocked_boss_ids", [])
	unlocked_boss_ids.clear()
	if saved_ids is Array:
		for s in saved_ids:
			var bid := str(s)
			if bid != "" and not unlocked_boss_ids.has(bid):
				unlocked_boss_ids.append(bid)
	cleared_full_rush = bool(cfg.get_value("progress", "cleared_full_rush", false))
	best_grade = str(cfg.get_value("progress", "best_grade", ""))
	AudioManager.set_bgm_volume(float(cfg.get_value("audio", "bgm_volume", 0.85)))
	AudioManager.set_sfx_volume(float(cfg.get_value("audio", "sfx_volume", 0.90)))


func save_persistent_progress() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("gallery", "unlocked_boss_ids", unlocked_boss_ids)
	cfg.set_value("progress", "cleared_full_rush", cleared_full_rush)
	cfg.set_value("progress", "best_grade", best_grade)
	cfg.set_value("audio", "bgm_volume", AudioManager.bgm_volume_linear)
	cfg.set_value("audio", "sfx_volume", AudioManager.sfx_volume_linear)
	cfg.save(SAVE_PATH)


func unlock_boss_in_gallery(boss_id: String) -> void:
	if boss_id != "" and not unlocked_boss_ids.has(boss_id):
		unlocked_boss_ids.append(boss_id)
		save_persistent_progress()


func record_parry_streak(streak: int) -> void:
	if streak > max_parry_streak:
		max_parry_streak = streak


func compute_run_grade() -> Dictionary:
	## Computes S+ / S / A / B / C rank card for itch.io shareable victory celebration!
	var total_def := total_parries + total_guards + total_hits_taken
	var parry_rate := int(round(100.0 * float(total_parries) / float(maxi(1, total_def))))
	var no_hit := (total_hits_taken == 0)

	var score := 0
	score += mini(45, int(round(float(parry_rate) * 0.55)))
	score += mini(25, max_parry_streak * 4)
	score += maxi(0, 30 - total_hits_taken * 4)
	if no_hit and total_parries >= 5:
		score += 20

	var grade := "C"
	var title := "初出茅庐的星光猫"
	var col := Color(0.74, 0.82, 0.94)
	if no_hit and total_parries >= 8:
		grade = "S+"
		title = "无伤星穹剑圣 · 传说级打铁"
		col = Color(1.0, 0.88, 0.32)
	elif score >= 80:
		grade = "S"
		title = "星光弹反大师 · 见招拆招"
		col = Color(1.0, 0.72, 0.25)
	elif score >= 62:
		grade = "A"
		title = "疾风太刀剑客"
		col = Color(0.75, 0.55, 1.0)
	elif score >= 42:
		grade = "B"
		title = "顽强破局者"
		col = Color(0.45, 0.85, 1.0)

	var order := ["", "C", "B", "A", "S", "S+"]
	if order.find(grade) > order.find(best_grade):
		best_grade = grade
		save_persistent_progress()

	return {
		"grade": grade,
		"title": title,
		"color": col,
		"parry_rate": parry_rate,
		"no_hit": no_hit,
	}


func start_new_run(difficulty: GameConfig.Difficulty, start_stage_index: int = 0, single_stage_practice: bool = false) -> void:
	GameConfig.current_difficulty = difficulty
	var cfg := GameConfig.get_difficulty_data()
	current_stage_index = clampi(start_stage_index, 0, GameConfig.BOSS_ROSTER.size() - 1)
	practice_single_stage = single_stage_practice
	player_hp = PLAYER_MAX_HP
	player_flasks = int(cfg["initial_flasks"])
	total_parries = 0
	total_guards = 0
	total_hits_taken = 0
	max_parry_streak = 0
	total_deathblows = 0
	run_elapsed_sec = 0.0
	is_run_active = true
	clear_hitstop()
	run_stats_changed.emit()


func on_stage_cleared() -> bool:
	## Returns true if there is a next stage, false if the entire 6-Boss Rush is cleared!
	var cleared_data := GameConfig.get_boss_data(current_stage_index)
	unlock_boss_in_gallery(str(cleared_data["id"]))
	release_stage_resources()
	if practice_single_stage:
		is_run_active = false
		return false

	current_stage_index += 1
	if current_stage_index >= GameConfig.BOSS_ROSTER.size():
		is_run_active = false
		cleared_full_rush = true
		save_persistent_progress()
		return false

	var cfg := GameConfig.get_difficulty_data()
	if bool(cfg["reset_between_bosses"]):
		player_hp = PLAYER_MAX_HP
		player_flasks = int(cfg["initial_flasks"])
	run_stats_changed.emit()
	return true


func restart_after_defeat() -> void:
	## Arcade 0-second restart back to Stage 1 (or same stage in F9 practice mode).
	release_stage_resources()
	var target_stage := current_stage_index if practice_single_stage else 0
	start_new_run(GameConfig.current_difficulty, target_stage, practice_single_stage)


func register_stage_resource(res: Resource) -> void:
	if res != null and not _stage_resource_refs.has(res):
		_stage_resource_refs.append(res)


func release_stage_resources() -> void:
	## Explicitly drop references to previous stage's textures/audio so WebGL2 avoids OOM.
	_stage_resource_refs.clear()


func trigger_hitstop(duration_ms: int, slow_scale: float = 0.04, restore_scale: float = 1.0) -> void:
	var target_end := Time.get_ticks_msec() + duration_ms
	if target_end > _hitstop_end_msec or not _in_hitstop:
		_hitstop_end_msec = target_end
		_hitstop_restore_scale = restore_scale
		_in_hitstop = true
		Engine.time_scale = slow_scale


func clear_hitstop() -> void:
	_in_hitstop = false
	_hitstop_end_msec = 0
	_hitstop_restore_scale = 1.0
	Engine.time_scale = 1.0
