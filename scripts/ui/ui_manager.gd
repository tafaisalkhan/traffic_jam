class_name UIManager
extends CanvasLayer

signal play_requested
signal level_requested(level_id: int)
signal restart_requested
signal undo_requested
signal pause_requested
signal resume_requested
signal main_menu_requested
signal next_requested
signal settings_changed(next_settings: Dictionary)
signal cosmetic_selected(cosmetic: String)
signal remove_ads_requested
signal restore_purchases_requested
signal rewarded_ad_requested
signal time_start_requested
signal time_boost_requested
signal time_ad_requested
signal time_options_closed
signal splash_finished
signal privacy_acknowledged
signal privacy_dismissed
signal coin_purchase_requested
signal lives_continue_requested
signal lives_ad_requested
signal daily_challenge_requested
signal daily_reward_claim_requested
signal shop_free_chest_requested
signal shop_pack_requested(product_id: String)
signal coffee_purchase_requested
signal rate_app_requested
signal share_game_requested
signal convoy_test_requested
signal in_app_update_action_requested(restart: bool)
signal powerup_pack_purchased
signal powerup_refill_requested(kind: String, cost: int, amount: int)
signal open_upgrades_requested

const Tokens = preload("res://scripts/core/design_tokens.gd")
const GameIcon = preload("res://assets/ui/traffic_mash_icon_hd.png")
const SplashArt = preload("res://assets/ui/traffic_mash_splash_hd.png")
const BtnPlayTex = preload("res://assets/ui/btn_play_tex.png")
const BtnMenuTex = preload("res://assets/ui/btn_menu_tex.png")
const BtnGoldTex = preload("res://assets/ui/btn_gold_tex.png")
const PanelHudTex = preload("res://assets/ui/panel_hud_tex.png")
const IconLevel = preload("res://assets/ui/icon_level.png")
const IconTime = preload("res://assets/ui/icon_time.png")
const IconCoin = preload("res://assets/ui/coin.png")
const IconStar = preload("res://assets/ui/star.png")
const IconSettings = preload("res://assets/ui/icon_settings.png")
const PowerSirenTex = preload("res://assets/ui/power_siren.png")
const PowerCraneTex = preload("res://assets/ui/power_crane.png")
const PowerFreezeTex = preload("res://assets/ui/power_freeze.png")
const PowerHintTex = preload("res://assets/ui/power_hint.png")
const OFF_WHITE := Color("f5f2eb")
const GameFont = preload("res://assets/fonts/LuckiestGuy-Regular.ttf")
const PrivacyPolicy = preload("res://scripts/core/privacy_policy.gd")
var root: Control
var hud: Control
var moves_label: Label
var status_label: Label
var time_icon: TextureRect
var coin_hud_label: Label
var lives_label: Label
var lives_ad_button: Button
var settings := {"music": true, "sound": true, "vibration": true, "daily_notifications": true}
var highest_unlocked := 1
var daily_completed_today := false
var daily_streak := 0
var daily_reward_day := 1
var daily_reward_can_claim := true
var free_chest_ready := true
var hints_count := 3
var no_fill_active := false
var support_overlay: Control
var daily_reward_overlay: Control
var update_overlay: Control
var daily_mission_overlay: Control
var upgrades_overlay: Control
var upgrades_body_root: Control
var powerups: Dictionary = {"siren": 2, "remove_car": 2, "freeze": 2, "hint": 3}
var stars_by_level: Dictionary = {}
var coins := 0
var selected_cosmetic := "classic"
var campaign_total := 10
var level_page := 0
var ads_removed := false
var purchase_available := false
var purchase_message := ""
var rewarded_ready := false
var reward_button: Button
var time_reward_button: Button
var time_overlay: Control
var privacy_overlay: Control
var coin_purchase_available := false
var coin_purchase_message := ""
var timer_label: Label
var time_button: Button
var screen_generation := 0
var current_screen := ""
var _pulsing_badges: Array = []
var _anim_t := 0.0

static func create_game_theme() -> Theme:
	var ui_theme := Theme.new()
	ui_theme.default_font = GameFont
	ui_theme.set_font("font", "Label", GameFont)
	ui_theme.set_font("font", "Button", GameFont)
	ui_theme.set_color("font_color", "Label", OFF_WHITE)
	ui_theme.set_color("font_color", "Button", OFF_WHITE)
	ui_theme.set_color("font_hover_color", "Button", OFF_WHITE)
	ui_theme.set_color("font_pressed_color", "Button", OFF_WHITE)
	return ui_theme

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	root = Control.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.theme = create_game_theme()
	# The board must receive taps through transparent gameplay UI areas. Buttons
	# and panels keep their own default input handling.
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)

func _process(delta: float) -> void:
	_anim_t += delta
	for i in range(_pulsing_badges.size() - 1, -1, -1):
		var raw_b = _pulsing_badges[i]
		if not is_instance_valid(raw_b):
			_pulsing_badges.remove_at(i)
			continue
		var b: Control = raw_b
		b.pivot_offset = b.size * 0.5
		b.rotation = sin(_anim_t * 6.0 + float(i)) * 0.14
		b.scale = Vector2.ONE * (1.0 + abs(sin(_anim_t * 4.2 + float(i))) * 0.12)

func configure_progress(highest: int, stars: Dictionary, total_coins: int, total_levels := 10) -> void:
	highest_unlocked = highest
	stars_by_level = stars.duplicate()
	coins = total_coins
	campaign_total = total_levels

func configure_powerups(data: Dictionary) -> void:
	for k in data:
		powerups[k] = int(data[k])

func configure_profile(next_settings: Dictionary, cosmetic: String) -> void:
	settings = next_settings.duplicate()
	selected_cosmetic = cosmetic

func configure_monetization(owned: bool, available: bool, message := "") -> void:
	ads_removed = owned
	purchase_available = available
	purchase_message = message

func configure_coin_store(available: bool, message := "") -> void:
	coin_purchase_available = available
	coin_purchase_message = message

func configure_daily(completed_today: bool, streak: int) -> void:
	daily_completed_today = completed_today
	daily_streak = streak

func configure_daily_reward(current_day: int, can_claim: bool, chest_ready := true, hints := 3) -> void:
	daily_reward_day = maxi(1, current_day)
	daily_reward_can_claim = can_claim
	free_chest_ready = chest_ready
	hints_count = hints

func configure_no_fill(no_fill: bool) -> void:
	no_fill_active = no_fill
	configure_rewarded(rewarded_ready)

func configure_rewarded(ready: bool) -> void:
	rewarded_ready = ready and not no_fill_active
	if reward_button != null and is_instance_valid(reward_button):
		reward_button.visible = rewarded_ready
		reward_button.disabled = not rewarded_ready
		reward_button.text = "WATCH AD  •  +50 COINS" if rewarded_ready else "REWARDED AD LOADING"
	if lives_ad_button != null and is_instance_valid(lives_ad_button):
		lives_ad_button.visible = rewarded_ready
		lives_ad_button.disabled = not rewarded_ready
		lives_ad_button.text = "WATCH AD (+50 COINS)" if rewarded_ready else "AD LOADING..."
	if time_reward_button != null and is_instance_valid(time_reward_button):
		time_reward_button.visible = rewarded_ready
		time_reward_button.disabled = not rewarded_ready
		time_reward_button.text = "WATCH AD: +50 COINS & +15s" if rewarded_ready else "REWARDED AD LOADING"

func _add_splash_background() -> void:
	_add_backdrop(Color("071728"))
	var artwork := TextureRect.new()
	artwork.texture = SplashArt
	artwork.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	artwork.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	artwork.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	artwork.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(artwork)

func show_splash() -> void:
	_clear()
	current_screen = "splash"
	_add_splash_background()
	var title := _label("CITY RESCUE PUZZLE", 42, OFF_WHITE); title.position = Vector2(45, 112); title.size = Vector2(630, 78); title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; root.add_child(title)
	var caption := _label("CLEAR THE ROAD. SAVE THE DAY.", 20, Tokens.GOLD); caption.add_theme_color_override("font_color", Tokens.GOLD); caption.position = Vector2(90, 193); caption.size = Vector2(540, 36); caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; root.add_child(caption)

	# 2D glossy game-styled loading bar
	var bar_frame := _tex_panel(Vector2(96, 1072), Vector2(528, 46), PanelHudTex)
	root.add_child(bar_frame)
	var bar_clip := Control.new()
	bar_clip.position = Vector2(10, 8); bar_clip.size = Vector2(508, 30); bar_clip.clip_contents = true
	bar_frame.add_child(bar_clip)
	var bar_fill := _tex_panel(Vector2(0, 0), Vector2(0, 30), BtnGoldTex)
	bar_clip.add_child(bar_fill)
	var bar_icon := _add_tex_icon(bar_frame, IconLevel, Vector2(0, -10), Vector2(44, 44))
	var loading := _label("PREPARING THE CITY  0%", 22, OFF_WHITE); loading.position = Vector2(96, 1130); loading.size = Vector2(528, 36); loading.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; root.add_child(loading)

	var generation := screen_generation
	var tween := create_tween()
	tween.tween_method(func(val: float) -> void:
		if screen_generation != generation:
			return
		var ratio := clampf(val / 100.0, 0.0, 1.0)
		if is_instance_valid(bar_fill):
			bar_fill.size.x = 508.0 * ratio
		if is_instance_valid(bar_icon):
			bar_icon.offset_left = 8.0 + 476.0 * ratio - 12.0
			bar_icon.offset_right = bar_icon.offset_left + 44.0
		if is_instance_valid(loading):
			loading.text = "PREPARING THE CITY  %d%%" % int(round(val))
	, 0.0, 100.0, 1.4).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tween.tween_callback(func():
		if screen_generation == generation:
			show_main_menu()
			splash_finished.emit()
	)

func show_main_menu() -> void:
	_clear()
	current_screen = "menu"
	_add_splash_background()
	var scrim := ColorRect.new(); scrim.color = Color("07172826"); scrim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT); scrim.mouse_filter = Control.MOUSE_FILTER_IGNORE; root.add_child(scrim)

	# Clean aligned top bar: visible Settings button on left, ONLY Coin count pill on right
	var settings_btn := _tex_button("", Vector2(24, 22), Vector2(76, 72), BtnMenuTex)
	settings_btn.pressed.connect(show_settings); root.add_child(settings_btn)
	_add_tex_icon(settings_btn, IconSettings, Vector2(16, 14), Vector2(44, 44))

	var coin_pill := _tex_panel(Vector2(476, 28), Vector2(220, 60), PanelHudTex); root.add_child(coin_pill)
	var menu_coin := _add_tex_icon(coin_pill, IconCoin, Vector2(14, 13), Vector2(34, 34))
	menu_coin.pivot_offset = Vector2(17, 17)
	_animate_pulse(menu_coin, 1.13, 0.7)
	var balance := _label("%d" % coins, 24, OFF_WHITE)
	balance.position = Vector2(52, 12); balance.size = Vector2(108, 36); balance.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; balance.vertical_alignment = VERTICAL_ALIGNMENT_CENTER; coin_pill.add_child(balance)
	var coin_plus := _tex_button("+", Vector2(166, 10), Vector2(40, 40), BtnPlayTex)
	coin_plus.add_theme_font_size_override("font_size", 22); coin_plus.pressed.connect(show_shop); coin_pill.add_child(coin_plus)

	# Title with bold shadow
	var title := _label("CITY RESCUE PUZZLE", 40, OFF_WHITE); title.position = Vector2(45, 118); title.size = Vector2(630, 68); title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_color_override("font_shadow_color", Color("040c16dd")); title.add_theme_constant_override("shadow_offset_x", 0); title.add_theme_constant_override("shadow_offset_y", 5); root.add_child(title)
	var subtitle := _label("CLEAR THE ROAD. SAVE THE DAY.", 18, Tokens.GOLD); subtitle.add_theme_color_override("font_color", Tokens.GOLD)
	subtitle.position = Vector2(90, 184); subtitle.size = Vector2(540, 32); subtitle.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	subtitle.add_theme_color_override("font_shadow_color", Color("040c16cc")); subtitle.add_theme_constant_override("shadow_offset_y", 3); root.add_child(subtitle)

	# Center Stage Banner / Level Progress Card (Ant Colony Wars arcade centerpiece)
	var stage_card := _tex_panel(Vector2(40, 240), Vector2(640, 470), PanelHudTex)
	root.add_child(stage_card)
	_animate_pop_in(stage_card, 0.06)

	var stage_title := _label("RESCUE MISSION", 28, Tokens.GOLD)
	stage_title.add_theme_color_override("font_color", Tokens.GOLD)
	stage_title.position = Vector2(0, 20); stage_title.size = Vector2(640, 38)
	stage_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	stage_card.add_child(stage_title)

	var stage_sub := _label("Dispatch the emergency convoy to clear gridlocks!", 17, OFF_WHITE)
	stage_sub.position = Vector2(40, 64); stage_sub.size = Vector2(560, 28)
	stage_sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	stage_card.add_child(stage_sub)

	# Hero Vehicle Icon / Centerpiece
	var hero_icon := TextureRect.new()
	hero_icon.texture = PowerSirenTex
	hero_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	hero_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	hero_icon.position = Vector2(256, 114)
	hero_icon.size = Vector2(128, 128)
	hero_icon.pivot_offset = Vector2(64, 64)
	hero_icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stage_card.add_child(hero_icon)
	_animate_pulse(hero_icon, 1.08, 1.2)

	var level_badge := _pill_box(Vector2(200, 264), Vector2(240, 52), Color("1e293b"), Color("38bdf8"), 16)
	stage_card.add_child(level_badge)
	var lvl_txt := _label("ZONE  •  LEVEL %d" % highest_unlocked, 20, Color("38bdf8"))
	lvl_txt.add_theme_color_override("font_color", Color("38bdf8"))
	lvl_txt.position = Vector2(0, 10); lvl_txt.size = Vector2(240, 32)
	lvl_txt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	level_badge.add_child(lvl_txt)

	var mission_tip := _label("Tap civilian vehicles to drive them out of gridlocks.\nClear the emergency route before the timer expires!", 16, Color("cbd5e1"))
	mission_tip.position = Vector2(40, 340); mission_tip.size = Vector2(560, 50)
	mission_tip.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	mission_tip.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	stage_card.add_child(mission_tip)

	# Main Menu Power-Ups Inventory Strip (matching Ant Colony Wars inventory layout)
	var power_strip := _tex_panel(Vector2(32, 730), Vector2(656, 142), PanelHudTex)
	root.add_child(power_strip)
	_animate_pop_in(power_strip, 0.12)

	var strip_hdr := _label("RESCUE POWER-UPS  •  TAP TO REFILL", 17, Tokens.GOLD)
	strip_hdr.add_theme_color_override("font_color", Tokens.GOLD)
	strip_hdr.position = Vector2(0, 10)
	strip_hdr.size = Vector2(656, 24)
	strip_hdr.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	power_strip.add_child(strip_hdr)

	var strip_btn := Button.new()
	strip_btn.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	strip_btn.flat = true
	strip_btn.pressed.connect(show_upgrades_dialog)
	_wire_button_juice(strip_btn)
	power_strip.add_child(strip_btn)

	var p_specs := [
		["SIREN", PowerSirenTex, int(powerups.get("siren", 0)), Color("62bdff")],
		["CRANE", PowerCraneTex, int(powerups.get("remove_car", 0)), Color("ffc45b")],
		["FREEZE", PowerFreezeTex, int(powerups.get("freeze", 0)), Color("91dc68")],
		["HINT", PowerHintTex, int(powerups.get("hint", 0)), Color("d1a0ff")]
	]
	for p_idx in range(p_specs.size()):
		var ps = p_specs[p_idx]
		var slot_x := 18 + p_idx * 156
		var slot_box := _pill_box(Vector2(slot_x, 40), Vector2(148, 86), Color("0d1e36"), ps[3], 14)
		slot_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
		power_strip.add_child(slot_box)

		var slot_ic := TextureRect.new()
		slot_ic.texture = ps[1]
		slot_ic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		slot_ic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		slot_ic.position = Vector2(8, 16)
		slot_ic.size = Vector2(54, 54)
		slot_ic.mouse_filter = Control.MOUSE_FILTER_IGNORE
		slot_box.add_child(slot_ic)

		var slot_lbl := _label("%s\nx%d" % [ps[0], ps[2]], 15, OFF_WHITE)
		slot_lbl.position = Vector2(62, 14)
		slot_lbl.size = Vector2(80, 56)
		slot_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		slot_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		slot_box.add_child(slot_lbl)

	# 4-Card Bottom Dock matching Ant Colony Wars (Daily Reward, Upgrades, Daily Jam, Shop)
	var bottom_dock := HBoxContainer.new()
	bottom_dock.position = Vector2(24, 892)
	bottom_dock.size = Vector2(672, 114)
	bottom_dock.add_theme_constant_override("separation", 14)
	root.add_child(bottom_dock)
	_animate_pop_in(bottom_dock, 0.16)

	var card_daily := _dock_card("Reward", IconCoin, Color("2e6b4e"), func():
		show_daily_reward()
	, daily_reward_can_claim)
	bottom_dock.add_child(card_daily)

	var card_upgrades := _dock_card("Upgrades", PowerSirenTex, Color("5c3b7a"), func():
		show_upgrades_dialog()
	, false)
	bottom_dock.add_child(card_upgrades)

	var card_jam := _dock_card("Daily Jam", IconStar, Color("7a3322"), func():
		daily_challenge_requested.emit()
	, not daily_completed_today)
	bottom_dock.add_child(card_jam)

	var card_shop := _dock_card("Shop", IconCoin, Color("6e4f16"), func():
		show_shop()
	, false)
	bottom_dock.add_child(card_shop)

	# Bottom Big Glossy PLAY Button
	var play := _tex_button("PLAY LEVEL %d" % highest_unlocked, Vector2(60, 1028), Vector2(600, 104), BtnPlayTex)
	play.add_theme_font_size_override("font_size", 34)
	play.pivot_offset = Vector2(300, 52)
	play.pressed.connect(play_requested.emit); root.add_child(play)
	_wire_button_juice(play)
	_animate_pulse(play, 1.04, 0.9)

func show_gameplay(level_id: int, moves: int, target: int, cars: int, message: String) -> void:
	_clear()
	current_screen = "gameplay"
	hud = Control.new(); hud.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT); hud.mouse_filter = Control.MOUSE_FILTER_IGNORE; root.add_child(hud)
	var status_panel := _tex_panel(Vector2(204, 50), Vector2(312, 82), PanelHudTex); hud.add_child(status_panel)
	_add_tex_icon(status_panel, IconLevel, Vector2(20, 23), Vector2(36, 36))
	var level_label := _label("LEVEL %02d" % level_id, 24, OFF_WHITE); level_label.position = Vector2(62, 18); level_label.size = Vector2(230, 46); level_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; level_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER; status_panel.add_child(level_label)
	moves_label = null
	var pause := _tex_icon_button(IconSettings, Vector2(22, 54), Vector2(58, 58)); pause.pressed.connect(func(): pause_requested.emit()); hud.add_child(pause)
	var lives_pill := _tex_panel(Vector2(90, 58), Vector2(104, 50), PanelHudTex); hud.add_child(lives_pill)
	lives_label = _label("♥ 3/3", 20, OFF_WHITE); lives_label.position = Vector2(0, 8); lives_label.size = Vector2(104, 34); lives_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; lives_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER; lives_pill.add_child(lives_label)
	var coin_hud := _tex_panel(Vector2(532, 54), Vector2(166, 52), PanelHudTex); hud.add_child(coin_hud)
	_add_tex_icon(coin_hud, IconCoin, Vector2(12, 10), Vector2(32, 32))
	coin_hud_label = _label("%d" % coins, 20, OFF_WHITE); coin_hud_label.position = Vector2(46, 10); coin_hud_label.size = Vector2(108, 32); coin_hud_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; coin_hud_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER; coin_hud.add_child(coin_hud_label)
	time_icon = TextureRect.new(); time_icon.texture = IconTime; time_icon.position = Vector2(534, 114); time_icon.size = Vector2(28, 28); time_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE; time_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED; time_icon.mouse_filter = Control.MOUSE_FILTER_IGNORE; hud.add_child(time_icon)
	timer_label = _label("TIME: --", 19, OFF_WHITE); timer_label.position = Vector2(564, 114); timer_label.size = Vector2(134, 30); timer_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; hud.add_child(timer_label)
	time_button = _tex_button("+15s", Vector2(552, 150), Vector2(128, 48), BtnGoldTex); time_button.pressed.connect(time_boost_requested.emit); hud.add_child(time_button)
	update_gameplay(level_id, moves, target, cars, message)

func update_coins(amount: int) -> void:
	coins = amount
	if coin_hud_label != null and is_instance_valid(coin_hud_label):
		coin_hud_label.text = "%d" % amount

func update_lives(current: int, total: int) -> void:
	if lives_label != null and is_instance_valid(lives_label):
		lives_label.text = "♥ %d/%d" % [current, total]
		lives_label.add_theme_color_override("font_color", Color("f87171") if current <= 1 else OFF_WHITE)

func update_gameplay(level_id: int, moves: int, target: int, cars: int, message: String) -> void:
	if moves_label != null and is_instance_valid(moves_label): moves_label.text = ""
	if status_label != null: status_label.text = message

func update_time(seconds: float) -> void:
	if timer_label != null:
		timer_label.text = "TIME: %ds" % ceili(seconds)
		timer_label.add_theme_color_override("font_color", Color("f87171") if seconds <= 10.0 else Color.WHITE)

func set_time_controls_visible(visible: bool) -> void:
	if time_icon != null: time_icon.visible = visible
	if timer_label != null: timer_label.visible = visible
	if time_button != null: time_button.visible = visible

func show_time_briefing(level_id: int, seconds: int) -> void:
	close_time_overlay()
	time_overlay = _overlay()
	var panel := _tex_panel(Vector2(88, 370), Vector2(544, 510), PanelHudTex)
	time_overlay.add_child(panel)

	var title := _label("LEVEL %d" % level_id, 38, OFF_WHITE)
	title.position = Vector2(22, 38)
	title.size = Vector2(500, 52)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	panel.add_child(title)

	var clock_row := HBoxContainer.new()
	clock_row.position = Vector2(22, 116)
	clock_row.size = Vector2(500, 64)
	clock_row.alignment = BoxContainer.ALIGNMENT_CENTER
	clock_row.add_theme_constant_override("separation", 14)
	panel.add_child(clock_row)

	var clock_icon := TextureRect.new()
	clock_icon.texture = IconTime
	clock_icon.custom_minimum_size = Vector2(46, 46)
	clock_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	clock_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	clock_icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	clock_row.add_child(clock_icon)

	var clock := _label("%d SECONDS" % seconds, 40, OFF_WHITE)
	clock.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	clock_row.add_child(clock)

	var guide := _label("Complete this level before time runs out.", 20, OFF_WHITE)
	guide.position = Vector2(22, 224)
	guide.size = Vector2(500, 60)
	guide.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	guide.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	panel.add_child(guide)

	var start := _tex_button("START LEVEL", Vector2(62, 360), Vector2(420, 76), BtnPlayTex)
	_wire_button_juice(start)
	start.pressed.connect(func(): close_time_overlay(); time_start_requested.emit())
	panel.add_child(start)

	_open_popup_animated(time_overlay, panel)

func show_time_options(coins_available: int, cost: int, expired: bool) -> void:
	close_time_overlay()
	time_overlay = _overlay()
	var show_ad_btn := rewarded_ready
	var panel := _tex_panel(Vector2(78, 344 if show_ad_btn else 368), Vector2(564, 558 if show_ad_btn else 488), PanelHudTex)
	time_overlay.add_child(panel)

	var heading := _label("TIME'S UP!" if expired else "NEED MORE TIME?", 36, Color("f87171") if expired else OFF_WHITE)
	heading.position = Vector2(27, 36)
	heading.size = Vector2(510, 52)
	heading.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	panel.add_child(heading)

	var balance := _label("YOUR COINS: %d" % coins_available, 24, Tokens.GOLD)
	balance.add_theme_color_override("font_color", Tokens.GOLD)
	balance.position = Vector2(27, 104)
	balance.size = Vector2(510, 40)
	balance.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	panel.add_child(balance)

	var buy := _tex_button("+15s  •  %d COINS" % cost if coins_available >= cost else "NEED %d COINS FOR +15s" % cost, Vector2(57, 168), Vector2(450, 72), BtnPlayTex)
	buy.add_theme_font_size_override("font_size", 24)
	buy.disabled = coins_available < cost
	_wire_button_juice(buy)
	buy.pressed.connect(time_boost_requested.emit)
	panel.add_child(buy)

	if show_ad_btn:
		time_reward_button = _tex_button("WATCH AD: +50 COINS & +15s" if rewarded_ready else "REWARDED AD LOADING", Vector2(57, 260), Vector2(450, 72), BtnGoldTex)
		time_reward_button.add_theme_font_size_override("font_size", 22)
		time_reward_button.disabled = not rewarded_ready
		_wire_button_juice(time_reward_button)
		time_reward_button.pressed.connect(time_ad_requested.emit)
		panel.add_child(time_reward_button)
	else:
		time_reward_button = null

	var bottom_y := 354 if show_ad_btn else 270
	if expired:
		var retry_btn := _tex_button("RETRY (%d COINS)" % cost, Vector2(57, bottom_y), Vector2(215, 68), BtnGoldTex)
		retry_btn.add_theme_font_size_override("font_size", 20)
		retry_btn.disabled = coins_available < cost
		_wire_button_juice(retry_btn)
		retry_btn.pressed.connect(func(): close_time_overlay(); restart_requested.emit())
		panel.add_child(retry_btn)

		var menu_btn := _tex_button("MAIN MENU", Vector2(292, bottom_y), Vector2(215, 68), BtnMenuTex)
		menu_btn.add_theme_font_size_override("font_size", 20)
		_wire_button_juice(menu_btn)
		menu_btn.pressed.connect(func(): close_time_overlay(); main_menu_requested.emit())
		panel.add_child(menu_btn)
	else:
		var exit_button := _tex_button("KEEP PLAYING", Vector2(97, bottom_y), Vector2(370, 68), BtnMenuTex)
		exit_button.add_theme_font_size_override("font_size", 24)
		_wire_button_juice(exit_button)
		exit_button.pressed.connect(func(): close_time_overlay(); time_options_closed.emit())
		panel.add_child(exit_button)

	_open_popup_animated(time_overlay, panel)

func close_time_overlay(on_done: Callable = Callable()) -> void:
	if time_overlay != null and is_instance_valid(time_overlay):
		var panel := time_overlay.get_child(1) as Control if time_overlay.get_child_count() > 1 else null
		_close_popup_animated(time_overlay, panel, func():
			time_overlay = null
			time_reward_button = null
			if on_done.is_valid(): on_done.call()
		)
	else:
		time_overlay = null
		time_reward_button = null
		if on_done.is_valid(): on_done.call()

func show_pause() -> void:
	var overlay := _overlay()
	var panel := _tex_panel(Vector2(98, 320), Vector2(524, 540), PanelHudTex)
	overlay.add_child(panel)

	var title := _label("PAUSED", 42, OFF_WHITE)
	title.position = Vector2(27, 36)
	title.size = Vector2(470, 56)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	panel.add_child(title)

	var resume := _tex_button("RESUME", Vector2(62, 120), Vector2(400, 72), BtnPlayTex)
	resume.add_theme_font_size_override("font_size", 26)
	_wire_button_juice(resume)
	resume.pressed.connect(func(): _close_popup_animated(overlay, panel, func(): resume_requested.emit()))
	panel.add_child(resume)

	var settings_p := _tex_button("SETTINGS", Vector2(62, 208), Vector2(400, 68), BtnMenuTex)
	settings_p.add_theme_font_size_override("font_size", 24)
	_wire_button_juice(settings_p)
	settings_p.pressed.connect(func(): _close_popup_animated(overlay, panel, func(): show_settings()))
	panel.add_child(settings_p)

	var restart := _tex_button("RESTART", Vector2(62, 292), Vector2(400, 68), BtnGoldTex)
	restart.add_theme_font_size_override("font_size", 24)
	_wire_button_juice(restart)
	restart.pressed.connect(func(): _close_popup_animated(overlay, panel, func(): restart_requested.emit()))
	panel.add_child(restart)

	var menu := _tex_button("MAIN MENU", Vector2(62, 376), Vector2(400, 68), BtnMenuTex)
	menu.add_theme_font_size_override("font_size", 24)
	_wire_button_juice(menu)
	menu.pressed.connect(func(): _close_popup_animated(overlay, panel, func(): main_menu_requested.emit()))
	panel.add_child(menu)

	_open_popup_animated(overlay, panel)

func show_lives_fail(coins_available: int, cost: int, ad_ready: bool) -> void:
	close_time_overlay()
	time_overlay = _overlay()
	var show_ad_btn := ad_ready and not no_fill_active
	var panel := _tex_panel(Vector2(78, 355 if show_ad_btn else 365), Vector2(564, 570 if show_ad_btn else 510), PanelHudTex)
	time_overlay.add_child(panel)

	var title := _label("CRASHED!", 40, OFF_WHITE)
	title.position = Vector2(22, 36)
	title.size = Vector2(520, 52)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	panel.add_child(title)

	var guide_msg := "All 3 lives lost! Continue with %d coins or watch an ad." % cost if show_ad_btn else "All 3 lives lost! Continue with %d coins or retry." % cost
	var guide := _label(guide_msg, 20, OFF_WHITE)
	guide.position = Vector2(32, 102)
	guide.size = Vector2(500, 56)
	guide.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	guide.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	panel.add_child(guide)

	var coin_row := HBoxContainer.new()
	coin_row.position = Vector2(32, 172)
	coin_row.size = Vector2(500, 40)
	coin_row.alignment = BoxContainer.ALIGNMENT_CENTER
	coin_row.add_theme_constant_override("separation", 10)
	panel.add_child(coin_row)

	var c_icon := TextureRect.new()
	c_icon.texture = IconCoin
	c_icon.custom_minimum_size = Vector2(32, 32)
	c_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	c_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	c_icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	coin_row.add_child(c_icon)

	var c_lbl := _label("COINS: %d" % coins_available, 22, OFF_WHITE)
	c_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	coin_row.add_child(c_lbl)

	var cont_btn := _tex_button("CONTINUE (%d COINS)" % cost, Vector2(60, 230), Vector2(444, 70), BtnPlayTex)
	cont_btn.disabled = coins_available < cost
	_wire_button_juice(cont_btn)
	cont_btn.pressed.connect(lives_continue_requested.emit)
	panel.add_child(cont_btn)

	if show_ad_btn:
		lives_ad_button = _tex_button("WATCH AD (+50 COINS)" if ad_ready else "AD LOADING...", Vector2(60, 316), Vector2(444, 68), BtnGoldTex)
		lives_ad_button.disabled = not ad_ready
		_wire_button_juice(lives_ad_button)
		lives_ad_button.pressed.connect(lives_ad_requested.emit)
		panel.add_child(lives_ad_button)
	else:
		lives_ad_button = null

	var retry_y := 402 if show_ad_btn else 322
	var retry_btn := _tex_button("RETRY (%d COINS)" % cost, Vector2(60, retry_y), Vector2(212, 66), BtnGoldTex)
	retry_btn.add_theme_font_size_override("font_size", 20)
	retry_btn.disabled = coins_available < cost
	_wire_button_juice(retry_btn)
	retry_btn.pressed.connect(func(): close_time_overlay(); restart_requested.emit())
	panel.add_child(retry_btn)

	var menu_btn := _tex_button("MAIN MENU", Vector2(292, retry_y), Vector2(212, 66), BtnMenuTex)
	menu_btn.add_theme_font_size_override("font_size", 20)
	_wire_button_juice(menu_btn)
	menu_btn.pressed.connect(func(): close_time_overlay(); main_menu_requested.emit())
	panel.add_child(menu_btn)

	_open_popup_animated(time_overlay, panel)

func show_complete(moves: int, target: int, earned_stars := -1) -> void:
	_clear()
	current_screen = "complete"
	var overlay := _overlay()
	var coin_hud := _tex_panel(Vector2(516, 92), Vector2(180, 54), PanelHudTex)
	overlay.add_child(coin_hud)
	var hud_coin_icon := _add_tex_icon(coin_hud, IconCoin, Vector2(14, 11), Vector2(32, 32))
	hud_coin_icon.pivot_offset = Vector2(16, 16)
	var start_coins := maxi(0, coins - 20)
	var hud_coin_lbl := _label("%d" % start_coins, 22, OFF_WHITE)
	hud_coin_lbl.position = Vector2(52, 11)
	hud_coin_lbl.size = Vector2(116, 32)
	hud_coin_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hud_coin_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	coin_hud.add_child(hud_coin_lbl)

	var panel := _tex_panel(Vector2(78, 340), Vector2(564, 600), PanelHudTex)
	overlay.add_child(panel)

	var title := _label("LEVEL COMPLETE!", 36, OFF_WHITE)
	title.position = Vector2(22, 34)
	title.size = Vector2(520, 50)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	panel.add_child(title)

	var stars := earned_stars if earned_stars > 0 else 3 if moves <= target else 2 if moves <= target + 2 else 1
	for s_idx in range(3):
		var star_tex := _add_tex_icon(panel, IconStar, Vector2(166 + s_idx * 84, 100), Vector2(64, 64))
		star_tex.pivot_offset = Vector2(32, 32)
		if s_idx >= stars:
			star_tex.modulate = Color(1.0, 1.0, 1.0, 0.25)
		else:
			star_tex.scale = Vector2.ZERO
			var star_tween := star_tex.create_tween()
			if s_idx > 0:
				star_tween.tween_interval(float(s_idx) * 0.2)
			star_tween.tween_property(star_tex, "scale", Vector2(1.22, 1.22), 0.22).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
			star_tween.tween_property(star_tex, "scale", Vector2.ONE, 0.14).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)

	var reward_row := HBoxContainer.new()
	reward_row.position = Vector2(22, 196)
	reward_row.size = Vector2(520, 40)
	reward_row.alignment = BoxContainer.ALIGNMENT_CENTER
	reward_row.add_theme_constant_override("separation", 10)
	panel.add_child(reward_row)

	var coin_tex := TextureRect.new()
	coin_tex.texture = IconCoin
	coin_tex.custom_minimum_size = Vector2(34, 34)
	coin_tex.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	coin_tex.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	coin_tex.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	reward_row.add_child(coin_tex)

	var reward_lbl := _label("+20", 24, OFF_WHITE)
	reward_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	reward_row.add_child(reward_lbl)

	# Fly 8 coins from the reward area into the top-right Coin HUD
	var fly_target := Vector2(534, 103)
	for c_idx in range(8):
		var fly_coin := _add_tex_icon(overlay, IconCoin, Vector2(344 + (c_idx % 3 - 1) * 18, 564), Vector2(30, 30))
		fly_coin.pivot_offset = Vector2(15, 15)
		fly_coin.modulate.a = 0.0
		var ft := fly_coin.create_tween()
		ft.tween_interval(0.45 + float(c_idx) * 0.07)
		ft.tween_property(fly_coin, "modulate:a", 1.0, 0.08)
		ft.tween_property(fly_coin, "position", fly_target, 0.55).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
		ft.tween_callback(func():
			if is_instance_valid(fly_coin): fly_coin.queue_free()
			if is_instance_valid(hud_coin_lbl):
				var progress_val := start_coins + int(round(20.0 * float(c_idx + 1) / 8.0))
				hud_coin_lbl.text = "%d" % progress_val
			if is_instance_valid(hud_coin_icon):
				var pt := hud_coin_icon.create_tween()
				pt.tween_property(hud_coin_icon, "scale", Vector2(1.22, 1.22), 0.07)
				pt.tween_property(hud_coin_icon, "scale", Vector2.ONE, 0.09)
		)

	var next := _tex_button("NEXT LEVEL", Vector2(70, 260), Vector2(424, 76), BtnPlayTex)
	_wire_button_juice(next)
	next.pressed.connect(next_requested.emit)
	panel.add_child(next)

	var retry := _tex_button("RETRY", Vector2(70, 360), Vector2(204, 68), BtnGoldTex)
	_wire_button_juice(retry)
	retry.pressed.connect(restart_requested.emit)
	panel.add_child(retry)

	var main_btn := _tex_button("MAIN MENU", Vector2(290, 360), Vector2(204, 68), BtnMenuTex)
	_wire_button_juice(main_btn)
	main_btn.pressed.connect(main_menu_requested.emit)
	panel.add_child(main_btn)

	_open_popup_animated(overlay, panel)

func show_level_select() -> void:
	_clear()
	current_screen = "level_select"
	_add_backdrop(Color("0d2139e6"))
	var title := _label("SELECT LEVEL", 38, OFF_WHITE); title.position = Vector2(70, 100); title.size = Vector2(580, 55); title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; root.add_child(title)
	var first_level := level_page * 10 + 1
	for index in range(10):
		var level_id := first_level + index
		if level_id > campaign_total: continue
		var position := Vector2(88 + (index % 2) * 285, 220 + (index / 2) * 145)
		var unlocked := level_id <= highest_unlocked
		var earned := int(stars_by_level.get(level_id, 0))
		var caption := "LEVEL %02d" % level_id if unlocked else "LOCKED"
		var button := _tex_button(caption, position, Vector2(250, 112), BtnPlayTex if unlocked else BtnMenuTex)
		button.disabled = not unlocked
		if unlocked:
			button.pressed.connect(level_requested.emit.bind(level_id))
			for s_idx in range(3):
				var s_icon := _add_tex_icon(button, IconStar, Vector2(77 + s_idx * 34, 74), Vector2(28, 28))
				if s_idx >= earned:
					s_icon.modulate = Color(1.0, 1.0, 1.0, 0.25)
		root.add_child(button)
	var previous := _button("<", Vector2(70, 1020), Vector2(70, 62), Tokens.PANEL_HIGHLIGHT); previous.disabled = level_page == 0; previous.pressed.connect(_previous_level_page); root.add_child(previous)
	var back := _button("BACK", Vector2(150, 1020), Vector2(420, 62), Tokens.PANEL_HIGHLIGHT); back.pressed.connect(show_main_menu); root.add_child(back)
	var next := _button(">", Vector2(580, 1020), Vector2(70, 62), Tokens.PANEL_HIGHLIGHT); next.disabled = first_level + 10 > campaign_total; next.pressed.connect(_next_level_page); root.add_child(next)

func _previous_level_page() -> void:
	level_page = maxi(0, level_page - 1)
	show_level_select()

func _next_level_page() -> void:
	level_page = mini((campaign_total - 1) / 10, level_page + 1)
	show_level_select()

func show_settings() -> void:
	_clear()
	current_screen = "settings"
	_add_backdrop(Color("0b1942"))

	var back_top := _tex_button("BACK", Vector2(24, 30), Vector2(148, 68), BtnMenuTex)
	back_top.add_theme_font_size_override("font_size", 26); back_top.pressed.connect(show_main_menu); root.add_child(back_top)
	var title := _label("SETTINGS", 46, OFF_WHITE); title.position = Vector2(180, 32); title.size = Vector2(360, 62); title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; root.add_child(title)

	# Toggles card
	var toggles_card := _tex_panel(Vector2(36, 122), Vector2(648, 490), PanelHudTex); root.add_child(toggles_card)
	var rows := [
		["MUSIC", "music"],
		["SOUND EFFECTS", "sound"],
		["VIBRATION", "vibration"],
		["GRAPHICS", "graphics_quality"],
		["DAILY ALERTS", "daily_notifications"]
	]
	var y := 152
	for row in rows:
		var key: String = row[1]
		var lbl := _label(row[0], 28, OFF_WHITE); lbl.position = Vector2(68, y + 12); lbl.size = Vector2(370, 48); root.add_child(lbl)
		var value := str(settings.get(key, "mobile")).to_upper() if key == "graphics_quality" else ("ON" if bool(settings.get(key, true)) else "OFF")
		var toggle := _tex_button(value, Vector2(452, y), Vector2(204, 72), BtnPlayTex if value != "OFF" else BtnMenuTex)
		toggle.add_theme_font_size_override("font_size", 26)
		toggle.pressed.connect(_toggle_setting.bind(key))
		root.add_child(toggle)
		y += 90

	# Actions card
	var actions_card := _tex_panel(Vector2(36, 624), Vector2(648, 560), PanelHudTex); root.add_child(actions_card)
	var remove_btn := _tex_button("ADS REMOVED ✓" if ads_removed else "REMOVE ADS • $4.99", Vector2(62, 650), Vector2(596, 74), BtnMenuTex if ads_removed else BtnGoldTex)
	remove_btn.add_theme_font_size_override("font_size", 26)
	remove_btn.disabled = ads_removed
	remove_btn.pressed.connect(remove_ads_requested.emit); root.add_child(remove_btn)

	var rate_btn := _tex_button("RATE GAME", Vector2(62, 740), Vector2(284, 74), BtnPlayTex)
	rate_btn.add_theme_font_size_override("font_size", 25); rate_btn.pressed.connect(rate_app_requested.emit); root.add_child(rate_btn)
	var share_btn := _tex_button("SHARE GAME", Vector2(374, 740), Vector2(284, 74), BtnMenuTex)
	share_btn.add_theme_font_size_override("font_size", 25); share_btn.pressed.connect(share_game_requested.emit); root.add_child(share_btn)

	var coffee_btn := _tex_button("COFFEE • $1.99", Vector2(62, 830), Vector2(284, 74), BtnGoldTex)
	coffee_btn.add_theme_font_size_override("font_size", 24); coffee_btn.pressed.connect(coffee_purchase_requested.emit); root.add_child(coffee_btn)
	var restore := _tex_button("RESTORE", Vector2(374, 830), Vector2(284, 74), BtnMenuTex)
	restore.add_theme_font_size_override("font_size", 25); restore.pressed.connect(restore_purchases_requested.emit); root.add_child(restore)

	var privacy := _tex_button("PRIVACY", Vector2(62, 920), Vector2(284, 72), BtnMenuTex)
	privacy.add_theme_font_size_override("font_size", 24); privacy.pressed.connect(show_privacy_popup); root.add_child(privacy)
	var back := _tex_button("MAIN MENU", Vector2(374, 920), Vector2(284, 72), BtnPlayTex)
	back.add_theme_font_size_override("font_size", 24); back.pressed.connect(show_main_menu); root.add_child(back)

	var note_text := coin_purchase_message if not coin_purchase_message.is_empty() else purchase_message if not purchase_message.is_empty() else "Progress is saved on your device. Google Play handles purchases."
	var note := _label(note_text, 22, Tokens.GOLD); note.add_theme_color_override("font_color", Tokens.GOLD)
	note.position = Vector2(64, 1016); note.size = Vector2(592, 110); note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; root.add_child(note)

func show_privacy_popup() -> void:
	if privacy_overlay != null and is_instance_valid(privacy_overlay):
		return
	privacy_overlay = _overlay()
	var card := _tex_panel(Vector2(50, 140), Vector2(620, 996), PanelHudTex); privacy_overlay.add_child(card)
	var heading := _label("PRIVACY POLICY", 38, OFF_WHITE); heading.position = Vector2(85, 186); heading.size = Vector2(550, 54); heading.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; privacy_overlay.add_child(heading)
	var subtitle := _label("Please read before you play", 22, Tokens.GOLD); subtitle.add_theme_color_override("font_color", Tokens.GOLD); subtitle.position = Vector2(90, 246); subtitle.size = Vector2(540, 36); subtitle.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; privacy_overlay.add_child(subtitle)
	var scroll := ScrollContainer.new(); scroll.position = Vector2(90, 304); scroll.size = Vector2(540, 616); privacy_overlay.add_child(scroll)
	var policy := Label.new(); policy.text = PrivacyPolicy.TEXT; policy.custom_minimum_size.x = 520; policy.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; policy.add_theme_font_size_override("font_size", 20); policy.add_theme_color_override("font_color", Color("e6f4ff")); scroll.add_child(policy)
	var continue_button := _tex_button("CONTINUE", Vector2(115, 954), Vector2(490, 72), BtnPlayTex)
	continue_button.add_theme_font_size_override("font_size", 26)
	_wire_button_juice(continue_button)
	continue_button.pressed.connect(func(): close_privacy_popup(func(): privacy_acknowledged.emit())); privacy_overlay.add_child(continue_button)
	var later_button := _tex_button("NOT NOW", Vector2(115, 1042), Vector2(490, 62), BtnMenuTex)
	later_button.add_theme_font_size_override("font_size", 22)
	_wire_button_juice(later_button)
	later_button.pressed.connect(func(): close_privacy_popup(func(): privacy_dismissed.emit())); privacy_overlay.add_child(later_button)
	_open_popup_animated(privacy_overlay, card)

func close_privacy_popup(on_done: Callable = Callable()) -> void:
	if privacy_overlay != null and is_instance_valid(privacy_overlay):
		var card := privacy_overlay.get_child(1) as Control if privacy_overlay.get_child_count() > 1 else null
		_close_popup_animated(privacy_overlay, card, func():
			privacy_overlay = null
			if on_done.is_valid(): on_done.call()
		)
	else:
		privacy_overlay = null
		if on_done.is_valid(): on_done.call()

func show_collection() -> void:
	_clear()
	current_screen = "collection"
	_add_backdrop(Color("0d2139e6"))
	var title := _label("VEHICLE COLLECTION", 34, Color.WHITE); title.position = Vector2(60, 115); title.size = Vector2(600, 50); title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; root.add_child(title)
	var subtitle := _label("SELECT A COLOUR TINT", 17, Tokens.GOLD); subtitle.position = Vector2(60, 175); subtitle.size = Vector2(600, 28); subtitle.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; root.add_child(subtitle)
	var options := [["classic", "CLASSIC", Tokens.PRIMARY], ["ocean", "OCEAN", Color("248dcc")], ["sunset", "SUNSET", Color("e47b46")]]
	for index in range(options.size()):
		var option = options[index]
		var suffix := "  SELECTED" if option[0] == selected_cosmetic else ""
		var button := _button(option[1] + suffix, Vector2(140, 285 + index * 105), Vector2(440, 70), option[2])
		button.pressed.connect(_choose_cosmetic.bind(option[0]))
		root.add_child(button)
	var back := _button("BACK", Vector2(150, 1020), Vector2(420, 62), Tokens.PANEL_HIGHLIGHT); back.pressed.connect(show_main_menu); root.add_child(back)

func _toggle_setting(key: String) -> void:
	if key == "graphics_quality": settings[key] = "battery" if settings.get(key, "mobile") == "mobile" else "mobile"
	else: settings[key] = not settings[key]
	settings_changed.emit(settings.duplicate())
	show_settings()

func _choose_cosmetic(cosmetic: String) -> void:
	selected_cosmetic = cosmetic
	cosmetic_selected.emit(cosmetic)
	show_collection()

func _clear() -> void:
	screen_generation += 1
	current_screen = ""
	_pulsing_badges.clear()
	for child in root.get_children(): child.queue_free()
	hud = null; moves_label = null; status_label = null; time_icon = null; coin_hud_label = null; lives_label = null
	reward_button = null; lives_ad_button = null
	time_overlay = null; time_reward_button = null; timer_label = null; time_button = null
	privacy_overlay = null; support_overlay = null; daily_reward_overlay = null
	update_overlay = null; daily_mission_overlay = null; upgrades_overlay = null

func _add_backdrop(color: Color) -> void:
	var rect := ColorRect.new(); rect.color = color; rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT); root.add_child(rect)

func _add_icon(position: Vector2, size: Vector2) -> void:
	var icon := TextureRect.new()
	icon.texture = GameIcon
	icon.position = position
	icon.size = size
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(icon)

func _overlay() -> Control:
	var overlay := Control.new()
	overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	var shade := ColorRect.new()
	shade.name = "Dim"
	shade.color = Color("08121c99")
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	overlay.add_child(shade)
	root.add_child(overlay)
	return overlay

func _open_popup_animated(overlay: Control, card: Control = null, delay := 0.0) -> void:
	if not is_instance_valid(overlay):
		return
	overlay.visible = true
	var dim: ColorRect = overlay.get_node_or_null("Dim")
	if dim == null and overlay.get_child_count() > 0 and overlay.get_child(0) is ColorRect:
		dim = overlay.get_child(0) as ColorRect
	if dim != null:
		dim.modulate.a = 0.0
		var dtw := dim.create_tween()
		dtw.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
		if delay > 0.0:
			dtw.tween_interval(delay)
		dtw.tween_property(dim, "modulate:a", 1.0, 0.16)

	if card == null and overlay.get_child_count() > 1:
		card = overlay.get_child(1) as Control

	if card != null and is_instance_valid(card):
		card.pivot_offset = card.size * 0.5
		card.scale = Vector2(0.4, 0.4)
		card.modulate.a = 0.0
		var tw := card.create_tween()
		tw.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
		if delay > 0.0:
			tw.tween_interval(delay)
		tw.tween_property(card, "modulate:a", 1.0, 0.12)
		tw.parallel().tween_property(card, "scale", Vector2(1.06, 0.95), 0.16).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		tw.tween_property(card, "scale", Vector2(0.98, 1.02), 0.09)
		tw.tween_property(card, "scale", Vector2.ONE, 0.08)

func _close_popup_animated(overlay: Control, card: Control = null, on_complete: Callable = Callable()) -> void:
	if not is_instance_valid(overlay) or not overlay.visible:
		if on_complete.is_valid():
			on_complete.call()
		return
	var dim: ColorRect = overlay.get_node_or_null("Dim")
	if dim == null and overlay.get_child_count() > 0 and overlay.get_child(0) is ColorRect:
		dim = overlay.get_child(0) as ColorRect

	if card == null and overlay.get_child_count() > 1:
		card = overlay.get_child(1) as Control

	if card != null and is_instance_valid(card):
		card.pivot_offset = card.size * 0.5
		var tw := card.create_tween()
		tw.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
		tw.tween_property(card, "scale", Vector2(1.05, 1.05), 0.06)
		tw.tween_property(card, "scale", Vector2(0.35, 0.35), 0.14).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_IN)
		tw.parallel().tween_property(card, "modulate:a", 0.0, 0.14)
		if dim != null and is_instance_valid(dim):
			tw.parallel().tween_property(dim, "modulate:a", 0.0, 0.14)
		tw.tween_callback(func():
			if is_instance_valid(overlay):
				overlay.queue_free()
			if on_complete.is_valid():
				on_complete.call()
		)
	else:
		if is_instance_valid(overlay):
			overlay.queue_free()
		if on_complete.is_valid():
			on_complete.call()

func _remove_overlay(overlay: Control, card: Control = null, on_complete: Callable = Callable()) -> void:
	_close_popup_animated(overlay, card, on_complete)

func _wire_button_juice(btn: Button) -> void:
	btn.button_down.connect(func():
		btn.pivot_offset = btn.size * 0.5
		var tw := btn.create_tween()
		tw.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
		tw.tween_property(btn, "scale", Vector2(0.91, 0.91), 0.06)
	)
	btn.button_up.connect(func():
		btn.pivot_offset = btn.size * 0.5
		var tw := btn.create_tween()
		tw.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
		tw.tween_property(btn, "scale", Vector2(1.06, 1.06), 0.09)
		tw.tween_property(btn, "scale", Vector2.ONE, 0.08)
	)

func _panel(position: Vector2, size: Vector2, color: Color, radius: int) -> Panel:
	var panel := Panel.new(); panel.position = position; panel.size = size
	var border := Tokens.PANEL_HIGHLIGHT; border.a = color.a
	var style := StyleBoxFlat.new(); style.bg_color = color; style.border_color = border; style.set_border_width_all(2); style.corner_radius_top_left = radius; style.corner_radius_top_right = radius; style.corner_radius_bottom_left = radius; style.corner_radius_bottom_right = radius; style.shadow_color = Color("050d18bb"); style.shadow_size = 12; style.shadow_offset = Vector2(0, 7)
	panel.add_theme_stylebox_override("panel", style); return panel

func _button(text: String, position: Vector2, size: Vector2, color: Color) -> Button:
	var button := Button.new(); button.text = text; button.position = position; button.size = size; button.add_theme_font_override("font", GameFont); button.add_theme_font_size_override("font_size", 22); button.add_theme_color_override("font_color", OFF_WHITE)
	var normal := StyleBoxFlat.new(); normal.bg_color = color; normal.corner_radius_top_left = 18; normal.corner_radius_top_right = 18; normal.corner_radius_bottom_left = 18; normal.corner_radius_bottom_right = 18; normal.shadow_color = Color("06111dbb"); normal.shadow_size = 7; normal.shadow_offset = Vector2(0,5)
	var pressed := normal.duplicate(); pressed.bg_color = color.darkened(0.17); pressed.shadow_size = 2; pressed.shadow_offset = Vector2(0,2)
	button.add_theme_stylebox_override("normal", normal); button.add_theme_stylebox_override("pressed", pressed); return button

func _label(text: String, font_size: int, _color: Color) -> Label:
	var label := Label.new()
	label.text = text
	label.add_theme_font_override("font", GameFont)
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", OFF_WHITE)
	label.add_theme_color_override("font_outline_color", Color("061124"))
	label.add_theme_constant_override("outline_size", 4)
	return label

func _tex_panel(position: Vector2, size: Vector2, tex: Texture2D) -> Panel:
	var panel := Panel.new(); panel.position = position; panel.size = size
	var style := StyleBoxTexture.new(); style.texture = tex
	style.texture_margin_left = 24; style.texture_margin_right = 24; style.texture_margin_top = 20; style.texture_margin_bottom = 20
	panel.add_theme_stylebox_override("panel", style); return panel

func _tex_button(text: String, position: Vector2, size: Vector2, tex: Texture2D) -> Button:
	var button := Button.new(); button.text = text; button.position = position; button.size = size
	var font_col := Tokens.INK if tex == BtnGoldTex else OFF_WHITE
	button.add_theme_font_override("font", GameFont); button.add_theme_font_size_override("font_size", 24)
	button.add_theme_color_override("font_color", font_col)
	button.add_theme_color_override("font_hover_color", font_col)
	button.add_theme_color_override("font_pressed_color", font_col)
	button.add_theme_color_override("font_disabled_color", font_col * Color(1, 1, 1, 0.55))
	if tex == BtnGoldTex:
		button.add_theme_color_override("font_outline_color", Color("fff8dc")); button.add_theme_constant_override("outline_size", 2)
	else:
		button.add_theme_color_override("font_outline_color", Color("061124")); button.add_theme_constant_override("outline_size", 5)
	var normal := StyleBoxTexture.new(); normal.texture = tex
	normal.texture_margin_left = 26; normal.texture_margin_right = 26; normal.texture_margin_top = 20; normal.texture_margin_bottom = 20
	var pressed := normal.duplicate(); pressed.modulate_color = Color(0.84, 0.88, 0.94, 1.0)
	var hover := normal.duplicate(); hover.modulate_color = Color(1.06, 1.06, 1.06, 1.0)
	button.add_theme_stylebox_override("normal", normal)
	button.add_theme_stylebox_override("hover", hover)
	button.add_theme_stylebox_override("pressed", pressed)
	return button

func _tex_icon_button(tex: Texture2D, position: Vector2, size: Vector2) -> TextureButton:
	var btn := TextureButton.new(); btn.texture_normal = tex; btn.position = position; btn.size = size
	btn.ignore_texture_size = true; btn.stretch_mode = TextureButton.STRETCH_KEEP_ASPECT_CENTERED
	return btn

func _add_tex_icon(parent: Control, tex: Texture2D, position: Vector2, size: Vector2) -> TextureRect:
	var icon := TextureRect.new()
	icon.texture = tex
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.custom_minimum_size = size
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(icon)
	icon.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)
	icon.offset_left = position.x
	icon.offset_top = position.y
	icon.offset_right = position.x + size.x
	icon.offset_bottom = position.y + size.y
	return icon


func show_daily_reward() -> void:
	if daily_reward_overlay != null and is_instance_valid(daily_reward_overlay):
		daily_reward_overlay.queue_free()
	daily_reward_overlay = _overlay()
	var card := _tex_panel(Vector2(44, 150), Vector2(632, 920), PanelHudTex)
	daily_reward_overlay.add_child(card)

	var close_btn := _tex_button("X", Vector2(616, 134), Vector2(68, 68), BtnGoldTex)
	close_btn.add_theme_font_size_override("font_size", 28)
	_wire_button_juice(close_btn)
	close_btn.pressed.connect(close_daily_reward)
	daily_reward_overlay.add_child(close_btn)

	# Header pill matching game theme
	var header_pill := _tex_panel(Vector2(96, 36), Vector2(440, 88), BtnGoldTex)
	card.add_child(header_pill)
	var header_lbl := _label("DAILY REWARD", 36, Tokens.INK)
	header_lbl.add_theme_color_override("font_color", Tokens.INK)
	header_lbl.position = Vector2(0, 18); header_lbl.size = Vector2(440, 52); header_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	header_pill.add_child(header_lbl)

	# 7-day window starting from current streak week (1..7, 8..14, etc.)
	var week_start := ((daily_reward_day - 1) / 7) * 7 + 1
	for i in range(6):
		var day_num := week_start + i
		var col := i % 3
		var row := i / 3
		var pos := Vector2(44 + col * 184, 168 + row * 188)
		_add_daily_reward_tile(card, pos, Vector2(168, 170), day_num)
	_add_daily_reward_tile(card, Vector2(44, 548), Vector2(536, 156), week_start + 6)

	var claim_amt := 20 * (1 + ((daily_reward_day - 1) % 7))
	var claim_text := "CLAIM +%d" % claim_amt if daily_reward_can_claim else "CLAIMED TODAY ✓"
	var mm := get_tree().root.get_node_or_null("MonetizationManager")
	var ad_ready := daily_reward_can_claim and mm != null and bool(mm.get("rewarded_ready"))
	var claim_btn := _tex_button(claim_text, Vector2(44 if ad_ready else 146, 756), Vector2(260 if ad_ready else 340, 92), BtnPlayTex if daily_reward_can_claim else BtnMenuTex)
	claim_btn.add_theme_font_size_override("font_size", 28 if ad_ready else 30)
	claim_btn.disabled = not daily_reward_can_claim
	_wire_button_juice(claim_btn)
	claim_btn.pressed.connect(func():
		daily_reward_claim_requested.emit()
		close_daily_reward()
	)
	card.add_child(claim_btn)

	if ad_ready:
		var ad_btn := _tex_button("AD · 2× (+%d)" % (claim_amt * 2), Vector2(320, 756), Vector2(260, 92), BtnPlayTex)
		ad_btn.add_theme_font_size_override("font_size", 26)
		_wire_button_juice(ad_btn)
		ad_btn.pressed.connect(func():
			if mm.has_method("show_rewarded") and mm.show_rewarded():
				mm.rewarded_ad_closed.connect(func(earned: bool):
					if earned:
						daily_reward_claim_requested.emit()
						var lm := get_tree().root.get_node_or_null("LevelManager")
						if lm != null and lm.has_method("add_coins"):
							lm.add_coins(claim_amt)
						close_daily_reward()
				, CONNECT_ONE_SHOT)
		)
		card.add_child(ad_btn)
	_open_popup_animated(daily_reward_overlay, card)

func close_daily_reward() -> void:
	if daily_reward_overlay != null and is_instance_valid(daily_reward_overlay):
		var card := daily_reward_overlay.get_child(1) as Control if daily_reward_overlay.get_child_count() > 1 else null
		_close_popup_animated(daily_reward_overlay, card, func():
			daily_reward_overlay = null
		)
	else:
		daily_reward_overlay = null

func _add_daily_reward_tile(parent: Control, pos: Vector2, size: Vector2, day_num: int) -> void:
	var claimed := (day_num < daily_reward_day) or (day_num == daily_reward_day and not daily_reward_can_claim)
	var is_today := (day_num == daily_reward_day and daily_reward_can_claim)
	var bg_col := Color("1c4d3a") if claimed else (Color("1e3a8a") if is_today else Color("142a46"))
	var border_col := Color("37d62a") if claimed else (Tokens.GOLD if is_today else Color("38bdf8"))
	var tile := _pill_box(pos, size, bg_col, border_col, 18)
	parent.add_child(tile)

	var day_lbl := _label("DAY %d" % day_num, 22, Tokens.GOLD if is_today else OFF_WHITE)
	day_lbl.add_theme_color_override("font_color", Tokens.GOLD if is_today else OFF_WHITE)
	day_lbl.position = Vector2(0, 10); day_lbl.size = Vector2(size.x, 32); day_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	tile.add_child(day_lbl)

	if claimed:
		var check_lbl := _label("✓", 56, Color("4ade80"))
		check_lbl.add_theme_color_override("font_color", Color("4ade80"))
		check_lbl.position = Vector2(0, 56); check_lbl.size = Vector2(size.x, size.y - 64); check_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		tile.add_child(check_lbl)
	else:
		_add_tex_icon(tile, IconCoin, Vector2(size.x * 0.5 - 28, 52), Vector2(56, 56))
		var tile_amt := 20 * (1 + ((day_num - 1) % 7))
		var amt_lbl := _label("+%d" % tile_amt, 26, Tokens.GOLD)
		amt_lbl.add_theme_color_override("font_color", Tokens.GOLD)
		amt_lbl.position = Vector2(0, size.y - 44); amt_lbl.size = Vector2(size.x, 34); amt_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		tile.add_child(amt_lbl)

func show_home_support_popup(action_idx: int = -1) -> void:
	if support_overlay != null and is_instance_valid(support_overlay):
		support_overlay.queue_free()
	var pick := action_idx if action_idx in [0, 1, 2] else randi() % 3
	support_overlay = _overlay()

	var card_size := Vector2(630, 610)
	var card := _tex_panel(Vector2(45, 330), card_size, PanelHudTex)
	support_overlay.add_child(card)

	# Red Square [✖] Close Button (Ant Colony Wars Style)
	var close_btn := Button.new()
	close_btn.text = "✖"
	close_btn.size = Vector2(46, 46)
	close_btn.position = Vector2(card_size.x - 24, -18)
	close_btn.add_theme_font_override("font", GameFont)
	close_btn.add_theme_font_size_override("font_size", 24)
	close_btn.add_theme_color_override("font_color", Color("ffffff"))
	var cs := StyleBoxFlat.new()
	cs.bg_color = Color("e83b3b")
	cs.border_color = Color("1a0808")
	cs.set_border_width_all(3)
	cs.border_width_bottom = 5
	cs.set_corner_radius_all(10)
	var ch := cs.duplicate()
	ch.bg_color = Color("ff5252")
	close_btn.add_theme_stylebox_override("normal", cs)
	close_btn.add_theme_stylebox_override("hover", ch)
	close_btn.add_theme_stylebox_override("pressed", ch)
	close_btn.pressed.connect(func():
		if support_overlay != null and is_instance_valid(support_overlay):
			_close_popup_animated(support_overlay, card, func(): support_overlay = null)
		else:
			support_overlay = null
	)
	card.add_child(close_btn)
	_wire_button_juice(close_btn)

	# Gold Header Pill
	var header_pill := _tex_panel(Vector2(70, -36), Vector2(490, 80), BtnGoldTex)
	card.add_child(header_pill)
	var titles := ["LOVE CITY RESCUE?", "SHARE THE LOVE", "A COFFEE FOR THE DEV?"]
	var header_lbl := _label(titles[pick], 30, Tokens.INK)
	header_lbl.add_theme_color_override("font_color", Tokens.INK)
	header_lbl.position = Vector2(0, 14); header_lbl.size = Vector2(490, 52); header_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	header_pill.add_child(header_lbl)

	if no_fill_active:
		var notice := _label("NO ADS TODAY", 24, Color("62d989"))
		notice.add_theme_color_override("font_color", Color("62d989"))
		notice.position = Vector2(150, 60); notice.size = Vector2(330, 36); notice.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		card.add_child(notice)

	if pick == 0:
		for i in range(5):
			_add_tex_icon(card, IconStar, Vector2(135 + i * 74, 126), Vector2(62, 62))
	else:
		_add_tex_icon(card, IconCoin, Vector2(255, 110), Vector2(120, 120))

	var texts := [
		"Enjoying the traffic puzzles?\nYour 5-star review helps us grow!",
		"Invite a friend to play\nCity Rescue Puzzle together!",
		"Support more levels & updates.\nCoffee is a one-time $1.99 consumable."
	]
	var desc_lbl := _label(texts[pick], 23, OFF_WHITE)
	desc_lbl.position = Vector2(45, 260); desc_lbl.size = Vector2(540, 110); desc_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; desc_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	card.add_child(desc_lbl)

	var cta_texts := ["RATE GAME", "SHARE GAME", "COFFEE • $1.99"]
	var cta := _tex_button(cta_texts[pick], Vector2(95, 444), Vector2(440, 92), BtnPlayTex)
	cta.add_theme_font_size_override("font_size", 28)
	_wire_button_juice(cta)
	cta.pressed.connect(func():
		var action_to_emit := pick
		if support_overlay != null and is_instance_valid(support_overlay):
			_close_popup_animated(support_overlay, card, func():
				support_overlay = null
				if action_to_emit == 0: rate_app_requested.emit()
				elif action_to_emit == 1: share_game_requested.emit()
				else: coffee_purchase_requested.emit()
			)
		else:
			support_overlay = null
			if action_to_emit == 0: rate_app_requested.emit()
			elif action_to_emit == 1: share_game_requested.emit()
			else: coffee_purchase_requested.emit()
	)
	card.add_child(cta)
	_open_popup_animated(support_overlay, card)


func show_in_app_update_popup(is_downloaded: bool = false) -> void:
	if update_overlay != null and is_instance_valid(update_overlay):
		update_overlay.queue_free()
	update_overlay = _overlay()

	var card := _tex_panel(Vector2(45, 330), Vector2(630, 560), PanelHudTex)
	update_overlay.add_child(card)

	var header_pill := _tex_panel(Vector2(100, 290), Vector2(520, 88), BtnGoldTex)
	update_overlay.add_child(header_pill)
	var title_text := "UPDATE READY!" if is_downloaded else "NEW UPDATE!"
	var header_lbl := _label(title_text, 34, Tokens.INK)
	header_lbl.add_theme_color_override("font_color", Tokens.INK)
	header_lbl.position = Vector2(0, 18); header_lbl.size = Vector2(520, 52); header_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	header_pill.add_child(header_lbl)

	var close_btn := _tex_button("X", Vector2(616, 314), Vector2(64, 64), BtnMenuTex)
	close_btn.add_theme_font_size_override("font_size", 26)
	_wire_button_juice(close_btn)
	close_btn.pressed.connect(func():
		if update_overlay != null and is_instance_valid(update_overlay):
			_close_popup_animated(update_overlay, card, func(): update_overlay = null)
		else:
			update_overlay = null
	)
	update_overlay.add_child(close_btn)

	_add_tex_icon(card, IconLevel, Vector2(255, 110), Vector2(120, 120))

	var desc_text := "A new version of City Rescue Puzzle has finished downloading!\nRestart now to enjoy the latest levels & improvements." if is_downloaded else "A fresh version of City Rescue Puzzle is available on Google Play!\nUpdate now for brand new levels & features."
	var desc_lbl := _label(desc_text, 24, OFF_WHITE)
	desc_lbl.position = Vector2(40, 250); desc_lbl.size = Vector2(550, 110); desc_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; desc_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	card.add_child(desc_lbl)

	var btn_title := "RESTART APP" if is_downloaded else "UPDATE NOW"
	var action_btn := _tex_button(btn_title, Vector2(95, 390), Vector2(440, 88), BtnPlayTex)
	action_btn.add_theme_font_size_override("font_size", 28)
	_wire_button_juice(action_btn)
	action_btn.pressed.connect(func():
		var is_down := is_downloaded
		if update_overlay != null and is_instance_valid(update_overlay):
			_close_popup_animated(update_overlay, card, func():
				update_overlay = null
				in_app_update_action_requested.emit(is_down)
			)
		else:
			update_overlay = null
			in_app_update_action_requested.emit(is_down)
	)
	card.add_child(action_btn)
	_open_popup_animated(update_overlay, card)


func show_daily_challenge_dialog() -> void:
	if daily_mission_overlay != null and is_instance_valid(daily_mission_overlay):
		daily_mission_overlay.queue_free()
	daily_mission_overlay = _overlay()

	var card := _tex_panel(Vector2(45, 300), Vector2(630, 620), PanelHudTex)
	daily_mission_overlay.add_child(card)

	var header_pill := _tex_panel(Vector2(100, 260), Vector2(520, 88), BtnGoldTex)
	daily_mission_overlay.add_child(header_pill)
	var header_lbl := _label("DAILY MISSION", 34, Tokens.INK)
	header_lbl.add_theme_color_override("font_color", Tokens.INK)
	header_lbl.position = Vector2(0, 18); header_lbl.size = Vector2(520, 52); header_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	header_pill.add_child(header_lbl)

	var close_btn := _tex_button("X", Vector2(616, 280), Vector2(64, 64), BtnMenuTex)
	close_btn.add_theme_font_size_override("font_size", 26)
	_wire_button_juice(close_btn)
	close_btn.pressed.connect(func():
		if daily_mission_overlay != null and is_instance_valid(daily_mission_overlay):
			_close_popup_animated(daily_mission_overlay, card, func(): daily_mission_overlay = null)
		else:
			daily_mission_overlay = null
	)
	daily_mission_overlay.add_child(close_btn)

	_add_tex_icon(card, IconTime, Vector2(255, 110), Vector2(120, 120))

	var desc_lbl := _label("Clear today's high-speed emergency jam!\nReward: +150 BONUS COINS\nStreak: %d Days Active" % daily_streak, 26, OFF_WHITE)
	desc_lbl.position = Vector2(40, 250); desc_lbl.size = Vector2(550, 120); desc_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; desc_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	card.add_child(desc_lbl)

	var start_btn := _tex_button("START MISSION", Vector2(95, 420), Vector2(440, 92), BtnPlayTex)
	start_btn.add_theme_font_size_override("font_size", 30)
	_wire_button_juice(start_btn)
	start_btn.pressed.connect(func():
		if daily_mission_overlay != null and is_instance_valid(daily_mission_overlay):
			_close_popup_animated(daily_mission_overlay, card, func():
				daily_mission_overlay = null
				daily_challenge_requested.emit()
			)
		else:
			daily_mission_overlay = null
			daily_challenge_requested.emit()
	)
	card.add_child(start_btn)
	_open_popup_animated(daily_mission_overlay, card)

func show_shop() -> void:
	_clear()
	current_screen = "shop"
	_add_backdrop(Color("0f1d56"))

	# Top bar: Back on left, ONLY Coin count pill on right
	var back_btn := _tex_button("BACK", Vector2(24, 24), Vector2(126, 62), BtnMenuTex)
	back_btn.add_theme_font_size_override("font_size", 20)
	back_btn.pressed.connect(show_main_menu); root.add_child(back_btn)

	var coin_pill := _tex_panel(Vector2(476, 26), Vector2(220, 60), PanelHudTex)
	root.add_child(coin_pill)
	_add_tex_icon(coin_pill, IconCoin, Vector2(14, 13), Vector2(34, 34))
	var balance := _label("%d" % coins, 24, OFF_WHITE)
	balance.position = Vector2(54, 12); balance.size = Vector2(148, 36); balance.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; balance.vertical_alignment = VERTICAL_ALIGNMENT_CENTER; coin_pill.add_child(balance)

	# Gold SHOP ribbon + awning
	var shop_ribbon := _tex_panel(Vector2(180, 110), Vector2(360, 74), BtnGoldTex)
	root.add_child(shop_ribbon)
	var shop_lbl := _label("SHOP", 34, Tokens.INK); shop_lbl.add_theme_color_override("font_color", Tokens.INK)
	shop_lbl.position = Vector2(0, 14); shop_lbl.size = Vector2(360, 46); shop_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; shop_ribbon.add_child(shop_lbl)

	for stripe_i in range(9):
		var stripe := ColorRect.new()
		stripe.color = Color("5b3ff5") if stripe_i % 2 == 0 else Color("818cf8")
		stripe.position = Vector2(stripe_i * 80, 206); stripe.size = Vector2(80, 38)
		root.add_child(stripe)

	var scroll := ScrollContainer.new()
	scroll.position = Vector2(32, 260); scroll.size = Vector2(656, 980)
	root.add_child(scroll)
	var vbox := VBoxContainer.new()
	vbox.custom_minimum_size = Vector2(636, 0)
	vbox.add_theme_constant_override("separation", 20)
	scroll.add_child(vbox)

	# Only 3 Coin Packs shown in Shop (1000 / $0.99, 2000 / $1.29, 3000 / $1.99)
	var packs := [
		["coins_1000", "1,000 COINS", "$0.99"],
		["coins_2000", "2,000 COINS", "$1.29"],
		["coins_3000", "3,000 COINS", "$1.99"]
	]
	for p in packs:
		var p_card := _tex_panel(Vector2.ZERO, Vector2(636, 152), PanelHudTex)
		p_card.custom_minimum_size = Vector2(636, 152)
		vbox.add_child(p_card)
		_add_tex_icon(p_card, IconCoin, Vector2(28, 38), Vector2(76, 76))
		var p_title := _label(p[1], 28, Tokens.GOLD); p_title.add_theme_color_override("font_color", Tokens.GOLD)
		p_title.position = Vector2(124, 52); p_title.size = Vector2(260, 48); p_card.add_child(p_title)
		var p_btn := _tex_button(p[2], Vector2(400, 38), Vector2(204, 76), BtnPlayTex)
		p_btn.add_theme_font_size_override("font_size", 26)
		_wire_button_juice(p_btn)
		p_btn.pressed.connect(shop_pack_requested.emit.bind(p[0])); p_card.add_child(p_btn)


func show_upgrades_dialog() -> void:
	if upgrades_overlay != null and is_instance_valid(upgrades_overlay):
		upgrades_overlay.queue_free()
	upgrades_overlay = _overlay()

	var card_size := Vector2(650, 920)
	var card := _tex_panel(Vector2(35, 160), card_size, PanelHudTex)
	upgrades_overlay.add_child(card)

	# Red Square [✖] Close Button overlapping top-right corner (Ant Colony Wars Style)
	var close_btn := Button.new()
	close_btn.text = "✖"
	close_btn.size = Vector2(46, 46)
	close_btn.position = Vector2(card_size.x - 24, -18)
	close_btn.add_theme_font_override("font", GameFont)
	close_btn.add_theme_font_size_override("font_size", 24)
	close_btn.add_theme_color_override("font_color", Color("ffffff"))
	var cs := StyleBoxFlat.new()
	cs.bg_color = Color("e83b3b")
	cs.border_color = Color("1a0808")
	cs.set_border_width_all(3)
	cs.border_width_bottom = 5
	cs.set_corner_radius_all(10)
	var ch := cs.duplicate()
	ch.bg_color = Color("ff5252")
	close_btn.add_theme_stylebox_override("normal", cs)
	close_btn.add_theme_stylebox_override("hover", ch)
	close_btn.add_theme_stylebox_override("pressed", ch)
	close_btn.pressed.connect(close_upgrades_dialog)
	card.add_child(close_btn)
	_wire_button_juice(close_btn)

	# Gold Header Pill with VBoxContainer so text NEVER overlaps!
	var header_pill := PanelContainer.new()
	header_pill.position = Vector2(80, -32)
	header_pill.size = Vector2(490, 76)
	header_pill.custom_minimum_size = Vector2(490, 76)
	var h_style := StyleBoxTexture.new()
	h_style.texture = BtnGoldTex
	h_style.texture_margin_left = 24
	h_style.texture_margin_right = 24
	h_style.texture_margin_top = 10
	h_style.texture_margin_bottom = 10
	header_pill.add_theme_stylebox_override("panel", h_style)
	card.add_child(header_pill)

	var h_vbox := VBoxContainer.new()
	h_vbox.alignment = BoxContainer.ALIGNMENT_CENTER
	h_vbox.add_theme_constant_override("separation", 2)
	header_pill.add_child(h_vbox)

	var header_lbl := Label.new()
	header_lbl.text = "RESCUE POWER-UPS"
	header_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	header_lbl.add_theme_font_override("font", GameFont)
	header_lbl.add_theme_font_size_override("font_size", 26)
	header_lbl.add_theme_color_override("font_color", Tokens.INK)
	h_vbox.add_child(header_lbl)

	var sub_lbl := Label.new()
	sub_lbl.text = "Spend Coins to Refill Charges"
	sub_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sub_lbl.add_theme_font_override("font", GameFont)
	sub_lbl.add_theme_font_size_override("font_size", 14)
	sub_lbl.add_theme_color_override("font_color", Color("4a3b10"))
	h_vbox.add_child(sub_lbl)

	# Coin balance pill at top of card
	var coin_bar := _tex_panel(Vector2(215, 60), Vector2(220, 50), PanelHudTex)
	card.add_child(coin_bar)
	_add_tex_icon(coin_bar, IconCoin, Vector2(12, 9), Vector2(32, 32))
	var coin_txt := _label("%d COINS" % coins, 20, Tokens.GOLD)
	coin_txt.add_theme_color_override("font_color", Tokens.GOLD)
	coin_txt.position = Vector2(50, 9); coin_txt.size = Vector2(160, 32); coin_txt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	coin_bar.add_child(coin_txt)

	var scroll := ScrollContainer.new()
	scroll.position = Vector2(20, 122)
	scroll.size = Vector2(610, 770)
	card.add_child(scroll)

	upgrades_body_root = VBoxContainer.new()
	upgrades_body_root.custom_minimum_size = Vector2(590, 0)
	upgrades_body_root.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	upgrades_body_root.add_theme_constant_override("separation", 14)
	scroll.add_child(upgrades_body_root)

	_render_upgrades_list()
	_open_popup_animated(upgrades_overlay, card)


func close_upgrades_dialog() -> void:
	if upgrades_overlay != null and is_instance_valid(upgrades_overlay):
		var card := upgrades_overlay.get_child(1) as Control if upgrades_overlay.get_child_count() > 1 else null
		_close_popup_animated(upgrades_overlay, card, func():
			upgrades_overlay = null
			if current_screen == "menu":
				show_main_menu()
		)
	else:
		upgrades_overlay = null


func refresh_upgrades_dialog() -> void:
	if upgrades_overlay != null and is_instance_valid(upgrades_overlay) and upgrades_body_root != null and is_instance_valid(upgrades_body_root):
		_render_upgrades_list()


func _render_upgrades_list() -> void:
	if upgrades_body_root == null or not is_instance_valid(upgrades_body_root):
		return
	for c in upgrades_body_root.get_children():
		c.queue_free()

	var powerup_items := [
		{
			"id": "siren",
			"title": "EMERGENCY SIREN",
			"desc": "Clears civilian cars on emergency rescue route.",
			"icon": PowerSirenTex,
			"cost": 50,
			"amount": 2,
			"count": int(powerups.get("siren", 0))
		},
		{
			"id": "remove_car",
			"title": "TOW CRANE",
			"desc": "Tap any civilian car to tow it from the jam.",
			"icon": PowerCraneTex,
			"cost": 60,
			"amount": 2,
			"count": int(powerups.get("remove_car", 0))
		},
		{
			"id": "freeze",
			"title": "TIME FREEZE",
			"desc": "Adds +20 seconds and pauses timer countdown.",
			"icon": PowerFreezeTex,
			"cost": 50,
			"amount": 2,
			"count": int(powerups.get("freeze", 0))
		},
		{
			"id": "hint",
			"title": "HINT BEACON",
			"desc": "Bouncing beacon highlights next best move.",
			"icon": PowerHintTex,
			"cost": 40,
			"amount": 3,
			"count": int(powerups.get("hint", 0))
		}
	]

	for item in powerup_items:
		var card := PanelContainer.new()
		card.custom_minimum_size = Vector2(590, 126)
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var c_style := StyleBoxFlat.new()
		c_style.bg_color = Color(0.08, 0.16, 0.28, 0.95)
		c_style.border_color = Color("1e3a5f")
		c_style.set_border_width_all(3)
		c_style.border_width_bottom = 6
		c_style.set_corner_radius_all(16)
		c_style.content_margin_left = 14
		c_style.content_margin_right = 14
		c_style.content_margin_top = 10
		c_style.content_margin_bottom = 10
		card.add_theme_stylebox_override("panel", c_style)
		upgrades_body_root.add_child(card)

		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 14)
		row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.alignment = BoxContainer.ALIGNMENT_CENTER
		card.add_child(row)

		# 1. Left: Icon slot box
		row.add_child(_icon_slot_box(item["icon"], Vector2(68, 68)))

		# 2. Middle: Info VBoxContainer (EXPAND_FILL - NEVER overlaps button)
		var info := VBoxContainer.new()
		info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		info.alignment = BoxContainer.ALIGNMENT_CENTER
		info.add_theme_constant_override("separation", 4)
		row.add_child(info)

		var t := Label.new()
		t.text = "%s (x%d)" % [item["title"], item["count"]]
		t.add_theme_font_override("font", GameFont)
		t.add_theme_font_size_override("font_size", 18)
		t.add_theme_color_override("font_color", Tokens.GOLD)
		t.add_theme_color_override("font_outline_color", Color("0a1824"))
		t.add_theme_constant_override("outline_size", 5)
		info.add_child(t)

		var d := Label.new()
		d.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		d.text = item["desc"]
		d.add_theme_font_override("font", GameFont)
		d.add_theme_font_size_override("font_size", 14)
		d.add_theme_color_override("font_color", OFF_WHITE)
		d.add_theme_color_override("font_outline_color", Color("081520"))
		d.add_theme_constant_override("outline_size", 3)
		info.add_child(d)

		# 3. Right: Lime green buy button
		var buy_btn := _lime_buy_button("%d COINS\n(+%d)" % [item["cost"], item["amount"]], Vector2(148, 72))
		var item_id: String = item["id"]
		var item_cost: int = item["cost"]
		var item_amt: int = item["amount"]
		buy_btn.pressed.connect(func():
			powerup_refill_requested.emit(item_id, item_cost, item_amt)
		)
		row.add_child(buy_btn)

	# Best Value Bundle Card at the bottom
	var bundle_card := PanelContainer.new()
	bundle_card.custom_minimum_size = Vector2(590, 132)
	bundle_card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var b_style := StyleBoxFlat.new()
	b_style.bg_color = Color(0.14, 0.12, 0.05, 0.95)
	b_style.border_color = Tokens.GOLD.darkened(0.2)
	b_style.set_border_width_all(3)
	b_style.border_width_bottom = 6
	b_style.set_corner_radius_all(16)
	b_style.content_margin_left = 14
	b_style.content_margin_right = 14
	b_style.content_margin_top = 10
	b_style.content_margin_bottom = 10
	bundle_card.add_theme_stylebox_override("panel", b_style)
	upgrades_body_root.add_child(bundle_card)

	var b_row := HBoxContainer.new()
	b_row.add_theme_constant_override("separation", 14)
	b_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b_row.alignment = BoxContainer.ALIGNMENT_CENTER
	bundle_card.add_child(b_row)

	b_row.add_child(_icon_slot_box(IconStar, Vector2(68, 68)))

	var b_info := VBoxContainer.new()
	b_info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b_info.alignment = BoxContainer.ALIGNMENT_CENTER
	b_info.add_theme_constant_override("separation", 4)
	b_row.add_child(b_info)

	var b_title := Label.new()
	b_title.text = "RESCUE PACK (BEST VALUE)"
	b_title.add_theme_font_override("font", GameFont)
	b_title.add_theme_font_size_override("font_size", 18)
	b_title.add_theme_color_override("font_color", Tokens.GOLD)
	b_title.add_theme_color_override("font_outline_color", Color("0a1824"))
	b_title.add_theme_constant_override("outline_size", 5)
	b_info.add_child(b_title)

	var b_sub := Label.new()
	b_sub.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	b_sub.text = "+2 Siren, +2 Crane, +2 Freeze, +3 Hints"
	b_sub.add_theme_font_override("font", GameFont)
	b_sub.add_theme_font_size_override("font_size", 14)
	b_sub.add_theme_color_override("font_color", OFF_WHITE)
	b_sub.add_theme_color_override("font_outline_color", Color("081520"))
	b_sub.add_theme_constant_override("outline_size", 3)
	b_info.add_child(b_sub)

	var b_btn := _lime_buy_button("150 COINS\n(ALL 4)", Vector2(148, 72))
	b_btn.pressed.connect(func():
		powerup_pack_purchased.emit()
	)
	b_row.add_child(b_btn)


func _animate_pulse(node: Control, max_scale := 1.06, duration := 0.8) -> void:
	var t := node.create_tween().set_loops()
	t.tween_property(node, "scale", Vector2(max_scale, max_scale), duration).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	t.tween_property(node, "scale", Vector2.ONE, duration).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)


func _animate_pop_in(node: Control, delay := 0.0) -> void:
	node.pivot_offset = node.size * 0.5
	node.scale = Vector2(0.4, 0.4)
	node.modulate.a = 0.0
	var t := node.create_tween()
	t.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	if delay > 0.0:
		t.tween_interval(delay)
	t.tween_property(node, "modulate:a", 1.0, 0.12)
	t.parallel().tween_property(node, "scale", Vector2(1.06, 0.95), 0.16).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	t.tween_property(node, "scale", Vector2(0.98, 1.02), 0.09)
	t.tween_property(node, "scale", Vector2.ONE, 0.08)

func _pill_box(pos: Vector2, size: Vector2, bg: Color, border: Color, radius := 24) -> Panel:
	var panel := Panel.new()
	panel.position = pos
	panel.size = size
	var style := StyleBoxFlat.new()
	style.bg_color = bg
	style.border_color = border
	style.set_border_width_all(4)
	style.set_corner_radius_all(radius)
	style.shadow_color = Color("040c1688")
	style.shadow_size = 8
	style.shadow_offset = Vector2(0, 5)
	panel.add_theme_stylebox_override("panel", style)
	return panel

func _flat_round_button(text: String, pos: Vector2, size: Vector2, bg: Color, border: Color, radius := 18) -> Button:
	var btn := Button.new()
	btn.text = text
	btn.position = pos
	btn.size = size
	btn.add_theme_font_override("font", GameFont)
	btn.add_theme_font_size_override("font_size", 22)
	btn.add_theme_color_override("font_color", Color.WHITE)
	var normal := StyleBoxFlat.new()
	normal.bg_color = bg
	normal.border_color = border
	normal.border_width_bottom = 6
	normal.border_width_left = 3
	normal.border_width_right = 3
	normal.border_width_top = 3
	normal.set_corner_radius_all(radius)
	var pressed := normal.duplicate()
	pressed.bg_color = bg.darkened(0.15)
	pressed.border_width_bottom = 2
	var hover := normal.duplicate()
	hover.bg_color = bg.lightened(0.08)
	btn.add_theme_stylebox_override("normal", normal)
	btn.add_theme_stylebox_override("hover", hover)
	btn.add_theme_stylebox_override("pressed", pressed)
	return btn

func _dock_card(title_txt: String, icon_tex: Texture2D, bg_col: Color, on_press: Callable, show_badge: bool = false) -> Control:
	var root_card := Control.new()
	root_card.custom_minimum_size = Vector2(154, 112)
	root_card.size = Vector2(154, 112)

	var btn := Button.new()
	btn.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var st := StyleBoxFlat.new()
	st.bg_color = bg_col
	st.border_color = Color("12202b")
	st.set_border_width_all(3)
	st.border_width_bottom = 6
	st.set_corner_radius_all(16)
	var hv := st.duplicate()
	hv.bg_color = bg_col.lightened(0.12)
	btn.add_theme_stylebox_override("normal", st)
	btn.add_theme_stylebox_override("hover", hv)
	btn.add_theme_stylebox_override("pressed", hv)
	btn.pressed.connect(on_press)
	root_card.add_child(btn)

	var ic := TextureRect.new()
	ic.texture = icon_tex
	ic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	ic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	ic.position = Vector2(49, 10)
	ic.size = Vector2(56, 52)
	ic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root_card.add_child(ic)

	var footer := PanelContainer.new()
	footer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	footer.position = Vector2(4, 72)
	footer.size = Vector2(146, 34)
	var fs := StyleBoxFlat.new()
	fs.bg_color = Color("f2f6fa")
	fs.corner_radius_bottom_left = 12
	fs.corner_radius_bottom_right = 12
	footer.add_theme_stylebox_override("panel", fs)
	root_card.add_child(footer)

	var lbl := Label.new()
	lbl.text = title_txt
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	lbl.add_theme_font_override("font", GameFont)
	lbl.add_theme_font_size_override("font_size", 15)
	lbl.add_theme_color_override("font_color", Color("142430"))
	footer.add_child(lbl)

	if show_badge:
		var badge := PanelContainer.new()
		badge.name = "Badge"
		badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
		badge.position = Vector2(128, -6)
		badge.size = Vector2(26, 26)
		var bs := StyleBoxFlat.new()
		bs.bg_color = Color("e83b3b")
		bs.border_color = Color("ffffff")
		bs.set_border_width_all(2)
		bs.set_corner_radius_all(8)
		badge.add_theme_stylebox_override("panel", bs)
		var bl := Label.new()
		bl.text = "!"
		bl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		bl.add_theme_font_override("font", GameFont)
		bl.add_theme_font_size_override("font_size", 16)
		bl.add_theme_color_override("font_color", Color("ffffff"))
		badge.add_child(bl)
		root_card.add_child(badge)
		_pulsing_badges.append(badge)

	_wire_button_juice(btn)
	return root_card

func _icon_slot_box(icon_tex: Texture2D, box_size: Vector2) -> PanelContainer:
	var p := PanelContainer.new()
	p.custom_minimum_size = box_size
	p.size = box_size
	var st := StyleBoxFlat.new()
	st.bg_color = Color("1e293b")
	st.border_color = Color("0c1c26")
	st.set_border_width_all(3)
	st.border_width_bottom = 5
	st.set_corner_radius_all(12)
	st.content_margin_left = 6
	st.content_margin_right = 6
	st.content_margin_top = 6
	st.content_margin_bottom = 6
	p.add_theme_stylebox_override("panel", st)
	var ic := TextureRect.new()
	ic.texture = icon_tex
	ic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	ic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	p.add_child(ic)
	return p

func _lime_buy_button(text: String, btn_size: Vector2) -> Button:
	var btn := Button.new()
	btn.text = text
	btn.custom_minimum_size = btn_size
	btn.size = btn_size
	btn.add_theme_font_override("font", GameFont)
	btn.add_theme_font_size_override("font_size", 17)
	btn.add_theme_color_override("font_color", Color("ffffff"))
	btn.add_theme_color_override("font_outline_color", Color("153309"))
	btn.add_theme_constant_override("outline_size", 6)
	var st := StyleBoxFlat.new()
	st.bg_color = Color("7ed321")
	st.border_color = Color("153309")
	st.set_border_width_all(3)
	st.border_width_bottom = 6
	st.set_corner_radius_all(14)
	var hv := st.duplicate()
	hv.bg_color = Color("94e835")
	btn.add_theme_stylebox_override("normal", st)
	btn.add_theme_stylebox_override("hover", hv)
	btn.add_theme_stylebox_override("pressed", hv)
	btn.add_theme_stylebox_override("disabled", st)
	_wire_button_juice(btn)
	return btn
