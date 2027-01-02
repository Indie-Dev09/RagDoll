extends Control
class_name NVUILayer
## RAGDOLL RICOCHET — full UI layer (ui agent, docs/CONTRACT.md §ui_layer.gd).
## Parent: CanvasLayer owned by main, z_index 10. Procedural vector UI, built-in font,
## big touch targets >= 48 px. HUD in top corners only. Draws its own screens in _draw();
## _btns rebuilt each frame; _gui_input handles mouse/touch; _unhandled_key_input handles
## 1-4 / Enter / P / Esc. No external assets; all vector drawing with ThemeDB.fallback_font.

signal play_pressed()
signal daily_pressed()
signal endless_pressed()
signal shop_pressed()
signal shop_closed()
signal retry_pressed()
signal title_pressed()
signal card_chosen(index: int)
signal reroll_pressed()
signal shop_buy(meta_id: String)
signal shop_unlock_skin(skin_id: String)
signal shop_equip_skin(skin_id: String)
signal pause_pressed()
signal resume_pressed()
signal mute_pressed()
signal ghost_pressed()
signal shake_pressed()
signal flash_pressed()
signal dots_pressed()
signal exit_survey(response: String)
signal grain_pressed()
signal map_pressed()
signal map_replay(room: int)
signal revive_pressed()
signal slow_mo_pressed()
# Point 132: rewarded hint/extra flick opt-in on fail/pause.
signal hint_pressed()
# Point 137: rewarded double-coins opt-in.
signal double_coins_pressed()
signal next_pressed()
# Point 233: scarf collection page — opens the full scarf grid.
signal scarf_pressed()
# Point 122: continue card on title.
signal continue_pressed()
# Point 124: weekly challenge card on title.
signal weekly_pressed()
# Point 126: reduced-motion toggle in pause.
signal motion_pressed()
# Point 125: high-contrast toggle in pause.
signal high_contrast_pressed()
# Point 127: haptics toggle in pause.
signal haptics_pressed()
# Point 276: large-text mode toggle (130% HUD / end-screen text).
signal large_text_pressed()
# Point 128: undo button on the gameplay HUD.
signal undo_pressed()
# Point 204: bank-or-risk combo — lock bonus coins before a wipeout.
signal bank_pressed()
# Point 209: rewarded continue — resume an endless run from the last checkpoint.
signal run_continue_pressed()
# Point 203: pick-1-of-2 free modifier offer every 3rd run.
signal modifier_chosen(id: String)
# Point 146: daily bonus chest on title.
signal daily_bonus_pressed()
# Point 142: coach mark completed by player action.
signal coach_mark_done(mark: String)
# Point 158: share score — copy seed+score to clipboard.
signal share_pressed()
# Point 189: daily seed share text copy button.
signal daily_seed_pressed()
# Point 170: save backup export / import via clipboard code string.
signal backup_export_pressed()
signal backup_import_pressed()
# Point 169: touch sensitivity slider value.
signal touch_sensitivity_changed(value: float)

# --- Palette (locked) ---
const BG := Color("#141428")
const PANEL := Color("#0B0B1A")
const CYAN := Color("#35E8FF")
const GOLD := Color("#FFD24A")
const RED := Color("#FF3B5C")
const VIOLET := Color("#9B5CFF")
const TEXT := Color("#F2F5FF")
const DIM := Color("#8A93B8")
const SLATE := Color("#2A2F4A")

# --- Layout (1280x720, 24px safe margins) ---
const MARGIN := 24
const CENTER_X := 640.0
const CENTER_Y := 360.0
const SAFE_LEFT := MARGIN
const SAFE_RIGHT := 1280 - MARGIN
const SAFE_TOP := MARGIN

# Screen name: title, gameplay, draft, pause, gameover, shop.
var screen_name: String = "title"

# Per-frame button rects for hit-testing.
var _btns: Array = []

# --- Animated transient state ---
var _banner_text: String = ""
var _banner_sub: String = ""
var _banner_color: Color = GOLD
var _banner_timer: float = 0.0
# Point 223: 3-2-1 ghost countdown shown on resume after blur.
var _resume_countdown: float = 0.0
var _banner_duration: float = 2.4

var _hint_text: String = ""
var _hint_timer: float = 0.0
var _hint_duration: float = 3.0

# Toasts: array of {title, desc, color, icon, timer, duration, x_offset}
var _toasts: Array = []
const TOAST_MAX: int = 2  # Point 308: toast queue max 2.
const TOAST_DURATION: float = 3.8

# Ad busy blocker.
var _ad_busy: bool = false
# Point 187: sunset wipe alpha — set by main.gd during room transitions, drawn as full-screen overlay.
var _wipe_alpha: float = 0.0
# Point 270: daily mutator text shown on the title chip (one UTC-day room rule).
var _daily_mutator_text: String = ""

# Last chosen hover card index (draft).
var _hover_card: int = -1
# Point 142: coach mark state.
var _coach_drag_visible: bool = false
var _coach_release_visible: bool = false
var _coach_bounce_visible: bool = false
var _coach_mark_timer: float = 0.0

# Point 146: daily bonus chest state on title.
var _daily_bonus_visible: bool = false
var _daily_bonus_coins: int = 0

# Point 148: newcomer menu — limited mode set.
var _title_limited: bool = false

var _muted: bool = false
var _ghost: bool = false
var _shake: bool = false
var _flash: bool = false
var _dots: bool = false
var _payout_text: String = ""
var _title_best_score: int = 0
var _title_coins: int = 0
var _title_daily_best: int = 0
var _title_daily_key: String = ""
var _title_endless_unlocked: bool = false
var _title_endless_best: int = 0
var _title_version: String = ""
var _title_daily_streak: int = 0
# Point 101: next-room teaser on the draft screen.
var _next_name: String = ""
var _teaser_kind: String = ""
# Point 122: continue card offer on title.
var _title_continue_room: int = 0
var _title_continue_mode: String = ""
# Point 124: weekly challenge card on title.
var _title_weekly_best: int = 0
var _title_weekly_days_left: int = 0
# Point 121: funnel counters for the hidden debug readout (long-press version).
var _funnel_start: int = 0
var _funnel_first_flick: int = 0
var _funnel_room1_clear: int = 0
var _funnel_reached_60s: int = 0
var _funnel_sessions: int = 0
# Point 121: debug readout long-press state on title.
var _debug_readout: bool = false
var _debug_press: bool = false
var _debug_press_t: float = 0.0
var _debug_rect: Rect2 = Rect2()
# Point 138: 7-day comeback streak calendar on title.
var _title_comeback_days: int = 0
var _title_last_award_day: int = 0
# Point 139: mode-card play counts + NEW dot if unplayed today.
var _title_mode_play_counts: Dictionary = {}
var _title_mode_unplayed_today: Dictionary = {}
# Point 123: mastery stars on the progress map dots.
var _map_room_stars: Dictionary = {}
var _map_total_stars: int = 0
# Point 162: perfect rooms (gold star on cleared map dots).
var _map_room_perfects: Dictionary = {}
# Point 128: undo button on the gameplay HUD.
var _undo_available: bool = false
# Point 126/127: pause toggle mirrors.
# Point 128: index of the undo button in _btns (set by show_gameplay).
var _undo_btn_idx: int = -1
# Point 204: bank-or-risk combo button index + enabled state.
var _bank_btn_idx: int = -1
var _bank_available: bool = false
var _motion: bool = false
var _high_contrast: bool = false
var _haptics: bool = false
# Point 276/277/278: back-reference to main.gd's NVSaveData (assigned by main.gd _ready after load).
var save: NVSaveData
# Point 102: session goal text shown on title / pause screens.
var _title_session_goal: String = ""
var _pause_session_goal: String = ""
# Point 280: current goals + bests shown on the pause screen.
var _pause_goals: Array = []
var _pause_best_score: int = 0
var _pause_room_best: int = 0
# Point 120: comeback chest coins awarded on the next-day title screen.
var _title_comeback_coins: int = 0
# Map screen (point 85).
var _map_best_room: int = 0
var _map_endless: bool = false
var _slow_mo: bool = false
# Game-over celebration (point 88).
var _over_new_best: bool = false
var _celebrate_timer: float = 0.0
# Point 163: revive offer countdown (seconds left).
var _revive_left: float = 0.0
var _revive_btn_rect: Rect2 = Rect2()
# Point 169: touch sensitivity slider state.
var _sens: float = 1.0
var _sens_drag: bool = false
var _sens_track: Rect2 = Rect2()
var _sens_label_rect: Rect2 = Rect2()
# Point 250: screen shake slider (0-100%), persisted via save.shake_level.
var _shake_level: float = 70.0
var _shake_drag: bool = false
var _shake_track: Rect2 = Rect2()
# Draft cards cached for frame-stable drawing.
var _draft_choices: Array = []
# Point 203: modifier pick-1-of-2 choice screen (shown by main.gd every 3rd run).
var _choice_a: Dictionary = {}
var _choice_b: Dictionary = {}
# Shop data cache for frame-stable drawing.
var _shop: Dictionary = {}
# Point 233: scarf collection screen cache.
var _scarf_skins: Array = []
var _scarf_coins: int = 0
var _scarf_equipped: String = ""

# --- Screen lifecycle ---

func show_title(data: Dictionary = {}) -> void:
	screen_name = "title"
	clear_btns()
	_btns.clear()
	var cx: float = CENTER_X
	var cy: float = CENTER_Y - 20.0
	# Title data (per-mode bests shown on the mode cards).
	_title_best_score = data.has("best_score") and int(data["best_score"]) or 0
	_title_coins = data.has("coins") and int(data["coins"]) or 0
	_title_daily_best = data.has("daily_best") and int(data["daily_best"]) or 0
	_title_daily_key = data.has("daily_key") and String(data["daily_key"]) or ""
	_title_endless_unlocked = data.has("endless_unlocked") and data.endless_unlocked
	_title_endless_best = data.has("endless_best") and int(data["endless_best"]) or 0
	_title_version = String(data.has("version") and data["version"] or "")
	_title_daily_streak = int(data.has("daily_streak") and data["daily_streak"] or 0)
	_title_session_goal = data.has("session_goal") and String(data["session_goal"]) or ""
	_title_comeback_coins = data.has("comeback_coins") and int(data["comeback_coins"]) or 0
	_title_daily_top5 = data.has("daily_top5") and data.daily_top5 or []
	_title_daily_top5_date = data.has("daily_top5_date") and String(data["daily_top5_date"]) or ""
	_muted = data.has("muted") and data.muted
	# Point 122: continue card offer.
	_title_continue_room = data.has("continue_room") and int(data["continue_room"]) or 0
	_title_continue_mode = data.has("continue_mode") and String(data["continue_mode"]) or ""
	# Point 124: weekly challenge card.
	_title_weekly_best = data.has("weekly_best") and int(data["weekly_best"]) or 0
	_title_weekly_days_left = data.has("weekly_days_left") and int(data["weekly_days_left"]) or 0
	# Point 121: funnel counters for the hidden debug readout (long-press version).
	_funnel_start = data.has("funnel_start") and int(data["funnel_start"]) or 0
	_funnel_first_flick = data.has("funnel_first_flick") and int(data["funnel_first_flick"]) or 0
	_funnel_room1_clear = data.has("funnel_room1_clear") and int(data["funnel_room1_clear"]) or 0
	_funnel_reached_60s = data.has("funnel_reached_60s") and int(data["funnel_reached_60s"]) or 0
	_funnel_sessions = data.has("funnel_sessions") and int(data["funnel_sessions"]) or 0
	# Point 138: 7-day comeback streak calendar.
	_title_comeback_days = data.has("comeback_days_since_last") and int(data["comeback_days_since_last"]) or 0
	_title_last_award_day = data.has("last_comeback_award_day") and int(data["last_comeback_award_day"]) or 0
	# Point 139: mode-card play counts + NEW dot if unplayed today.
	_title_mode_play_counts = data.has("mode_play_counts") and data.mode_play_counts or {}
	_title_mode_unplayed_today = data.has("mode_unplayed_today") and data.mode_unplayed_today or {}
	# Point 236: weekly goals — shown on the title card.
	_title_weekly_goals = data.has("weekly_goals") and data.weekly_goals or []
	# Point 144: first-session goal completion.
	_title_first_clear_done = data.has("session_goal_clear_room1") and data.session_goal_clear_room1
	# Point 145: weekly challenge progress.
	_title_weekly_goal = data.has("weekly_challenge_goal") and String(data["weekly_challenge_goal"]) or "25 wall bounces"
	_title_weekly_progress = data.has("weekly_challenge_progress") and int(data["weekly_challenge_progress"]) or 0
	_title_weekly_awarded = data.has("weekly_challenge_awarded") and data.weekly_challenge_awarded
	# Point 146: daily bonus chest.
	_title_daily_bonus_visible = data.has("daily_bonus_visible") and data.daily_bonus_visible
	_title_daily_bonus_coins = data.has("daily_bonus_coins") and int(data["daily_bonus_coins"]) or 0
	# Point 148: newcomer menu — until first clear, limit title modes.
	_title_limited = data.has("title_limited") and data.title_limited
	# Four big mode cards (points 83/124): Rooms / Endless / Daily Seed / Weekly.
	var card_w: float = 260.0
	var card_h: float = 240.0
	var gap: float = 40.0
	var total_w: float = card_w * 4.0 + gap * 3.0
	var start_x: float = (1280.0 - total_w) / 2.0
	var card_y: float = cy + 30.0
	var _today: String = NVConfig.daily_seed_string()
	# Point 139: mode-card bests + play counts + NEW dot if unplayed today.
	var _room_count: int = int(_title_mode_play_counts.get("rooms", 0))
	var _endless_count: int = int(_title_mode_play_counts.get("endless", 0))
	var _daily_count: int = int(_title_mode_play_counts.get("daily", 0))
	var _weekly_count: int = int(_title_mode_play_counts.get("weekly", 0))
	var _room_new: bool = not (_title_mode_unplayed_today.has(_today) and _title_mode_unplayed_today[_today].has("rooms"))
	var _endless_new: bool = not (_title_mode_unplayed_today.has(_today) and _title_mode_unplayed_today[_today].has("endless"))
	var _daily_new: bool = not (_title_mode_unplayed_today.has(_today) and _title_mode_unplayed_today[_today].has("daily"))
	var _weekly_new: bool = not (_title_mode_unplayed_today.has(_today) and _title_mode_unplayed_today[_today].has("weekly"))
	# Point 148: newcomer menu — until first clear, only Play + Daily + mute.
	if _title_limited:
		add_btn(start_x, card_y, card_w, card_h, "ROOMS %d%s" % [_room_count, _room_new and " NEW" or ""], play_pressed)
		add_btn(start_x + (card_w + gap) * 2.0, card_y, card_w, card_h, "DAILY SEED %d%s" % [_daily_count, _daily_new and " NEW" or ""], daily_pressed)
	else:
		add_btn(start_x, card_y, card_w, card_h, "ROOMS %d%s" % [_room_count, _room_new and " NEW" or ""], play_pressed)
		add_btn(start_x + (card_w + gap), card_y, card_w, card_h, "ENDLESS %d%s" % [_endless_count, _endless_new and " NEW" or ""], endless_pressed)
		add_btn(start_x + (card_w + gap) * 2.0, card_y, card_w, card_h, "DAILY SEED %d%s" % [_daily_count, _daily_new and " NEW" or ""], daily_pressed)
		# Point 189: copy daily seed share text to the clipboard.
		add_btn(start_x + (card_w + gap) * 2.0 + card_w - 52.0, card_y + 12.0, 48.0, 44.0, "COPY", daily_seed_pressed)
		add_btn(start_x + (card_w + gap) * 3.0, card_y, card_w, card_h, "WEEKLY %d%s" % [_weekly_count, _weekly_new and " NEW" or ""], weekly_pressed)
	# Progress map (point 85).
	add_btn(SAFE_LEFT, card_y + card_h + 8.0, 100.0, 44.0, "MAP", map_pressed)
		# Point 233: scarf collection page.
		add_btn(SAFE_LEFT, card_y + card_h + 58.0, 100.0, 44.0, "SCARVES", scarf_pressed)
	# Point 122: continue card — one-tap resume of a quit run.
	if _title_continue_room > 0:
		add_btn(cx - 200.0, card_y + card_h + 8.0, 400.0, 44.0, "CONTINUE - ROOM %d" % [_title_continue_room], continue_pressed)
	# Point 146: daily bonus chest — once per day, tap to open.
	if _title_daily_bonus_visible:
		add_btn(cx - 110.0, card_y + card_h + 60.0, 220.0, 52.0, "DAILY BONUS +%dc" % [_title_daily_bonus_coins], daily_bonus_pressed)
	# Mute button (top right).
	add_btn(SAFE_RIGHT - 56.0, SAFE_TOP + 6.0, 48.0, 48.0, muted_icon(_muted), mute_pressed)

func show_gameplay() -> void:
	screen_name = "gameplay"
	clear_btns()
	add_btn(SAFE_RIGHT - 110.0, SAFE_TOP + 8.0, 100.0, 44.0, "PAUSE", pause_pressed)
	add_btn(SAFE_RIGHT - 56.0, SAFE_TOP + 8.0, 48.0, 44.0, muted_icon(_muted), mute_pressed)
	# Point 128: undo last flick — once per room, costs the 3rd mastery star.
	# Live only while this room's pre-flick snapshot exists (dead otherwise).
	_undo_btn_idx = _btns.size()
	add_btn(SAFE_LEFT, 664.0, 110.0, 44.0, "UNDO", undo_pressed)
	# Point 204: bank-or-risk combo — lock bonus coins before a wipeout.
	# Enabled via set_bank_available() when the combo reaches x5. Starts dead.
	_bank_btn_idx = _btns.size()
	add_btn(SAFE_LEFT, 108.0, 110.0, 44.0, "BANK", bank_pressed)
	set_bank_available(false)

func set_hud(hud: Dictionary) -> void:
	# Update HUD labels. Called from main.gd each frame; labels drawn in _draw().
	# hud keys: room, rooms_total, flicks, flick_max, score, style_mult, style_t,
	#   coins, best_score, time, touch_mode, muted, daily, hint_active
	_hud = hud
	# Point 96: keep the HUD mute button label in sync with audio state so
	# touch players see the current mute status (M key also toggles it).
	var muted: bool = hud.has("muted") and hud.muted
	if muted != _muted:
		_muted = muted
		if screen_name == "gameplay":
			for b in _btns:
				if b.has("label") and (String(b.label) == "SOUND" or String(b.label) == "MUTE"):
					b.label = muted_icon(_muted)
					break

# Point 128: enable/disable the undo button once a pre-flick snapshot exists.
func set_undo_available(available: bool) -> void:
	_undo_available = bool(available)
	if _undo_btn_idx >= 0 and _undo_btn_idx < _btns.size():
		var b: Dictionary = _btns[_undo_btn_idx]
		b.dead = not available
		b.label = available and "UNDO" or "UNDO --"

# Point 204: enable/disable the on-screen BANK button when the combo reaches x5.
func set_bank_available(available: bool) -> void:
	_bank_available = bool(available)
	if _bank_btn_idx >= 0 and _bank_btn_idx < _btns.size():
		var b: Dictionary = _btns[_bank_btn_idx]
		b.dead = not available
		b.label = available and "BANK" or "BANK --"

# Point 203: show a pick-1-of-2 modifier choice screen (pauses the timer in main.gd).
func show_modifier_choice(a: Dictionary, b: Dictionary) -> void:
	screen_name = "modifier"
	clear_btns()
	_choice_a = a.duplicate()
	_choice_b = b.duplicate()
	var card_w: float = 500.0
	var card_h: float = 250.0
	var gap: float = 40.0
	var total_w: float = card_w * 2.0 + gap
	var start_x: float = (1280.0 - total_w) / 2.0
	var cy: float = CENTER_Y - 30.0
	var _a_name: String = String(_choice_a.has("name") and _choice_a.name or "MODIFIER A")
	var _b_name: String = String(_choice_b.has("name") and _choice_b.name or "MODIFIER B")
	add_btn(start_x, cy, card_w, card_h, _a_name, Callable(self, "_on_modifier_chosen_a").bind(_choice_a.has("id") and String(_choice_a.id) or ""))
	add_btn(start_x + card_w + gap, cy, card_w, card_h, _b_name, Callable(self, "_on_modifier_chosen_b").bind(_choice_b.has("id") and String(_choice_b.id) or ""))
	var _back_x: float = SAFE_LEFT
	add_btn(_back_x, 664.0, 110.0, 44.0, "SKIP", Callable(self, "_on_modifier_chosen_skip"))

var _hud: Dictionary = {}

# Point 203: modifier choice handlers — emit the chosen id so main.gd applies it one run only.
func _on_modifier_chosen_a(id: String) -> void:
	modifier_chosen.emit(id)

func _on_modifier_chosen_b(id: String) -> void:
	modifier_chosen.emit(id)

# Point 203: skip the offer — no modifier, run proceeds normally.
func _on_modifier_chosen_skip() -> void:
	modifier_chosen.emit("")

# Point 203: draw the modifier pick-1-of-2 choice screen.
func _draw_modifier(sz: Vector2) -> void:
	var cx: float = CENTER_X
	draw_text("CHOOSE ONE MODIFIER", GOLD, 34.0, Vector2(cx, 150.0), center=true)
	draw_text("One free modifier for the NEXT run only.", DIM, 20.0, Vector2(cx, 186.0), center=true)
	var card_w: float = 500.0
	var gap: float = 40.0
	var total_w: float = card_w * 2.0 + gap
	var start_x: float = (1280.0 - total_w) / 2.0
	var cy: float = CENTER_Y + 60.0
	var _ax: float = start_x
	draw_rect(Rect2(_ax, cy - 90.0, card_w, 200.0), PANEL, true, 10.0)
	var _ac: Color = CYAN
	if _choice_a.has("color"):
		_ac = _choice_a["color"]
	draw_rect(Rect2(_ax, cy - 90.0, card_w, 200.0), _ac, false, 2.0)
	draw_text(String(_choice_a.has("name") and _choice_a.name or "A"), TEXT, 28.0, Vector2(_ax + card_w * 0.5, cy - 50.0), center=true)
	draw_text(String(_choice_a.has("desc") and _choice_a.desc or ""), DIM, 18.0, Vector2(_ax + card_w * 0.5, cy - 10.0), center=true)
	var _bx: float = start_x + card_w + gap
	draw_rect(Rect2(_bx, cy - 90.0, card_w, 200.0), PANEL, true, 10.0)
	var _bc: Color = CYAN
	if _choice_b.has("color"):
		_bc = _choice_b["color"]
	draw_rect(Rect2(_bx, cy - 90.0, card_w, 200.0), _bc, false, 2.0)
	draw_text(String(_choice_b.has("name") and _choice_b.name or "B"), TEXT, 28.0, Vector2(_bx + card_w * 0.5, cy - 50.0), center=true)
	draw_text(String(_choice_b.has("desc") and _choice_b.desc or ""), DIM, 18.0, Vector2(_bx + card_w * 0.5, cy - 10.0), center=true)

var _last_over_data: Dictionary = {}
# Point 105: room variety tags for the progress map dots.
var _map_tags: Array = []
# Point 106: ghost best time for the current room (shown on the draft screen).
var _draft_ghost_best: float = 0.0
# Point 109: ad-break countdown state shown on the draft screen.
var _draft_ad_countdown: float = 0.0
var _draft_ad_skippable: bool = false
# Point 129: pace split — room timer vs best clear time, shown on draft.
var _pace_split_text: String = ""
var _pace_split_color: Color = NVConfig.COLORS.gold
# Point 110: exit survey shown on the game-over screen.
var _survey_pending: bool = false

func show_draft(choices: Array, room: int, payout_text: String, can_reroll: bool, next_name: String = "", teaser_kind: String = "", ghost_best: float = 0.0, ad_countdown: float = 0.0, ad_skippable: bool = false, pace_text: String = "", pace_color: Color = NVConfig.COLORS.gold) -> void:
	screen_name = "draft"
	_payout_text = payout_text
	clear_btns()
	_draft_choices = choices.duplicate()
	_next_name = next_name
	_teaser_kind = teaser_kind
	_draft_ghost_best = ghost_best
	_draft_ad_countdown = ad_countdown
	_draft_ad_skippable = ad_skippable
	# Point 129: pace split at exit — room timer vs best clear time.
	_pace_split_text = pace_text
	_pace_split_color = pace_color
	var cx: float = CENTER_X
	var card_w: float = 280.0
	var card_h: float = 400.0
	var gap: float = 24.0
	var count: float = float(choices.size())
	var total_w: float = card_w * count + gap * (count - 1.0)
	var start_x: float = (1280.0 - total_w) / 2.0
	for i in range(choices.size()):
		var x: float = start_x + (card_w + gap) * float(i)
		var choice: Dictionary = choices[i]
		var label: String = String(choice["name"]) if choice.has("name") else "CARD"
		add_card(x, 150.0, card_w, card_h, label, true, i)
		# Reroll hint above first card.
		if i == 0 and can_reroll:
			add_btn(x + card_w - 56.0, 100.0, 48.0, 44.0, "RR", reroll_pressed)
	# Reroll button (primary, bottom center).
	if can_reroll:
		add_btn(cx - 120.0, 620.0, 240.0, 56.0, "REROLL", reroll_pressed)
	# Point 101: NEXT button — one tap starts the next room.
	# Point 109: ad-break countdown — label shows the wait until skippable.
	var next_label: String = "NEXT ROOM"
	if _draft_ad_countdown > 0.0:
		next_label = "NEXT ROOM IN %d" % [int(ceilf(_draft_ad_countdown))]
	add_btn(cx + 20.0, 620.0, 220.0, 60.0, next_label, next_pressed)

func hide_draft() -> void:
	screen_name = "gameplay"
	clear_btns()
	_hover_card = -1

func show_game_over(data: Dictionary) -> void:
	screen_name = "gameover"
	clear_btns()
	_revive_btn_rect = Rect2()
	_last_over_data = data
	var is_new_best: bool = data.has("is_new_best") and data.is_new_best
	_over_new_best = is_new_best
	var revive: bool = data.has("revive") and data.revive
	# Point 110: exit survey — one tap on the game-over screen (non-revive path).
	_survey_pending = not revive and not (data.has("exit_survey") and data.exit_survey != "")
	var cx: float = CENTER_X
	var cy: float = CENTER_Y - 60.0
	var stats_y: float = cy + 20.0
	var by: float = stats_y + 176.0   # below the 1-glance result card
	if revive:
		# Point 163: revive offer — cost shown up front, countdown ring, decline button equal size.
		_revive_left = 10.0
		add_btn(cx - 260.0, by, 200.0, 60.0, "PLAY AGAIN", retry_pressed)
		add_btn(cx + 60.0, by, 200.0, 60.0, "REVIVE %dc" % [data.has("revive_cost") and int(data.revive_cost) or 50], revive_pressed)
		_revive_btn_rect = Rect2(cx + 60.0, by, 200.0, 60.0)
	else:
		if _survey_pending:
			var sw: float = 140.0
			var sx: float = cx - (sw * 1.5 + 8.0)
			add_btn(sx, by, sw, 52.0, "😄 FUN", Callable(self, "_on_exit_survey").bind("fun"))
			add_btn(sx + (sw + 16.0), by, sw, 52.0, "😐 OK", Callable(self, "_on_exit_survey").bind("ok"))
			add_btn(sx + (sw + 16.0) * 2.0, by, sw, 52.0, "😞 CONFUSING", Callable(self, "_on_exit_survey").bind("confusing"))
		else:
			# Point 225: one big RETRY — the primary action on the result screen.
			add_btn(cx - 140.0, by, 280.0, 66.0, "RETRY", retry_pressed)
	var _oy: float = by + 82.0
	if data.has("continue_ok") and data.continue_ok:
		add_btn(cx - 130.0, _oy, 260.0, 60.0, "CONTINUE (AD)", run_continue_pressed)
		_oy += 76.0
	add_btn(cx - 110.0, _oy, 220.0, 52.0, "SHOP", shop_pressed)
	add_btn(cx - 110.0, _oy + 64.0, 220.0, 52.0, "TITLE", title_pressed)
	# Point 137/208: rewarded double-coins button — once per run, supported-guarded.
	var _dy: float = _oy + 140.0
	if data.has("double_coins_ok") and data.double_coins_ok:
		add_btn(cx - 110.0, _dy, 220.0, 52.0, "DOUBLE COINS", double_coins_pressed)
		_dy += 64.0
	# Point 158: share score — copy seed+score to clipboard.
	add_btn(cx - 110.0, _dy, 220.0, 52.0, "SHARE SCORE", share_pressed)

func show_pause(data: Dictionary = {}) -> void:
	screen_name = "pause"
	clear_btns()
	var cx: float = CENTER_X
	var cy: float = CENTER_Y
	_muted = data.has("muted") and data.muted
	_pause_session_goal = data.has("session_goal") and String(data["session_goal"]) or ""
	_ghost = data.has("ghost") and data.ghost
	_slow_mo = data.has("slow_mo") and data.slow_mo
	# Point 169: load saved touch sensitivity.
	_sens = save.touch_sensitivity
	add_btn(cx - 130.0, cy - 20.0, 260.0, 60.0, "RESUME", resume_pressed)
	add_btn(cx - 130.0, cy + 52.0, 260.0, 60.0, "RESTART RUN", retry_pressed)
	add_btn(cx - 130.0, cy + 124.0, 260.0, 60.0, "QUIT TO TITLE", title_pressed)
	add_btn(cx - 170.0, cy + 196.0, 160.0, 52.0, muted and "UNMUTE" or "MUTE", mute_pressed)
	add_btn(cx + 10.0, cy + 196.0, 160.0, 52.0, _ghost and "GHOST: ON" or "GHOST: OFF", ghost_pressed)
	_shake = data.has("reduce_shake") and data.reduce_shake
	_flash = data.has("reduce_flash") and data.reduce_flash
	_dots = data.has("larger_aim_dots") and data.larger_aim_dots
	_grain = data.has("film_grain") and data.film_grain
	_motion = data.has("reduce_motion") and data.reduce_motion
	_high_contrast = data.has("high_contrast") and data.high_contrast
	_haptics = data.has("haptics") and data.haptics
	_large_text = data.has("large_text") and data.large_text
	_pause_goals = data.has("goals") and data["goals"] or []
	_pause_best_score = data.has("best_score") and data["best_score"] or 0
	_pause_room_best = data.has("room_best") and data["room_best"] or 0
	_shake_level = float(save.shake_level)
	var row: float = cy + 256.0
	var rw: float = 140.0
	var rgap: float = 10.0
	var rstart: float = cx - (rw * 2.0 + rgap * 2.0)
	add_btn(rstart, row, rw, 52.0, _shake and "SHAKE: ON" or "SHAKE: OFF", shake_pressed)
	add_btn(rstart + (rw + rgap), row, rw, 52.0, _flash and "FLASH: ON" or "FLASH: OFF", flash_pressed)
	add_btn(rstart + (rw + rgap) * 2.0, row, rw, 52.0, _dots and "DOTS: ON" or "DOTS: OFF", dots_pressed)
	add_btn(rstart + (rw + rgap) * 3.0, row, rw, 52.0, _grain and "GRAIN: ON" or "GRAIN: OFF", grain_pressed)
	# Point 89: slow-mo aim assist — shown only when an offer is active,
	# never forced; opt-in via this button or the S key.
	if data.has("slow_mo_offered") and data.slow_mo_offered:
		add_btn(rstart + (rw + rgap) * 4.0, row, rw, 52.0, _slow_mo and "SLOW-MO: ON" or "SLOW-MO: OFF", slow_mo_pressed)
	# Point 126/127: reduced-motion / haptics toggles (persisted, no-op desktop for haptics).
	var row2: float = row + 60.0
	add_btn(rstart, row2, rw, 52.0, _motion and "MOTION: ON" or "MOTION: OFF", motion_pressed)
	add_btn(rstart + (rw + rgap), row2, rw, 52.0, _high_contrast and "HC: ON" or "HC: OFF", high_contrast_pressed)
	add_btn(rstart + (rw + rgap) * 2.0, row2, rw, 52.0, _haptics and "HAPTICS: ON" or "HAPTICS: OFF", haptics_pressed)
	add_btn(rstart + (rw + rgap) * 3.0, row2, rw, 52.0, _large_text and "LARGE TEXT: ON" or "LARGE TEXT: OFF", large_text_pressed)
	# Point 132: rewarded hint/extra-flick opt-in — supported-guarded, max 2/session.
	var _hint_btn: bool = data.has("hint_available") and data.hint_available
	if _hint_btn:
		add_btn(rstart + (rw + rgap) * 4.0, row2, rw, 52.0, "HINT", hint_pressed)
	# Point 169: touch sensitivity slider row.
	var sens_row: float = row2 + 76.0
	_sens_track = Rect2(cx - 200.0, sens_row, 400.0, 10.0)
	add_btn(cx - 260.0, sens_row - 8.0, 120.0, 44.0, "SENSITIVITY", _noop)
	add_btn(cx + 140.0, sens_row - 8.0, 120.0, 44.0, "%d%%" % [int(_sens * 100.0)], _noop)
	# Point 178: tutorial skip / replay — toggles save.tutorial_seen.
	add_btn(cx + 270.0, sens_row - 8.0, 140.0, 44.0, save.tutorial_seen and "TUTORIAL: OFF" or "TUTORIAL: ON", Callable(self, "_toggle_tutorial"))
	# Point 250: screen shake slider row (0-100%).
	var shake_row: float = sens_row + 40.0
	_shake_track = Rect2(cx - 200.0, shake_row, 400.0, 10.0)
	add_btn(cx - 260.0, shake_row - 8.0, 120.0, 44.0, "SCREEN SHAKE", _noop)
	add_btn(cx + 140.0, shake_row - 8.0, 120.0, 44.0, "%d%%" % [int(_shake_level)], _noop)
	# Point 170: backup export / import via clipboard code string.
	add_btn(cx - 130.0, sens_row + 40.0, 260.0, 52.0, "EXPORT SAVE", Callable(self, "emit_signal").bind("backup_export_pressed"))
	add_btn(cx - 130.0, sens_row + 104.0, 260.0, 52.0, "IMPORT SAVE", Callable(self, "emit_signal").bind("backup_import_pressed"))

func hide_pause() -> void:
	screen_name = "gameplay"
	clear_btns()


# Point 85: progress map — cleared dots replay, the next dot continues,
# locked dots show the goal and cannot be started.
func show_map(data: Dictionary = {}) -> void:
	screen_name = "map"
	clear_btns()
	_map_best_room = int(data.has("best_room") and data["best_room"] or 0)
	_map_endless = bool(data.has("endless_unlocked") and data["endless_unlocked"])
	_map_tags = data.has("room_tags") and data.room_tags or []
	_map_room_stars = data.has("room_stars") and data.room_stars or {}
	_map_room_perfects = data.has("room_perfects") and data.room_perfects or {}
	_map_total_stars = int(data.has("total_stars") and data["total_stars"] or 0)
	var cx: float = CENTER_X
	add_btn(cx - 60.0, 662.0, 120.0, 46.0, "BACK", title_pressed)
	var dot: float = 26.0
	var step: float = 144.0
	var start_x: float = cx - step * 3.5
	var y: float = 306.0
	for i in range(1, 9):
		var x: float = start_x + step * float(i - 1)
		var cleared: bool = i <= _map_best_room
		var current: bool = (not cleared) and i == _map_best_room + 1 and _map_best_room < 8
		if cleared or current:
			_btns.append({"rect": Rect2(x - dot - 6.0, y - dot - 6.0, dot * 2.0 + 12.0, dot * 2.0 + 12.0), "label": "", "on_press": Callable(self, "_on_map_tapped").bind(i), "dead": false, "map_dot": true})

func _on_map_tapped(room: int) -> void:
	map_replay.emit(room)


func show_shop(data: Dictionary = {}) -> void:
	screen_name = "shop"
	clear_btns()
	_shop = data
	_update_shop_cached()

func update_shop(data: Dictionary) -> void:
	if screen_name != "shop":
		return
	_shop = data
	_update_shop_cached()

func _update_shop_cached() -> void:
	clear_btns()
	var cx: float = CENTER_X
	var coins: int = _shop.has("coins") and int(_shop.coins) or 0
	var tab: String = _shop.has("tab") ? String(_shop.tab) : "upgrades"
	# Tabs: the selected tab keeps its own callable (harmless re-apply) so it is
	# drawn as active instead of dead.
	var ty: float = 168.0
	var ux: float = cx - 150.0
	var sx: float = cx + 10.0
	var selected_up: bool = tab == "upgrades"
	add_btn(ux - 70.0, ty, 140.0, 46.0, "UPGRADES", Callable(self, "_update_shop_tab").bind(coins, "upgrades"), selected_up)
	add_btn(sx - 70.0, ty, 140.0, 46.0, "SKINS", Callable(self, "_update_shop_tab").bind(coins, "skins"), not selected_up)
	# Items.
	var iy: float = 236.0
	var ih: float = 100.0
	var gap: float = 18.0
	if tab == "upgrades":
		var items: Array = _shop.has("items") and _shop.items or []
		for i in range(items.size()):
			var item: Dictionary = items[i]
			var x: float = 24.0 + float(i) * 172.0
			var level: int = item.has("level") and int(item["level"]) or 0
			var max_level: int = item.has("max_level") and int(item["max_level"]) or 0
			var cost: int = item.has("cost") and int(item["cost"]) or 0
			var affordable: bool = item.has("affordable") and item["affordable"] or false
			var maxed: bool = item.has("maxed") and item["maxed"] or false
			var name: String = item.has("name") and String(item["name"]) or "Upgrade"
			var desc: String = item.has("desc") and String(item["desc"]) or ""
			add_shop_item(x, iy, 160.0, ih, name, desc, level, max_level, cost, affordable, maxed,
				Callable(self, "_on_shop_buy").bind(item.has("id") and String(item["id"]) or ""), affordable and not maxed)
			x += 172.0 + gap
	else:
		var skins: Array = _shop.has("skins") and _shop.skins or []
		for i in range(skins.size()):
			var skin: Dictionary = skins[i]
			var x: float = 24.0 + float(i) * 172.0
			var name: String = skin.has("name") and String(skin["name"]) or "Skin"
			var desc: String = skin.has("desc") and String(skin["desc"]) or ""
			var cost: int = skin.has("cost") and int(skin["cost"]) or 0
			var owned: bool = skin.has("owned") and skin["owned"] or false
			var equipped: bool = skin.has("equipped") and skin["equipped"] or false
			var affordable: bool = skin.has("affordable") and skin["affordable"] or false
			add_shop_item(x, iy, 160.0, ih, name, desc, owned and 1 or 0, 1, cost, affordable, not owned,
				owned and (equipped and null or Callable(self, "_on_shop_equip_skin").bind(skin.has("id") and String(skin["id"]) or "")) or Callable(self, "_on_shop_unlock_skin").bind(skin.has("id") and String(skin["id"]) or ""),
				affordable or owned)
			x += 172.0 + gap
	# Back button.
	add_btn(cx - 60.0, iy + ih + 24.0, 120.0, 46.0, "BACK", Callable(self, "hide_shop"))

func _update_shop_tab(coins: int, tab: String) -> void:
	update_shop({"coins": coins, "tab": tab})

func hide_shop() -> void:
	screen_name = "gameplay"
	clear_btns()

# Point 233: scarf collection page — grid of scarves; locked ones show the
# unlock condition with a progress bar; one tap equips (unlocks if affordable).
func show_scarf_collection(data: Dictionary = {}) -> void:
	screen_name = "scarf"
	clear_btns()
	_scarf_skins = data.has("skins") and data.skins or []
	_scarf_coins = int(data.has("coins") and data.coins or 0)
	_scarf_equipped = String(data.has("equipped") and data.equipped or "")
	var cx: float = CENTER_X
	add_btn(cx - 60.0, 662.0, 120.0, 46.0, "BACK", title_pressed)
	# One button per scarf: recorded for hit-testing, drawn by _draw_scarf.
	var i: int = 0
	var card_w: float = 200.0
	var gap: float = 30.0
	var count: int = max(1, _scarf_skins.size())
	var total_w: float = card_w * float(count) + gap * float(count - 1)
	var start_x: float = (1280.0 - total_w) * 0.5
	while i < _scarf_skins.size():
		var x: float = start_x + float(i) * (card_w + gap)
		add_btn(x, 150.0, card_w, 220.0, "", Callable(self, "_on_scarf_tapped").bind(String(_scarf_skins[i].has("id") and _scarf_skins[i].id or "")))
		var b: Dictionary = _btns[_btns.size() - 1]
		b.scarf_item = true
		i += 1

func _on_scarf_tapped(skin_id: String) -> void:
	var skin: Dictionary = {}
	for s in _scarf_skins:
		if String(s.has("id") and s.id or "") == skin_id:
			skin = s
			break
	var owned: bool = skin.has("owned") and skin["owned"]
	var equipped: bool = skin.has("equipped") and skin["equipped"]
	var affordable: bool = skin.has("affordable") and skin["affordable"]
	if owned and not equipped:
		shop_equip_skin.emit(skin_id)
	elif not owned and affordable:
		shop_unlock_skin.emit(skin_id)

func show_banner(text: String, color: Color = GOLD, sub: String = "", duration: float = 2.4) -> void:
	_banner_text = text
	_banner_sub = sub
	_banner_color = color
	_banner_timer = 0.0
	_banner_duration = duration

func get_banner_active() -> bool:
	# Point 116: main.gd consults this to let a tap skip the room-intro banner.
	return _banner_timer > 0.0 and _banner_text != ""

func dismiss_banner() -> void:
	# Point 116: tap-to-skip the room-intro banner.
	_banner_timer = 0.0
	_banner_text = ""

func show_hint(text: String, duration: float = 3.0) -> void:
	_hint_text = text
	_hint_timer = 0.0
	_hint_duration = duration

func push_toast(title: String, desc: String, color: Color = GOLD, icon: String = "trophy") -> void:
	if _toasts.size() >= TOAST_MAX:
		_toasts.remove_at(0)
	var offset: float = 0.0
	for t in _toasts:
		offset += 80.0
	_toasts.append({"title": title, "desc": desc, "color": color, "icon": icon, "timer": 0.0, "duration": TOAST_DURATION, "x": offset})

func set_ad_busy(busy: bool) -> void:
	_ad_busy = busy

# Point 187: set the room-transition wipe alpha (0.0–1.0) for the sunset curtain overlay.
func set_wipe_alpha(alpha: float) -> void:
	_wipe_alpha = clampf(alpha, 0.0, 1.0)

# Point 270: set the mutator shown on the title chip (UTC-day room rule).
func set_daily_mutator(text: String) -> void:
	var _map: Dictionary = {
		"low_gravity": "TODAY: LOW GRAVITY",
		"bouncy_walls": "TODAY: BOUNCY WALLS",
		"coin_rain": "TODAY: COIN RAIN",
	}
	_daily_mutator_text = _map.has(text) and String(_map[text]) or text

# Point 223: set the 3-2-1 resume countdown (seconds remaining, drawn on the pause screen).
func set_resume_countdown(seconds: float) -> void:
	_resume_countdown = clampf(seconds, 0.0, 3.0)

func get_screen() -> String:
	return screen_name

# --- Button helpers ---

func add_btn(x: float, y: float, w: float, h: float, label: String, on_press: Callable, selected: bool = false) -> void:
	# Buttons are always recorded so _draw_buttons can render them; null on_press
	# means a visible-but-locked control (e.g. a locked map dot) — never a dead link.
	var rect: Rect2 = Rect2(x, y, w, h)
	_btns.append({"rect": rect, "label": label, "on_press": on_press, "dead": on_press == null, "selected": selected})

func clear_btns() -> void:
	_btns.clear()

func add_card(x: float, y: float, w: float, h: float, label: String, affordable: bool, index: int) -> void:
	var rect: Rect2 = Rect2(x, y, w, h)
	_btns.append({"rect": rect, "label": label, "on_press": Callable(self, "_on_card_chosen").bind(index), "card": true, "index": index})

func add_shop_item(x: float, y: float, w: float, h: float, name: String, desc: String, level: int, max_level: int, cost: int, affordable: bool, maxed: bool, on_buy: Callable, can_act: bool) -> void:
	var rect: Rect2 = Rect2(x, y, w, h)
	_btns.append({"rect": rect, "label": name, "desc": desc, "level": level, "max_level": max_level, "cost": cost,
		"affordable": affordable, "maxed": maxed, "on_press": on_buy, "can_act": can_act, "shop_item": true})

# --- Muted icon (procedural) ---

func muted_icon(muted: bool) -> String:
	return muted and "MUTE" or "SOUND"

# --- Input ---

func _gui_input(event: InputEvent) -> void:
	if _ad_busy:
		return
	# Point 121: long-press the version line (0.6 s) to toggle the local funnel readout.
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		var pos: Vector2 = event.position
		if _debug_rect.has_point(pos):
			if event.pressed:
				_debug_press = true
				_debug_press_t = 0.0
			else:
				_debug_press = false
			return
	# Point 169: touch sensitivity slider drag (pause screen only).
	if screen_name == "pause" and _sens_track.has_no_area() == false:
		if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
			var pos: Vector2 = event.position
			if _sens_track.has_point(pos):
				if event.pressed:
					_sens_drag = true
					_set_sens_from_pointer(pos)
				else:
					_sens_drag = false
				return
		elif event is InputEventMouseMotion and _sens_drag:
			_set_sens_from_pointer(event.position)
			return
		# Point 250: screen shake slider drag (pause screen only).
		elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
			var pos: Vector2 = event.position
			if _shake_track.has_point(pos):
				if event.pressed:
					_shake_drag = true
					_set_shake_from_pointer(pos)
				else:
					_shake_drag = false
				return
		elif event is InputEventMouseMotion and _shake_drag:
			_set_shake_from_pointer(event.position)
			return
		elif event is InputEventScreenTouch:
			var pos: Vector2 = event.position
			if event.pressed:
				if _sens_track.has_point(pos):
					_sens_drag = true
					_set_sens_from_pointer(pos)
					return
			else:
				_sens_drag = false
				return
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		var pos: Vector2 = event.position
		for b in _btns:
			if b.has("rect") and b.rect.has_point(pos):
				var on_press: Callable = b.on_press
				if on_press != null:
					on_press.call()
				break
	elif event is InputEventScreenTouch and event.pressed:
		var pos: Vector2 = event.position
		for b in _btns:
			if b.has("rect") and b.rect.has_point(pos):
				var on_press: Callable = b.on_press
				if on_press != null:
					on_press.call()
				break

# Point 169: map pointer position on the sensitivity track to a value in [0.5, 2.0].
func _set_sens_from_pointer(pos: Vector2) -> void:
	var track: Rect2 = _sens_track
	if track.has_no_area():
		return
	var t: float = clampf((pos.x - track.position.x) / track.size.x, 0.0, 1.0)
	var value: float = lerpf(0.5, 2.0, t)
	if _sens != value:
		_sens = value
		save.touch_sensitivity = value
		touch_sensitivity_changed.emit(value)

# Point 250: map pointer position on the shake track to [0, 100] and persist.
func _set_shake_from_pointer(pos: Vector2) -> void:
	var track: Rect2 = _shake_track
	if track.has_no_area():
		return
	var t: float = clampf((pos.x - track.position.x) / track.size.x, 0.0, 1.0)
	var value: float = round(lerpf(0.0, 100.0, t))
	if _shake_level != value:
		_shake_level = value
		save.shake_level = int(value)
		save.save_data()

# Point 169: no-op placeholder for signal-bound buttons that need no action.
func _noop() -> void:
	pass

func _toggle_tutorial() -> void:
	save.tutorial_seen = not save.tutorial_seen
	save.save_data()

func _unhandled_key_input(event: InputEventKey) -> void:
	if not event.pressed or _ad_busy:
		return
	var kc: int = event.key_code
	if screen_name == "modifier":
		if kc == KEY_1:
			modifier_chosen.emit(_choice_a.has("id") and String(_choice_a.id) or "")
			return
		if kc == KEY_2:
			modifier_chosen.emit(_choice_b.has("id") and String(_choice_b.id) or "")
			return
		if kc == KEY_ESCAPE or kc == KEY_RETURN:
			modifier_chosen.emit("")
			return
	if screen_name == "scarf" and kc >= KEY_1 and kc <= KEY_5:
		var idx: int = kc - KEY_1
		if idx < _scarf_skins.size():
			_on_scarf_tapped(String(_scarf_skins[idx].has("id") and _scarf_skins[idx].id or ""))
		return
	if kc >= KEY_1 and kc <= KEY_4:
		var idx: int = kc - KEY_1
		emit_signal("card_chosen", idx)
	elif kc == KEY_ENTER or kc == KEY_RETURN:
		var s: String = screen_name
		if s == "title":
			emit_signal("play_pressed")
		elif s == "draft":
			emit_signal("card_chosen", 0)
		elif s == "gameover":
			emit_signal("retry_pressed")
	elif kc == KEY_N:
		if screen_name == "draft":
			emit_signal("next_pressed")
	elif kc == KEY_ESCAPE:
		var s: String = screen_name
		if s == "gameover":
			if _survey_pending:
				if kc == KEY_1:
					emit_signal("exit_survey", "fun")
				elif kc == KEY_2:
					emit_signal("exit_survey", "ok")
				elif kc == KEY_3:
					emit_signal("exit_survey", "confusing")
			elif kc == KEY_ENTER or kc == KEY_RETURN:
				emit_signal("retry_pressed")
			elif kc == KEY_ESCAPE:
				emit_signal("title_pressed")
		elif s == "pause":
			emit_signal("resume_pressed")
		elif s == "shop":
			emit_signal("shop_closed")
		elif s == "map":
			emit_signal("title_pressed")
		elif s == "scarf":
			emit_signal("title_pressed")
	elif kc == KEY_P:
		var s: String = screen_name
		if s == "gameplay":
			emit_signal("pause_pressed")
		elif s == "pause":
			emit_signal("resume_pressed")

func _on_card_chosen(idx: int) -> void:
	emit_signal("card_chosen", idx)

func _on_shop_buy(meta_id: String) -> void:
	emit_signal("shop_buy", meta_id)

func _on_shop_unlock_skin(skin_id: String) -> void:
	emit_signal("shop_unlock_skin", skin_id)

func _on_shop_equip_skin(skin_id: String) -> void:
	emit_signal("shop_equip_skin", skin_id)

func _on_exit_survey(response: String) -> void:
	# Point 110: exit survey — emit so main.gd stores the response locally.
	exit_survey.emit(response)

# --- Timing ---

func _process(delta: float) -> void:
	# Banner decay.
	if _banner_timer > 0.0:
		_banner_timer += delta
		if _banner_timer >= _banner_duration:
			_banner_timer = 0.0
			_banner_text = ""
	# Hint decay.
	if _hint_timer > 0.0:
		_hint_timer += delta
	if _hint_timer >= _hint_duration:
		_hint_timer = 0.0
		_hint_text = ""
	# Point 163: revive countdown ticks down while the game-over screen is open.
	if screen_name == "gameover" and _revive_left > 0.0:
		_revive_left = maxf(_revive_left - delta, 0.0)
	# Point 121: debug readout long-press timer (0.6 s on the version line).
	if _debug_press:
		_debug_press_t += delta
		var mp: Vector2 = get_viewport().get_mouse_position()
		if _debug_press_t >= 0.6 and _debug_rect.has_point(mp):
			_debug_readout = not _debug_readout
			_debug_press = false
			_debug_press_t = 0.0
		elif _debug_press_t > 0.0:
			_debug_press_t = 0.0
# Celebration timer: counts up while a new-best game-over is on screen.
	if screen_name == "gameover" and _over_new_best:
		_celebrate_timer = clampf(_celebrate_timer + delta, 0.0, 2.0)
	else:
		_celebrate_timer = 0.0

	# Toasts decay.
	var i: int = 0
	while i < _toasts.size():
		var t: Dictionary = _toasts[i]
		t.timer = float(t.timer) + delta
		if t.timer >= t.duration:
			_toasts.remove_at(i)
		else:
			i += 1

# --- Drawing ---

func _draw() -> void:
	var sz: Vector2 = get_viewport_rect().size
	draw_rect(Rect2(Vector2.ZERO, sz), BG)
	# All interactive buttons are drawn here so every screen stays frame-stable
	# (previously buttons were recorded but never redrawn after show_*).
	_draw_buttons()
	var s: String = screen_name
	if s == "title":
		_draw_title(sz)
	elif s == "gameplay":
		_draw_gameplay_hud(sz)
	elif s == "draft":
		_draw_draft(sz)
	elif s == "gameover":
		_draw_gameover(sz)
	elif s == "pause":
		_draw_pause(sz)
	elif s == "shop":
		_draw_shop(sz)
	elif s == "scarf":
		_draw_scarf(sz)
	elif s == "map":
		_draw_map(sz)
	elif s == "modifier":
		_draw_modifier(sz)
	# Transient overlays (drawn on top of any screen).
	_draw_banner(sz)
	_draw_hint(sz)
	_draw_toasts(sz)
	# Ad busy blocker.
	if _ad_busy:
		_draw_rect(Rect2(Vector2.ZERO, sz), Color(BG, 0.55))
		draw_text("AD", RED, 48.0, Vector2(CENTER_X, CENTER_Y), center=true)
# Point 187: sunset wipe overlay — drawn on top of any screen.
	if _wipe_alpha > 0.0:
		var sz: Vector2 = get_viewport_rect().size
		draw_rect(Rect2(Vector2.ZERO, sz), Color(0.08, 0.04, 0.12, _wipe_alpha * 0.8))

# Draw every interactive button (frame-stable). Cards, shop items and map dots
# are drawn by their own screen drawers and are skipped here.
func _draw_buttons() -> void:
	for b in _btns:
		var rect: Rect2 = b.has("rect") and b.rect or Rect2()
		if rect.size == Vector2.ZERO:
			continue
		if b.has("card") and b.card:
			continue
		if b.has("shop_item") and b.shop_item:
			continue
		if b.has("map_dot") and b.map_dot:
			continue
		if b.has("scarf_item") and b.scarf_item:
			continue
		var active: bool = b.on_press != null
		var selected: bool = b.has("selected") and b.selected
		var dead: bool = b.has("dead") and b.dead
		var fill: Color = active and PANEL or Color(PANEL.r, PANEL.g, PANEL.b, 0.35)
		var border: Color = selected and GOLD or (dead and DIM or (active and CYAN or DIM))
		var label_color: Color = (selected or active) and not dead and TEXT or DIM
		draw_rect(rect, fill, true, 8.0)
		draw_rect(rect, border, false, 2.0)
		var label: String = b.has("label") and String(b.label) or ""
		if label != "":
			draw_text(label, label_color, 22.0, rect.position + rect.size * 0.5, center=true)

# Draw one mode card on the title screen (point 83).
# unlocked: when false the card is dimmed and shows a lock hint; input is still
# guarded on the main side (_start_endless_run refuses while locked).
func _draw_mode_card(x: float, y: float, w: float, h: float, title: String, sub: String, color: Color, unlocked: bool) -> void:
	var panel: Rect2 = Rect2(x, y, w, h)
	draw_rect(panel, PANEL, true, 12.0)
	draw_rect(panel, unlocked and color or DIM, false, 3.0)
	draw_text(title, unlocked and TEXT or DIM, 34.0, Vector2(x + w * 0.5, y + 72.0), center=true)
	draw_text(sub, unlocked and color or DIM, 26.0, Vector2(x + w * 0.5, y + 124.0), center=true)
	if not unlocked:
		draw_text("LOCKED", RED, 24.0, Vector2(x + w * 0.5, y + 174.0), center=true)
		draw_text("CLEAR ALL 8 ROOMS", DIM, 17.0, Vector2(x + w * 0.5, y + 204.0), center=true)

func _draw_title(sz: Vector2) -> void:
	var cx: float = CENTER_X
	var cy: float = CENTER_Y - 20.0
	draw_text("RAGDOLL RICOCHET", TEXT, 64.0, Vector2(cx, cy - 100.0), center=true)
	draw_text("FLICK  •  BOUNCE  •  BREAK  •  ESCAPE", DIM, 28.0, Vector2(cx, cy - 24.0), center=true)
	# Four mode cards (points 83/124): Rooms / Endless / Daily Seed / Weekly.
	# Geometry matches show_title() so buttons sit exactly on the drawn cards.
	var card_w: float = 260.0
	var card_h: float = 240.0
	var gap: float = 40.0
	var total_w: float = card_w * 4.0 + gap * 3.0
	var start_x: float = (1280.0 - total_w) / 2.0
	var card_y: float = cy + 30.0
	# Point 139: mode-card bests + play counts + NEW dot if unplayed today.
	var _today: String = NVConfig.daily_seed_string()
	var _room_count: int = int(_title_mode_play_counts.get("rooms", 0))
	var _endless_count: int = int(_title_mode_play_counts.get("endless", 0))
	var _daily_count: int = int(_title_mode_play_counts.get("daily", 0))
	var _weekly_count: int = int(_title_mode_play_counts.get("weekly", 0))
	var _room_new: bool = not (_title_mode_unplayed_today.has(_today) and _title_mode_unplayed_today[_today].has("rooms"))
	var _endless_new: bool = not (_title_mode_unplayed_today.has(_today) and _title_mode_unplayed_today[_today].has("endless"))
	var _daily_new: bool = not (_title_mode_unplayed_today.has(_today) and _title_mode_unplayed_today[_today].has("daily"))
	var _weekly_new: bool = not (_title_mode_unplayed_today.has(_today) and _title_mode_unplayed_today[_today].has("weekly"))
	var _room_title: String = "ROOMS %d%s" % [_room_count, _room_new and " NEW" or ""]
	var _endless_title: String = "ENDLESS %d%s" % [_endless_count, _endless_new and " NEW" or ""]
	var _daily_title: String = "DAILY SEED %d%s" % [_daily_count, _daily_new and " NEW" or ""]
	var _weekly_title: String = "WEEKLY %d%s" % [_weekly_count, _weekly_new and " NEW" or ""]
	_draw_mode_card(start_x, card_y, card_w, card_h, _room_title, "BEST %d" % [_title_best_score], VIOLET, true)
	_draw_mode_card(start_x + (card_w + gap), card_y, card_w, card_h, _endless_title, "BEST %dm" % [_title_endless_best], GOLD, _title_endless_unlocked)
	var daily_sub: String = "BEST %d" % [_title_daily_best]
	if _title_daily_streak > 0:
		daily_sub = daily_sub + "  •  STREAK %d" % [_title_daily_streak]
	_draw_mode_card(start_x + (card_w + gap) * 2.0, card_y, card_w, card_h, _daily_title, daily_sub, DIM, true)
	var weekly_sub: String = "BEST %d" % [_title_weekly_best]
	if _title_weekly_days_left > 0:
		weekly_sub = weekly_sub + "  •  %d DAYS LEFT" % [_title_weekly_days_left]
	_draw_mode_card(start_x + (card_w + gap) * 3.0, card_y, card_w, card_h, _weekly_title, weekly_sub, CYAN, true)
	# Point 157: daily streak dots — visual dot row on the title for the daily streak.
	if _title_daily_streak > 0:
		var dot_w: float = 16.0
		var dot_gap: float = 6.0
		var dots_x: float = cx - (dot_w * 7.0 + dot_gap * 6.0) * 0.5
		var dots_y: float = card_y + card_h + 16.0
		draw_text("DAILY STREAK", DIM, 16.0, Vector2(cx, dots_y - 4.0), center=true)
		for d in range(7):
			var filled: bool = d < _title_daily_streak
			var dc: Color = filled and GOLD or Color(DIM.r, DIM.g, DIM.b, 0.35)
			draw_circle(Vector2(dots_x + float(d) * (dot_w + dot_gap), dots_y), dot_w * 0.5, dc)
		draw_text("PLAY DAILY TO CLAIM %dc" % [min(_title_daily_streak * 10, 100)], GOLD, 14.0, Vector2(cx, dots_y + 18.0), center=true)
	# Point 102: next session goal merged into the controls hint line.
	var hint_line: String = "DRAG BACK TO LAUNCH  •  RELEASE TO FLY  •  1-3 PICK CARDS  •  R RESTART"
	if _title_session_goal != "":
		hint_line = hint_line + "   |   NEXT SESSION: " + _title_session_goal
	draw_text(hint_line, DIM, 20.0, Vector2(cx, 672.0), center=true)
	# Point 142: coach marks — three contextual overlays that dismiss on doing.
	if not _title_first_clear_done:
		if _coach_drag_visible:
			draw_rect(Rect2(cx - 180.0, cy + 100.0, 360.0, 80.0), PANEL, true, 10.0)
			draw_rect(Rect2(cx - 180.0, cy + 100.0, 360.0, 80.0), GOLD, false, 2.0)
			draw_text("COACH: DRAG BACK TO AIM", GOLD, 24.0, Vector2(cx, cy + 116.0), center=true)
			draw_text("Pull back on the doll to set launch power.", TEXT, 18.0, Vector2(cx, cy + 142.0), center=true)
		if _coach_release_visible:
			draw_rect(Rect2(cx - 180.0, cy + 190.0, 360.0, 80.0), PANEL, true, 10.0)
			draw_rect(Rect2(cx - 180.0, cy + 190.0, 360.0, 80.0), GOLD, false, 2.0)
			draw_text("COACH: RELEASE TO FLICK", GOLD, 24.0, Vector2(cx, cy + 206.0), center=true)
			draw_text("Let go to launch — ricochet off walls for combos.", TEXT, 18.0, Vector2(cx, cy + 232.0), center=true)
		if _coach_bounce_visible and _coach_bounce_count > 0:
			draw_rect(Rect2(cx - 180.0, cy + 280.0, 360.0, 80.0), PANEL, true, 10.0)
			draw_rect(Rect2(cx - 180.0, cy + 280.0, 360.0, 80.0), CYAN, false, 2.0)
			draw_text("COACH: WALL BOUNCE COMBO", CYAN, 24.0, Vector2(cx, cy + 296.0), center=true)
			draw_text("Bounce off walls to multiply your score (%dx)." % [_coach_bounce_count], TEXT, 18.0, Vector2(cx, cy + 322.0), center=true)
	# Point 146: daily bonus chest visual on title.
	if _title_daily_bonus_visible:
		var chest_x: float = cx
		var chest_y: float = 600.0
		draw_rect(Rect2(chest_x - 60.0, chest_y, 120.0, 70.0), PANEL, true, 12.0)
		draw_rect(Rect2(chest_x - 60.0, chest_y, 120.0, 70.0), GOLD, false, 3.0)
		draw_text("DAILY BONUS", GOLD, 26.0, Vector2(chest_x, chest_y + 14.0), center=true)
		draw_text("+ %d coins" % [_title_daily_bonus_coins], TEXT, 22.0, Vector2(chest_x, chest_y + 46.0), center=true)
	# Point 90: version + credits line. Long-press here (0.6 s) reveals the
	# Point 121 local funnel counters (hidden debug readout, no network SDK).
	_debug_rect = Rect2(cx - 260.0, 696.0, 520.0, 30.0)
	draw_text("RAGDOLL RICOCHET  v%s  •  synth sfx & music  •  procedural art" % [_title_version], DIM, 14.0, Vector2(cx, 706.0), center=true)
	# Point 121: hidden debug readout (local only, no network SDK).
	if _debug_readout:
		var ro: Rect2 = Rect2(cx - 220.0, 150.0, 440.0, 130.0)
		draw_rect(ro, PANEL, true, 8.0)
		draw_rect(ro, CYAN, false, 2.0)
		draw_text("FUNNEL (LOCAL ONLY)", DIM, 16.0, Vector2(ro.x + 10.0, ro.y + 8.0))
		draw_text("START  %d" % [_funnel_start], TEXT, 16.0, Vector2(ro.x + 10.0, ro.y + 26.0))
		draw_text("FLICK  %d" % [_funnel_first_flick], TEXT, 16.0, Vector2(ro.x + 10.0, ro.y + 42.0))
		draw_text("R1CLR  %d" % [_funnel_room1_clear], TEXT, 16.0, Vector2(ro.x + 10.0, ro.y + 58.0))
		draw_text("60S    %d" % [_funnel_reached_60s], TEXT, 16.0, Vector2(ro.x + 10.0, ro.y + 74.0))
		draw_text("SESS   %d" % [_funnel_sessions], TEXT, 16.0, Vector2(ro.x + 10.0, ro.y + 90.0))
			# Point 140: perf budget debug readout — TTF and room-gen time.
		draw_text("TTF    %dms" % [int(save.ttf_ms)], TEXT, 16.0, Vector2(ro.x + 220.0, ro.y + 26.0))
		draw_text("RGEN   %dms" % [int(save.room_gen_ms)], TEXT, 16.0, Vector2(ro.x + 220.0, ro.y + 42.0))
	# Point 120: comeback chest — returning next day grants a coin chest.
	# Placed under the Rooms card (always unlocked, cx - 340): its lower panel
	# is empty, so the chest reads there without colliding with lock text.
	if _title_comeback_coins > 0:
		var chest_x: float = cx - 340.0
		var chest_y: float = 534.0
		draw_text("WELCOME BACK", GOLD, 20.0, Vector2(chest_x, chest_y - 16.0), center=true)
		draw_rect(Rect2(chest_x - 26.0, chest_y, 52.0, 34.0), PANEL, true, 8.0)
		draw_rect(Rect2(chest_x - 26.0, chest_y, 52.0, 34.0), GOLD, false, 2.0)
		draw_rect(Rect2(chest_x - 14.0, chest_y - 10.0, 28.0, 14.0), GOLD, true, 5.0)
		draw_text("+%d COINS" % [_title_comeback_coins], GOLD, 24.0, Vector2(chest_x, chest_y + 46.0), center=true)
	# Point 107: daily top-5 and "beat yesterday" prompt.
	if _title_daily_top5.size() > 0:
		draw_text("DAILY TOP 5", DIM, 18.0, Vector2(SAFE_RIGHT, 300.0), right=true)
		var i: int = 0
		while i < _title_daily_top5.size() and i < 5:
			var entry: Dictionary = _title_daily_top5[i]
			var s: int = int(entry.has("score") and entry["score"] or 0)
			draw_text("%d.  %d" % [i + 1, s], TEXT, 20.0, Vector2(SAFE_RIGHT, 322.0 + float(i) * 20.0), right=true)
			i += 1
	# Point 236: weekly goal card — three rotating goals with coin payouts.
	if _title_weekly_goals.size() > 0:
		var _wx: float = SAFE_RIGHT - 300.0
		var _wy: float = 410.0
		draw_rect(Rect2(_wx - 10.0, _wy - 10.0, 300.0, 160.0), PANEL, true, 10.0)
		draw_rect(Rect2(_wx - 10.0, _wy - 10.0, 300.0, 160.0), GOLD, false, 2.0)
		draw_text("WEEKLY GOALS", GOLD, 20.0, Vector2(_wx + 140.0, _wy + 6.0), center=true)
		var _wy2: float = _wy + 28.0
		for g in _title_weekly_goals:
			var awarded: bool = g.has("awarded") and g.awarded
			var prog: int = int(g.has("progress") and g.progress or 0)
			var tgt: int = int(g.has("target") and g.target or 1)
			var pct: float = clampf(float(prog) / float(max(1, tgt)), 0.0, 1.0)
			var wcoins: int = int(g.has("coins") and g.coins or 0)
			var gcolor: Color = awarded and GOLD or TEXT
			draw_text(String(g.has("desc") and g.desc or "Goal"), gcolor, 16.0, Vector2(_wx, _wy2))
			draw_rect(Rect2(_wx, _wy2 + 16.0, 260.0, 5.0), SLATE)
			draw_rect(Rect2(_wx, _wy2 + 16.0, 260.0 * pct, 5.0), gcolor)
			var _wlabel: String = awarded and "DONE  +%dc" % [wcoins] or "%d/%d  +%dc" % [prog, tgt, wcoins]
			draw_text(_wlabel, gcolor, 15.0, Vector2(_wx + 260.0, _wy2 + 14.0), right=true)
			_wy2 += 44.0
		# Point 270: daily mutator chip — one room rule per UTC day.
		if _daily_mutator_text != "":
			var _mx: float = SAFE_LEFT
			var _my: float = 252.0
			draw_rect(Rect2(_mx, _my, 240.0, 34.0), PANEL, true, 8.0)
			draw_rect(Rect2(_mx, _my, 240.0, 34.0), CYAN, false, 2.0)
			draw_text(_daily_mutator_text, TEXT, 18.0, Vector2(_mx + 120.0, _my + 17.0), center=true)
# Point 239: mastery badges — profile strip on the title.
	var _badge_defs: Array = [
		{"id": "ricochet_100", "label": "CENTURION", "sub": "100 ricochets"},
		{"id": "combo_10", "label": "CHAIN MASTER", "sub": "combo x10"},
		{"id": "distance_500", "label": "HALF KILO", "sub": "500 m run"},
	]
	var _bx: float = SAFE_RIGHT - 300.0
	var _by: float = 600.0
	draw_text("BADGES", DIM, 16.0, Vector2(_bx, _by))
	var _by2: float = _by + 20.0
	for bdef in _badge_defs:
		var _bid: String = String(bdef.has("id") and bdef.id or "")
		var _earned: bool = save.badges.has(_bid) and save.badges[_bid]
		var _bcolor: Color = _earned and GOLD or Color(DIM.r, DIM.g, DIM.b, 0.5)
		draw_text("%s — %s" % [String(bdef.has("label") and bdef.label or ""), String(bdef.has("sub") and bdef.sub or "")], _bcolor, 15.0, Vector2(_bx, _by2))
		_by2 += 16.0

	var yester_best: int = 0
	if _title_daily_top5.size() > 0 and _title_daily_top5_date != "" and _title_daily_top5_date != _title_daily_key:
		var first: Dictionary = _title_daily_top5[0]
		yester_best = int(first.has("score") and first["score"] or 0)
	if yester_best > 0:
		draw_text("BEAT YESTERDAY: %d" % [yester_best], CYAN, 18.0, Vector2(cx, 690.0), center=true)
	# Point 138: 7-day comeback streak calendar — escalating coins days 2/4/7.
	if _title_comeback_days > 0 or _title_last_award_day > 0:
		var cal_y: float = 600.0
		draw_text("COMEBACK STREAK", DIM, 18.0, Vector2(cx, cal_y - 10.0), center=true)
		for d in range(2, 8):
			var day_x: float = cx - 90.0 + float(d - 2) * 30.0
			var day_color: Color = TEXT
			var day_label: String = "%d" % [d]
			if d <= _title_comeback_days:
				day_color = GOLD
				day_label = "%d+" % [d]
			elif d == _title_comeback_days + 1:
				day_color = CYAN
				day_label = "%d?" % [d]
			var coins_award: int = 0
			if d == 2:
				coins_award = 25
			elif d == 4:
				coins_award = 50
			elif d == 7:
				coins_award = 100
			draw_text(day_label, day_color, 16.0, Vector2(day_x, cal_y + 12.0), center=true)
			if coins_award > 0:
				draw_text("%dc" % [coins_award], DIM, 10.0, Vector2(day_x, cal_y + 28.0), center=true)

func _draw_gameplay_hud(sz: Vector2) -> void:
	# Top-left: room + flicks.
	var cx: float = SAFE_LEFT
	var cy: float = SAFE_TOP + 6.0
	var room: int = _hud.has("room") and int(_hud["room"]) or 1
	var rooms_total: int = _hud.has("rooms_total") and int(_hud["rooms_total"]) or 8
	var room_text: String = room > rooms_total and "ROOM %d" % [room] or "ROOM %d/%d" % [room, rooms_total]
	# Point 276: large-text mode scales HUD text 130%.
	var _lt: float = save.large_text and 1.3 or 1.0
	draw_text_ink(room_text, TEXT, 28.0 * _lt, Vector2(cx, cy))
	# Flick pips below room.
	var flicks: int = _hud.has("flicks") and int(_hud["flicks"]) or 3
	var flick_max: int = _hud.has("flick_max") and int(_hud["flick_max"]) or 3
	for i in range(flick_max):
		var px: float = cx + float(i) * 26.0
		var filled: bool = i < flicks
		draw_rect(Rect2(px, cy + 36.0, 20.0, 7.0), filled and CYAN or DIM)

	# Goals ladder (point 34): bottom-left, always visible.
	var goals: Array = _hud.has("goals") and _hud["goals"] or []
	var gy: float = cy + 58.0
	if goals.size() > 0:
		draw_text("GOALS", DIM, 18.0 * _lt, Vector2(cx, gy))
		gy += 22.0
		var gw: float = 150.0
		for g in goals:
			var desc: String = String(g.has("desc") and g["desc"] or "Goal")
			var prog: int = int(g.has("progress") and g["progress"] or 0)
			var tgt: int = int(g.has("target") and g["target"] or 1)
			var done: bool = g.has("done") and g["done"]
			var pct: float = clampf(float(prog) / float(max(1, tgt)), 0.0, 1.0)
			var gcolor: Color = done and GOLD or TEXT
			draw_text(desc, gcolor, 19.0 * _lt, Vector2(cx, gy))
			draw_rect(Rect2(cx + 172.0, gy + 3.0, gw, 5.0), DIM)
			draw_rect(Rect2(cx + 172.0, gy + 3.0, gw * pct, 5.0), gcolor)
			if done:
				draw_text("DONE", GOLD, 16.0 * _lt, Vector2(cx + 334.0, gy))
			gy += 20.0
	# Point 114: streak flame — consecutive rooms cleared without failing.
	var streak: int = _hud.has("streak") and int(_hud["streak"]) or 0
	if streak > 0:
		draw_text("STREAK", DIM, 15.0 * _lt, Vector2(cx, gy))
		var fx: float = cx + 56.0
		draw_circle(Vector2(fx, gy + 7.0), 8.0, GOLD)
		draw_circle(Vector2(fx, gy + 7.0), 4.0, BG)
		draw_text("x%d" % [streak], GOLD, 22.0 * _lt, Vector2(fx + 20.0, gy + 2.0))
		gy += 34.0
	# Top-right: score + style + coins.
	var rx: float = SAFE_RIGHT
	var score: int = _hud.has("score") and int(_hud["score"]) or 0
	var style_mult: float = _hud.has("style_mult") and float(_hud["style_mult"]) or 1.0
	var coins: int = _hud.has("coins") and int(_hud["coins"]) or 0
	var best_score: int = _hud.has("best_score") and int(_hud["best_score"]) or 0
	draw_text_ink("SCORE  " + str(score), TEXT, 26.0 * _lt, Vector2(rx, cy), right=true)
	var style_color: Color = style_mult >= 4.0 and GOLD or CYAN
	draw_text("STYLE  x%d" % [int(style_mult)], style_color, 26.0 * _lt, Vector2(rx, cy + 32.0), right=true)
	draw_text("COINS  " + str(coins), GOLD, 26.0 * _lt, Vector2(rx, cy + 96.0), right=true)
	draw_text("BEST  " + str(best_score), VIOLET, 20.0 * _lt, Vector2(rx, cy + 122.0), right=true)
	# Style chain bar under style chip.
	var style_t: float = _hud.has("style_t") and float(_hud["style_t"]) or 0.0
	var bar_w: float = 120.0
	draw_rect(Rect2(rx - bar_w, cy + 56.0, bar_w, 5.0), DIM)
	draw_rect(Rect2(rx - bar_w, cy + 56.0, bar_w * clampf(style_t, 0.0, 1.0), 5.0), style_color)
	# Point 104: combo meter bar under the style chain bar.
	var combo_meter: float = _hud.has("combo_meter") and float(_hud["combo_meter"]) or 0.0
	var combo_color: Color = combo_meter >= 50.0 and GOLD or CYAN
	draw_text("COMBO  %d%%" % [int(combo_meter)], combo_color, 20.0 * _lt, Vector2(rx, cy + 66.0), right=true)
	draw_rect(Rect2(rx - bar_w, cy + 80.0, bar_w, 5.0), DIM)
	draw_rect(Rect2(rx - bar_w, cy + 80.0, bar_w * clampf(combo_meter / 100.0, 0.0, 1.0), 5.0), combo_color)
	# Time (daily).
	var time: float = _hud.has("time") and float(_hud["time"]) or 0.0
	# Point 246: combo timer ring — drains as the combo meter decays; pulses in the
	# last second so the player fights to keep the chain alive.
	var ring_center: Vector2 = Vector2(rx - bar_w + 16.0, cy + 82.5)
	var ring_r: float = 12.0
	var ring_pct: float = clampf(combo_meter / 100.0, 0.0, 1.0)
	var ring_alpha: float = 1.0
	var ring_color: Color = combo_color
	if combo_meter > 0.0 and combo_meter < 12.0:
		ring_alpha = 0.45 + 0.45 * sin(time * 10.0)
		ring_color = RED
	draw_arc(ring_center, ring_r, 2.0, -TAU * 0.25, -TAU * 0.25 + TAU * ring_pct, Color(ring_color.r, ring_color.g, ring_color.b, ring_alpha * 0.9))
	draw_text("TIME  " + fmt("%0.1fs", time), DIM, 20.0 * _lt, Vector2(rx, cy + 144.0), right=true)
	# Point 129: room timer vs best pace (green ahead of best, red behind).
	var room_timer: float = _hud.has("room_timer") and float(_hud["room_timer"]) or 0.0
	var pace_ahead: bool = _hud.has("pace_ahead") and _hud["pace_ahead"]
	var pace_color: Color = pace_ahead and NVConfig.COLORS.cyan or NVConfig.COLORS.dim
	draw_text("ROOM  " + fmt("%0.1fs", room_timer), pace_color, 20.0 * _lt, Vector2(rx, cy + 168.0), right=true)
	# Distance (endless mode; point 39).
	var endless: bool = _hud.has("endless") and _hud["endless"]
	if endless:
		var dist_m: int = int(floor(float(_hud.has("distance") and _hud["distance"] or 0.0) / 100.0))
		var pb_ahead: bool = _hud.has("pb_ahead") and _hud["pb_ahead"]
		var dist_color: Color = pb_ahead and NVConfig.COLORS.cyan or Color(GOLD.r, GOLD.g, GOLD.b, 0.5)
		draw_text("DIST  %dm%s" % [dist_m, pb_ahead and " GHOST" or ""], dist_color, 20.0 * _lt, Vector2(rx, cy + 168.0), right=true)
		var best_dist: int = _hud.has("best_distance") and int(_hud["best_distance"]) or 0
		if best_dist > 0:
			draw_text("BEST  %dm" % [best_dist], VIOLET, 20.0 * _lt, Vector2(rx, cy + 192.0), right=true)
	# Hint pill (bottom center).
	if _hint_timer > 0.0 and _hint_text != "":
		_draw_hint_pill(_hint_text)

func _draw_draft(sz: Vector2) -> void:
	var cx: float = CENTER_X
	var room: int = _hud.has("room") and int(_hud["room"]) or 1
	draw_text("ROOM %d CLEARED" % [room], TEXT, 48.0, Vector2(cx, 70.0), center=true)
	var payout: String = _payout_text
	if payout != "":
		draw_text(payout, GOLD, 26.0, Vector2(cx, 116.0), center=true)
	draw_text("PICK A CARD", CYAN, 36.0, Vector2(cx, 154.0), center=true)
	# Point 101: next-room teaser — name, silhouette, one-tap NEXT button.
	if _teaser_kind != "":
		draw_text("NEXT: %s" % [_next_name], CYAN, 20.0, Vector2(cx, 560.0), center=true)
		_draw_teaser(Vector2(cx, 600.0), _teaser_kind)
	# Point 106: ghost best time for this room.
	if _draft_ghost_best > 0.0:
		draw_text("GHOST BEST %s" % [fmt("%0.1fs", _draft_ghost_best)], CYAN, 18.0, Vector2(SAFE_RIGHT, 532.0), right=true)
	# Point 129: pace split — room timer vs best clear time (green ahead, red behind).
	if _pace_split_text != "":
		draw_text(_pace_split_text, _pace_split_color, 20.0, Vector2(SAFE_RIGHT, 556.0), right=true)
	# Point 109: ad-break countdown on the draft screen.
	if _teaser_kind == "":
		if _draft_ad_countdown > 0.0:
			var secs: int = int(ceilf(_draft_ad_countdown))
			var skip_hint: String = _draft_ad_skippable and "   •   SPACE TO SKIP" or ""
			draw_text("NEXT ROOM IN %d%s" % [secs, skip_hint], CYAN, 20.0, Vector2(cx, 578.0), center=true)
		elif _draft_ad_skippable:
			draw_text("NEXT ROOM NOW   •   SPACE TO SKIP", CYAN, 20.0, Vector2(cx, 578.0), center=true)
	# Card panels: frame-stable, drawn every frame from the cached choices.
	var i: int = 0
	while i < _draft_choices.size():
		var b: Dictionary = {}
		var j: int = 0
		while j < _btns.size():
			var cand: Dictionary = _btns[j]
			if cand.has("card") and cand.card and int(cand.index) == i:
				b = cand
				break
			j += 1
		if b.has("rect"):
			var rect: Rect2 = b.rect
			var choice: Dictionary = _draft_choices[i]
			var color: Color = NVConfig.hex(String(choice.has("color") and choice["color"] or "#35E8FF"))
			var hover: bool = _hover_card == i
			if hover:
				draw_rect(rect.grow(8.0), Color(GOLD, 0.25), true, 16.0)
			draw_rect(rect, PANEL, true, 10.0)
			draw_rect(rect, hover and GOLD or color, false, 3.0)
			draw_text(String(choice.has("name") and choice["name"] or "CARD"), TEXT, 26.0, Vector2(rect.position.x + rect.size.x * 0.5, rect.position.y + 80.0), center=true)
			draw_text(str(String(choice.has("rarity") and choice["rarity"] or "common")).upper(), color, 16.0, Vector2(rect.position.x + rect.size.x * 0.5, rect.position.y + 122.0), center=true)
			var tagline: String = String(choice.has("tagline") and choice["tagline"] or "")
			if tagline != "":
				draw_text(tagline, DIM, 16.0, Vector2(rect.position.x + rect.size.x * 0.5, rect.position.y + 150.0), center=true)
			var desc: String = String(choice.has("desc") and choice["desc"] or "")
			if desc != "":
				if desc.length() > 26:
					desc = desc.substr(0, 24) + "..."
				draw_text(desc, TEXT, 14.0, Vector2(rect.position.x + rect.size.x * 0.5, rect.position.y + 182.0), center=true)
		i += 1
	draw_text("1-2-3-4 pick  •  REROLL swaps", DIM, 18.0, Vector2(cx, sz.y - 40.0), center=true)

# Point 101: silhouette teaser of the next room's lead hazard.
func _draw_teaser(c: Vector2, kind: String) -> void:
	match kind:
		"saw":
			draw_circle(c, 18, SLATE)
			draw_circle(c, 7, BG)
			var step: float = 1.570796
			for i in range(4):
				var a: float = float(i) * step
				draw_triangle(c + Vector2(cos(a), sin(a)) * 18.0,
						c + Vector2(cos(a + 0.18), sin(a + 0.18)) * 22.0,
						c + Vector2(cos(a - 0.18), sin(a - 0.18)) * 22.0, SLATE)
		"crusher":
			draw_rect(Rect2(c - Vector2(24.0, 16.0), Vector2(48.0, 32.0)), SLATE)
		"laser":
			draw_rect(Rect2(c - Vector2(5.0, 26.0), Vector2(10.0, 52.0)), VIOLET)
			draw_rect(Rect2(c - Vector2(10.0, 4.0), Vector2(20.0, 8.0)), VIOLET)
		"spikes":
			draw_triangle(c + Vector2(0.0, -19.0), c + Vector2(-17.0, 15.0), c + Vector2(17.0, 15.0), RED)
		"pit":
			draw_rect(Rect2(c - Vector2(26.0, 11.0), Vector2(52.0, 22.0)), PANEL)
			draw_rect(Rect2(c - Vector2(26.0, 11.0), Vector2(52.0, 22.0)), SLATE, false, 2.0)
		"cannon":
			draw_rect(Rect2(c - Vector2(12.0, 12.0), Vector2(24.0, 24.0)), SLATE)
			draw_rect(Rect2(c + Vector2(6.0, -4.0), Vector2(10.0, 16.0)), SLATE)
		"fan":
			draw_circle(c, 16, SLATE)
			draw_line(c + Vector2(-16.0, 0.0), c + Vector2(16.0, 0.0), SLATE, 2.0)
			draw_line(c + Vector2(0.0, -16.0), c + Vector2(0.0, 16.0), SLATE, 2.0)
		"spring":
			draw_rect(Rect2(c - Vector2(12.0, 8.0), Vector2(24.0, 16.0)), SLATE)
			draw_rect(Rect2(c - Vector2(6.0, 0.0), Vector2(12.0, 10.0)), CYAN)
		"ball":
			draw_circle(c, 15, DIM)
		_:
			draw_rect(Rect2(c - Vector2(16.0, 16.0), Vector2(32.0, 32.0)), DIM)

func _draw_celebration(center: Vector2) -> void:
	# Point 88: confetti burst for a new best run, drawn on the UI layer so it
	# shows over the game-over panel (world-layer fx would be hidden behind it).
	if _celebrate_timer <= 0.0:
		return
	var alpha: float = clampf(1.0 - _celebrate_timer / 1.5, 0.0, 1.0)
	if alpha <= 0.0:
		return
	for i in range(10):
		var a: float = float(i) * 0.62831853 + _celebrate_timer * 2.0
		var r: float = 20.0 + _celebrate_timer * 110.0
		var p: Vector2 = center + Vector2(cos(a), sin(a)) * r
		var c: Color = (i % 2 == 0) and GOLD or CYAN
		draw_circle(p, 3.0, Color(c.r, c.g, c.b, alpha * 0.9))

func _draw_gameover(sz: Vector2) -> void:
	var cx: float = CENTER_X
	var cy: float = CENTER_Y - 60.0
	var victory: bool = _last_over_data.has("victory") and _last_over_data["victory"]
	var reason: String = _last_over_data.has("reason") and String(_last_over_data["reason"]) or ""
	var score: int = _last_over_data.has("score") and int(_last_over_data["score"]) or 0
	var rooms: int = _last_over_data.has("rooms") and int(_last_over_data["rooms"]) or 0
	var time: float = _last_over_data.has("time") and float(_last_over_data["time"]) or 0.0
	var coins: int = _last_over_data.has("coins") and int(_last_over_data["coins"]) or 0
	var best_score: int = _last_over_data.has("best_score") and int(_last_over_data["best_score"]) or 0
	var is_new_best: bool = _last_over_data.has("is_new_best") and _last_over_data["is_new_best"]
	var endless: bool = _last_over_data.has("endless") and _last_over_data["endless"]
	var daily: bool = _last_over_data.has("daily") and _last_over_data["daily"]
	var daily_streak: int = _last_over_data.has("daily_streak") and int(_last_over_data["daily_streak"]) or 0
	var death_cause: String = _last_over_data.has("death_cause") and String(_last_over_data["death_cause"]) or ""
	var next_unlock_id: String = _last_over_data.has("next_unlock_id") and String(_last_over_data["next_unlock_id"]) or ""
	var next_unlock_cost: int = int(_last_over_data.has("next_unlock_cost") and _last_over_data["next_unlock_cost"] or 0)
	var next_unlock_needed: int = int(_last_over_data.has("next_unlock_needed") and _last_over_data["next_unlock_needed"] or 0)

	# Point 276: large-text mode scales end-screen text 130%.
	var _lt: float = save.large_text and 1.3 or 1.0
	var title_text: String = victory and "STUNT LEGEND" or "WIPEOUT"
	var title_color: Color = victory and GOLD or RED
	draw_text(title_text, title_color, 72.0 * _lt, Vector2(cx, cy - 130.0), center=true)
	if not victory and death_cause != "":
		draw_text(death_cause.upper(), RED, 24.0 * _lt, Vector2(cx, cy - 74.0), center=true)
	# Result card panel (point 47).
	var card: Rect2 = Rect2(cx - 300.0, cy - 60.0, 600.0, 250.0)
	draw_rect(card, PANEL, true, 10.0)
	draw_rect(card, title_color, false, 2.0)
	# Celebration confetti for a new best run (point 88).
	if is_new_best:
		_draw_celebration(Vector2(cx, cy + 10.0))

	# --- 1-glance result: score, best, delta bar (point 225) ---
	var sx: float = cx - 210.0
	draw_text("SCORE", DIM, 18.0 * _lt, Vector2(sx, cy + 14.0))
	draw_text(str(score), TEXT, 44.0 * _lt, Vector2(sx, cy + 36.0))
	var bx: float = cx + 130.0
	draw_text("BEST", DIM, 18.0 * _lt, Vector2(bx, cy + 14.0))
	draw_text(str(best_score), VIOLET, 44.0 * _lt, Vector2(bx, cy + 36.0))
	# Delta % bar between score and best.
	var _delta_pct: float = 0.0
	var _delta_text: String = ""
	if best_score > 0:
		_delta_pct = clampf(float(score) / float(max(1, best_score)), 0.0, 1.0)
		_delta_text = "%d%% of best" % [int(_delta_pct * 100.0)]
	elif score > 0:
		_delta_text = is_new_best and "NEW BEST" or ""
	var _bar_x: float = sx + 105.0
	var _bar_y: float = cy + 52.0
	var _bar_w: float = 210.0
	draw_rect(Rect2(_bar_x, _bar_y, _bar_w, 7.0), SLATE)
	draw_rect(Rect2(_bar_x, _bar_y, _bar_w * _delta_pct, 7.0), is_new_best and GOLD or CYAN)
	draw_text(_delta_text, DIM, 15.0 * _lt, Vector2(_bar_x + _bar_w * 0.5, _bar_y + 19.0), center=true)

	# --- Open-loop tease: next scarf/unlock progress beside retry (point 230) ---
	var _nu_y: float = cy + 92.0
	if next_unlock_id != "" and next_unlock_cost > 0:
		var _nu_pct: float = clampf(1.0 - float(next_unlock_needed) / float(max(1, next_unlock_cost)), 0.0, 1.0)
		draw_text("NEXT SCARF: %s" % [next_unlock_id], DIM, 18.0 * _lt, Vector2(cx - 190.0, _nu_y))
		draw_rect(Rect2(cx - 190.0, _nu_y + 20.0, 380.0, 7.0), SLATE)
		draw_rect(Rect2(cx - 190.0, _nu_y + 20.0, 380.0 * _nu_pct, 7.0), GOLD)
		draw_text("%d coins to unlock" % [next_unlock_needed], GOLD, 17.0 * _lt, Vector2(cx, _nu_y + 34.0), center=true)
	elif not victory:
		draw_text("PLAY AGAIN TO UNLOCK MORE SCARVES", DIM, 16.0 * _lt, Vector2(cx, _nu_y), center=true)
	draw_text("ROOMS  %d   TIME  %s" % [rooms, fmt("%0.1fs", time)], DIM, 16.0 * _lt, Vector2(cx, _nu_y + 64.0), center=true)

	# Point 237: nearest-unlock tease — one item only; kind rotates (scarf / modifier / room).
	var _tease: Dictionary = _last_over_data.has("tease_unlock") and _last_over_data["tease_unlock"] or {}
	if _tease.has("id") and String(_tease.id) != "":
		var _tkind: String = String(_tease.has("kind") and _tease.kind or "scarf").upper()
		var _tname: String = String(_tease.has("name") and _tease.name or _tease.id)
		var _tneed: int = int(_tease.has("needed") and _tease.needed or 0)
		draw_text("NEXT UNLOCK: %s %s — %s" % [_tkind, _tname, _tneed > 0 and "%d coins" % [_tneed] or "ready"], GOLD, 17.0 * _lt, Vector2(cx, _nu_y + 80.0), center=true)

	if is_new_best:
		var nb_pulse: float = 1.0 + 0.2 * sin(_celebrate_timer * 8.0)
		var nb_size: float = 30.0 * _lt * nb_pulse
		draw_text("NEW BEST RUN!", GOLD, nb_size, Vector2(cx, _nu_y + 108.0), center=true)
	# Point 110: thanks after the exit survey is answered.
	if _last_over_data.has("exit_survey") and _last_over_data.exit_survey != "":
		draw_text("THANKS FOR THE FEEDBACK", GOLD, 16.0 * _lt, Vector2(cx, 680.0), center=true)
	# Point 110: exit survey prompt.
	if _survey_pending and not is_new_best:
		draw_text("HOW WAS THE ROOM?", DIM, 16.0 * _lt, Vector2(cx, 452.0), center=true)
	# Point 163: revive countdown ring over the REVIVE button (gold, alpha 0.9).
	if _revive_left > 0.0 and _revive_btn_rect.has_no_area() == false:
		var ring_center: Vector2 = _revive_btn_rect.position + _revive_btn_rect.size * 0.5
		var ring_radius: float = 34.0
		var ring_thickness: float = 4.0
		var progress: float = clampf(_revive_left / 10.0, 0.0, 1.0)
		var arc_end: float = -TAU * 0.25 + TAU * progress
		var arc_color: Color = Color(GOLD.r, GOLD.g, GOLD.b, 0.9)
		draw_arc(ring_center, ring_radius, ring_thickness, -TAU * 0.25, arc_end, arc_color)
		var remain: int = int(ceilf(_revive_left))
		draw_text(str(remain), GOLD, 24.0 * _lt, ring_center, center=true)

func _draw_pause(sz: Vector2) -> void:
	var cx: float = CENTER_X
	var cy: float = CENTER_Y
	# Point 223: 3-2-1 ghost countdown on resume after blur — shown over the pause.
	if _resume_countdown > 0.0:
		var remain: int = int(ceilf(_resume_countdown))
		var pulse: float = 0.8 + 0.4 * sin(Time.get_ticks_msec() / 1000.0 * 8.0)
		draw_text(str(remain), GOLD, 110.0 * pulse, Vector2(cx, cy - 40.0), center=true)
		draw_text("RESUMING", CYAN, 22.0, Vector2(cx, cy + 70.0), center=true)
		return
	draw_text("PAUSED", TEXT, 72.0, Vector2(cx, cy - 100.0), center=true)
	# Point 102: next session goal on the pause screen.
	if _pause_session_goal != "":
		draw_text(_pause_session_goal, DIM, 17.0, Vector2(cx, cy + 300.0), center=true)
	# Point 280: current goals + bests on the pause screen.
	var gy: float = cy + 140.0
	if _pause_goals.size() > 0:
		draw_text("GOALS", DIM, 17.0, Vector2(cx, gy), center=true)
		gy += 22.0
		for g in _pause_goals:
			var done: bool = g.has("done") and g.done
			var prog: int = int(g.has("progress") and g.progress or 0)
			var tgt: int = int(g.has("target") and g.target or 1)
			var pct: float = clampf(float(prog) / float(max(1, tgt)), 0.0, 1.0)
			var gcolor: Color = done and GOLD or TEXT
			draw_text(String(g.has("desc") and g.desc or "Goal"), gcolor, 17.0, Vector2(cx - 150.0, gy))
			draw_rect(Rect2(cx + 10.0, gy + 3.0, 280.0, 5.0), DIM)
			draw_rect(Rect2(cx + 10.0, gy + 3.0, 280.0 * pct, 5.0), gcolor)
			if done:
				draw_text("DONE", GOLD, 16.0, Vector2(cx + 160.0, gy))
			gy += 22.0
		gy += 10.0
	draw_text("BEST  %d   ROOM BEST  %d" % [_pause_best_score, _pause_room_best], VIOLET, 19.0, Vector2(cx, gy), center=true)
	# Point 169: touch sensitivity slider — track, fill, handle.
	var sens_row: float = cy + 386.0
	var track: Rect2 = _sens_track
	if not track.has_no_area():
		draw_rect(track, SLATE, true, 4.0)
		var fill_w: float = clampf((_sens - 0.5) / 1.5, 0.0, 1.0) * track.size.x
		var fill: Rect2 = Rect2(track.position.x, track.position.y, fill_w, track.size.y)
		draw_rect(fill, CYAN, true, 4.0)
		var hx: float = track.position.x + fill_w
		var handle: Rect2 = Rect2(hx - 8.0, track.position.y - 6.0, 16.0, 22.0)
		draw_rect(handle, TEXT, true, 4.0)
		draw_rect(handle, CYAN, false, 2.0)
	# Point 250: screen shake slider — track, fill, handle.
	var shake_track: Rect2 = _shake_track
	if not shake_track.has_no_area():
		draw_rect(shake_track, SLATE, true, 4.0)
		var fill_w: float = clampf(_shake_level / 100.0, 0.0, 1.0) * shake_track.size.x
		var fill: Rect2 = Rect2(shake_track.position.x, shake_track.position.y, fill_w, shake_track.size.y)
		draw_rect(fill, NVConfig.COLORS.violet, true, 4.0)
		var hx: float = shake_track.position.x + fill_w
		var handle: Rect2 = Rect2(hx - 8.0, shake_track.position.y - 6.0, 16.0, 22.0)
		draw_rect(handle, TEXT, true, 4.0)
		draw_rect(handle, NVConfig.COLORS.violet, false, 2.0)

func _draw_shop(sz: Vector2) -> void:
	var cx: float = CENTER_X
	draw_text("STUNT SCHOOL", TEXT, 48.0, Vector2(cx, 70.0), center=true)
	var coins: int = _shop.has("coins") and int(_shop.coins) or 0
	draw_text("COINS  " + str(coins), GOLD, 30.0, Vector2(cx, 118.0), center=true)
	var tab: String = _shop.has("tab") ? String(_shop.tab) : "upgrades"
	if tab == "upgrades":
		_draw_upgrade_row()
	else:
		_draw_skin_row()

# Point 233: draw the scarf collection grid — preview, condition + progress bar.
func _draw_scarf(sz: Vector2) -> void:
	var cx: float = CENTER_X
	draw_text("SCARF COLLECTION", TEXT, 40.0, Vector2(cx, 70.0), center=true)
	draw_text("%d COINS" % [_scarf_coins], GOLD, 26.0, Vector2(cx, 110.0), center=true)
	var i: int = 0
	var card_w: float = 200.0
	var gap: float = 30.0
	var count: int = max(1, _scarf_skins.size())
	var total_w: float = card_w * float(count) + gap * float(count - 1)
	var start_x: float = (1280.0 - total_w) * 0.5
	var cy: float = 150.0
	while i < _scarf_skins.size():
		var skin: Dictionary = _scarf_skins[i]
		var x: float = start_x + float(i) * (card_w + gap)
		var owned: bool = skin.has("owned") and skin["owned"]
		var equipped: bool = skin.has("equipped") and skin["equipped"]
		var affordable: bool = skin.has("affordable") and skin["affordable"]
		var cost: int = int(skin.has("cost") and skin.cost or 0)
		var name: String = String(skin.has("name") and skin.name or "Skin")
		var desc: String = String(skin.has("desc") and skin.desc or "")
		var progress: float = clampf(float(skin.has("progress") and skin.progress or 0.0), 0.0, 1.0)
		var locked: bool = not owned
		var rect: Rect2 = Rect2(x, cy, card_w, 210.0)
		var c: Color = equipped and GOLD or (owned and CYAN or (affordable and CYAN or DIM))
		draw_rect(rect, PANEL, true, 10.0)
		draw_rect(rect, c, false, 2.0)
		# Preview: head + body + scarf stream; locked skins are dim silhouettes.
		var sx: float = x + card_w * 0.5
		var sy: float = cy + 82.0
		var bc: Color = locked and DIM or NVConfig.hex(String(skin.has("body") and skin.body or "#35E8FF"))
		var sc: Color = locked and DIM or NVConfig.hex(String(skin.has("scarf") and skin.scarf or "#35E8FF"))
		draw_circle(Vector2(sx, sy - 12.0), 10.0, bc)
		draw_rect(Rect2(sx - 11.0, sy, 22.0, 16.0), bc, true, 3.0)
		draw_line(Vector2(sx + 11.0, sy + 4.0), Vector2(sx + 26.0, sy - 8.0), sc, 6.0)
		if locked:
			draw_rect(Rect2(sx - 3.0, sy - 18.0, 12.0, 12.0), DIM, true, 2.0)
			draw_circle(Vector2(sx + 4.0, sy - 20.0), 5.0, DIM)
		draw_text(name, TEXT, 20.0, Vector2(sx, cy + 130.0), center=true)
		if desc.length() > 26:
			desc = desc.substr(0, 24) + "..."
		draw_text(desc, DIM, 13.0, Vector2(sx, cy + 152.0), center=true)
		var _cond: String = skin.has("condition") and String(skin.condition) or ""
		draw_text(_cond, DIM, 15.0, Vector2(sx, cy + 174.0), center=true)
		draw_rect(Rect2(x + 20.0, cy + 194.0, card_w - 40.0, 6.0), SLATE)
		draw_rect(Rect2(x + 20.0, cy + 194.0, (card_w - 40.0) * progress, 6.0), c)
		var state_text: String = equipped and "EQUIPPED" or (owned and "TAP TO EQUIP" or (affordable and "UNLOCK %d" % [cost] or "%d COINS" % [cost]))
		draw_text(state_text, c, 16.0, Vector2(sx, cy + 204.0), center=true)
		i += 1
	draw_text("TAP TO EQUIP (INSTANT PREVIEW)  •  UNLOCK WITH COINS", DIM, 15.0, Vector2(cx, 640.0), center=true)


func _draw_map(sz: Vector2) -> void:
	var cx: float = CENTER_X
	draw_text("PROGRESS MAP", TEXT, 48.0, Vector2(cx, 86.0), center=true)
	# Point 123: mastery stars — total unlocks scarf colours in the shop.
	draw_text("TOTAL STARS  %d" % [_map_total_stars], GOLD, 22.0, Vector2(cx, 124.0), center=true)
	if _map_best_room >= 8:
		draw_text("ALL ROOMS CLEARED — ENDLESS MODE OPEN", GOLD, 24.0, Vector2(cx, 152.0), center=true)
	elif _map_endless:
		draw_text("ENDLESS MODE UNLOCKED", GOLD, 24.0, Vector2(cx, 152.0), center=true)
	var dot: float = 26.0
	var step: float = 144.0
	var start_x: float = cx - step * 3.5
	var y: float = 306.0
	for i in range(1, 9):
		var x: float = start_x + step * float(i - 1)
		var cleared: bool = i <= _map_best_room
		var current: bool = (not cleared) and i == _map_best_room + 1 and _map_best_room < 8
		var c: Color = cleared and CYAN or (current and GOLD or DIM)
		draw_circle(Vector2(x, y), dot + 3.0, SLATE)
		draw_circle(Vector2(x, y), dot, c)
		draw_text("ROOM %d" % [i], TEXT, 18.0, Vector2(x, y + 42.0), center=true)
		draw_text(cleared and "CLEARED" or (current and "NEXT" or "LOCKED"), c, 16.0, Vector2(x, y + 62.0), center=true)
		# Point 105: room variety tag (Bounce / Precision / Speed / Chaos).
		var tidx: int = i - 1
		if tidx >= 0 and tidx < _map_tags.size():
			var tag: Dictionary = _map_tags[tidx]
			var tname: String = tag.has("name") and String(tag["name"]) or ""
			if tname != "":
				var tcolor: Color = (cleared or current) and NVConfig.hex(String(tag.has("color") and tag["color"] or "#8A93B8")) or DIM
				draw_text(tname, tcolor, 14.0, Vector2(x, y + 84.0), center=true)
		if cleared:
			# Point 123: mastery stars on cleared dots (1-3 stars).
			var stars: int = int(_map_room_stars.has(str(i)) and _map_room_stars[str(i)] or 0)
			var sx: float = x - float(stars) * 9.0
			var si: int = 0
			while si < stars:
				draw_circle(Vector2(sx + float(si) * 18.0, y + 96.0), 5.0, GOLD)
				si += 1
			if _map_room_perfects.has(str(i)) and _map_room_perfects[str(i)]:
				draw_star(Vector2(x, y + 112.0), GOLD, 8.0)
			draw_text("CLICK TO REPLAY", DIM, 14.0, Vector2(x, y + 120.0), center=true)
	draw_text("CLEARED ROOMS CAN BE REPLAYED FROM THE MAP. KEEP FLICKING TO UNLOCK THE REST.", DIM, 15.0, Vector2(cx, 640.0), center=true)


func _draw_upgrade_row() -> void:
	var iy: float = 236.0
	var items: Array = _shop.has("items") and _shop.items or []
	var i: int = 0
	while i < items.size():
		var item: Dictionary = items[i]
		var x: float = 24.0 + float(i) * 172.0
		var level: int = item.has("level") and int(item["level"]) or 0
		var max_level: int = item.has("max_level") and int(item["max_level"]) or 0
		var cost: int = item.has("cost") and int(item["cost"]) or 0
		var affordable: bool = item.has("affordable") and item["affordable"] or false
		var maxed: bool = item.has("maxed") and item["maxed"] or false
		var name: String = item.has("name") and String(item["name"]) or "Upgrade"
		var desc: String = item.has("desc") and String(item["desc"]) or ""
		if desc.length() > 26:
			desc = desc.substr(0, 24) + "..."
		var can_act: bool = item.has("can_act") and item["can_act"] or false
		var c: Color = maxed and GOLD or (can_act and CYAN or DIM)
		var rect: Rect2 = Rect2(x, 236.0, 160.0, 100.0)
		draw_rect(rect, PANEL, true, 10.0)
		draw_rect(rect, c, false, 2.0)
		draw_text(name, TEXT, 20.0, Vector2(x + 80.0, 254.0), center=true)
		draw_text(desc, DIM, 13.0, Vector2(x + 80.0, 276.0), center=true)
		var p: int = 0
		while p < max_level:
			draw_circle(Vector2(x + 20.0 + float(p) * 14.0, 298.0), 4.0, p < level and CYAN or DIM)
			p += 1
		var state_text: String = maxed and "MAXED" or (can_act and "BUY %d" % [cost] or "%d COINS" % [cost])
		draw_text(state_text, c, 17.0, Vector2(x + 80.0, 320.0), center=true)
		i += 1

func _draw_skin_row() -> void:
	var iy: float = 236.0
	var skins: Array = _shop.has("skins") and _shop.skins or []
	var i: int = 0
	while i < skins.size():
		var skin: Dictionary = skins[i]
		var x: float = 24.0 + float(i) * 172.0
		var owned: bool = skin.has("owned") and skin["owned"] or false
		var equipped: bool = skin.has("equipped") and skin["equipped"] or false
		var affordable: bool = skin.has("affordable") and skin["affordable"] or false
		var cost: int = skin.has("cost") and int(skin["cost"]) or 0
		var name: String = skin.has("name") and String(skin["name"]) or "Skin"
		var desc: String = skin.has("desc") and String(skin["desc"]) or ""
		var locked: bool = not owned
		var can_act: bool = owned and not equipped or (not owned and affordable)
		var c: Color = owned and (equipped and GOLD or CYAN) or (affordable and CYAN or DIM)
		var rect: Rect2 = Rect2(x, iy, 160.0, 100.0)
		draw_rect(rect, PANEL, true, 10.0)
		draw_rect(rect, c, false, 2.0)
		draw_text(name, TEXT, 20.0, Vector2(x + 80.0, 252.0), center=true)
		# Scarf preview: head + body + scarf stream. Locked skins draw as dim silhouettes
		# with the exact unlock goal shown underneath.
		var sx: float = x + 40.0
		var sy: float = 292.0
		var bc: Color = locked and DIM or NVConfig.hex(String(skin.has("body") and skin["body"] or "#35E8FF"))
		var sc: Color = locked and DIM or NVConfig.hex(String(skin.has("scarf") and skin["scarf"] or "#35E8FF"))
		draw_circle(Vector2(sx, sy - 10.0), 8.0, bc)
		draw_rect(Rect2(sx - 9.0, sy, 18.0, 14.0), bc, true, 3.0)
		draw_line(Vector2(sx + 9.0, sy + 4.0), Vector2(sx + 20.0, sy - 6.0), sc, 5.0)
		if locked:
			draw_rect(Rect2(sx - 2.0, sy - 14.0, 10.0, 10.0), DIM, true, 2.0)
			draw_circle(Vector2(sx + 3.0, sy - 16.0), 4.0, DIM)
		if desc.length() > 26:
			desc = desc.substr(0, 24) + "..."
		draw_text(desc, DIM, 13.0, Vector2(x + 80.0, 278.0), center=true)
		var state_text: String = equipped and "EQUIPPED" or (owned and "EQUIP" or (affordable and "UNLOCK %d" % [cost] or "%d COINS" % [cost]))
		draw_text(state_text, c, 17.0, Vector2(x + 80.0, 310.0), center=true)
		if locked:
			draw_text("GOAL: UNLOCK WITH COINS", DIM, 13.0, Vector2(x + 80.0, 328.0), center=true)
		i += 1



func _draw_banner(sz: Vector2) -> void:
	if _banner_timer <= 0.0 or _banner_text == "":
		return
	var alpha: float = clampf(1.0 - (_banner_timer / _banner_duration), 0.0, 1.0)
	var c: Color = Color(_banner_color.r, _banner_color.g, _banner_color.b, alpha)
	var sc: Color = Color(TEXT.r, TEXT.g, TEXT.b, alpha)
	var cx: float = CENTER_X
	draw_text(_banner_text, c, 56.0, Vector2(cx, 120.0), center=true)
	if _banner_sub != "":
		draw_text(_banner_sub, sc, 26.0, Vector2(cx, 166.0), center=true)

func _draw_hint(sz: Vector2) -> void:
	if _hint_timer <= 0.0 or _hint_text == "":
		return
	_draw_hint_pill(_hint_text)

func _draw_hint_pill(text: String) -> void:
	var f: Font = ThemeDB.fallback_font
	if f == null:
		return
	var w: float = f.get_string_size(text, 24.0).x + 40.0
	var cx: float = CENTER_X
	var rect: Rect2 = Rect2(cx - w * 0.5, 640.0, w, 40.0)
	draw_rect(rect, PANEL, true, 4.0)
	_draw_rect_outline(rect, CYAN, 2.0)
	draw_text(text, TEXT, 24.0, Vector2(cx, 656.0), center=true)

func _draw_toasts(sz: Vector2) -> void:
	var start_y: float = 100.0
	var i: int = 0
	while i < _toasts.size():
		var t: Dictionary = _toasts[i]
		var timer: float = float(t.timer)
		var duration: float = float(t.duration)
		var alpha: float = 1.0
		if timer > duration - 0.8:
			alpha = clampf(1.0 - (timer - (duration - 0.8)) / 0.8, 0.0, 1.0)
		var x: float = float(t.x)
		var y: float = start_y + float(i) * 80.0
		var c: Color = t.has("color") and t["color"] or GOLD
		var tc: Color = Color(c.r, c.g, c.b, alpha)
		var rect: Rect2 = Rect2(1280.0 - 320.0 + (1.0 - alpha) * 60.0, y, 296.0, 64.0)
		draw_rect(rect, PANEL, true, 6.0)
		_draw_rect_outline(rect, c, 2.0)
		var icon: String = t.has("icon") and String(t["icon"]) or "trophy"
		draw_text(icon + "  " + (t.has("title") and String(t["title"]) or ""), tc, 22.0, Vector2(rect.x + 16.0, rect.y + 10.0))
		draw_text(t.has("desc") and String(t["desc"]) or "", Color(TEXT.r, TEXT.g, TEXT.b, alpha * 0.9), 16.0, Vector2(rect.x + 16.0, rect.y + 34.0))
		i += 1

# --- Text helpers ---

func draw_text(text: String, color: Color, size: float, pos: Vector2, center: bool = false, right: bool = false) -> void:
	var f: Font = ThemeDB.fallback_font
	if f == null:
		return
	var w: float = f.get_string_size(text, size).x
	var x: float = pos.x
	if center:
		x = pos.x - w / 2.0
	elif right:
		x = pos.x - w
	draw_string(f, Vector2(x, pos.y), text, color, -1, size)

# Ink-outlined numeral for painterly HUD readability (point 31).
func draw_text_ink(text: String, color: Color, size: float, pos: Vector2, center: bool = false, right: bool = false) -> void:
	var ink: Color = BG
	draw_text(text, ink, size, pos + Vector2(2.0, 2.0), center, right)
	draw_text(text, color, size, pos, center, right)

func fmt(template: String, arg: float) -> String:
	var s: String = str(arg)
	var dot: int = s.find(".")
	if dot >= 0:
		if s.length() > dot + 2:
			s = s.substr(0, dot + 2)
		elif s.length() == dot + 1:
			s = s + "0"
	else:
		s = s + ".0"
	return s

func _draw_rect_outline(rect: Rect2, color: Color, width: float = 1.0) -> void:
	var tl: Vector2 = rect.position
	var tr: Vector2 = rect.position + Vector2(rect.size.x, 0.0)
	var bl: Vector2 = rect.position + Vector2(0.0, rect.size.y)
	var br: Vector2 = rect.position + rect.size
	draw_line(tl, tr, color, width)
	draw_line(tr, br, color, width)
	draw_line(br, bl, color, width)
	draw_line(bl, tl, color, width)

# Point 162: five-pointed star for perfect-room gold star on map dots.
func draw_star(center: Vector2, color: Color, radius: float) -> void:
	var pts: Array = []
	for i in range(10):
		var a: float = PI * 2.0 * float(i) / 10.0 - PI * 0.5
		var r: float = radius if i % 2 == 0 else radius * 0.4
		pts.append(center + Vector2(cos(a), sin(a)) * r)
	draw_polygon(pts, [color])
