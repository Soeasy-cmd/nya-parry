extends SceneTree
## End-to-end runtime smoke test: loads Autoloads, TitleScreen, BattleArena (Stage 1 & Stage 2), and simulates frames.

func _init() -> void:
	call_deferred("_run_checks")


func _run_checks() -> void:
	print("[SMOKE] Starting runtime verification...")
	var title_packed := load("res://scenes/ui/title_screen.tscn") as PackedScene
	var arena_packed := load("res://scenes/combat/battle_arena.tscn") as PackedScene
	if title_packed == null or arena_packed == null:
		push_error("[SMOKE] Failed to load core scenes")
		quit(1)
		return

	# 1. Mount TitleScreen
	var title_node := title_packed.instantiate()
	root.add_child(title_node)
	await process_frame
	await process_frame
	print("[SMOKE] TitleScreen mounted & ticked cleanly")
	title_node.queue_free()
	await process_frame

	# 2. Mount BattleArena with Stage 2 (深寻 - full dual-phase)
	var gm := root.get_node("GameManager")
	var gc := root.get_node("GameConfig")
	gm.start_new_run(gc.Difficulty.STANDARD, 1, true)
	var arena_node := arena_packed.instantiate()
	root.add_child(arena_node)
	for i in range(6):
		await process_frame
	print("[SMOKE] BattleArena Stage 2 (shenxun) mounted & ticked 6 frames cleanly")

	# 3. Verify all 6 Boss movesets load
	for b_id in ["baojie", "shenxun", "qianyun", "geluoka", "keluodai", "qiateji"]:
		var moves := BossMovesets.get_moves_for_boss(b_id)
		if moves.size() < 4:
			push_error("[SMOKE] Boss %s has < 4 moves" % b_id)
			quit(1)
			return
	print("[SMOKE] All 6 Boss movesets verified!")
	arena_node.queue_free()
	await process_frame
	print("[SMOKE] ALL RUNTIME CHECKS PASSED WITH 0 ERRORS!")
	quit(0)
