extends Node
## Zero-latency SFX pool with ±8% pitch jitter + Dual-track BGM seamless crossfade engine.

const SFX_POOL_SIZE: int = 16
const BGM_VOLUME_DB: float = -6.0
const SFX_VOLUME_DB: float = -1.0

var _sfx_players: Array[AudioStreamPlayer] = []
var _sfx_cursor: int = 0
var _sfx_cache: Dictionary = {}

var bgm_volume_linear: float = 0.85
var sfx_volume_linear: float = 0.90

var _bgm_a: AudioStreamPlayer
var _bgm_b: AudioStreamPlayer
var _active_bgm_is_a: bool = true
var _current_bgm_key: String = ""
var _bgm_tween: Tween


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for i in range(SFX_POOL_SIZE):
		var p := AudioStreamPlayer.new()
		p.name = "SfxPlayer_%d" % i
		p.volume_db = SFX_VOLUME_DB
		add_child(p)
		_sfx_players.append(p)

	_bgm_a = AudioStreamPlayer.new()
	_bgm_a.name = "BgmTrackA"
	_bgm_a.volume_db = -80.0
	add_child(_bgm_a)

	_bgm_b = AudioStreamPlayer.new()
	_bgm_b.name = "BgmTrackB"
	_bgm_b.volume_db = -80.0
	add_child(_bgm_b)

	_preload_core_sfx()


func _preload_core_sfx() -> void:
	var sfx_names := [
		"parry_perfect_01", "parry_perfect_02", "parry_perfect_03",
		"guard_block_01", "guard_block_02",
		"sword_swing_01", "sword_swing_02", "sword_swing_03",
		"hit_flesh_01", "hit_flesh_02",
		"player_hurt", "perilous_kanji", "glint_telegraph",
		"dodge_whoosh", "stomp_kick", "heal_drink",
		"posture_break", "deathblow_execute", "phase_transition",
		"ui_click", "ui_confirm",
	]
	for key in sfx_names:
		var path := "res://assets/audio/sfx/%s.wav" % key
		if ResourceLoader.exists(path):
			_sfx_cache[key] = load(path)


func set_bgm_volume(linear_val: float) -> void:
	bgm_volume_linear = clampf(linear_val, 0.0, 1.0)
	var active := _get_active_bgm()
	if active and active.playing:
		active.volume_db = _bgm_target_db()


func set_sfx_volume(linear_val: float) -> void:
	sfx_volume_linear = clampf(linear_val, 0.0, 1.0)


func _bgm_target_db() -> float:
	if bgm_volume_linear <= 0.01:
		return -80.0
	return BGM_VOLUME_DB + linear_to_db(bgm_volume_linear)


func _sfx_target_db(offset_db: float = 0.0) -> float:
	if sfx_volume_linear <= 0.01:
		return -80.0
	return SFX_VOLUME_DB + linear_to_db(sfx_volume_linear) + offset_db


func play_sfx(key: String, pitch_jitter: float = 0.04, volume_offset_db: float = 0.0) -> void:
	if sfx_volume_linear <= 0.01:
		return
	var stream: AudioStream = _sfx_cache.get(key, null)
	if stream == null:
		var path := "res://assets/audio/sfx/%s.wav" % key
		if ResourceLoader.exists(path):
			stream = load(path)
			_sfx_cache[key] = stream
	if stream == null:
		return

	var player := _sfx_players[_sfx_cursor]
	_sfx_cursor = (_sfx_cursor + 1) % SFX_POOL_SIZE
	player.stop()
	player.stream = stream
	player.pitch_scale = randf_range(1.0 - pitch_jitter, 1.0 + pitch_jitter) if pitch_jitter > 0.0 else 1.0
	player.volume_db = _sfx_target_db(volume_offset_db)
	player.play()


func play_parry_perfect(chain_count: int = 0) -> void:
	if sfx_volume_linear <= 0.01:
		return
	var variants := ["parry_perfect_01", "parry_perfect_02", "parry_perfect_03"]
	var chosen: String = variants[randi() % variants.size()]
	var stream: AudioStream = _sfx_cache.get(chosen, null)
	if stream == null:
		play_sfx(chosen, 0.08, 1.0)
		return
	var player := _sfx_players[_sfx_cursor]
	_sfx_cursor = (_sfx_cursor + 1) % SFX_POOL_SIZE
	player.stop()
	player.stream = stream
	# Sekiro-style rising pitch across consecutive rhythm deflects + organic ±5% micro-jitter
	var chain_lift := minf(0.18, float(maxi(0, chain_count - 1)) * 0.032)
	player.pitch_scale = (1.0 + chain_lift) * randf_range(0.95, 1.05)
	player.volume_db = _sfx_target_db(1.2)
	player.play()


func play_guard_block() -> void:
	var variants := ["guard_block_01", "guard_block_02"]
	play_sfx(variants[randi() % variants.size()], 0.06, -1.0)


func play_sword_swing(combo_step: int = 1) -> void:
	var idx := clampi(combo_step, 1, 3)
	play_sfx("sword_swing_0%d" % idx, 0.06, -2.5)


func play_hit_flesh() -> void:
	var variants := ["hit_flesh_01", "hit_flesh_02"]
	play_sfx(variants[randi() % variants.size()], 0.07, 0.0)


func _resolve_bgm_stream(bgm_key: String) -> AudioStream:
	for ext in ["ogg", "mp3", "wav"]:
		var path := "res://assets/audio/bgm/%s.%s" % [bgm_key, ext]
		if ResourceLoader.exists(path):
			var stream := load(path)
			if stream is AudioStreamMP3:
				stream.loop = true
			elif stream is AudioStreamOggVorbis:
				stream.loop = true
			return stream
	return null


func play_bgm(bgm_key: String, crossfade_sec: float = 1.2) -> void:
	if bgm_key == _current_bgm_key and _get_active_bgm().playing:
		return

	var stream := _resolve_bgm_stream(bgm_key)
	if stream == null:
		return

	_current_bgm_key = bgm_key
	var old_player := _get_active_bgm()
	_active_bgm_is_a = not _active_bgm_is_a
	var new_player := _get_active_bgm()

	var goal_db := _bgm_target_db()
	new_player.stop()
	new_player.stream = stream
	new_player.volume_db = -45.0 if crossfade_sec > 0.05 else goal_db
	new_player.play()

	if _bgm_tween and _bgm_tween.is_valid():
		_bgm_tween.kill()

	if crossfade_sec <= 0.05:
		old_player.stop()
		old_player.stream = null
		return

	_bgm_tween = create_tween().set_parallel(true)
	_bgm_tween.tween_property(new_player, "volume_db", goal_db, crossfade_sec).set_trans(Tween.TRANS_SINE)
	if old_player.playing:
		_bgm_tween.tween_property(old_player, "volume_db", -48.0, crossfade_sec).set_trans(Tween.TRANS_SINE)
		_bgm_tween.chain().tween_callback(func():
			old_player.stop()
			old_player.stream = null
		)


func stop_bgm(fade_sec: float = 0.6) -> void:
	_current_bgm_key = ""
	if _bgm_tween and _bgm_tween.is_valid():
		_bgm_tween.kill()
	var active := _get_active_bgm()
	if not active.playing:
		return
	if fade_sec <= 0.05:
		active.stop()
		active.stream = null
		return
	_bgm_tween = create_tween()
	_bgm_tween.tween_property(active, "volume_db", -50.0, fade_sec)
	_bgm_tween.tween_callback(func():
		active.stop()
		active.stream = null
	)


func _get_active_bgm() -> AudioStreamPlayer:
	return _bgm_a if _active_bgm_is_a else _bgm_b
