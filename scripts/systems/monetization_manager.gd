class_name MonetizationManager
extends Node

signal purchase_state_changed(owned: bool, message: String)
signal rewarded_ready_changed(ready: bool)
signal reward_earned(coins: int)
signal rewarded_ad_closed(earned: bool)
signal coin_purchase_verified(coins: int)
signal coin_purchase_state_changed(message: String)
signal no_fill_changed(no_fill: bool)
signal pack_purchase_verified(coins: int, hints: int, helis: int)
signal coffee_purchased(message: String)
signal in_app_update_available(available: bool)
signal in_app_update_downloaded()

const SECRETS_PATH := "res://admob_secrets.json"
const GOOGLE_TEST_PREFIX := "ca-app-pub-3940256099942544"
const PRODUCT_ID := "remove_ads"
const COFFEE_PRODUCT_ID := "cofee"
const COIN_PRODUCT_ID := "coins_500"
const COIN_PRODUCT_AMOUNT := 500
const ANDROID_PLUGIN := "TrafficMashMonetization"
const INTERSTITIAL_INTERVAL := 3
const INTERSTITIAL_COOLDOWN_SEC := 120.0
const MIN_SESSION_SECONDS_BEFORE_INTERSTITIAL := 60.0
const INTERSTITIAL_COOLDOWN_AFTER_REWARDED_SEC := 90.0
const REWARD_COINS := 50
const STREAK_SUPPORT_PATH := "user://traffic_streak_support.cfg"
const PLAY_STORE_URL := "https://play.google.com/store/apps/details?id=org.trafficmash.puzzle"

const SHOP_PACKS := {
	"coins_1000": {"coins": 1000, "hints": 0, "helis": 0},
	"coins_2000": {"coins": 2000, "hints": 0, "helis": 0},
	"coins_3000": {"coins": 3000, "hints": 0, "helis": 0}
}

var ads_removed := false
var ads_allowed := false
var no_fill_this_launch := false
var completed_since_ad := 0
var banner_unit_id := ""
var interstitial_unit_id := ""
var rewarded_unit_id := ""

var plugin: Object
var admob: Object
var banner_plugin: Object
var ad_size_plugin: Object
var interstitial_plugin: Object
var rewarded_plugin: Object
var bottom_banner_uid := -1
var top_banner_uid := -1
var bottom_banner_loaded := false
var top_banner_loaded := false
var interstitial_uid := -1
var rewarded_uid := -1
var bottom_banner_desired := false
var top_banner_desired := false
var gameplay_banner_active := false
var gameplay_banner_timer: Timer
var interstitial_ready := false
var rewarded_ready := false
var reward_pending := false
var reward_granted_this_ad := false
var pending_pack_id := ""
var last_interstitial_time := -100.0
var last_rewarded_time := -100.0
var session_start_time := 0.0
var interstitials_this_hour := 0
var hour_start_time := 0.0
var app_rated := false
var coffee_bought := false
var open_streak_days := 0
var last_open_date := ""
var ad_free_until_unix := 0
var pending_streak_ad_free_notice := false

func _ready() -> void:
	session_start_time = Time.get_unix_time_from_system()
	_load_streak_and_support()
	_load_admob_secrets()
	if Engine.has_singleton("TrafficMashAppPlugin"):
		plugin = Engine.get_singleton("TrafficMashAppPlugin")
	elif Engine.has_singleton(ANDROID_PLUGIN):
		plugin = Engine.get_singleton(ANDROID_PLUGIN)
	if plugin != null:
		if plugin.has_signal("purchase_verified"):
			plugin.connect("purchase_verified", _on_purchase_verified)
		if plugin.has_signal("purchase_success"):
			plugin.connect("purchase_success", _on_purchase_success)
		if plugin.has_signal("purchase_failed"):
			plugin.connect("purchase_failed", _on_purchase_failed)
		if plugin.has_signal("coin_purchase_verified"):
			plugin.connect("coin_purchase_verified", _on_coin_purchase_verified)
		if plugin.has_signal("in_app_update_available"):
			plugin.connect("in_app_update_available", func(avail: bool): in_app_update_available.emit(avail))
		if plugin.has_signal("in_app_update_downloaded"):
			plugin.connect("in_app_update_downloaded", func(): in_app_update_downloaded.emit())
	call_deferred("_startup_services")

func _startup_services() -> void:
	if not is_inside_tree():
		return
	if plugin != null and plugin.has_method("restore_purchases"):
		plugin.call("restore_purchases")
	if ads_allowed:
		_setup_admob()

func _load_streak_and_support() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(STREAK_SUPPORT_PATH) == OK:
		app_rated = bool(cfg.get_value("support", "app_rated", false))
		coffee_bought = bool(cfg.get_value("support", "coffee_purchased", false))
		open_streak_days = int(cfg.get_value("streak", "open_streak_days", 0))
		last_open_date = str(cfg.get_value("streak", "last_open_date", ""))
		ad_free_until_unix = int(cfg.get_value("streak", "ad_free_until_unix", 0))
		pending_streak_ad_free_notice = bool(cfg.get_value("streak", "pending_streak_ad_free_notice", false))
	record_app_open_streak()

func _save_streak_and_support() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("support", "app_rated", app_rated)
	cfg.set_value("support", "coffee_purchased", coffee_bought)
	cfg.set_value("streak", "open_streak_days", open_streak_days)
	cfg.set_value("streak", "last_open_date", last_open_date)
	cfg.set_value("streak", "ad_free_until_unix", ad_free_until_unix)
	cfg.set_value("streak", "pending_streak_ad_free_notice", pending_streak_ad_free_notice)
	cfg.save(STREAK_SUPPORT_PATH)

func is_ad_free() -> bool:
	return ads_removed or ad_free_until_unix > int(Time.get_unix_time_from_system())

func mark_app_rated() -> void:
	if app_rated:
		return
	app_rated = true
	_save_streak_and_support()

func mark_coffee_purchased() -> void:
	if coffee_bought:
		return
	coffee_bought = true
	_save_streak_and_support()

func record_app_open_streak() -> bool:
	var today := Time.get_date_string_from_system()
	if last_open_date == today:
		return false
	var streak := 1
	if not last_open_date.is_empty():
		var t_unix := Time.get_unix_time_from_datetime_string(today + "T00:00:00")
		var l_unix := Time.get_unix_time_from_datetime_string(last_open_date + "T00:00:00")
		if absf((t_unix - l_unix) / 86400.0 - 1.0) < 0.1:
			streak = open_streak_days + 1
	last_open_date = today
	open_streak_days = streak
	if open_streak_days >= 4:
		var now_unix := int(Time.get_unix_time_from_system())
		ad_free_until_unix = maxi(ad_free_until_unix, now_unix) + 86400
		open_streak_days = 0
		pending_streak_ad_free_notice = true
	_save_streak_and_support()
	return true

func _load_admob_secrets() -> void:
	if not FileAccess.file_exists(SECRETS_PATH):
		return
	var file := FileAccess.open(SECRETS_PATH, FileAccess.READ)
	if file == null:
		return
	var parsed = JSON.parse_string(file.get_as_text())
	if parsed is Dictionary:
		banner_unit_id = str(parsed.get("ADMOB_BANNER_ID", "")).strip_edges()
		interstitial_unit_id = str(parsed.get("ADMOB_INTERSTITIAL_ID", "")).strip_edges()
		rewarded_unit_id = str(parsed.get("ADMOB_REWARDED_ID", "")).strip_edges()

func enable_ads() -> void:
	if ads_allowed:
		return
	ads_allowed = true
	_setup_admob()

func _mark_no_fill(reason: String) -> void:
	if not no_fill_this_launch:
		no_fill_this_launch = true
		push_warning("AdMob no-fill active: %s" % reason)
		hide_banner()
		if banner_plugin != null:
			if bottom_banner_uid >= 0:
				banner_plugin.call("destroy", bottom_banner_uid)
				bottom_banner_uid = -1
			if top_banner_uid >= 0:
				banner_plugin.call("destroy", top_banner_uid)
				top_banner_uid = -1
		bottom_banner_loaded = false
		top_banner_loaded = false
		no_fill_changed.emit(true)
	rewarded_ready = false
	rewarded_ready_changed.emit(false)

func _is_test_ad_id(ad_id: String) -> bool:
	return ad_id.begins_with(GOOGLE_TEST_PREFIX)

func _setup_admob() -> void:
	if OS.get_name() != "Android":
		return
	if OS.is_debug_build():
		banner_unit_id = "ca-app-pub-3940256099942544/6300978111"
		interstitial_unit_id = "ca-app-pub-3940256099942544/1033173712"
		rewarded_unit_id = "ca-app-pub-3940256099942544/5224354917"
	else:
		if banner_unit_id.is_empty() or interstitial_unit_id.is_empty() or rewarded_unit_id.is_empty():
			_mark_no_fill("missing production AdMob IDs in admob_secrets.json")
			return
		if _is_test_ad_id(banner_unit_id) or _is_test_ad_id(interstitial_unit_id) or _is_test_ad_id(rewarded_unit_id):
			_mark_no_fill("test AdMob IDs detected — blocking ads")
			return
	if not Engine.has_singleton("PoingGodotAdMob"):
		_mark_no_fill("PoingGodotAdMob singleton unavailable")
		return
	admob = Engine.get_singleton("PoingGodotAdMob")
	banner_plugin = Engine.get_singleton("PoingGodotAdMobAdView") if Engine.has_singleton("PoingGodotAdMobAdView") else null
	ad_size_plugin = Engine.get_singleton("PoingGodotAdMobAdSize") if Engine.has_singleton("PoingGodotAdMobAdSize") else null
	interstitial_plugin = Engine.get_singleton("PoingGodotAdMobInterstitialAd") if Engine.has_singleton("PoingGodotAdMobInterstitialAd") else null
	rewarded_plugin = Engine.get_singleton("PoingGodotAdMobRewardedAd") if Engine.has_singleton("PoingGodotAdMobRewardedAd") else null
	admob.call("initialize")
	if banner_plugin != null:
		banner_plugin.connect("on_ad_loaded", _on_banner_loaded)
		banner_plugin.connect("on_ad_failed_to_load", _on_banner_failed)
		if not no_fill_this_launch and not is_ad_free():
			bottom_banner_uid = _load_banner_at(1)
	if interstitial_plugin != null:
		interstitial_plugin.connect("on_interstitial_ad_loaded", _on_interstitial_loaded)
		interstitial_plugin.connect("on_interstitial_ad_failed_to_load", _on_interstitial_failed)
		interstitial_plugin.connect("on_interstitial_ad_dismissed_full_screen_content", _on_interstitial_closed)
		interstitial_plugin.connect("on_interstitial_ad_failed_to_show_full_screen_content", _on_interstitial_show_failed)
		if not no_fill_this_launch and not is_ad_free():
			_load_interstitial()
	if rewarded_plugin != null:
		rewarded_plugin.connect("on_rewarded_ad_loaded", _on_rewarded_loaded)
		rewarded_plugin.connect("on_rewarded_ad_failed_to_load", _on_rewarded_failed)
		rewarded_plugin.connect("on_rewarded_ad_user_earned_reward", _on_user_earned_reward)
		rewarded_plugin.connect("on_rewarded_ad_dismissed_full_screen_content", _on_rewarded_closed)
		rewarded_plugin.connect("on_rewarded_ad_failed_to_show_full_screen_content", _on_rewarded_show_failed)
		_load_rewarded()

func _ad_request() -> Dictionary:
	return {"mediation_extras": {}, "extras": {}, "google_request_agent": "TrafficMash-Godot"}

func _load_banner_at(ad_position: int) -> int:
	if banner_unit_id.is_empty():
		return -1
	var size := {"width": 320, "height": 50}
	if ad_size_plugin != null:
		size = ad_size_plugin.call("getCurrentOrientationAnchoredAdaptiveBannerAdSize", -1)
	var uid := int(banner_plugin.call("create", {"ad_unit_id": banner_unit_id, "ad_position": ad_position, "ad_size": size}))
	if uid >= 0:
		banner_plugin.call("hide", uid)
	banner_plugin.call("load_ad", uid, _ad_request(), PackedStringArray())
	return uid

func show_menu_banners() -> void:
	gameplay_banner_active = false
	if gameplay_banner_timer != null:
		gameplay_banner_timer.stop()
	if no_fill_this_launch or is_ad_free():
		hide_banner()
		return
	# Strictly ONE single Bottom Banner on non-gameplay screens
	top_banner_desired = false
	bottom_banner_desired = true
	_sync_banners()

# Active gameplay: Ads during gameplay are strictly disabled per AdMob Policy Standard
func show_gameplay_banner() -> void:
	hide_banner()

func show_banner() -> void:
	show_menu_banners()

func hide_banner() -> void:
	gameplay_banner_active = false
	if gameplay_banner_timer != null:
		gameplay_banner_timer.stop()
	top_banner_desired = false
	bottom_banner_desired = false
	_sync_banners()

func _ensure_gameplay_banner_timer() -> void:
	if gameplay_banner_timer != null:
		return
	gameplay_banner_timer = Timer.new()
	gameplay_banner_timer.wait_time = 5.0
	gameplay_banner_timer.one_shot = false
	gameplay_banner_timer.timeout.connect(_on_gameplay_banner_timer_timeout)
	add_child(gameplay_banner_timer)

func _on_gameplay_banner_timer_timeout() -> void:
	if not gameplay_banner_active or no_fill_this_launch:
		if gameplay_banner_timer != null:
			gameplay_banner_timer.stop()
		return
	top_banner_desired = not top_banner_desired
	bottom_banner_desired = false
	_sync_banners()

var _banner_retry_attempt: int = 0
var _interstitial_retry_attempt: int = 0
var _rewarded_retry_attempt: int = 0

func _sync_banners() -> void:
	if banner_plugin == null:
		return
	if bottom_banner_uid >= 0:
		if bottom_banner_desired and bottom_banner_loaded and not no_fill_this_launch and not is_ad_free():
			banner_plugin.call("show", bottom_banner_uid)
		else:
			banner_plugin.call("hide", bottom_banner_uid)
	if top_banner_uid >= 0:
		banner_plugin.call("hide", top_banner_uid)

func _on_banner_loaded(uid: int) -> void:
	if uid == bottom_banner_uid:
		_banner_retry_attempt = 0
		bottom_banner_loaded = true
		_sync_banners()

func _on_banner_failed(uid: int, _error: Dictionary) -> void:
	if uid == bottom_banner_uid:
		bottom_banner_loaded = false
		if banner_plugin != null and bottom_banner_uid >= 0:
			banner_plugin.call("destroy", bottom_banner_uid)
			bottom_banner_uid = -1
		if _banner_retry_attempt < 6 and not is_ad_free():
			var delay := minf(64.0, 2.0 * pow(2.0, float(_banner_retry_attempt))) + randf_range(0.0, 0.75)
			_banner_retry_attempt += 1
			get_tree().create_timer(delay).timeout.connect(func():
				if banner_plugin != null and bottom_banner_uid < 0 and not is_ad_free():
					bottom_banner_uid = _load_banner_at(1)
			)

func _load_interstitial() -> void:
	if interstitial_plugin == null or no_fill_this_launch or is_ad_free() or interstitial_unit_id.is_empty():
		return
	interstitial_ready = false
	interstitial_uid = int(interstitial_plugin.call("create"))
	interstitial_plugin.call("load", interstitial_unit_id, _ad_request(), PackedStringArray(), interstitial_uid)

func _on_interstitial_loaded(uid: int) -> void:
	if uid == interstitial_uid:
		_interstitial_retry_attempt = 0
		interstitial_ready = true

func _on_interstitial_failed(uid: int, _error: Dictionary) -> void:
	if uid == interstitial_uid:
		interstitial_ready = false
		if _interstitial_retry_attempt < 6 and not is_ad_free():
			var delay := minf(64.0, 2.0 * pow(2.0, float(_interstitial_retry_attempt))) + randf_range(0.0, 0.75)
			_interstitial_retry_attempt += 1
			get_tree().create_timer(delay).timeout.connect(_load_interstitial)

func _on_interstitial_closed(uid: int) -> void:
	if uid == interstitial_uid:
		interstitial_plugin.call("destroy", uid)
		_load_interstitial()

func _on_interstitial_show_failed(uid: int, _error: Dictionary) -> void:
	_on_interstitial_closed(uid)

func _load_rewarded() -> void:
	if rewarded_plugin == null or rewarded_unit_id.is_empty():
		return
	rewarded_ready = false
	rewarded_ready_changed.emit(false)
	rewarded_uid = int(rewarded_plugin.call("create"))
	rewarded_plugin.call("load", rewarded_unit_id, _ad_request(), PackedStringArray(), rewarded_uid)

func _on_rewarded_loaded(uid: int) -> void:
	if uid == rewarded_uid:
		_rewarded_retry_attempt = 0
		rewarded_ready = true
		rewarded_ready_changed.emit(true)

func _on_rewarded_failed(uid: int, _error: Dictionary) -> void:
	if uid == rewarded_uid:
		rewarded_ready = false
		rewarded_ready_changed.emit(false)
		if _rewarded_retry_attempt < 6:
			var delay := minf(64.0, 2.0 * pow(2.0, float(_rewarded_retry_attempt))) + randf_range(0.0, 0.75)
			_rewarded_retry_attempt += 1
			get_tree().create_timer(delay).timeout.connect(_load_rewarded)

func show_rewarded() -> bool:
	if no_fill_this_launch:
		reward_earned.emit(REWARD_COINS)
		rewarded_ad_closed.emit(true)
		return true
	if rewarded_plugin == null or not rewarded_ready:
		return false
	rewarded_ready = false
	rewarded_ready_changed.emit(false)
	reward_pending = true
	reward_granted_this_ad = false
	rewarded_plugin.call("show", rewarded_uid)
	return true

func _on_user_earned_reward(uid: int, _item: Dictionary) -> void:
	if uid == rewarded_uid and reward_pending:
		reward_pending = false
		reward_granted_this_ad = true
		reward_earned.emit(REWARD_COINS)

func _on_rewarded_closed(uid: int) -> void:
	if uid == rewarded_uid:
		reward_pending = false
		rewarded_ad_closed.emit(reward_granted_this_ad)
		reward_granted_this_ad = false
		if rewarded_plugin != null and not no_fill_this_launch:
			rewarded_plugin.call("destroy", uid)
			_load_rewarded()

func _on_rewarded_show_failed(uid: int, _error: Dictionary) -> void:
	_on_rewarded_closed(uid)

func purchase_available() -> bool:
	return plugin != null and (plugin.has_method("purchase_consumable") or plugin.has_method("purchase_coins"))

func coin_purchase_available() -> bool:
	return plugin != null and plugin.has_method("purchase_coins") and plugin.has_signal("coin_purchase_verified")

func request_coin_purchase() -> void:
	request_pack_purchase(COIN_PRODUCT_ID)

func request_coffee_purchase() -> void:
	if plugin != null and plugin.has_method("purchase_consumable"):
		plugin.call("purchase_consumable", COFFEE_PRODUCT_ID)
	elif plugin != null and plugin.has_method("purchase_coins"):
		plugin.call("purchase_coins", COFFEE_PRODUCT_ID)
	else:
		coffee_purchased.emit("Google Play Billing is unavailable in this build.")

func request_pack_purchase(product_id: String) -> void:
	pending_pack_id = product_id
	if not coin_purchase_available():
		coin_purchase_state_changed.emit("Store purchases are unavailable in this build.")
		return
	plugin.call("purchase_coins", product_id)

func _on_coin_purchase_verified(product_id: String) -> void:
	if product_id == COFFEE_PRODUCT_ID:
		coffee_purchased.emit("Thank you for buying the developer a coffee!")
		return
	if SHOP_PACKS.has(product_id):
		var pack: Dictionary = SHOP_PACKS[product_id]
		var c := int(pack.get("coins", 0))
		var h := int(pack.get("hints", 0))
		var helis := int(pack.get("helis", 0))
		if h > 0 or helis > 0:
			pack_purchase_verified.emit(c, h, helis)
		else:
			coin_purchase_verified.emit(c)
		coin_purchase_state_changed.emit("%d coins added!" % c)

func request_remove_ads() -> void:
	if ads_removed:
		purchase_state_changed.emit(true, "Ads are already removed.")
	elif plugin != null and plugin.has_method("purchase_remove_ads"):
		plugin.call("purchase_remove_ads", PRODUCT_ID)
	else:
		purchase_state_changed.emit(false, "Google Play Billing is unavailable in this build.")

func restore_purchases() -> void:
	if plugin != null and plugin.has_method("restore_purchases"):
		plugin.call("restore_purchases")
	else:
		purchase_state_changed.emit(ads_removed, "Store restore is unavailable in this build.")

func request_rate_app() -> void:
	if Engine.has_singleton("TrafficMashAppPlugin"):
		Engine.get_singleton("TrafficMashAppPlugin").call("request_in_app_review", PLAY_STORE_URL)
	elif plugin != null and plugin.has_method("request_in_app_review"):
		plugin.call("request_in_app_review")
	else:
		OS.shell_open(PLAY_STORE_URL)

func request_share_game() -> void:
	var share_text := "Try City Rescue Puzzle! Clear the traffic jam: %s" % PLAY_STORE_URL
	if Engine.has_singleton("TrafficMashAppPlugin"):
		Engine.get_singleton("TrafficMashAppPlugin").call("share_text", share_text)
	elif plugin != null and plugin.has_method("share_text"):
		plugin.call("share_text", share_text)
	else:
		DisplayServer.clipboard_set(share_text)

func check_in_app_update() -> void:
	if OS.get_name() != "Android":
		return
	if Engine.has_singleton("TrafficMashAppPlugin"):
		Engine.get_singleton("TrafficMashAppPlugin").call("check_in_app_update")
	elif plugin != null and plugin.has_method("check_in_app_update"):
		plugin.call("check_in_app_update")

func start_in_app_update() -> void:
	if Engine.has_singleton("TrafficMashAppPlugin"):
		Engine.get_singleton("TrafficMashAppPlugin").call("start_update_flow")
	elif plugin != null and plugin.has_method("start_update_flow"):
		plugin.call("start_update_flow")
	else:
		OS.shell_open(PLAY_STORE_URL)

func complete_in_app_update() -> void:
	if Engine.has_singleton("TrafficMashAppPlugin"):
		Engine.get_singleton("TrafficMashAppPlugin").call("complete_update")
	elif plugin != null and plugin.has_method("complete_update"):
		plugin.call("complete_update")
	else:
		get_tree().reload_current_scene()

func show_level_end_interstitial() -> bool:
	if no_fill_this_launch or ads_removed:
		return false
	var now := Time.get_ticks_msec() / 1000.0
	if now - last_interstitial_time < INTERSTITIAL_COOLDOWN_SEC:
		return false
	if now - hour_start_time > 3600.0:
		hour_start_time = now
		interstitials_this_hour = 0
	if interstitials_this_hour >= 10:
		return false
	if interstitial_plugin != null and interstitial_ready:
		interstitial_ready = false
		interstitial_plugin.call("show", interstitial_uid)
		completed_since_ad = 0
		last_interstitial_time = now
		interstitials_this_hour += 1
		return true
	return false

func on_level_completed() -> void:
	if no_fill_this_launch or ads_removed:
		return
	completed_since_ad += 1

func on_between_levels() -> void:
	if no_fill_this_launch or ads_removed:
		return
	if completed_since_ad < INTERSTITIAL_INTERVAL:
		return
	show_level_end_interstitial()

func _on_purchase_success(product_id: String) -> void:
	_on_purchase_verified(product_id)
	if SHOP_PACKS.has(product_id):
		_on_coin_purchase_verified(product_id)

func _on_purchase_verified(product_id: String) -> void:
	if product_id == PRODUCT_ID:
		ads_removed = true
		completed_since_ad = 0
		hide_banner()
		purchase_state_changed.emit(true, "Ads removed. Thank you!")
		return
	if product_id == COFFEE_PRODUCT_ID:
		coffee_purchased.emit("Thank you for buying the developer a coffee!")

func _on_purchase_failed(message: String) -> void:
	purchase_state_changed.emit(ads_removed, message)
