extends RefCounted
class_name NVSaveData
## Persistent save for RAGDOLL RICOCHET at user://ragdoll_ricochet_save.json.
## Tolerates missing / corrupt / partial JSON; never crashes. Atomic write where supported.

const SAVE_PATH: String = "user://ragdoll_ricochet_save.json"
const TMP_PATH: String = "user://ragdoll_ricochet_save.json.tmp"
const SAVE_VERSION: int = 2

# Wallet / stats
var best_score: int = 0
var coins: int = 0
var total_coins_earned: int = 0
var total_runs: int = 0
var total_clears: int = 0
var total_rooms_cleared: int = 0
var total_kills: int = 0
var best_room: int = 0

# Meta progression
var upgrades: Dictionary = {}
var skins: Array = ["dusty"]
var equipped_skin: String = "dusty"

# Achievements / daily
var achievements: Dictionary = {}
var daily_best: Dictionary = {}

# Settings
var tutorial_seen: bool = false
var muted: bool = false

# Endless mode unlocked after first full clear (point 83).
var endless_unlocked: bool = false

# Daily streak: consecutive days with a daily gauntlet run (point 86).
var daily_streak: int = 0
var daily_last_date: String = ""

# Accessibility / feel settings (Batch 5, point 48).
var reduce_shake: bool = false
var reduce_flash: bool = false
var larger_aim_dots: bool = false
var ghost_enabled: bool = false
var film_grain: bool = false   # point 71: animated film grain toggle (default off to save startup memory)
# Point 125: high-contrast hazard cues — shape + icon, not colour only.
var high_contrast: bool = false
# Point 126: reduced motion — cuts shake / flash / confetti everywhere FX fire.
var reduce_motion: bool = false
# Point 127: mobile haptics via guarded navigator.vibrate bridge.
var haptics: bool = true
# Point 250: screen shake intensity, 0 (off) to 100 (max), persisted.
var shake_level: int = 70
# Point 276: large-text mode — scales HUD/end-screen text 130%, default off.
var large_text: bool = false
# Point 278: one-hand keyboard mode — arrows aim, Space launches, hints only in this mode.
var keyboard_mode: bool = false

# Save format version — used to merge defaults over older saves without wiping progress (point 98).
var version: int = 2

# Endless best distance (Batch 5, points 39/49).
var best_distance: int = 0
# Point 107: daily seed leaderboard-lite — local top-5 daily scores.
var daily_top5: Array = []
var daily_top5_date: String = ""
# Point 110: exit survey response (fun / ok / confusing), stored locally.
var exit_survey: String = ""

# Point 112: session goal card — one small goal carried into a run, reward on complete.
var session_goal: Dictionary = {}
# Point 114: streak flame — best consecutive-room streak (persisted).
var best_streak: int = 0
# Point 116: per-room best clear score (shown on room intro banners).
var room_best_scores: Dictionary = {}
# Point 120: comeback reward — last play date for next-day detection.
var last_play_date: String = ""
# Point 309: comeback coin shower — one coin arc over the first pad chain
# after a new personal-best distance, granted on the next run.
var comeback_coin_shower: bool = false

# Point 191/197.
var first_launch_done: bool = false
var start_mode: String = "rooms"   # "rooms" | "endless" — last played mode

# Point 121: first-minute funnel counters (local only, no network SDK).
var funnel_start: int = 0
var funnel_first_flick: int = 0
var funnel_room1_clear: int = 0
var funnel_reached_60s: int = 0
var funnel_sessions: int = 0

# Point 122: mid-run continue snapshot (cleared when a run ends).
var continue_mode: String = ""
var continue_room: int = 0
var continue_endless_level: int = 0
var continue_seed: int = 0
var continue_daily_key: String = ""
var continue_weekly_key: String = ""
var continue_score: int = 0
var continue_coins: int = 0
var continue_rooms: int = 0
var continue_stacks: Dictionary = {}

# Point 123: mastery stars per room (clear / under par flicks / all coins).
var room_stars: Dictionary = {}
var total_stars: int = 0

# Point 124: weekly challenge — local best per week key.
var weekly_best: Dictionary = {}
var weekly_key: String = ""

# Point 129: per-room best clear times (pace split at exit).
var room_best_times: Dictionary = {}

# Point 131: rewarded revive once per run, guarded by SDK.
var revive_used_this_run: bool = false

# Point 132: rewarded hint/extra-flick opt-in (local, max 2/session).
var hint_extra_flick_this_session: int = 0
var hint_extra_flick_total: int = 0

# Point 133: interstitial pacing — last ad frame logged locally.
var last_ad_frame: int = 0

# Point 134: one-minute reach saver state.
var room1_softened: bool = false

# Point 135: session-depth toasts — milestones at 2/4/6 min with coin bonus.
var session_2min_awarded: bool = false
var session_4min_awarded: bool = false
var session_6min_awarded: bool = false
var best_session_time: float = 0.0

# Point 136: run-summary card data.
var last_run_summary: Dictionary = {}

# Point 137: double-coins opt-in — once per run, local counter.
var double_coins_this_run: bool = false
var double_coins_opt_in_count: int = 0

# Point 138: 7-day comeback streak calendar on title.
var comeback_days_since_last: int = 0
var last_comeback_award_day: int = 0

# Point 139: mode-card bests + play counts + NEW dot if unplayed today.
var mode_play_counts: Dictionary = {}
var mode_unplayed_today: Dictionary = {}

# Point 140: perf budget debug readout fields.
var ttf_ms: float = 0.0
var room_gen_ms: float = 0.0

# Point 141: first-10-seconds guided room state.
var first_10s_hook_done: bool = false
var first_success_shown: bool = false

# Point 142: three coach marks — seen/dismissed states.
var coach_drag_seen: bool = false
var coach_release_seen: bool = false
var coach_bounce_seen: bool = false

# Point 143: failure help — per-room fail count and tip shown.
var fails_same_room: int = 0
var failure_tip_shown: bool = false
var practice_ghost_available: bool = false

# Point 144: first-session goal ladder — stages 1-4 completion.
var session_goal_clear_room1: bool = false
var session_goal_2_bounce: bool = false
var session_goal_10_coins: bool = false
var session_goal_try_daily_endless: bool = false

# Point 145: weekly challenge card — rotating goal + local progress.
var weekly_challenge_goal: String = "25 wall bounces"
var weekly_challenge_progress: int = 0
var weekly_challenge_awarded: bool = false

# Point 146: daily bonus chest — once per day, streak-scaled coins.
var last_daily_bonus_date: String = """"""
var daily_bonus_streak: int = 0

# Point 147: drop-off funnel counters — local only.
var funnel_first_room_started: int = 0
var funnel_first_room_cleared: int = 0
var funnel_fails_before_first_clear: int = 0
var funnel_coach_completed: bool = false
var funnel_mode_first_plays: Dictionary = {}

# Point 148: newcomer menu simplification — unlocked title modes.
var title_modes_unlocked: Dictionary = {}

# Point 149: near-miss close-to-best tracking.
var near_miss_close_best_score: int = 0
var near_miss_close_shown: bool = false
# Point 162: perfect rooms — cleared with zero damage taken.
var room_perfects: Dictionary = {}
# Point 169: touch drag sensitivity multiplier (0.5 - 2.0).
var touch_sensitivity: float = 1.0
# Point 162: perfect rooms — cleared with zero damage taken.
var room_perfects: Dictionary = {}
# Point 169: touch drag sensitivity multiplier (0.5 - 2.0).
var touch_sensitivity: float = 1.0
# Point 162: perfect rooms — cleared with zero damage taken.
var room_perfects: Dictionary = {}
# Point 169: touch drag sensitivity multiplier (0.5 - 2.0).
var touch_sensitivity: float = 1.0

# Point 232: general play streak — consecutive days playing any mode, coin bonus day 2/3/7.
var play_streak: int = 0
var play_last_date: String = ""

# Point 239: mastery badges — stored badge ids, toast once each.
var badges: Dictionary = {}
# Point 239: total wall ricochets across all runs (for the 100-ricochet badge).
var ricochets_total: int = 0

# Point 238: comeback shield grant date — one free shield per day after 24h+ absence.
var comeback_shield_date: String = ""

# Point 236: weekly goals — 3 rotating goals with coin payout, progress saved.
var weekly_goals: Array = []
var weekly_goal_week: String = ""

# Point 281: coin-sink cosmetics — trail colours + scarf patterns (config.gd TRAILS / SCARF_PATTERNS).
var trail_owned: Array = ["cyan"]
var trail_equipped: String = "cyan"
var scarf_pattern_owned: Array = ["solid"]
var scarf_pattern_equipped: String = "solid"

# Point 283: runs played this session (run 3 bonus modifier, run 5 coin chest, stop hook after run 5).
var session_runs: int = 0

# Point 284: comeback run guarantee — consecutive sub-100m deaths.
var deaths_under_100_streak: int = 0
var comeback_guarantee_pending: bool = false

# Point 285: personal-best proximity audio state (reset per run).
var pb_near_best_notified: bool = false
var pb_passed_notified: bool = false

# Point 286: idle attract mode state.
var attract_idle_timer: float = 0.0

# Point 290: portal thumbnail moment pose (debug key).
var thumbnail_pose_armed: bool = false

# Point 150: perf/size guard — no new assets (no new fields needed).

func _init() -> void:
	_reset_defaults()

func _reset_defaults() -> void:
	best_score = 0
	coins = 0
	total_coins_earned = 0
	total_runs = 0
	total_clears = 0
	total_rooms_cleared = 0
	total_kills = 0
	best_room = 0
	upgrades = {}
	for id in NVConfig.META_ORDER:
		upgrades[id] = 0
	skins = ["dusty"]
	equipped_skin = "dusty"
	achievements = {}
	daily_best = {}
	tutorial_seen = false
	muted = false
	endless_unlocked = false
	daily_streak = 0
	daily_last_date = ""
	reduce_shake = false
	reduce_flash = false
	larger_aim_dots = false
	ghost_enabled = false
	film_grain = false   # point 71: animated film grain toggle (default off to save startup memory)
	high_contrast = false   # point 125
	reduce_motion = false   # point 126
	haptics = true          # point 127
		shake_level = 70        # point 250: screen shake intensity 0-100
	large_text = false      # point 276
	keyboard_mode = false   # point 278
	best_distance = 0
	room_perfects = {}
	touch_sensitivity = 1.0
	room_perfects = {}
	touch_sensitivity = 1.0
	room_perfects = {}
	touch_sensitivity = 1.0
	daily_top5 = []
	daily_top5_date = ""
	exit_survey = ""
	session_goal = {}
	best_streak = 0
	room_best_scores = {}
	last_play_date = ""
	# Point 309: comeback coin shower flag.
	comeback_coin_shower = false
	# Point 191/197.
	first_launch_done = false
	start_mode = "rooms"
	# Point 121: first-minute funnel counters.
	funnel_start = 0
	funnel_first_flick = 0
	funnel_room1_clear = 0
	funnel_reached_60s = 0
	funnel_sessions = 0
	# Point 122: mid-run continue snapshot.
	continue_mode = ""
	continue_room = 0
	continue_endless_level = 0
	continue_seed = 0
	continue_daily_key = ""
	continue_weekly_key = ""
	continue_score = 0
	continue_coins = 0
	continue_rooms = 0
	continue_stacks = {}
	# Point 123: mastery stars.
	room_stars = {}
	total_stars = 0
	# Point 124: weekly challenge.
	weekly_best = {}
	weekly_key = ""
	# Point 129: per-room best clear times.
	room_best_times = {}
	# Point 131: rewarded revive once per run, guarded by SDK.
	revive_used_this_run = false
	# Point 132: rewarded hint/extra-flick opt-in (local, max 2/session).
	hint_extra_flick_this_session = 0
	hint_extra_flick_total = 0
	# Point 133: interstitial pacing — last ad frame logged locally.
	last_ad_frame = 0
	# Point 134: one-minute reach saver state.
	room1_softened = false
	# Point 135: session-depth toasts — milestones at 2/4/6 min with coin bonus.
	session_2min_awarded = false
	session_4min_awarded = false
	session_6min_awarded = false
	best_session_time = 0.0
	# Point 136: run-summary card data.
	last_run_summary = {}
	# Point 137: double-coins opt-in — once per run, local counter.
	double_coins_this_run = false
	double_coins_opt_in_count = 0
	# Point 138: 7-day comeback streak calendar on title.
	comeback_days_since_last = 0
	last_comeback_award_day = 0
	# Point 139: mode-card bests + play counts + NEW dot if unplayed today.
	mode_play_counts = {}
	mode_unplayed_today = {}
	# Point 140: perf budget debug readout fields.
	ttf_ms = 0.0
	room_gen_ms = 0.0
	# Point 141: first-10-seconds guided room state.
	first_10s_hook_done = false
	first_success_shown = false
	# Point 142: three coach marks.
	coach_drag_seen = false
	coach_release_seen = false
	coach_bounce_seen = false
	# Point 143: failure help.
	fails_same_room = 0
	failure_tip_shown = false
	practice_ghost_available = false
	# Point 144: first-session goal ladder.
	session_goal_clear_room1 = false
	session_goal_2_bounce = false
	session_goal_10_coins = false
	session_goal_try_daily_endless = false
	# Point 145: weekly challenge card.
	weekly_challenge_goal = "25 wall bounces"
	weekly_challenge_progress = 0
	weekly_challenge_awarded = false
	# Point 146: daily bonus chest.
	last_daily_bonus_date = ""
	daily_bonus_streak = 0
	# Point 147: drop-off funnel counters.
	funnel_first_room_started = 0
	funnel_first_room_cleared = 0
	funnel_fails_before_first_clear = 0
	funnel_coach_completed = false
	funnel_mode_first_plays = {}
	# Point 148: newcomer menu simplification.
	title_modes_unlocked = {}
	# Point 149: near-miss close-to-best.
	near_miss_close_best_score = 0
	near_miss_close_shown = false
	# Point 232: general play streak.
	play_streak = 0
	play_last_date = ""
	# Point 239: mastery badges.
	badges = {}
	# Point 239: total ricochets.
	ricochets_total = 0
	# Point 238: comeback shield date.
	comeback_shield_date = ""
	# Point 236: weekly goals.
	weekly_goals = []
	weekly_goal_week = ""
	# Point 281: coin-sink cosmetics — trail colours + scarf patterns.
	trail_owned = ["cyan"]
	trail_equipped = "cyan"
	scarf_pattern_owned = ["solid"]
	scarf_pattern_equipped = "solid"
	# Point 283: runs played this session.
	session_runs = 0
	# Point 284: comeback run guarantee — consecutive sub-100m deaths.
	deaths_under_100_streak = 0
	comeback_guarantee_pending = false
	# Point 285: personal-best proximity audio state (per run).
	pb_near_best_notified = false
	pb_passed_notified = false
	# Point 286: idle attract mode state.
	attract_idle_timer = 0.0
	# Point 290: portal thumbnail moment pose (debug key).
	thumbnail_pose_armed = false
	# Point 150: perf/size guard — no new assets (no new fields needed).
	version = SAVE_VERSION

func load_data() -> void:
	var f: FileAccess = FileAccess.open(SAVE_PATH, FileAccess.READ)
	if f == null:
		_reset_defaults()
		return
	var text: String = f.get_as_text()
	f.close()
	var result: Variant = JSON.parse_string(text)
	if result == null or typeof(result) != TYPE_DICTIONARY:
			_reset_defaults()
		return
	_apply_dict(result)

func _apply_dict(d: Dictionary) -> void:
	# Point 98: version-aware merge. Read the saved version (0 if never saved / new format).
	# Every field below uses .get(key, default) so missing keys are filled with defaults
	# while existing values are preserved — updates never wipe progress.
	var loaded_version: int = int(d.get("version", 0))
	if loaded_version > 0 and loaded_version < SAVE_VERSION:
		# Older save format: keep all existing values, new fields get defaults below.
		pass
	version = SAVE_VERSION  # data is now in current format after defaults are applied

	best_score = int(d.get("best_score", 0))
	coins = int(d.get("coins", 0))
	total_coins_earned = int(d.get("total_coins_earned", 0))
	total_runs = int(d.get("total_runs", 0))
	total_clears = int(d.get("total_clears", 0))
	total_rooms_cleared = int(d.get("total_rooms_cleared", 0))
	total_kills = int(d.get("total_kills", 0))
	best_room = int(clamp(int(d.get("best_room", 0)), 0, NVConfig.SCORE.rooms))

	var raw_upgrades: Variant = d.get("upgrades", {})
	if typeof(raw_upgrades) == TYPE_DICTIONARY:
		upgrades = {}
		for id in NVConfig.META_ORDER:
			upgrades[id] = clamp(int(raw_upgrades.get(id, 0)), 0, NVConfig.get_meta(id).max_level)

	var raw_skins: Variant = d.get("skins", [])
	if typeof(raw_skins) == TYPE_ARRAY and raw_skins.size() > 0:
		skins = []
		for s in raw_skins:
			var sid: String = String(s)
			if sid != "" and !skins.has(sid):
				skins.append(sid)
		if !skins.has("dusty"):
			skins.append("dusty")
	else:
		skins = ["dusty"]

	equipped_skin = String(d.get("equipped_skin", "dusty"))
	if !skins.has(equipped_skin):
		equipped_skin = "dusty"

	var raw_ach: Variant = d.get("achievements", {})
	if typeof(raw_ach) == TYPE_DICTIONARY:
		achievements = {}
		for a in NVConfig.ACHIEVEMENTS:
			achievements[a.id] = bool(raw_ach.get(a.id, false))

	var raw_daily: Variant = d.get("daily_best", {})
	if typeof(raw_daily) == TYPE_DICTIONARY:
		daily_best = {}
		for k in raw_daily.keys():
			daily_best[String(k)] = int(raw_daily[k])

	tutorial_seen = bool(d.get("tutorial_seen", false))
	muted = bool(d.get("muted", false))
	endless_unlocked = bool(d.get("endless_unlocked", false))
	daily_streak = int(clamp(int(d.get("daily_streak", 0)), 0, 1000))
	daily_last_date = String(d.get("daily_last_date", ""))
	reduce_shake = bool(d.get("reduce_shake", false))
	reduce_flash = bool(d.get("reduce_flash", false))
	larger_aim_dots = bool(d.get("larger_aim_dots", false))
	ghost_enabled = bool(d.get("ghost_enabled", false))
	film_grain = bool(d.get("film_grain", false))
	high_contrast = bool(d.get("high_contrast", false))
	reduce_motion = bool(d.get("reduce_motion", false))
	haptics = bool(d.get("haptics", true))
	shake_level = int(clamp(int(d.get("shake_level", 70)), 0, 100))
	large_text = bool(d.get("large_text", false))
	keyboard_mode = bool(d.get("keyboard_mode", false))
	best_distance = int(clamp(int(d.get("best_distance", 0)), 0, 100000))
	var raw_top5: Variant = d.get("daily_top5", [])
	if typeof(raw_top5) == TYPE_ARRAY:
		daily_top5 = []
		for entry in raw_top5:
			if typeof(entry) == TYPE_DICTIONARY:
				daily_top5.append({"score": int(entry.get("score", 0)), "date": String(entry.get("date", ""))})
	daily_top5_date = String(d.get("daily_top5_date", ""))
	exit_survey = String(d.get("exit_survey", ""))
	var raw_goal: Variant = d.get("session_goal", {})
	if typeof(raw_goal) == TYPE_DICTIONARY:
		session_goal = raw_goal
	else:
		session_goal = {}
	best_streak = int(clamp(int(d.get("best_streak", 0)), 0, 10000))
	var raw_room_bests: Variant = d.get("room_best_scores", {})
	if typeof(raw_room_bests) == TYPE_DICTIONARY:
		room_best_scores = {}
		for k in raw_room_bests.keys():
			room_best_scores[String(k)] = int(raw_room_bests[k])
	else:
		room_best_scores = {}
	last_play_date = String(d.get("last_play_date", ""))
	# Point 191/197.
	first_launch_done = bool(d.get("first_launch_done", false))
	start_mode = String(d.get("start_mode", "rooms"))
	# Point 121: first-minute funnel counters.
	funnel_start = int(clamp(int(d.get("funnel_start", 0)), 0, 1000000))
	funnel_first_flick = int(clamp(int(d.get("funnel_first_flick", 0)), 0, 1000000))
	funnel_room1_clear = int(clamp(int(d.get("funnel_room1_clear", 0)), 0, 1000000))
	funnel_reached_60s = int(clamp(int(d.get("funnel_reached_60s", 0)), 0, 1000000))
	funnel_sessions = int(clamp(int(d.get("funnel_sessions", 0)), 0, 1000000))
	# Point 122: mid-run continue snapshot.
	continue_mode = String(d.get("continue_mode", ""))
	continue_room = int(clamp(int(d.get("continue_room", 0)), 0, 10000))
	continue_endless_level = int(clamp(int(d.get("continue_endless_level", 0)), 0, 10000))
	continue_seed = int(d.get("continue_seed", 0))
	continue_daily_key = String(d.get("continue_daily_key", ""))
	continue_weekly_key = String(d.get("continue_weekly_key", ""))
	continue_score = int(d.get("continue_score", 0))
	continue_coins = int(d.get("continue_coins", 0))
	continue_rooms = int(d.get("continue_rooms", 0))
	var raw_stacks: Variant = d.get("continue_stacks", {})
	if typeof(raw_stacks) == TYPE_DICTIONARY:
		continue_stacks = {}
		for k in raw_stacks.keys():
			continue_stacks[String(k)] = Variant(raw_stacks[k])
	else:
		continue_stacks = {}
	# Point 123: mastery stars.
	var raw_room_stars: Variant = d.get("room_stars", {})
	if typeof(raw_room_stars) == TYPE_DICTIONARY:
		room_stars = {}
		for k in raw_room_stars.keys():
			room_stars[String(k)] = clamp(int(raw_room_stars[k]), 0, 3)
	else:
		room_stars = {}
	total_stars = int(clamp(int(d.get("total_stars", 0)), 0, 10000))
	# Point 124: weekly challenge.
	var raw_weekly: Variant = d.get("weekly_best", {})
	if typeof(raw_weekly) == TYPE_DICTIONARY:
		weekly_best = {}
		for k in raw_weekly.keys():
			weekly_best[String(k)] = int(raw_weekly[k])
	else:
		weekly_best = {}
	weekly_key = String(d.get("weekly_key", ""))
	# Point 129: per-room best clear times.
	var raw_best_times: Variant = d.get("room_best_times", {})
	if typeof(raw_best_times) == TYPE_DICTIONARY:
		room_best_times = {}
		for k in raw_best_times.keys():
			room_best_times[String(k)] = max(0.0, float(raw_best_times[k]))
	else:
		room_best_times = {}
	# Point 131: rewarded revive once per run.
	revive_used_this_run = bool(d.get("revive_used_this_run", false))
	# Point 132: rewarded hint/extra-flick opt-in (local, max 2/session).
	hint_extra_flick_this_session = int(clamp(int(d.get("hint_extra_flick_this_session", 0)), 0, 10000))
	hint_extra_flick_total = int(clamp(int(d.get("hint_extra_flick_total", 0)), 0, 10000))
	# Point 133: interstitial pacing — last ad frame logged locally.
	last_ad_frame = int(clamp(int(d.get("last_ad_frame", 0)), 0, 1000000000))
	# Point 134: one-minute reach saver state.
	room1_softened = bool(d.get("room1_softened", false))
	# Point 135: session-depth toasts — milestones at 2/4/6 min with coin bonus.
	session_2min_awarded = bool(d.get("session_2min_awarded", false))
	session_4min_awarded = bool(d.get("session_4min_awarded", false))
	session_6min_awarded = bool(d.get("session_6min_awarded", false))
	best_session_time = max(0.0, float(d.get("best_session_time", 0.0)))
	# Point 136: run-summary card data.
	last_run_summary = {}
	# Point 137: double-coins opt-in — once per run, local counter.
	double_coins_this_run = bool(d.get("double_coins_this_run", false))
	double_coins_opt_in_count = int(clamp(int(d.get("double_coins_opt_in_count", 0)), 0, 10000))
	# Point 138: 7-day comeback streak calendar on title.
	comeback_days_since_last = int(clamp(int(d.get("comeback_days_since_last", 0)), 0, 1000))
	last_comeback_award_day = int(clamp(int(d.get("last_comeback_award_day", 0)), 0, 1000000))
	# Point 139: mode-card bests + play counts + NEW dot if unplayed today.
	var raw_mode_counts: Variant = d.get("mode_play_counts", {})
	if typeof(raw_mode_counts) == TYPE_DICTIONARY:
		mode_play_counts = {}
		for k in raw_mode_counts.keys():
			mode_play_counts[String(k)] = int(clamp(int(raw_mode_counts[k]), 0, 100000))
	else:
		mode_play_counts = {}
	var raw_mode_unplayed: Variant = d.get("mode_unplayed_today", {})
	if typeof(raw_mode_unplayed) == TYPE_DICTIONARY:
		mode_unplayed_today = {}
		for k in raw_mode_unplayed.keys():
			mode_unplayed_today[String(k)] = bool(raw_mode_unplayed[k])
	else:
		mode_unplayed_today = {}
	# Point 140: perf budget debug readout fields.
	ttf_ms = max(0.0, float(d.get("ttf_ms", 0.0)))
	room_gen_ms = max(0.0, float(d.get("room_gen_ms", 0.0)))
	# Point 141: first-10-seconds guided room state.
	first_10s_hook_done = bool(d.get("first_10s_hook_done", false))
	first_success_shown = bool(d.get("first_success_shown", false))
	# Point 142: three coach marks.
	coach_drag_seen = bool(d.get("coach_drag_seen", false))
	coach_release_seen = bool(d.get("coach_release_seen", false))
	coach_bounce_seen = bool(d.get("coach_bounce_seen", false))
	# Point 143: failure help.
	fails_same_room = int(clamp(int(d.get("fails_same_room", 0)), 0, 10000))
	failure_tip_shown = bool(d.get("failure_tip_shown", false))
	practice_ghost_available = bool(d.get("practice_ghost_available", false))
	# Point 144: first-session goal ladder.
	session_goal_clear_room1 = bool(d.get("session_goal_clear_room1", false))
	session_goal_2_bounce = bool(d.get("session_goal_2_bounce", false))
	session_goal_10_coins = bool(d.get("session_goal_10_coins", false))
	session_goal_try_daily_endless = bool(d.get("session_goal_try_daily_endless", false))
	# Point 145: weekly challenge card.
	weekly_challenge_goal = String(d.get("weekly_challenge_goal", "25 wall bounces"))
	weekly_challenge_progress = int(clamp(int(d.get("weekly_challenge_progress", 0)), 0, 100000))
	weekly_challenge_awarded = bool(d.get("weekly_challenge_awarded", false))
	# Point 146: daily bonus chest.
	last_daily_bonus_date = String(d.get("last_daily_bonus_date", ""))
	daily_bonus_streak = int(clamp(int(d.get("daily_bonus_streak", 0)), 0, 10000))
	# Point 147: drop-off funnel counters.
	funnel_first_room_started = int(clamp(int(d.get("funnel_first_room_started", 0)), 0, 1000000))
	funnel_first_room_cleared = int(clamp(int(d.get("funnel_first_room_cleared", 0)), 0, 1000000))
	funnel_fails_before_first_clear = int(clamp(int(d.get("funnel_fails_before_first_clear", 0)), 0, 1000000))
	funnel_coach_completed = bool(d.get("funnel_coach_completed", false))
	var raw_mode_first_plays: Variant = d.get("funnel_mode_first_plays", {})
	if typeof(raw_mode_first_plays) == TYPE_DICTIONARY:
		funnel_mode_first_plays = {}
		for k in raw_mode_first_plays.keys():
			funnel_mode_first_plays[String(k)] = bool(raw_mode_first_plays[k])
	else:
		funnel_mode_first_plays = {}
	# Point 148: newcomer menu simplification.
	var raw_title_modes: Variant = d.get("title_modes_unlocked", {})
	if typeof(raw_title_modes) == TYPE_DICTIONARY:
		title_modes_unlocked = {}
		for k in raw_title_modes.keys():
			title_modes_unlocked[String(k)] = bool(raw_title_modes[k])
	else:
		title_modes_unlocked = {}
	# Point 149: near-miss close-to-best.
	near_miss_close_best_score = int(clamp(int(d.get("near_miss_close_best_score", 0)), 0, 1000000))
	near_miss_close_shown = bool(d.get("near_miss_close_shown", false))
	# Point 232: general play streak.
	play_streak = int(clamp(int(d.get("play_streak", 0)), 0, 10000))
	play_last_date = String(d.get("play_last_date", ""))
	# Point 239: mastery badges.
	var raw_badges: Variant = d.get("badges", {})
	if typeof(raw_badges) == TYPE_DICTIONARY:
		badges = {}
		for k in raw_badges.keys():
			badges[String(k)] = bool(raw_badges[k])
	else:
		badges = {}
	# Point 239: total ricochets.
	ricochets_total = int(clamp(int(d.get("ricochets_total", 0)), 0, 1000000))
	# Point 238: comeback shield date.
	comeback_shield_date = String(d.get("comeback_shield_date", ""))
	# Point 236: weekly goals.
	var raw_wg: Variant = d.get("weekly_goals", [])
	if typeof(raw_wg) == TYPE_ARRAY:
		weekly_goals = []
		for wg in raw_wg:
			if typeof(wg) == TYPE_DICTIONARY:
				weekly_goals.append({
					"id": String(wg.get("id", "")),
					"kind": String(wg.get("kind", "")),
					"target": int(wg.get("target", 0)),
					"progress": int(wg.get("progress", 0)),
					"awarded": bool(wg.get("awarded", false)),
					"coins": int(wg.get("coins", 0)),
				})
	weekly_goal_week = String(d.get("weekly_goal_week", ""))
	# Point 281: coin-sink cosmetics — trail colours + scarf patterns.
	var raw_trail_owned: Variant = d.get("trail_owned", [])
	if typeof(raw_trail_owned) == TYPE_ARRAY and raw_trail_owned.size() > 0:
		trail_owned = []
		for t in raw_trail_owned:
			var ts: String = String(t)
			if ts != "" and !trail_owned.has(ts):
				trail_owned.append(ts)
		if !trail_owned.has("cyan"):
			trail_owned.append("cyan")
	else:
		trail_owned = ["cyan"]
	trail_equipped = String(d.get("trail_equipped", "cyan"))
	if !trail_owned.has(trail_equipped):
		trail_equipped = "cyan"
	var raw_scarf_owned: Variant = d.get("scarf_pattern_owned", [])
	if typeof(raw_scarf_owned) == TYPE_ARRAY and raw_scarf_owned.size() > 0:
		scarf_pattern_owned = []
		for s in raw_scarf_owned:
			var ss: String = String(s)
			if ss != "" and !scarf_pattern_owned.has(ss):
				scarf_pattern_owned.append(ss)
		if !scarf_pattern_owned.has("solid"):
			scarf_pattern_owned.append("solid")
	else:
		scarf_pattern_owned = ["solid"]
	scarf_pattern_equipped = String(d.get("scarf_pattern_equipped", "solid"))
	if !scarf_pattern_owned.has(scarf_pattern_equipped):
		scarf_pattern_equipped = "solid"
	# Point 283: runs played this session.
	session_runs = int(clamp(int(d.get("session_runs", 0)), 0, 100000))
	# Point 284: comeback run guarantee.
	deaths_under_100_streak = int(clamp(int(d.get("deaths_under_100_streak", 0)), 0, 100000))
	comeback_guarantee_pending = bool(d.get("comeback_guarantee_pending", false))
	# Point 285: personal-best proximity audio state (per run).
	pb_near_best_notified = bool(d.get("pb_near_best_notified", false))
	pb_passed_notified = bool(d.get("pb_passed_notified", false))
	# Point 286: idle attract mode state.
	attract_idle_timer = max(0.0, float(d.get("attract_idle_timer", 0.0)))
	# Point 290: portal thumbnail moment pose (debug key).
	thumbnail_pose_armed = bool(d.get("thumbnail_pose_armed", false))
	# Point 162: perfect-room progress for the map gold star.
	var raw_perfects: Variant = d.get("room_perfects", {})
	if typeof(raw_perfects) == TYPE_DICTIONARY:
		room_perfects = {}
		for k in raw_perfects.keys():
			room_perfects[String(k)] = bool(raw_perfects[k])
	# Point 169: touch sensitivity setting (clamped to a sane range).
	touch_sensitivity = clamp(float(d.get("touch_sensitivity", 1.0)), 0.5, 2.0)
	# Point 162: perfect-room progress for the map gold star.
	var raw_perfects: Variant = d.get("room_perfects", {})
	if typeof(raw_perfects) == TYPE_DICTIONARY:
		room_perfects = {}
		for k in raw_perfects.keys():
			room_perfects[String(k)] = bool(raw_perfects[k])
	# Point 169: touch sensitivity setting (clamped to a sane range).
	touch_sensitivity = clamp(float(d.get("touch_sensitivity", 1.0)), 0.5, 2.0)
	# Point 162: perfect-room progress for the map gold star.
	var raw_perfects: Variant = d.get("room_perfects", {})
	if typeof(raw_perfects) == TYPE_DICTIONARY:
		room_perfects = {}
		for k in raw_perfects.keys():
			room_perfects[String(k)] = bool(raw_perfects[k])
	# Point 169: touch sensitivity setting (clamped to a sane range).
	touch_sensitivity = clamp(float(d.get("touch_sensitivity", 1.0)), 0.5, 2.0)

func save_data() -> void:
	var dir: DirAccess = DirAccess.open("user://")
	var json: String = _to_json()
	var ok: bool = false
	var f: FileAccess = FileAccess.open(TMP_PATH, FileAccess.WRITE)
	if f != null:
		f.store_string(json)
		f.close()
		# Godot 4.3 has no FileAccess.rename; use DirAccess.rename_absolute after closing handles.
		var err: Error = dir.rename_absolute(TMP_PATH, SAVE_PATH)
		ok = (err == OK)
	if not ok:
		# Direct write fallback (required on web builds).
		f = FileAccess.open(SAVE_PATH, FileAccess.WRITE)
		if f != null:
			f.store_string(json)
			f.close()
			ok = true
	if not ok:
	
func _to_json() -> String:
	var d: Dictionary = {
		"best_score": best_score,
		"coins": coins,
		"total_coins_earned": total_coins_earned,
		"total_runs": total_runs,
		"total_clears": total_clears,
		"total_rooms_cleared": total_rooms_cleared,
		"total_kills": total_kills,
		"best_room": best_room,
		"upgrades": upgrades,
		"skins": skins,
		"equipped_skin": equipped_skin,
		"achievements": achievements,
		"daily_best": daily_best,
		"tutorial_seen": tutorial_seen,
		"muted": muted,
		"endless_unlocked": endless_unlocked,
		"daily_streak": daily_streak,
		"daily_last_date": daily_last_date,
		"reduce_shake": reduce_shake,
		"reduce_flash": reduce_flash,
		"larger_aim_dots": larger_aim_dots,
		"ghost_enabled": ghost_enabled,
		"film_grain": film_grain,
		"reduce_motion": reduce_motion,
		"shake_level": shake_level,
		"large_text": large_text,
		"keyboard_mode": keyboard_mode,
		"best_distance": best_distance,
		"daily_top5": daily_top5,
		"daily_top5_date": daily_top5_date,
		"exit_survey": exit_survey,
		"session_goal": session_goal,
		"best_streak": best_streak,
		"room_best_scores": room_best_scores,
		"last_play_date": last_play_date,
		# Point 309: comeback coin shower flag.
		"comeback_coin_shower": comeback_coin_shower,
		# Point 191/197.
		"first_launch_done": first_launch_done,
		"start_mode": start_mode,
		# Point 121: first-minute funnel counters.
		"funnel_start": funnel_start,
		"funnel_first_flick": funnel_first_flick,
		"funnel_room1_clear": funnel_room1_clear,
		"funnel_reached_60s": funnel_reached_60s,
		"funnel_sessions": funnel_sessions,
		# Point 122: mid-run continue snapshot.
		"continue_mode": continue_mode,
		"continue_room": continue_room,
		"continue_endless_level": continue_endless_level,
		"continue_seed": continue_seed,
		"continue_daily_key": continue_daily_key,
		"continue_weekly_key": continue_weekly_key,
		"continue_score": continue_score,
		"continue_coins": continue_coins,
		"continue_rooms": continue_rooms,
		"continue_stacks": continue_stacks,
		# Point 123: mastery stars.
		"room_stars": room_stars,
		"total_stars": total_stars,
		# Point 124: weekly challenge.
		"weekly_best": weekly_best,
		"weekly_key": weekly_key,
		# Point 129: per-room best clear times.
		"room_best_times": room_best_times,
		# Point 131: rewarded revive once per run, guarded by SDK.
		"revive_used_this_run": revive_used_this_run,
		# Point 132: rewarded hint/extra-flick opt-in (local, max 2/session).
		"hint_extra_flick_this_session": hint_extra_flick_this_session,
		"hint_extra_flick_total": hint_extra_flick_total,
		# Point 133: interstitial pacing — last ad frame logged locally.
		"last_ad_frame": last_ad_frame,
		# Point 134: one-minute reach saver state.
		"room1_softened": room1_softened,
		# Point 135: session-depth toasts — milestones at 2/4/6 min with coin bonus.
		"session_2min_awarded": session_2min_awarded,
		"session_4min_awarded": session_4min_awarded,
		"session_6min_awarded": session_6min_awarded,
		"best_session_time": best_session_time,
		# Point 136: run-summary card data.
		"last_run_summary": last_run_summary,
		# Point 137: double-coins opt-in — once per run, local counter.
		"double_coins_this_run": double_coins_this_run,
		"double_coins_opt_in_count": double_coins_opt_in_count,
		# Point 138: 7-day comeback streak calendar on title.
		"comeback_days_since_last": comeback_days_since_last,
		"last_comeback_award_day": last_comeback_award_day,
		# Point 139: mode-card bests + play counts + NEW dot if unplayed today.
		"mode_play_counts": mode_play_counts,
		"mode_unplayed_today": mode_unplayed_today,
		# Point 140: perf budget debug readout fields.
		"ttf_ms": ttf_ms,
		"room_gen_ms": room_gen_ms,
		# Point 141: first-10-seconds guided room state.
		"first_10s_hook_done": first_10s_hook_done,
		"first_success_shown": first_success_shown,
		# Point 142: three coach marks.
		"coach_drag_seen": coach_drag_seen,
		"coach_release_seen": coach_release_seen,
		"coach_bounce_seen": coach_bounce_seen,
		# Point 143: failure help.
		"fails_same_room": fails_same_room,
		"failure_tip_shown": failure_tip_shown,
		"practice_ghost_available": practice_ghost_available,
		# Point 144: first-session goal ladder.
		"session_goal_clear_room1": session_goal_clear_room1,
		"session_goal_2_bounce": session_goal_2_bounce,
		"session_goal_10_coins": session_goal_10_coins,
		"session_goal_try_daily_endless": session_goal_try_daily_endless,
		# Point 145: weekly challenge card.
		"weekly_challenge_goal": weekly_challenge_goal,
		"weekly_challenge_progress": weekly_challenge_progress,
		"weekly_challenge_awarded": weekly_challenge_awarded,
		# Point 146: daily bonus chest.
		"last_daily_bonus_date": last_daily_bonus_date,
		"daily_bonus_streak": daily_bonus_streak,
		# Point 147: drop-off funnel counters.
		"funnel_first_room_started": funnel_first_room_started,
		"funnel_first_room_cleared": funnel_first_room_cleared,
		"funnel_fails_before_first_clear": funnel_fails_before_first_clear,
		"funnel_coach_completed": funnel_coach_completed,
		"funnel_mode_first_plays": funnel_mode_first_plays,
		# Point 148: newcomer menu simplification.
		"title_modes_unlocked": title_modes_unlocked,
		# Point 149: near-miss close-to-best.
		"near_miss_close_best_score": near_miss_close_best_score,
		"near_miss_close_shown": near_miss_close_shown,
		# Point 232: general play streak.
		"play_streak": play_streak,
		"play_last_date": play_last_date,
		# Point 239: mastery badges.
		"badges": badges,
		# Point 239: total ricochets.
		"ricochets_total": ricochets_total,
		# Point 238: comeback shield date.
		"comeback_shield_date": comeback_shield_date,
		# Point 236: weekly goals.
		"weekly_goals": weekly_goals,
		"weekly_goal_week": weekly_goal_week,
		# Point 281: coin-sink cosmetics — trail colours + scarf patterns.
		"trail_owned": trail_owned,
		"trail_equipped": trail_equipped,
		"scarf_pattern_owned": scarf_pattern_owned,
		"scarf_pattern_equipped": scarf_pattern_equipped,
		# Point 283: runs played this session.
		"session_runs": session_runs,
		# Point 284: comeback run guarantee.
		"deaths_under_100_streak": deaths_under_100_streak,
		"comeback_guarantee_pending": comeback_guarantee_pending,
		# Point 285: personal-best proximity audio state (per run).
		"pb_near_best_notified": pb_near_best_notified,
		"pb_passed_notified": pb_passed_notified,
		# Point 286: idle attract mode state.
		"attract_idle_timer": attract_idle_timer,
		# Point 290: portal thumbnail moment pose (debug key).
		"thumbnail_pose_armed": thumbnail_pose_armed,
		# Point 162: perfect-room progress.
		"room_perfects": room_perfects,
		# Point 169: touch sensitivity setting.
		"touch_sensitivity": touch_sensitivity,
		# Point 162: perfect-room progress.
		"room_perfects": room_perfects,
		# Point 169: touch sensitivity setting.
		"touch_sensitivity": touch_sensitivity,
		# Point 162: perfect-room progress.
		"room_perfects": room_perfects,
		# Point 169: touch sensitivity setting.
		"touch_sensitivity": touch_sensitivity,
		"version": version,
	}
	return JSON.stringify(d)

func add_coins(amount: int) -> void:
	coins += amount
	total_coins_earned += amount
	save_data()

func get_upgrade_level(id: String) -> int:
	return int(upgrades.get(id, 0))

func upgrade_cost(id: String) -> int:
	var meta: Dictionary = NVConfig.get_meta(id)
	if meta == {} or meta.empty():
		return -1
	var level: int = get_upgrade_level(id)
	if level >= meta.max_level:
		return -1
	var costs: Array = meta.costs
	if level < costs.size():
		return int(costs[level])
	return -1

func can_buy(id: String) -> bool:
	return upgrade_cost(id) >= 0 and coins >= upgrade_cost(id)

func buy_upgrade(id: String) -> bool:
	if not can_buy(id):
		return false
	var cost: int = upgrade_cost(id)
	coins -= cost
	upgrades[id] = get_upgrade_level(id) + 1
	total_coins_earned = max(0, total_coins_earned)  # coins spent are not "un-earned"; keep wallet separate
	save_data()
	return true

func can_unlock_skin(id: String) -> bool:
	if skins.has(id):
		return false
	var skin: Dictionary = NVConfig.get_skin(id)
	if skin == {} or skin.empty():
		return false
	return coins >= int(skin.cost)

func unlock_skin(id: String) -> bool:
	if not can_unlock_skin(id):
		return false
	coins -= int(NVConfig.get_skin(id).cost)
	skins.append(id)
	save_data()
	return true

# Point 123: grant a scarf colour when a star threshold is first reached.
# No coin cost — stars are the unlock currency.
func unlock_skin_reward(id: String) -> bool:
	if skins.has(id):
		return false
	var skin: Dictionary = NVConfig.get_skin(id)
	if skin == {} or skin.empty():
		return false
	skins.append(id)
	save_data()
	return true

func equip_skin(id: String) -> bool:
	if !skins.has(id):
		return false
	equipped_skin = id
	save_data()
	return true

func record_run(score: int, rooms_cleared: int, impacts: int, coins_earned: int, daily_key: String, victory: bool) -> bool:
	total_runs += 1
	total_coins_earned += coins_earned
	total_kills += impacts
	total_rooms_cleared += rooms_cleared
	if victory:
		total_clears += 1
	best_room = max(best_room, int(rooms_cleared))
	add_coins(coins_earned)
	var new_best: bool = false
	if score > best_score:
		best_score = score
		new_best = true
	if daily_key != "":
		var prev: int = int(daily_best.get(daily_key, 0))
		if score > prev:
			daily_best[daily_key] = score
	save_data()
	return new_best

func unlock_achievement(id: String) -> bool:
	if achievements.get(id, false):
		return false
	achievements[id] = true
	var coins_reward: int = 0
	for a in NVConfig.ACHIEVEMENTS:
		if a.id == id:
			coins_reward = int(a.coins)
			break
	if coins_reward > 0:
		add_coins(coins_reward)
	else:
		save_data()
	return true

func record_daily_top5(score: int, today: String) -> void:
	# Point 107: keep local top-5 daily scores for the current daily key.
	if today != daily_top5_date:
		daily_top5 = []
		daily_top5_date = today
	daily_top5.append({"score": score, "date": today})
	daily_top5.sort_custom(function(a, b):
		return int(a.score) > int(b.score)
	)
	while daily_top5.size() > 5:
		daily_top5.pop_back()
	save_data()

func is_daily_done(daily_key: String) -> bool:
	return daily_best.has(daily_key)

func mark_daily_done(daily_key: String) -> void:
	# mark_daily_done keeps the existing best; runs are recorded via record_run.
	pass

# Point 86: daily streak. Returns the streak after today's run: 1 if starting over,
# incremented when the previous daily run was yesterday, unchanged if today was
# already counted. Safe to call more than once per day.
func update_daily_streak(today: String) -> int:
	if today == "" or daily_last_date == today:
		return daily_streak
	var yesterday: String = _yesterday_string()
	if daily_last_date == yesterday:
		daily_streak += 1
	else:
		daily_streak = 1
	daily_last_date = today
	save_data()
	return daily_streak

# Point 302: streak flame — consecutive UTC days played (any mode).
# Safe to call more than once per day; missing a day resets to 1, no punishment.
func update_play_streak(today: String) -> int:
	if today == "" or play_last_date == today:
		return play_streak
	var yesterday: String = _yesterday_string()
	if play_last_date == yesterday:
		play_streak += 1
	else:
		play_streak = 1
	play_last_date = today
	save_data()
	return play_streak

func set_exit_survey(response: String) -> void:
	# Point 110: store exit survey response locally.
	exit_survey = response
	save_data()

func _yesterday_string() -> String:
	var unix: int = int(Time.get_unix_time_from_system()) - 86400
	var d: Dictionary = Time.get_datetime_dict_from_unix(unix)
	return "%04d-%02d-%02d" % [d.year, d.month, d.day]

# Point 170: backup code string — hex-encoded JSON of the full save dict,
# small enough to paste into settings or send to another device.
func export_code() -> String:
	var json: String = _to_json()
	var bytes: PoolByteArray = json.to_utf8()
	var out: String = ""
	for i in range(bytes.size()):
		out = out + "%02x" % [bytes.get(i)]
	return out

func import_code(code: String) -> bool:
	if code == "":
		return false
	var hex: String = code.strip_edges()
	if hex.length() % 2 != 0:
		return false
	var bytes: PoolByteArray = PoolByteArray()
	var i: int = 0
	while i < hex.length():
		var pair: String = hex.substr(i, 2)
		var v: int = int(pair, 16)
		if v < 0:
			return false
		bytes.push_back(v)
		i += 2
	var text: String = bytes.get_string_from_utf8()
	var result: Variant = JSON.parse_string(text)
	if result == null or typeof(result) != TYPE_DICTIONARY:
		return false
	_apply_dict(result)
	save_data()
	return true

