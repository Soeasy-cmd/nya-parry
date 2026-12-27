extends Control
## NYA! PARRY Title Screen — 3 Difficulty Tiers, Quick Stage 2 Showcase, F9 Practice Selector & Credits Disclosure.

var _selected_diff: GameConfig.Difficulty = GameConfig.Difficulty.STANDARD
var _selected_mode: String = "rush" # "rush" (6-Boss Main Campaign) or "practice" (Single Boss Select)
var _selected_stage_idx: int = 0
var _diff_buttons: Dictionary = {}
var _mode_buttons: Dictionary = {}
var _stage_buttons: Dictionary = {}
var _diff_desc_lbl: Label
var _mode_desc_lbl: Label
var _practice_box: HBoxContainer
var _start_btn: Button
var _credits_popup: Control
var _gallery_popup: Control
var _support_popup: Control
var _gal_card_p1: TextureRect
var _gal_card_p2: TextureRect
var _gal_title_lbl: Label
var _gal_bio_lbl: Label
var _gal_quote_lbl: Label
var _gal_bgm_p1_btn: Button
var _gal_bgm_p2_btn: Button
var _gal_selected_boss: Dictionary = {}


func _ready() -> void:
	Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
	get_tree().paused = false
	GameManager.clear_hitstop()
	AudioManager.play_bgm("bgm_title", 0.6)
	_build_ui()
	_select_difficulty(GameConfig.current_difficulty)
	_select_mode("rush")
	_select_stage(0)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("toggle_practice"):
		GameConfig.practice_unlocked = not GameConfig.practice_unlocked
		if GameConfig.practice_unlocked:
			_select_mode("practice")


func _build_ui() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)

	# Full-bleed Title Artwork
	var bg := TextureRect.new()
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.texture = GameConfig.load_texture_safe("res://assets/cg/bg_title_screen.jpg")
	bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	bg.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	add_child(bg)

	# Dark atmospheric gradient vignette for high-contrast typography
	var dim := ColorRect.new()
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0.03, 0.03, 0.07, 0.56)
	add_child(dim)

	# Left-aligned Hero Menu Panel
	var margin := MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 68)
	margin.add_theme_constant_override("margin_top", 56)
	margin.add_theme_constant_override("margin_right", 68)
	margin.add_theme_constant_override("margin_bottom", 40)
	add_child(margin)

	var root_vb := VBoxContainer.new()
	root_vb.add_theme_constant_override("separation", 18)
	margin.add_child(root_vb)

	# Game Title
	var title := Label.new()
	title.text = "NYA! PARRY"
	title.add_theme_font_size_override("font_size", 68)
	title.add_theme_color_override("font_color", Color(1.0, 0.94, 0.78))
	root_vb.add_child(title)

	var subtitle := Label.new()
	var record_txt := ""
	if GameManager.best_grade != "":
		record_txt = "   |   ★ 最佳评级：%s（图鉴 %d/6）" % [GameManager.best_grade, GameManager.unlocked_boss_ids.size()]
	elif GameManager.unlocked_boss_ids.size() > 0:
		record_txt = "   |   图鉴解锁：%d/6" % GameManager.unlocked_boss_ids.size()
	subtitle.text = "哈基米大战 AI 群星  ·  3D 越肩硬核 Boss Rush" + record_txt
	subtitle.add_theme_font_size_override("font_size", 21)
	subtitle.add_theme_color_override("font_color", Color(0.82, 0.88, 1.0))
	root_vb.add_child(subtitle)

	# Spacer
	var sp := Control.new()
	sp.custom_minimum_size = Vector2(0, 12)
	root_vb.add_child(sp)

	# --- STEP 1: DIFFICULTY PICKER ---
	var diff_hdr := Label.new()
	diff_hdr.text = "① 选择难度档位（药瓶 / 弹反窗口 / 闪避无敌帧联动）"
	diff_hdr.add_theme_font_size_override("font_size", 16)
	diff_hdr.add_theme_color_override("font_color", Color(0.92, 0.86, 1.0))
	root_vb.add_child(diff_hdr)

	var diff_row := HBoxContainer.new()
	diff_row.add_theme_constant_override("separation", 12)
	root_vb.add_child(diff_row)

	for diff_key in [GameConfig.Difficulty.STORY, GameConfig.Difficulty.STANDARD, GameConfig.Difficulty.GAUNTLET]:
		var cfg: Dictionary = GameConfig.DIFFICULTY_DATA[diff_key]
		var btn := Button.new()
		btn.text = str(cfg["name"])
		btn.custom_minimum_size = Vector2(200, 42)
		btn.toggle_mode = true
		var dk: GameConfig.Difficulty = diff_key
		btn.pressed.connect(func():
			AudioManager.play_sfx("ui_click")
			_select_difficulty(dk)
		)
		diff_row.add_child(btn)
		_diff_buttons[diff_key] = btn

	_diff_desc_lbl = Label.new()
	_diff_desc_lbl.add_theme_font_size_override("font_size", 14)
	_diff_desc_lbl.add_theme_color_override("font_color", Color(1.0, 0.88, 0.55))
	root_vb.add_child(_diff_desc_lbl)

	# --- STEP 2: MODE PICKER ---
	var mode_hdr := Label.new()
	mode_hdr.text = "② 选择游玩模式"
	mode_hdr.add_theme_font_size_override("font_size", 16)
	mode_hdr.add_theme_color_override("font_color", Color(0.92, 0.86, 1.0))
	root_vb.add_child(mode_hdr)

	var mode_row := HBoxContainer.new()
	mode_row.add_theme_constant_override("separation", 12)
	root_vb.add_child(mode_row)

	var mode_rush_btn := Button.new()
	mode_rush_btn.text = "六关一命连战（主线模式 · 第 1 关起）"
	mode_rush_btn.custom_minimum_size = Vector2(305, 42)
	mode_rush_btn.toggle_mode = true
	mode_rush_btn.pressed.connect(func():
		AudioManager.play_sfx("ui_click")
		_select_mode("rush")
	)
	mode_row.add_child(mode_rush_btn)
	_mode_buttons["rush"] = mode_rush_btn

	var mode_prac_btn := Button.new()
	mode_prac_btn.text = "自由选关挑战（任选 6 位 Boss 练手）"
	mode_prac_btn.custom_minimum_size = Vector2(305, 42)
	mode_prac_btn.toggle_mode = true
	mode_prac_btn.pressed.connect(func():
		AudioManager.play_sfx("ui_click")
		_select_mode("practice")
	)
	mode_row.add_child(mode_prac_btn)
	_mode_buttons["practice"] = mode_prac_btn

	_mode_desc_lbl = Label.new()
	_mode_desc_lbl.add_theme_font_size_override("font_size", 14)
	_mode_desc_lbl.add_theme_color_override("font_color", Color(0.76, 0.90, 1.0))
	root_vb.add_child(_mode_desc_lbl)

	# Stage Selector Row (shown cleanly right under Mode Picker when "自由选关挑战" is selected!)
	_practice_box = HBoxContainer.new()
	_practice_box.add_theme_constant_override("separation", 8)
	_practice_box.visible = false
	root_vb.add_child(_practice_box)
	for i in range(GameConfig.BOSS_ROSTER.size()):
		var b := GameConfig.BOSS_ROSTER[i]
		var pb := Button.new()
		pb.text = "S%d %s" % [int(b["stage"]), str(b["name"])]
		pb.custom_minimum_size = Vector2(102, 36)
		pb.toggle_mode = true
		var idx := i
		pb.pressed.connect(func():
			AudioManager.play_sfx("ui_click")
			_select_stage(idx)
		)
		_practice_box.add_child(pb)
		_stage_buttons[idx] = pb

	# --- STEP 3: UNMISTAKABLE HERO "START GAME" CTA BUTTON ---
	var cta_row := HBoxContainer.new()
	cta_row.add_theme_constant_override("separation", 16)
	root_vb.add_child(cta_row)

	_start_btn = Button.new()
	_start_btn.text = "⚔️   开  始  游  戏"
	_start_btn.custom_minimum_size = Vector2(340, 62)
	_start_btn.add_theme_font_size_override("font_size", 26)
	_start_btn.add_theme_color_override("font_color", Color(1.0, 0.97, 0.86))
	var start_sb := StyleBoxFlat.new()
	start_sb.bg_color = Color(0.42, 0.20, 0.68, 0.95)
	start_sb.border_width_left = 2
	start_sb.border_width_right = 2
	start_sb.border_width_top = 2
	start_sb.border_width_bottom = 2
	start_sb.border_color = Color(1.0, 0.84, 0.36, 0.96)
	start_sb.corner_radius_top_left = 10
	start_sb.corner_radius_top_right = 10
	start_sb.corner_radius_bottom_left = 10
	start_sb.corner_radius_bottom_right = 10
	var start_hover := start_sb.duplicate()
	start_hover.bg_color = Color(0.54, 0.26, 0.82, 0.98)
	_start_btn.add_theme_stylebox_override("normal", start_sb)
	_start_btn.add_theme_stylebox_override("hover", start_hover)
	_start_btn.add_theme_stylebox_override("pressed", start_hover)
	_start_btn.pressed.connect(_on_start_game_pressed)
	cta_row.add_child(_start_btn)

	# Secondary Row: Gallery, Support/Tip, Credits
	var sub_row := HBoxContainer.new()
	sub_row.add_theme_constant_override("separation", 12)
	root_vb.add_child(sub_row)

	var gallery_btn := Button.new()
	gallery_btn.text = "🎨 星穹图鉴 & BGM 鉴赏 (%d/6)" % GameManager.unlocked_boss_ids.size()
	gallery_btn.custom_minimum_size = Vector2(240, 40)
	gallery_btn.pressed.connect(func():
		AudioManager.play_sfx("ui_click")
		_credits_popup.visible = false
		_support_popup.visible = false
		_gallery_popup.visible = not _gallery_popup.visible
		if _gallery_popup.visible:
			_select_gallery_boss(0)
	)
	sub_row.add_child(gallery_btn)

	var support_btn := Button.new()
	support_btn.text = "☕ 请哈基米吃罐头 · 支持开发"
	support_btn.custom_minimum_size = Vector2(235, 40)
	support_btn.pressed.connect(func():
		AudioManager.play_sfx("ui_confirm")
		_credits_popup.visible = false
		_gallery_popup.visible = false
		_support_popup.visible = not _support_popup.visible
	)
	sub_row.add_child(support_btn)

	var credits_btn := Button.new()
	credits_btn.text = "操作指南 & 合规声明"
	credits_btn.custom_minimum_size = Vector2(180, 40)
	credits_btn.pressed.connect(func():
		AudioManager.play_sfx("ui_click")
		_gallery_popup.visible = false
		_support_popup.visible = false
		_credits_popup.visible = not _credits_popup.visible
	)
	sub_row.add_child(credits_btn)

	# Teaser Row: Future Roadmap Locked Modes (inspires itch.io community support!)
	var teaser_row := HBoxContainer.new()
	teaser_row.add_theme_constant_override("separation", 12)
	root_vb.add_child(teaser_row)

	var lock_endless := Button.new()
	lock_endless.text = "🔒 无尽修罗连战 & 竞速榜（后续更新计划）"
	lock_endless.modulate = Color(0.82, 0.84, 0.94, 0.82)
	lock_endless.custom_minimum_size = Vector2(305, 34)
	lock_endless.pressed.connect(func():
		AudioManager.play_sfx("ui_click")
		_credits_popup.visible = false
		_gallery_popup.visible = false
		_support_popup.visible = true
	)
	teaser_row.add_child(lock_endless)

	var lock_boss7 := Button.new()
	lock_boss7.text = "🔒 神秘第 7 Boss「算力奇点」& 哈基米换装"
	lock_boss7.modulate = Color(0.95, 0.82, 0.98, 0.85)
	lock_boss7.custom_minimum_size = Vector2(305, 34)
	lock_boss7.pressed.connect(func():
		AudioManager.play_sfx("ui_click")
		_credits_popup.visible = false
		_gallery_popup.visible = false
		_support_popup.visible = true
	)
	teaser_row.add_child(lock_boss7)

	# Bottom Controls Summary Strip
	var spacer_bottom := Control.new()
	spacer_bottom.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root_vb.add_child(spacer_bottom)

	var footer := Label.new()
	footer.text = "键鼠操作：WASD 疾跑 | 左键 左右斩/忍杀 | Q/长按左键 居合 | 右键 弹反/格挡 | Shift 闪避 | Space 跳/踩头 | R 喝药 | ESC 暂停"
	footer.add_theme_font_size_override("font_size", 14)
	footer.add_theme_color_override("font_color", Color(0.86, 0.90, 0.98, 0.90))
	root_vb.add_child(footer)

	_build_gallery_popup()
	_build_support_popup()
	_build_credits_popup()


func _make_modal_shell(w: int, h: int, bg_path: String) -> Array:
	## Full-screen opaque dimmer + crisp solid card + auto-loading custom anime background art (zero text bleed!)
	var overlay := ColorRect.new()
	overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	overlay.color = Color(0.01, 0.01, 0.04, 0.84)
	overlay.visible = false
	add_child(overlay)

	var card := PanelContainer.new()
	card.set_anchors_preset(Control.PRESET_CENTER)
	card.offset_left = -w * 0.5
	card.offset_right = w * 0.5
	card.offset_top = -h * 0.5
	card.offset_bottom = h * 0.5
	card.clip_contents = true
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.06, 0.05, 0.11, 0.98)
	sb.border_width_left = 2
	sb.border_width_right = 2
	sb.border_width_top = 2
	sb.border_width_bottom = 2
	sb.border_color = Color(0.92, 0.78, 0.42, 0.85)
	sb.corner_radius_top_left = 12
	sb.corner_radius_top_right = 12
	sb.corner_radius_bottom_left = 12
	sb.corner_radius_bottom_right = 12
	card.add_theme_stylebox_override("panel", sb)
	overlay.add_child(card)

	# Auto-load custom AI-girls intimate daily CG background when present!
	var bg_tex := GameConfig.load_texture_safe(bg_path)
	if bg_tex != null:
		var bg_rect := TextureRect.new()
		bg_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
		bg_rect.texture = bg_tex
		bg_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		bg_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		bg_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
		card.add_child(bg_rect)

		var scrim := ColorRect.new()
		scrim.set_anchors_preset(Control.PRESET_FULL_RECT)
		scrim.color = Color(0.04, 0.03, 0.08, 0.66)
		scrim.mouse_filter = Control.MOUSE_FILTER_IGNORE
		card.add_child(scrim)

	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 28)
	margin.add_theme_constant_override("margin_right", 28)
	margin.add_theme_constant_override("margin_top", 22)
	margin.add_theme_constant_override("margin_bottom", 22)
	card.add_child(margin)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 12)
	margin.add_child(vb)
	return [overlay, vb]


func _build_credits_popup() -> void:
	var shell := _make_modal_shell(780, 440, "res://assets/cg/bg_modal_credits.jpg")
	_credits_popup = shell[0]
	var cvb: VBoxContainer = shell[1]

	var ctitle := Label.new()
	ctitle.text = "NYA! PARRY — 操作要点 & 合规声明"
	ctitle.add_theme_font_size_override("font_size", 24)
	ctitle.add_theme_color_override("font_color", Color(1.0, 0.92, 0.62))
	cvb.add_child(ctitle)

	var cbody := Label.new()
	cbody.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	cbody.add_theme_font_size_override("font_size", 15)
	cbody.text = (
		"【核心打铁技巧】\n"
		+ "• 听到金属闪光提示音后瞬间按【右键】触发完美弹反，可弹开近战与远程弹幕并大幅削减 Boss 架势！\n"
		+ "• 注意别贪刀：连砍 Boss 2~3 刀会被 Boss 触发【完美弹反】并反击，记得看火星立刻切右键反制！\n"
		+ "• 看到红字【危】下段横扫时按【Space】起跳，空中贴近 Boss 再按【Space】可踩头踏击！\n"
		+ "• Boss 架势槽打满出现红点时，贴身按【左键】发动「星穹绝影·忍殺」终极处决！\n\n"
		+ "【资源与合规标注】\n"
		+ "• 本作为免费独立游戏（无后端、无内购、无数据收集）。\n"
		+ "• 美术立绘与音乐含 AI 辅助生成及人工二次加工；全部战斗音效为 CC0-1.0 程序化开源合成。\n"
		+ "• 全部角色与名称均为原创架空玩梗设定，与任何现实机构或商标无关。"
	)
	cvb.add_child(cbody)

	var close_btn := Button.new()
	close_btn.text = "关闭"
	close_btn.custom_minimum_size = Vector2(140, 40)
	close_btn.pressed.connect(func():
		AudioManager.play_sfx("ui_click")
		_credits_popup.visible = false
	)
	cvb.add_child(close_btn)


func _build_gallery_popup() -> void:
	var shell := _make_modal_shell(940, 560, "res://assets/cg/bg_modal_gallery.jpg")
	_gallery_popup = shell[0]
	var gvb: VBoxContainer = shell[1]

	var hdr_row := HBoxContainer.new()
	gvb.add_child(hdr_row)
	var gtitle := Label.new()
	gtitle.text = "🎨 星穹图鉴 & 原声 BGM 鉴赏室"
	gtitle.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	gtitle.add_theme_font_size_override("font_size", 24)
	gtitle.add_theme_color_override("font_color", Color(1.0, 0.92, 0.65))
	hdr_row.add_child(gtitle)

	var title_bgm_btn := Button.new()
	title_bgm_btn.text = "♪ 播放标题曲"
	title_bgm_btn.pressed.connect(func():
		AudioManager.play_sfx("ui_click")
		AudioManager.play_bgm("bgm_title", 0.5)
	)
	hdr_row.add_child(title_bgm_btn)

	var close_btn := Button.new()
	close_btn.text = "关闭"
	close_btn.custom_minimum_size = Vector2(90, 34)
	close_btn.pressed.connect(func():
		AudioManager.play_sfx("ui_click")
		_gallery_popup.visible = false
		AudioManager.play_bgm("bgm_title", 0.6)
	)
	hdr_row.add_child(close_btn)

	# 6 Boss selector tabs
	var tab_row := HBoxContainer.new()
	tab_row.add_theme_constant_override("separation", 8)
	gvb.add_child(tab_row)
	for i in range(GameConfig.BOSS_ROSTER.size()):
		var b := GameConfig.BOSS_ROSTER[i]
		var bid := str(b["id"])
		var unlocked := GameManager.unlocked_boss_ids.has(bid)
		var tbtn := Button.new()
		tbtn.text = ("★ " if unlocked else "🔒 ") + "S%d %s" % [int(b["stage"]), str(b["name"])]
		tbtn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var idx := i
		tbtn.pressed.connect(func():
			AudioManager.play_sfx("ui_click")
			_select_gallery_boss(idx)
		)
		tab_row.add_child(tbtn)

	# Content split: P1/P2 Cards + Bio & BGM Player
	var content := HBoxContainer.new()
	content.size_flags_vertical = Control.SIZE_EXPAND_FILL
	content.add_theme_constant_override("separation", 18)
	gvb.add_child(content)

	_gal_card_p1 = TextureRect.new()
	_gal_card_p1.custom_minimum_size = Vector2(215, 290)
	_gal_card_p1.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_gal_card_p1.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	content.add_child(_gal_card_p1)

	_gal_card_p2 = TextureRect.new()
	_gal_card_p2.custom_minimum_size = Vector2(215, 290)
	_gal_card_p2.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_gal_card_p2.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	content.add_child(_gal_card_p2)

	var info_vb := VBoxContainer.new()
	info_vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info_vb.add_theme_constant_override("separation", 12)
	content.add_child(info_vb)

	_gal_title_lbl = Label.new()
	_gal_title_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_gal_title_lbl.add_theme_font_size_override("font_size", 22)
	info_vb.add_child(_gal_title_lbl)

	_gal_bio_lbl = Label.new()
	_gal_bio_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_gal_bio_lbl.add_theme_font_size_override("font_size", 15)
	_gal_bio_lbl.add_theme_color_override("font_color", Color(0.84, 0.88, 0.96))
	info_vb.add_child(_gal_bio_lbl)

	_gal_quote_lbl = Label.new()
	_gal_quote_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_gal_quote_lbl.add_theme_font_size_override("font_size", 16)
	_gal_quote_lbl.add_theme_color_override("font_color", Color(1.0, 0.92, 0.72))
	info_vb.add_child(_gal_quote_lbl)

	var bgm_row := HBoxContainer.new()
	bgm_row.add_theme_constant_override("separation", 10)
	info_vb.add_child(bgm_row)

	_gal_bgm_p1_btn = Button.new()
	_gal_bgm_p1_btn.text = "♪ 试听一阶段 BGM"
	_gal_bgm_p1_btn.pressed.connect(func():
		if _gal_selected_boss.has("bgm_p1"):
			AudioManager.play_sfx("ui_click")
			AudioManager.play_bgm(str(_gal_selected_boss["bgm_p1"]), 0.45)
	)
	bgm_row.add_child(_gal_bgm_p1_btn)

	_gal_bgm_p2_btn = Button.new()
	_gal_bgm_p2_btn.text = "♪ 试听二阶段觉醒 BGM"
	_gal_bgm_p2_btn.pressed.connect(func():
		if _gal_selected_boss.has("bgm_p2"):
			AudioManager.play_sfx("ui_click")
			AudioManager.play_bgm(str(_gal_selected_boss["bgm_p2"]), 0.45)
	)
	bgm_row.add_child(_gal_bgm_p2_btn)


func _select_gallery_boss(idx: int) -> void:
	var b := GameConfig.get_boss_data(idx)
	_gal_selected_boss = b
	var unlocked := GameManager.unlocked_boss_ids.has(str(b["id"]))
	_gal_card_p1.texture = GameConfig.load_texture_safe(str(b["card_p1"]))
	_gal_card_p2.texture = GameConfig.load_texture_safe(str(b["card_p2"]))
	_gal_card_p2.modulate = Color(1, 1, 1, 1) if unlocked else Color(0.12, 0.12, 0.16, 1.0)
	_gal_title_lbl.text = "STAGE %d · %s（%s）" % [int(b["stage"]), str(b["name"]), str(b["title_p1"])]
	_gal_title_lbl.add_theme_color_override("font_color", b["accent_p1"])
	if unlocked:
		_gal_bio_lbl.text = "【二阶段真名】%s\n\n%s" % [str(b["title_p2"]), str(b.get("bio", ""))]
		_gal_quote_lbl.text = "一阶段：%s\n二阶段：%s" % [str(b.get("intro_line", "")), str(b.get("p2_line", ""))]
		_gal_bgm_p2_btn.disabled = false
	else:
		_gal_bio_lbl.text = "【二阶段真名】？？？\n\n%s\n\n（在主线或练习模式中击败该 Boss 即可解锁二阶段完整档案、真容与觉醒配乐！）" % str(b.get("bio", ""))
		_gal_quote_lbl.text = "一阶段：%s" % str(b.get("intro_line", ""))
		_gal_bgm_p2_btn.disabled = true


func _build_support_popup() -> void:
	var shell := _make_modal_shell(800, 500, "res://assets/cg/bg_modal_support.jpg")
	_support_popup = shell[0]
	var svb: VBoxContainer = shell[1]

	var stitle := Label.new()
	stitle.text = "☕ 请哈基米吃星光罐头 · 后续更新路线图"
	stitle.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	stitle.add_theme_font_size_override("font_size", 24)
	stitle.add_theme_color_override("font_color", Color(1.0, 0.90, 0.48))
	svb.add_child(stitle)

	var split := HBoxContainer.new()
	split.add_theme_constant_override("separation", 20)
	svb.add_child(split)

	var txt := Label.new()
	txt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	txt.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	txt.text = (
		"【作者的心里话】\n"
		+ "这是我第一次从零亲手打造的免费 3D 硬核打铁 Boss Rush（全 6 关双阶段完全免费、无广告、无内购）。虽然借助了 AI 辅助美术与编曲，但从策划、战斗手感、动画调校到无数次打磨与修复，倾注了非常多的心血、时间与精力。\n\n"
		+ "【助力后续开发 · 更新计划】\n"
		+ "一个人持续打磨游戏很不容易，如果你的打铁体验很爽、觉得这只猫猫很有趣，欢迎任意打赏一杯咖啡/星光罐头给作者一点继续肝下去的动力！后续计划持续更新：\n"
		+ "  ★ 全新神秘角色 & 隐藏第 7 位 Boss「算力奇点」\n"
		+ "  ★ 更多华丽新招式、更细腻动作帧与专属主题新场景\n"
		+ "  ★ 无尽修罗连战、竞速榜与哈基米多套新时装\n\n"
		+ "Thank you for playing NYA! PARRY! 100% Free to play — optional tips directly fuel future bosses, movesets, arenas & animations!"
	)
	split.add_child(txt)

	# Auto-loads optional QR code image when developer drops assets/ui/support_qr.png!
	var qr_tex := GameConfig.load_texture_safe("res://assets/ui/support_qr.png")
	if qr_tex != null:
		var qr_rect := TextureRect.new()
		qr_rect.texture = qr_tex
		qr_rect.custom_minimum_size = Vector2(180, 180)
		qr_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		qr_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		split.add_child(qr_rect)

	var btn_row := HBoxContainer.new()
	btn_row.alignment = BoxContainer.ALIGNMENT_CENTER
	btn_row.add_theme_constant_override("separation", 14)
	svb.add_child(btn_row)

	var close_btn := Button.new()
	close_btn.text = "返回标题界面"
	close_btn.custom_minimum_size = Vector2(180, 42)
	close_btn.pressed.connect(func():
		AudioManager.play_sfx("ui_click")
		_support_popup.visible = false
	)
	btn_row.add_child(close_btn)


func _apply_choice_style(btn: Button, active: bool) -> void:
	btn.button_pressed = active
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.26, 0.22, 0.44, 0.94) if active else Color(0.08, 0.09, 0.16, 0.80)
	sb.border_width_left = 2 if active else 1
	sb.border_width_right = 2 if active else 1
	sb.border_width_top = 2 if active else 1
	sb.border_width_bottom = 2 if active else 1
	sb.border_color = Color(1.0, 0.86, 0.42, 0.96) if active else Color(0.45, 0.50, 0.65, 0.45)
	sb.corner_radius_top_left = 6
	sb.corner_radius_top_right = 6
	sb.corner_radius_bottom_left = 6
	sb.corner_radius_bottom_right = 6
	btn.add_theme_stylebox_override("normal", sb)
	btn.add_theme_stylebox_override("pressed", sb)
	btn.add_theme_stylebox_override("hover", sb)
	btn.add_theme_color_override("font_color", Color(1.0, 0.95, 0.72) if active else Color(0.84, 0.88, 0.95))


func _select_difficulty(diff: GameConfig.Difficulty) -> void:
	_selected_diff = diff
	GameConfig.current_difficulty = diff
	for k in _diff_buttons.keys():
		_apply_choice_style(_diff_buttons[k] as Button, k == diff)
	var cfg: Dictionary = GameConfig.DIFFICULTY_DATA[diff]
	_diff_desc_lbl.text = str(cfg["desc"])


func _select_mode(mode: String) -> void:
	_selected_mode = mode
	for k in _mode_buttons.keys():
		_apply_choice_style(_mode_buttons[k] as Button, k == mode)
	if _practice_box:
		_practice_box.visible = (mode == "practice")
	if mode == "rush":
		_mode_desc_lbl.text = "从 Stage 1 兜宝一路连续讨伐至 Stage 6 恰特姬，解锁完整结局 CG 与 S+~C 战绩评级！"
		if _start_btn:
			_start_btn.text = "⚔️   开  始  游  戏（六关主线）"
	else:
		var b := GameConfig.get_boss_data(_selected_stage_idx)
		_mode_desc_lbl.text = "自由选择任意一位 Boss 单独挑战，适合熟悉弹反节奏或录制高光片段！（当前已选：Stage %d %s）" % [int(b["stage"]), str(b["name"])]
		if _start_btn:
			_start_btn.text = "⚔️   开  始  挑  战（Stage %d %s）" % [int(b["stage"]), str(b["name"])]


func _select_stage(idx: int) -> void:
	_selected_stage_idx = clampi(idx, 0, GameConfig.BOSS_ROSTER.size() - 1)
	for k in _stage_buttons.keys():
		_apply_choice_style(_stage_buttons[k] as Button, int(k) == _selected_stage_idx)
	if _selected_mode == "practice":
		_select_mode("practice")


func _on_start_game_pressed() -> void:
	AudioManager.play_sfx("ui_confirm")
	if _selected_mode == "rush":
		GameManager.start_new_run(_selected_diff, 0, false)
	else:
		GameManager.start_new_run(_selected_diff, _selected_stage_idx, true)
	get_tree().change_scene_to_file("res://scenes/combat/battle_arena.tscn")
