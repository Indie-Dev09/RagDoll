extends Node2D
## RAGDOLL RICOCHET — main simulation glue (lead-owned, docs/CONTRACT.md §main.gd).
## States: TITLE, PLAYING, DRAFT, PAUSED, OVER.
## Builds the world tree in _ready and wires every module strictly through the
## module APIs in docs/CONTRACT.md. Only main.gd/main.tscn are lead-owned here.

# --- Runtime world tree (built in _ready; main.tscn keeps only the Main node) ---
var world: Node2D
var ragdoll: NVRagdoll
var hazard_layer: NVHazardLayer
var fx_layer: NVFXLayer
var canvas: CanvasLayer
var ui: NVUILayer
var audio: NVGameAudio
var portal: RefCounted            # instance of res://src/portal.gd (no class_name)
var save: NVSaveData

# --- Config shorthands ---
const HAZARDS: Dictionary = NVConfig.HAZARDS
const SCORE: Dictionary = NVConfig.SCORE
const PHYSICS: Dictionary = NVConfig.PHYSICS
const CARD_ORDER: Array[String] = NVConfig.CARD_ORDER

# Point 220: soak-test / memory-soak debug overlay (F3 toggles).
# Stripped in release: set DEBUG_BUILD = false before exporting to portals.
const DEBUG_BUILD := true
# Point 220: overlay state (debug builds only).
var _dbg_show: bool = false
var _dbg_tick: float = 0.0
var _dbg_fps: int = 0
var _dbg_draw_calls: int = 0
var _dbg_live_particles: int = 0
var _dbg_static_mb: float = 0.0
# Point 287: frame-time graph — rolling buffer (last 60 frames) + worst-frame ms this session.
var _dbg_frame_times: Array = []
var _dbg_frame_idx: int = 0
var _dbg_worst_frame_ms: float = 0.0
# Point 288: draw-call trim — skyline windows batched per frame; logged once.
var _dbg_trim_windows: int = 0
var _dbg_trim_logged: bool = false
# Point 290: flight apex tracking for the debug thumbnail pose.
var _flight_peak_y: float = 0.0
# Point 290: portal thumbnail moment — armed pose flag (debug key).
var _thumbnail_pose: bool = false

# Point 253: resize/rotate survival — track viewport size changes so the run
# is never reset when the iframe resizes or rotates mid-flight.
var _screen_size: Vector2 = Vector2.ZERO
var _resize_count: int = 0
# Point 254: low-end FPS auto-quality tiers (0=high, 1=med, 2=low).
var _quality_tier: int = 0
var _fps_low_acc: float = 0.0
var _fps_hi_acc: float = 0.0
# Point 256: error boundary — friendly restart screen on unexpected script error.
var _error_state: bool = false
var _error_msg: String = ""
# Point 255: audio unlock on first gesture + -12 dB music duck during ads.
var _touch_or_click_handled: bool = false
var _gestures_done: bool = false
var _first_gesture_t: float = 0.0
# Point 257: first-input analytics markers (local, no network).
var _session_start_ms: float = 0.0
var _first_launch_ms: float = -1.0
var _launched_ever: bool = false
var _deaths_room1: int = 0
var _retries_session: int = 0
# Point 260: soak + leak check — per-minute console logging in endless soak.
var _soak_log_acc: float = 0.0

# --- Game state ---
enum GameState { TITLE, PLAYING, DRAFT, PAUSED, OVER }
var state: GameState = GameState.TITLE

# Run data
var run_seed: int = 0
var daily: bool = false
var daily_key: String = ""
var current_room: int = 1
const ROOMS_TOTAL: int = 8
var rooms_cleared_run: int = 0
var score: int = 0
var coins_run: int = 0
var impacts_total: int = 0
var run_time: float = 0.0
var best_flick_run: int = 0
var pit_save_used_ever: bool = false

# Endless mode: active after clearing all 8 rooms; rooms keep escalating.
var endless_mode: bool = false
var endless_level: int = 0

# --- Batch 21: Session Length, Retention & Playgama Ads ---

# Point 203: every 3rd run offers pick-1-of-2 free modifiers for next run only.
var _runs_played: int = 0
var _modifier_offered: bool = false
var _next_run_modifiers: Dictionary = {}   # { id: {name, desc, fx: {...}} } applied one run only
# Point 204: bank-or-risk combo at x5+.
var _combo_banked: int = 0
var _combo_bank_available: bool = false
var _combo_bank_value: int = 0
# Point 203: one-run-only modifiers applied from a pick-1-of-2 offer.
var _mod_low_gravity: bool = false
var _mod_coin_magnet: bool = false
var _mod_extra_bounce: bool = false
# Point 205: mystery crate drops every ~400 m.
var _crate_next_distance: float = 400.0
var _crate_active: bool = false
var _crate_pos: Vector2 = Vector2.ZERO
var _crate_kind: String = ""
var _crate_revealed: bool = false
# Point 205: mystery crate drops every ~400 m (glow drawn via fx_layer pulse).
var _crate_glow_t: float = 0.0
# Point 206: one-hit shield absorbs one hazard death, shatters with slow-mo.
var _shield_active: bool = false
var _shield_until: float = 0.0
var _shield_ring_t: float = 0.0
var _shield_active: bool = false
var _shield_until: float = 0.0
# Point 207: ad timing gate — 3 deaths OR 90s gameplay, whichever later, 20s between ads.
var _deaths_this_run: int = 0
var _deaths_total: int = 0
var _last_ad_time: float = 0.0
var _ad_awaiting_resume: bool = false
# Point 222: death-to-retry — 0.3s freeze showing cause of death, then instant retry.
var _death_freeze_until: float = 0.0
var _death_cause: String = ""
# Point 273: death replay ghost — 2s translucent replay of the fatal arc.
var _death_path: Array = []
var _death_replay_until: float = 0.0
var _death_hazard_pos: Vector2 = Vector2.ZERO
var _death_hazard_kind: String = ""
# Point 223: auto-pause on blur + 3-2-1 ghost countdown on resume.
# The countdown ticks via _resume_countdown_timer (PAUSE_MODE_ALWAYS) so it
# keeps advancing while the scene tree is paused on blur.
var _blur_paused: bool = false
var _resume_countdown_timer: Timer
var _resume_ticks: int = 0
# Point 224: periodic autosave interval (every change is also saved inline).
var _autosave_timer: float = 0.0
# Point 226: hint escalation stage (0 = none, 1 = cannon glow, 2 = ghost arc).
var _hint_escalation_stage: int = 0
# Point 227: last detected input device (touch / mouse / keyboard).
var _last_input_device: String = ""
# Point 209: rewarded continue once per endless run from last checkpoint.
var _continue_used_this_run: bool = false
# Point 201/202: near-best tease on the end screen.
var _near_best_tease: bool = false

# Point 232: play streak — consecutive days played (any mode), coin bonus day 2/3/7.
var _play_streak_checked_today: bool = false
# Point 235: personal-best ghost distance for endless (faint ghost arc/marker).
var _pb_ghost_distance: float = 0.0
# Point 239: ricochets this run (wall bounces), for the 100-ricochet badge.
var _ricochets_run: int = 0
# Point 239: combo x10 badge flag this run.
var _combo_x10_achieved: bool = false
# Point 239: 500m run badge flag this run.
var _run_500m_achieved: bool = false
# Point 240: next endless biome-shift distance (every 500 m).
var _next_biome_shift: float = 500.0
# Point 238: comeback shield granted this session (after 24h+ absence).
var _comeback_shield_granted: bool = false
# Point 236: weekly goals — 3 rotating goals with coin payout.
var _weekly_goals: Array = []
# Point 236: sub-meter distance accumulator for the weekly distance goal.
var _weekly_distance_accum: float = 0.0
# Point 233: scarf collection screen state.
var _scarf_collection: bool = false

# Point 89: deaths in the current room; after 3, an optional (never forced)
# slow-mo aim assist is offered via the S key or the pause menu.
var deaths_in_room: int = 0
var slow_mo_offered: bool = false
var slow_mo_active: bool = false

# Point 92: rewarded revive, once per run, hooks only.
var revive_used_this_run: bool = false

# Point 102: session goal ladder (1/3/5/10 min goals, toast + coin bonus).
var _session_time: float = 0.0
var _session_rooms: int = 0
var _session_coins: int = 0
var _session_perfects: int = 0
var _session_goals: Array = []
# Point 104: combo meter (0-100, drains slowly, refills on bounces/coins, bonus at run end).
var _combo_meter: float = 0.0
var _combo_tick_acc: float = 0.0
# Point 246: combo timer tick in the last second.
var _combo_bonus_paid: bool = false
# Point 106: ghost of best run per room.
var _room_ghosts: Dictionary = {}
var _room_ghost_best: Dictionary = {}
var _room_start_time: float = 0.0
# Point 108: unlock pacing (first scarf ~5 min, second ~20 min).
var _session_unlocks: int = 0
var _session_start_time: float = 0.0
# Point 109: ad-break countdown between runs.
var _ad_countdown: float = 0.0
var _ad_skippable: bool = false
var _ad_break_pending: bool = false
# Point 110: exit survey response.
var _exit_survey: String = ""
# Point 113: position of the most recent room failure (near-miss retry).
var _fail_pos: Vector2 = Vector2.ZERO
# Point 114: streak flame — consecutive rooms cleared without failing.
var _room_streak: int = 0
# Point 115: power flick — one super-bounce flick granted by a golden pickup.
var power_flick: int = 0
# Point 118: reused HUD dictionary so _update_hud() allocates nothing per frame.
var _hud_cache: Dictionary = {}
# Point 118: reused array for completed session goals (avoids per-frame []).
var _goal_completed: Array = []
# Point 117: low-end perf guard — frame-time sampling.
var _frame_time_acc: float = 0.0
var _frame_samples: int = 0
var _low_end: bool = false
# Point 174: wind gusts — periodic sideways force + streaks (chaos rooms).
var _wind_dir: Vector2 = Vector2.ZERO
var _wind_until: float = 0.0

# Point 121: per-run 60s funnel flag — counted once per run.
var _funnel_60s_done: bool = false
# Point 122: continue card offer state on the title screen.
var _continue_available: bool = false
# Point 123: coins available vs collected in the current room (all-coins star).
var _room_coin_total: int = 0
var _coins_collected_room: int = 0
# Point 124: weekly challenge state.
var weekly: bool = false
var weekly_key: String = ""
# Point 128: undo — one pre-flick snapshot per room, usable once per room.
var _undo_available: bool = false
var _undo_used_this_room: bool = false
var _undo_snap_pos: Vector2 = Vector2.ZERO
var _undo_snap_vel: Vector2 = Vector2.ZERO
var _undo_snap_flicks: int = 3
# Point 129: room timer for the pace split at exit.
var _room_timer: float = 0.0
# Point 129: pace split text/color drawn on the draft screen after a clear.
var _pace_split_text: String = ""
var _pace_split_color: Color = NVConfig.COLORS.gold
# Point 131: brief invulnerability after a rewarded revive.
var _revive_invuln_until: float = 0.0
# Point 132: rewarded hint/extra-flick opt-in — local counter for this session.
var _hint_extra_flick_this_session: int = 0
# Point 133: interstitial pacing — min 180s between ads, none first 60s / mid-room / mid-combo.
var _last_ad_time: float = 0.0
# Point 134: one-minute reach saver — hint + softened hazards if room1 not cleared by 45s.
var _room1_start_time: float = 0.0
var _room1_hint_shown: bool = false
# Point 135: session-depth toasts at 2/4/6 min with coin bonus.
var _session_milestone_awarded: Dictionary = {}
# Point 136/137: run-summary card + rewarded double-coins once per run.
var _double_coins_used: bool = false
# Point 139: mode play counts + NEW dot if unplayed today.
var _mode_play_counts: Dictionary = {}

# Point 141: first-10-seconds guided room state.
var _first_10s_guided: bool = false
var _first_10s_target: Vector2 = Vector2.ZERO
var _first_10s_coin_arc: bool = false
var _first_10s_nice_bounce: bool = false

# Point 142: three coach marks — drag/release/bounce.
var _coach_drag_done: bool = false
var _coach_release_done: bool = false
var _coach_bounce_done: bool = false
var _coach_bounce_count: int = 0

# Point 143: failure help — per-room fail count and cause-specific tips.
var _fail_count_room: int = 0
var _fail_reason_last: String = ""

# Point 144: first-session goal ladder — 4 stages.
var _first_session_goal_clear_room1: bool = false
var _first_session_goal_2_bounce: bool = false
var _first_session_goal_10_coins: bool = false
var _first_session_goal_try_mode: bool = false

# Point 145: weekly challenge card.
var _weekly_challenge_goal: String = "25 wall bounces"
var _weekly_challenge_progress: int = 0
var _weekly_challenge_type: String = "bounces"

# Point 146: daily bonus chest.
var _daily_bonus_available: bool = false
var _daily_bonus_coins: int = 0

# Point 147: drop-off funnel counters.
var _funnel_first_room_started: bool = false
var _funnel_fails_before_clear: int = 0
var _funnel_coach_completed: bool = false

# Point 148: newcomer menu simplification.
var _title_first_clear_done: bool = false

# Point 149: near-miss close-to-best.
var _near_miss_close_best_score: int = 0
# Point 162: perfect-room state (zero damage taken on a cleared room).
var _room_damaged: bool = false
# Point 165: previous-attempt ghost trail per room (faint dots, same room).
var _room_ghost_last: Dictionary = {}
# Point 163: revive offer countdown (seconds left).
var _revive_left: float = 0.0
# Point 164: combo milestones already paid (toast + shower shown once).
var _combo_milestones_paid: Dictionary = {5: false, 10: false, 20: false}
# Point 170: clipboard backup import in flight.
var _import_awaiting: bool = false
# true while the current drag came from the screen (touch).
var _touch_drag: bool = false

# Point 261: trick-shot callouts — live multi-surface chain names.
var _trick_surfaces: Array = []
var _trick_chain_floor: bool = false
var _trick_skyline: bool = false
var _callout_until: float = 0.0
var _callout_text: String = ""
var _callout_color: Color = NVConfig.COLORS.cyan
var _callout_scale: float = 1.0
# Point 263: one mid-air nudge per flight — refills only on a clean pad bounce.
var _nudge_available: bool = false
var _nudge_used: bool = false
var _nudge_cooldown_until: float = 0.0
var _nudge_flare_until: float = 0.0
var _nudge_side: int = 1
# Point 264: pad charge timing.
var _pad_charge: float = 0.0
var _pad_full: bool = false
# Point 265: wind gust telegraphs (endless).
var _gust_cooldown: float = 0.0
var _gust_telegraph_until: float = 0.0
var _gust_dir: Vector2 = Vector2.ZERO
# Point 267: combo decay choice at x8.
var _combo_gamble_until: float = 0.0
var _combo_gamble_active: bool = false
var _combo_gamble_fast: bool = false
var _combo_gamble_holding: bool = false
var _combo_gamble_hold_start: float = 0.0
# Point 268: landing roll scoring.
var _roll_active: bool = false
var _roll_dist: float = 0.0
var _roll_dust_t: float = 0.0
# Point 269: rival marker at 75 % of personal best (endless).
var _rival_distance: float = 0.0
var _rival_passed: bool = false
# Point 270: room mutator of the day.
var _daily_mutator: String = ""
var _coin_rain_t: float = 0.0

# Point 90: build version shown on the title screen.
const VERSION: String = "1.0.0"
# Point 163: rewarded revive cost in coins (deducted when accepted).
const REVIVE_COST: int = 50

# Point 264: pad charge timing — pads charge over 1.2 s; a full pad launches
# 25 % harder with a chime.
const PAD_CHARGE_TIME: float = 1.2
const PAD_LAUNCH_MULT: float = 1.25
# Point 263: one mid-air nudge per flight.
const NUDGE_COOLDOWN: float = 1.0
const NUDGE_IMPULSE: float = 160.0
const NUDGE_LIFT: float = 60.0
# Point 265: wind gust telegraphs (endless).
const GUST_TELEGRAPH_TIME: float = 1.0
const GUST_LAST: float = 1.5
# Point 266: breakable crate walls.
const CRATE_SHATTER_SPEED: float = 300.0
const CRATE_HP: int = 3
# Point 267: combo decay choice at x8 — bank now or hold to gamble for x10.
const COMBO_GAMBLE_CHAIN: int = 8
const COMBO_GAMBLE_TARGET: int = 10
const COMBO_GAMBLE_WINDOW: float = 1.0
const COMBO_GAMBLE_HOLD: float = 0.5
# Point 268: landing roll scoring.
const ROLL_POINTS_PER_M: int = 6
const PRECISION_RADIUS: float = 60.0

# Room flick economy
var flicks_left: int = 3
var flicks_max: int = 3
var flicks_used_room: int = 0
var flick_impacts: int = 0

# Style chain (decays 1.2 s after last scoring event)
var style_chain: int = 0
var style_timer: float = 0.0
var style_mult: float = 1.0
var style_base: int = 0

# Card stacks (per run): id -> count
var stacks: Dictionary = {}
var flicks_bonus_next: int = 0        # encore refund

# Physics modifier members (recomputed on room load and card pick)
var gravity_mult: float = 1.0
var launch_power_mult: float = 1.0
var bounce_mult: float = 1.0
var friction_mult: float = 1.0
var mass_mult: float = 1.0
var pickup_radius_mult: float = 1.0
var pickup_radius_bonus: float = 0.0
var coin_mult: float = 1.0
var fan_mult: float = 1.0
var impact_mult: float = 1.0
var head_mult: float = 1.0

# Aim / drag
var dragging: bool = false
var drag_start: Vector2 = Vector2.ZERO
var drag_end: Vector2 = Vector2.ZERO
var pull_anchor: Vector2 = Vector2.ZERO
var _room_slingshot: Vector2 = Vector2.ZERO
# Point 278: one-hand keyboard aim — arrows aim, hold to charge, Space launch.
var _kb_aim_dir: Vector2 = Vector2(1.0, 0.0)
var _kb_charge: float = 0.0
var _kb_aiming: bool = false

# Live doll state
var is_launched: bool = false
var settled: bool = true
var settle_timer: float = 0.0
var flight_timer: float = 0.0
var exit_reached_this_room: bool = false
var last_rest_pos: Vector2 = Vector2.ZERO
var pit_saves_left: int = 0

# Juice / timing
var hitstop_until: float = 0.0
var shake: float = 0.0
# Point 244: landing prediction dot — faint dot where the doll will land if no input.
var _landing_dot_pos: Vector2 = Vector2.ZERO
var _landing_dot_alpha: float = 0.0
# Point 97: clamp the first delta after the window regains focus so a large
# tab-away gap never jumps the sim / run clock (no physics jump on regain).
var _delta_guard: bool = false
var interstitial_shown: bool = false

# Camera / juice (sunset painterly look)
var _camera_offset: Vector2 = Vector2.ZERO
var _camera_zoom: float = 1.0
var _cam_prev_dir: Vector2 = Vector2.ZERO
var _cam_overshoot: Vector2 = Vector2.ZERO
var _cloud_time: float = 0.0
var _bird_time: float = 0.0
var _time_of_day: float = 0.0   # 0.0 = golden hour, 1.0 = deep dusk
var _ambient_timer: float = 0.0 # ambient particle emitter timer
var _input_buffer: float = 0.0        # buffered release/restart intent (~0.1 s)
var _buffered_restart: bool = false
var _coyote_until: float = 0.0        # grace after settling to still re-aim / nudge
var _run_start_time: float = 0.0      # first-10-seconds hook clock
var _first_10s_hook_done: bool = false
# Point 191: mid-action first launch — skip title, go straight to Room 1.
var _mid_action_launch: bool = false
# Point 192: one-tap first launch — preset sweet angle, armed for the first 5 s.
var _one_tap_armed: bool = false
var _one_tap_until: float = 0.0
# Point 194: oversized first targets (rooms 1-3), normal from Room 4.
var _target_scale_mult: float = 1.0
# Point 195: aim sensitivity curve + deadzone + release smoothing.
var _drag_curve_t: float = 0.0
var _drag_last_dist: float = 0.0
# Point 198: fail-forward — first 60 s respawn at last pad, combo kept half.
var _fail_forward_until: float = 0.0
var _checkpoint_pos: Vector2 = Vector2.ZERO
# Point 200: idle cannon pulse + suggested ghost arc.
var _aim_idle_until: float = 0.0
var _ghost_arc_dir: Vector2 = Vector2.ZERO
var _ghost_arc_power: float = 0.0
var _ghost_arc_shown: bool = false
# Point 182: cached sunset gradient bands — rebuilt once per time-of-day keyframe
# and drawn without per-frame Color construction or array allocation.
var _sunset_bands: PackedColorArray = PackedColorArray()
var _sunset_bands_dirty: bool = true
# Point 186: combo pop scale — peaks on a style-chain gain, decays visibly.
var _combo_pop: float = 0.0
# Point 187: room transition wipe — sunset curtain, skippable with one tap.
var _wipe_until: float = 0.0
var _wipe_skip_locked: bool = false
# Point 151: ghost hand fade after first launch (room 1, first time only).
var _hand_fade_start: float = 0.0
var _hand_fade_until: float = 0.0
var _hand_fade_duration: float = 1.0

var _room_exit: Vector2 = Vector2.ZERO
# Goals ladder (point 34): 3 active goals per run.
var _goals: Array = []
var _goals_completed: int = 0
var _near_miss_count: int = 0
var _max_flight_single: int = 0    # best single-launch flight, tenths of a second
# Distance traveled (point 39: endless distance banners).
var _distance_run: float = 0.0
var _best_distance: int = 0
# Point 304: milestone banners — once per run each.
var _ms_500_done: bool = false
var _ms_1000_done: bool = false
var _ms_2500_done: bool = false
var _next_distance_banner: float = 100.0
# Combo banking pulse (point 32).
var _style_pulse_timer: float = 0.0
# Near-miss slow-mo (point 45): hazard clock slows briefly on a near miss.
var _slow_mo_until: float = 0.0
# Ghost of best endless run (point 46): recorded flight path replayed when
# save.ghost_enabled is true (off by default).
var _run_path: Array[Vector2] = []
var _ghost_path: Array[Vector2] = []
var _audio_initialized: bool = false   # audio buffers built lazily after title
# Cached star positions (night sky) — generated once, reused each frame (no per-frame RNG).
var _star_positions: Array[Vector2] = []
# Cached foreground grass tufts — generated once, reused each frame (no per-frame RNG).
var _grass_positions: Array = []
# Shared RNG for per-frame _draw() randomness (avoids new RandomNumberGenerator each frame).
var _draw_rng: RandomNumberGenerator = RandomNumberGenerator.new()

# Point 285: personal-best proximity audio (heartbeat within 10% of best, record jingle once per run).
var _pb_heartbeat_t: float = 0.0
var _pb_heartbeat_played: bool = false
var _pb_passed_played: bool = false
# Point 289: input-to-photon debug counter (pointer-down -> aim arc visible -> release -> launch).
var _aim_down_frame: int = 0
var _launch_frame: int = 0
var _input_to_photon_worst: int = 0
# Point 286: idle attract mode (title ghost demo after 20s idle).
var _attract_idle: float = 0.0
var _attract_active: bool = false
# Point 290: portal thumbnail moment pose (debug key).
var _thumbnail_armed: bool = false
# Point 284: comeback run guarantee active this room (early pad chain + coin arc, no early hazards).
var _comeback_guarantee_active: bool = false
# Point 289: input-to-photon frame counter + debug worst-case log.
var _frame: int = 0
var _aim_arc_visible_frame: int = 0
# Point 291: launch anticipation — 120 ms squash + rising creak before the stretch-pop launch.
var _launch_ready_at: float = 0.0
var _launch_queued: Vector2 = Vector2.ZERO
# Point 292: first-bounce teaching — room 1's first pad pulses until the first bounce.
var _first_bounce_done: bool = false
var _teach_pad_pos: Vector2 = Vector2.ZERO
var _teach_pulse_at: float = 0.0
# Point 294: landing-grade coin multiplier for the next coin pickup.
var _grade_coin_mult: float = 1.0
var _grade_mult_until: float = 0.0
# Point 296: near-miss slow-mo cooldown (max once per 5 s).
var _nm_slow_cooldown_until: float = 0.0
# Point 300: silhouette style index, changes at each sunset shift.
var _sunset_style: int = 0
# Point 298: aim cancel — true once the pull has moved past the cancel deadzone.
var _aim_pulled_away: bool = false

# Screen flow
var wipeout_reason: String = ""
var _draft_choices: Array = []
var _last_payout_text: String = ""
var _last_over_data: Dictionary = {}
var _shop_from: String = ""

var _app_start_ms: float = Time.get_ticks_msec()

func _ready() -> void:
	randomize()
	# Point 258: mouse emulates touch so the touch-target audit can be
	# verified on desktop builds as well as on real touch devices.
	ProjectSettings.set_setting("input/devices/pointing/emulate_touch_from_mouse", true)
	# Point 253: capture initial viewport size so resize/rotate can be detected.
	_screen_size = get_viewport_rect().size
	# Point 257: session start time for time-to-first-launch analytics.
	_session_start_ms = Time.get_ticks_msec()
	# Point 140: perf budget guard — time-to-first-frame.
	save.ttf_ms = (Time.get_ticks_msec() - _app_start_ms)

	# --- Build the UI tree. Gameplay layers (world, hazards, ragdoll, fx) are
	# built lazily in _build_world() on first run start so the title screen
	# stays lightweight for startup memory. ---
	canvas = CanvasLayer.new()
	canvas.layer = 10
	add_child(canvas)

	ui = NVUILayer.new()
	ui.anchors_preset = Control.PRESET_FULL_RECT
	ui.process_mode = Node.PROCESS_MODE_ALWAYS
	canvas.add_child(ui)

	audio = NVGameAudio.new()
	add_child(audio)
	# Point 223: resume countdown timer keeps ticking while the tree is
	# paused (blur pause) so the 3-2-1 ghost countdown can auto-resume.
	_resume_countdown_timer = Timer.new()
	_resume_countdown_timer.wait_time = 1.0
	_resume_countdown_timer.one_shot = false
	_resume_countdown_timer.autostart = false
	_resume_countdown_timer.pause_mode = Node.PAUSE_MODE_ALWAYS
	_resume_countdown_timer.timeout.connect(_on_resume_countdown_tick)
	add_child(_resume_countdown_timer)

	portal = load("res://src/portal.gd").new()

	# --- Signal wiring (exact signatures per CONTRACT.md) ---
	ui.play_pressed.connect(_start_run)
	ui.daily_pressed.connect(_start_daily_run)
	ui.endless_pressed.connect(_start_endless_run)
	ui.shop_pressed.connect(_open_shop)
	ui.shop_closed.connect(_close_shop)
	ui.retry_pressed.connect(_restart_run)
	ui.title_pressed.connect(_goto_title)
	ui.card_chosen.connect(_on_card_chosen)
	ui.next_pressed.connect(_on_next_pressed)
	ui.daily_seed_pressed.connect(_on_copy_daily_seed)
	ui.reroll_pressed.connect(_reroll_draft)
	ui.shop_buy.connect(_on_shop_buy)
	ui.shop_unlock_skin.connect(_on_shop_unlock_skin)
	ui.shop_equip_skin.connect(_on_shop_equip_skin)
	ui.pause_pressed.connect(_pause_game)
	ui.resume_pressed.connect(_resume_game)
	ui.mute_pressed.connect(_toggle_mute)
	ui.ghost_pressed.connect(_toggle_ghost)
	ui.shake_pressed.connect(_toggle_shake)
	ui.flash_pressed.connect(_toggle_flash)
	ui.dots_pressed.connect(_toggle_dots)
	ui.grain_pressed.connect(_toggle_film_grain)
	ui.map_pressed.connect(_show_map)
	ui.map_replay.connect(_start_run_at)
	ui.revive_pressed.connect(_on_revive)
	ui.slow_mo_pressed.connect(_toggle_slow_mo)
	ui.exit_survey.connect(_on_exit_survey)
	ui.continue_pressed.connect(_resume_continue)
	ui.weekly_pressed.connect(_start_weekly_run)
	ui.scarf_pressed.connect(_show_scarf_collection)
	ui.motion_pressed.connect(_toggle_motion)
	ui.high_contrast_pressed.connect(_toggle_high_contrast)
	ui.haptics_pressed.connect(_toggle_haptics)
	ui.large_text_pressed.connect(_toggle_large_text)
	ui.undo_pressed.connect(_undo_flick)
	ui.hint_pressed.connect(_on_hint_pressed)
	ui.double_coins_pressed.connect(_on_double_coins_pressed)
	ui.bank_pressed.connect(_on_bank_pressed)
	ui.run_continue_pressed.connect(_on_run_continue_pressed)
	ui.modifier_chosen.connect(_on_modifier_chosen)
	ui.daily_bonus_pressed.connect(_on_daily_bonus_pressed)
	ui.coach_mark_done.connect(_on_coach_mark_done)
	ui.share_pressed.connect(_on_share_pressed)
	# Point 170: save backup export / import via clipboard code string.
	ui.backup_export_pressed.connect(_on_backup_export)
	ui.backup_import_pressed.connect(_on_backup_import)
	# Point 169: touch sensitivity slider.
	ui.touch_sensitivity_changed.connect(_on_touch_sensitivity_changed)

	portal.ad_state_changed.connect(ui.set_ad_busy)
	portal.audio_enabled_changed.connect(_on_audio_enabled_changed)
	portal.ad_state_changed.connect(_on_ad_state_changed)
	portal.pause_requested.connect(_pause_game)
	portal.resume_requested.connect(_resume_game)

	# --- Subsystems ---
	save = NVSaveData.new()
	save.load_data()
	ui.save = save
	audio.set_muted(save.muted)

	portal.boot()
	# Precompute static draw data once (reused each frame; no per-frame RNG allocations).
	var _star_rng: RandomNumberGenerator = RandomNumberGenerator.new()
	_star_rng.seed = 2026
	for _ in range(40):
		_star_positions.append(Vector2(_star_rng.randi_range(0, 1280), _star_rng.randi_range(40, 520)))
	var _grass_rng: RandomNumberGenerator = RandomNumberGenerator.new()
	_grass_rng.seed = run_seed * 131 + 777
	for _g in range(12):
		var _edge: bool = _grass_rng.randf() < 0.5
		var _gx: float = _edge ? _grass_rng.randi_range(0, 70) : _grass_rng.randi_range(1210, 1280)
		var _gh: float = float(_grass_rng.randi_range(6, 16))
		_grass_positions.append({"x": _gx, "h": _gh, "edge": _edge})
	_draw_rng.randomize()

	# Point 191: mid-action first launch — skip the title tap on the very first
	# play, open Room 1 with the cannon loaded and go straight into the run.
	if not save.first_launch_done:
		save.first_launch_done = true
		save.start_mode = "rooms"
		save.save_data()
		# Point 192: arm the one-tap preset launch for the first 5 s.
		var _now_rl: float = Time.get_ticks_msec() / 1000.0
		_one_tap_armed = true
		_one_tap_until = _now_rl + 5.0
		_start_run()
	else:
		# Point 270: room mutator of the day chip on the title — same for
		# everyone, derived from the UTC daily seed, no server.
		ui.set_daily_mutator(_pick_daily_mutator())
		ui.show_title(_title_data())
	portal.notify_ready()

func _notification(what: int) -> void:
	# Point 84 + 97: focus/blur safety. On blur: auto-pause + mute audio.
	# On regain: 3-2-1 ghost countdown then auto-resume (never punish tab switch).
	var now: float = Time.get_ticks_msec() / 1000.0
	# Point 253: resize/rotate survival — canvas rescales on iframe resize or
	# rotation mid-flight; the run is never reset.
	if what == MainLoop.NOTIFICATION_WM_SIZE_CHANGED:
		var new_size: Vector2 = get_viewport_rect().size
		if new_size != _screen_size:
			_screen_size = new_size
			_resize_count += 1
			print("Resize/rotate: %dx%d (change #%d)" % [int(new_size.x), int(new_size.y), _resize_count])
		return
	if what == MainLoop.NOTIFICATION_WM_FOCUS_OUT:
		if state == GameState.PLAYING:
			_pause_game()
			_blur_paused = true
		# Cancel any in-flight resume countdown so we never auto-resume
		# while the tab is still hidden.
		if _resume_ticks > 0 and _resume_countdown_timer != null:
			_resume_countdown_timer.stop()
			_resume_ticks = 0
			ui.set_resume_countdown(0.0)
		audio.set_muted(true)
	elif what == MainLoop.NOTIFICATION_WM_FOCUS_IN:
		if _blur_paused and state == GameState.PAUSED:
			_resume_ticks = 3
			ui.set_resume_countdown(3.0)
			_delta_guard = true
			if _resume_countdown_timer != null:
				_resume_countdown_timer.stop()
				_resume_countdown_timer.start()
		else:
			_delta_guard = true

# Build gameplay layers (world, hazards, ragdoll, fx) once, lazily on first run start.
# Keeping this out of _ready() keeps the title screen lightweight for startup memory.
func _build_world() -> void:
	world = Node2D.new()
	world.name = "World"
	add_child(world)

	hazard_layer = NVHazardLayer.new()
	world.add_child(hazard_layer)

	ragdoll = NVRagdoll.new()
	world.add_child(ragdoll)   # drawn after hazards so the doll sits on top
	hazard_layer.ragdoll_ref = ragdoll

	fx_layer = NVFXLayer.new()
	fx_layer.z_index = 5
	world.add_child(fx_layer)
	# Signal wiring (gameplay layers, exact signatures per CONTRACT.md).
	ragdoll.body_impact.connect(_on_body_impact)
	hazard_layer.hazard_contact.connect(_on_hazard_contact)
	hazard_layer.near_miss.connect(_on_near_miss)
	hazard_layer.coin_collected.connect(_on_coin_collected)
	hazard_layer.coin_pulled.connect(_on_coin_pulled)   # point 243: magnet trail pitch blip
	hazard_layer.exit_reached.connect(_on_exit_reached)
	hazard_layer.cannon_fired.connect(_on_cannon_fired)   # point 79

	ragdoll.build(NVConfig.get_skin(save.equipped_skin))
	_recompute_modifiers()
	ragdoll.set_physics(_physics_cfg())

# --- Run flow ---

# One-time run initialization: seed, wallet, goals, modifiers. Then _load_room()
# places the doll at the first room, or any room for a map replay (point 85).
func _begin_run(daily_run: bool, weekly_run: bool = false) -> void:
	# Build gameplay layers lazily on first run start (keeps title-screen memory low).
	if world == null:
		_build_world()
	# Build heavy audio buffers lazily after the title screen (keeps startup memory low).
	if not _audio_initialized:
		audio.init()
		_audio_initialized = true
	# Point 203: count runs for the every-3rd-run modifier offer (resumes/map replays opt out via _skip_modifier_offer).
	_runs_played += 1
	_skip_modifier_offer = false
	# Point 283: track runs this session (run 3 bonus modifier, run 5 coin chest, stop hook after run 5).
	save.session_runs += 1
	save.save_data()
	# Point 203: apply modifiers chosen in the previous run's offer, then clear them.
	_apply_next_run_modifiers()
	_next_run_modifiers = {}
	# Reset Batch 21 run-only state.
	_combo_banked = 0
	_combo_bank_available = false
	_crate_active = false
	_crate_revealed = false
	_crate_next_distance = 400.0   # _distance_run is reset to 0 below
	_shield_active = false
	_shield_until = 0.0
	_deaths_this_run = 0
	_continue_used_this_run = false
	_near_best_tease = false
	daily = daily_run
	weekly = weekly_run
	daily_key = NVConfig.daily_seed_string() if daily else ""
	weekly_key = NVConfig.weekly_seed_string() if weekly else ""
	run_seed = weekly_key.hash() if weekly else (daily_key.hash() if daily else Time.get_ticks_msec().to_int())
	score = 0
	coins_run = 0
	# Point 283: run 5 coin chest — bonus coins on the fifth run of the session.
	if save.session_runs == 5:
		var _chest: int = 100
		coins_run += _chest
		save.add_coins(_chest)
		ui.push_toast("RUN 5 CHEST", "+%dc bonus" % [_chest], NVConfig.COLORS.gold, "trophy")
	impacts_total = 0
	run_time = 0.0
	best_flick_run = 0
	rooms_cleared_run = 0
	pit_save_used_ever = false
	stacks = {}
	style_base = save.get_upgrade_level("style")
	flicks_bonus_next = 0
	interstitial_shown = false
	rerolls_left = save.get_upgrade_level("reroll")
	# Point 89: per-room death counter and slow-mo offer reset each run.
	deaths_in_room = 0
	slow_mo_offered = false
	slow_mo_active = false
	revive_used_this_run = false
	get_tree().paused = false
	get_tree().time_scale = 1.0
	if hazard_layer != null:
		hazard_layer.time_scale(1.0)
	state = GameState.PLAYING
	_run_start_time = Time.get_ticks_msec() / 1000.0
	_first_10s_hook_done = false
	# Point 232: play streak — consecutive days played (any mode).
	_check_play_streak()
	# Point 238: comeback shield — returning after 24h+ grants one free shield.
	_grant_comeback_shield()
	# Point 236: weekly goals — rotate 3 goals per week, track progress.
	_init_weekly_goals()
	# Goals ladder: generate 3 starting goals.
	_gen_goals()
	_distance_run = 0.0
	_run_path = []
	_best_distance = save.best_distance  # persisted endless best (point 49)
	# Point 269: rival marker at 75 % of personal best (endless only).
	if endless_mode:
		_rival_distance = _best_distance * 0.75
		_rival_passed = false
	_ricochets_run = 0                   # point 239: wall ricochets this run
	_next_biome_shift = 500.0            # point 240: first endless biome shift at 500 m
	_pb_ghost_distance = float(save.best_distance)  # point 235: endless ghost to beat this run
	_weekly_distance_accum = 0.0         # point 236: sub-meter distance accumulator
	_next_distance_banner = 100.0
	# Point 304: milestone banners — once per run each.
	_ms_500_done = false
	_ms_1000_done = false
	_ms_2500_done = false
	# Point 104: reset combo meter for new run.
	_combo_meter = 0.0
	_combo_bonus_paid = false
	# Point 106: record room start time for ghost timing.
	_room_start_time = Time.get_ticks_msec() / 1000.0
	# Point 108: unlock pacing tracking.
	_session_unlocks = 0
	_session_start_time = Time.get_ticks_msec() / 1000.0
	# Point 302: streak flame — consecutive UTC days played (any mode).
	var _today: String = NVConfig.daily_seed_string()
	save.update_play_streak(_today)
	# Point 109: reset ad-break state.
	_ad_countdown = 0.0
	_ad_skippable = false
	_ad_break_pending = false
	# Point 114: a new run starts the streak at zero.
	_room_streak = 0
	# Point 115: power flick carries until used, not across runs.
	power_flick = 0
	# Point 121: per-run 60s funnel flag — counted once per run.
	_funnel_60s_done = false
	# Point 123/128: per-room star inputs reset each room.
	_room_coin_total = 0
	_coins_collected_room = 0
	# Point 128: undo snapshot resets each room.
	_undo_available = false
	_undo_used_this_room = false
	ui.set_undo_available(false)
	# Point 131: per-run revive invulnerability resets.
	_revive_invuln_until = 0.0
	# Point 164: combo milestone popups reset each run.
	_combo_milestones_paid = {5: false, 10: false, 20: false}
	# Point 170: no clipboard import in flight at run start.
	_import_awaiting = false
	# Point 134: one-minute reach saver — track room1 start time only for room 1.
	if current_room == 1:
		_room1_start_time = Time.get_ticks_msec() / 1000.0
		_room1_hint_shown = false
	else:
		_room1_start_time = 0.0
		_room1_hint_shown = false
		# Point 198: fail-forward window — first 60 s of the session.
		var _now: float = Time.get_ticks_msec() / 1000.0
		_fail_forward_until = _now + 60.0
		_checkpoint_pos = Vector2.ZERO
		# Point 200: idle cannon pulse starts counting once aiming begins.
		_aim_idle_until = 0.0
		_ghost_arc_shown = false
		# Point 285: personal-best proximity audio — restore persisted notification
		# flags so a reloaded run does not replay the record jingle twice.
		_pb_heartbeat_t = 0.0
		_pb_heartbeat_played = save.pb_near_best_notified
		_pb_passed_played = save.pb_passed_notified
		# Point 286: leave any title attract demo behind when a run starts.
		_attract_active = false
		_attract_idle = 0.0
		# Point 203: every 3rd run offers pick-1-of-2 free modifiers for next run only.
		if not _skip_modifier_offer and _runs_played > 0 and _runs_played % 3 == 0:
			_offer_modifier_choice()
			# Choice screen pauses the timer; unpaused when a modifier is picked.
			get_tree().paused = true

func _new_run(daily_run: bool, weekly_run: bool = false) -> void:
	# Point 283: stopping hook — session arc closes after run 5; no run 6.
	if save.session_runs >= 5:
		ui.show_title(_title_data())
		ui.push_toast("SESSION COMPLETE", "Five runs this session", NVConfig.COLORS.gold, "trophy")
		return
	# Point 122: a fresh run never resumes a quit run.
	_clear_continue()
	save.start_mode = "rooms"
	_begin_run(daily_run, weekly_run)
	# Point 102: fresh session goal ladder for this run.
	_session_time = 0.0
	_session_rooms = 0
	_session_coins = 0
	_session_perfects = 0
	_gen_session_goals()
	# Point 135: session milestone awards reset per run.
	_session_milestone_awarded = {}
	# Point 137: double-coins opt-in resets per run.
	_double_coins_used = false
	# Point 208: rewarded double-coins — opt-in resets each fresh run (once per run).
	save.double_coins_this_run = false
	# Point 291/292/294/296/298/300: per-run reset of Batch 30 state.
	_launch_ready_at = 0.0
	_launch_queued = Vector2.ZERO
	_aim_pulled_away = false
	_first_bounce_done = false
	_grade_coin_mult = 1.0
	_grade_mult_until = 0.0
	_nm_slow_cooldown_until = 0.0
	_sunset_style = 0
	_load_room(1)
	ui.show_gameplay()
	# Point 181: first-10-seconds clarity — instant objective, no menu wall.
	if save.keyboard_mode:
		ui.push_toast("FIRST ROOM", "Arrows aim › Space launch", NVConfig.COLORS.cyan)
	else:
		ui.push_toast("REACH THE EXIT", "Flick toward the gold portal", NVConfig.COLORS.cyan, "trophy")
	portal.gameplay_start()
	audio.set_music_playing(true)

# Point 85: replay any cleared room straight from the progress map. Starts a run
# at the given room (practice), endless flags off.
func _start_run_at(room: int) -> void:
	if state == GameState.PLAYING:
		return
	endless_mode = false
	endless_level = 0
	# Point 122: a map replay is a fresh run — no continue snapshot.
	_clear_continue()
	# Point 203: map replays are practice, not fresh runs — skip the modifier offer.
	_skip_modifier_offer = true
	_begin_run(false)
	_load_room(clamp(room, 1, ROOMS_TOTAL))
	ui.show_gameplay()
	portal.gameplay_start()
	audio.set_music_playing(true)

# Point 197: returning-player fast lane — resume furthest room / endless, one tap,
# remembers last mode, no tutorial replay after first clear.
func _start_run() -> void:
	if state == GameState.PLAYING:
		return
	if save.first_launch_done and save.start_mode == "endless" and save.endless_unlocked:
		_start_endless_run()
		return
	if save.first_launch_done and save.best_room >= 2:
		_start_run_at(clamp(save.best_room, 1, ROOMS_TOTAL))
		return
	_new_run(false)

func _start_daily_run() -> void:
	if state == GameState.PLAYING:
		return
	_new_run(true)

# Point 124: weekly challenge run — one seeded room from the week key.
func _start_weekly_run() -> void:
	if state == GameState.PLAYING:
		return
	_new_run(false, true)

func _start_endless_run() -> void:
	if state == GameState.PLAYING:
		return
	if not save.endless_unlocked:
		ui.push_toast("ENDLESS LOCKED", "Clear all 8 rooms to unlock", NVConfig.COLORS.violet)
		return
	endless_mode = true
	endless_level = 1
	_new_run(false)
	save.start_mode = "endless"   # point 197: remembers last mode

func _load_room(index: int) -> void:
	# Point 140: perf budget guard — time room generation.
	var _gen_start: float = Time.get_ticks_msec() / 1000.0
	current_room = index
	# Point 284: arm the comeback guarantee for this endless room.
	if endless_mode and save.comeback_guarantee_pending:
		_comeback_guarantee_active = true
	# Point 194: oversized targets for rooms 1-3, normal from Room 4.
	_target_scale_mult = 1.5 if current_room <= 3 else 1.0
	var seed_value: int = daily_key.hash() if daily else run_seed
	var room: Dictionary = NVRoomGen.generate(seed_value, index)
	var _gen_ms: float = (Time.get_ticks_msec() / 1000.0 - _gen_start) * 1000.0
	save.room_gen_ms = max(save.room_gen_ms, _gen_ms)
	_room_slingshot = room.slingshot
	# Point 123: count coins available in this room (all-coins mastery star).
	_room_coin_total = 0
	_coins_collected_room = 0
	for _p in room.pickups:
		if _p.has("kind") and (_p.kind == "coin" or _p.kind == "gem"):
			_room_coin_total += int(_p.value)

	hazard_layer.load_room(room)
	hazard_layer.reset_near_miss()
	# Point 284: comeback run guarantee — early pad chain + coin arc, no early hazards (invisible).
	if _comeback_guarantee_active:
		_comeback_guarantee_active = false
		# Point 284: no hazards in the first 150 m of a comeback room (invisible guarantee).
		hazard_layer.remove_hazards_before(150.0)
		var _start: Vector2 = ragdoll.get_center()
		for i in range(6):
			var _cpos: Vector2 = _start + Vector2(110.0 + float(i) * 75.0, -35.0 * cos(float(i) * 1.0))
			hazard_layer.spawn_pickup("coin", _cpos, 1)
	# Time of day keyframes over rooms/distance (point 44):
	# dawn -> golden hour -> dusk -> deep night as the run pushes into endless.
	# Point 161: biome tint shifts every 5 rooms — sunset -> dusk -> night —
	# banding on top of the smooth endless creep.
	var band: int = (current_room - 1) / 5
	var tod: float = clampf(float(band) * 0.25, 0.0, 1.0)
	if endless_mode:
		var _e: float = clampf(1.0 - 0.25 / (1.0 + float(endless_level) * 0.5), 0.0, 1.0)
		var _eband: int = (endless_level - 1) / 5
		tod = max(tod, max(clampf(float(_eband) * 0.25, 0.0, 1.0), _e))
	_time_of_day = clampf(tod, 0.0, 0.95)
	# Point 309: comeback coin shower — coin arc over the first pad chain.
	if save.comeback_coin_shower:
		save.comeback_coin_shower = false
		save.save_data()
		var _start: Vector2 = _room_slingshot
		for i in range(6):
			var _cpos: Vector2 = _start + Vector2(45.0 + float(i) * 60.0, -32.0 * sin(float(i) * 1.4))
			hazard_layer.spawn_pickup("coin", _cpos, 1)

	last_rest_pos = room.rest
	# Point 198: fail-forward checkpoint — respawn here on first-minute deaths.
	_checkpoint_pos = room.rest
	_room_exit = room["exit"] if room.has("exit") else Vector2(1080.0, 100.0)
	ragdoll.place(room.rest)
	ragdoll.set_physics(_physics_cfg())

	exit_reached_this_room = false
	is_launched = false
	_launch_ready_at = 0.0
	_launch_queued = Vector2.ZERO
	settled = true
	settle_timer = 0.0
	flight_timer = 0.0
	flicks_used_room = 0
	flick_impacts = 0
	# Point 162: a room is perfect only if the doll takes no damage in it.
	_room_damaged = false
	flicks_left = room.flicks + save.get_upgrade_level("flicks") + int(stacks.get("second_wind", 0)) + flicks_bonus_next
	flicks_bonus_next = 0
	flicks_max = flicks_left
	pit_saves_left = save.get_upgrade_level("helmet") + int(stacks.get("safety_helmet", 0))
	# Point 129: room timer for the pace split at exit.
	_room_timer = 0.0
	# Point 128: undo snapshot resets each room.
	_undo_available = false
	_undo_used_this_room = false
	ui.set_undo_available(false)
	# Point 89: per-room death counter and slow-mo offer reset each room.
	deaths_in_room = 0
	slow_mo_offered = false
	slow_mo_active = false
	# Point 84: restore normal speed if a slow-mo room carries over.
	get_tree().time_scale = 1.0
	_thumbnail_pose = false
	_thumbnail_armed = false
	# Point 182: sunset bands depend on the time-of-day keyframe; rebuild next frame.
	_sunset_bands_dirty = true
	if hazard_layer != null:
		hazard_layer.time_scale(1.0)
	_slow_mo_until = 0.0
	style_chain = style_base
	style_timer = 0.0
	_update_hud()
	# Point 263/264: a new room means a new pad — nudge refills, charge empty.
	_nudge_available = true
	_nudge_used = false
	_pad_charge = 0.0
	_pad_full = false
	_trick_surfaces.clear()
	_trick_chain_floor = false
	_trick_skyline = false
	_roll_active = false
	_roll_dist = 0.0
	# Point 273: clear death replay ghost for the new room.
	_death_path.clear()
	_death_replay_until = 0.0
	_death_hazard_pos = Vector2.ZERO
	_death_hazard_kind = ""
	# Point 292: first-bounce teaching — room 1's first pad pulses until the first bounce.
	if current_room == 1:
		_teach_pad_pos = room.slingshot
		_first_bounce_done = false
		_teach_pulse_at = 0.0
	# Point 116: room intro banner — room tag + best score, 0.8 s, skippable by tap.
	var _tag: Dictionary = room.has("tag") and room.tag or {}
	var _tag_name: String = _tag.has("name") and String(_tag["name"]) or "ROOM"
	var _tag_color: Color = NVConfig.hex(String(_tag.has("color") and String(_tag["color"]) or "#8A93B8"))
	var _best: int = int(save.room_best_scores.get(str(current_room), 0))
	var _best_text: String = _best > 0 and "BEST %d" % [_best] or "FIRST FLICK"
	ui.show_banner("ROOM %d: %s" % [current_room, _tag_name], _tag_color, _best_text, 0.8)

func _restart_run() -> void:
	if state == GameState.TITLE:
		return
	# Point 257: retries-per-session analytics marker.
	_retries_session += 1
	get_tree().paused = false
	_new_run(false)

# --- Input ---

func _input(event: InputEvent) -> void:
	# Point 227: track the active input device so hints match what the player can use.
	if event is InputEventScreenTouch:
		_last_input_device = "touch"
	elif event is InputEventMouseButton or event is InputEventMouseMotion:
		_last_input_device = "mouse"
	# Point 255: first user gesture unlocks audio — browsers block audio until
	# the user interacts; nothing is played before this point.
	if not _touch_or_click_handled:
		_touch_or_click_handled = true
		if not _gestures_done:
			_gestures_done = true
			_first_gesture_t = Time.get_ticks_msec()
			AudioServer.set_listener_attribute(0, "listener", "active", true)
			if audio != null:
				audio.set_music_playing(true)
	# Point 286: idle attract mode — any input exits the ghost demo instantly.
	if state == GameState.TITLE and _attract_active:
		_attract_active = false
		_attract_idle = 0.0
	# Point 116: tap skips the room intro banner.
	if (event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT) or (event is InputEventScreenTouch and event.pressed):
		# Point 192: one-tap first launch — tap anywhere in the first 5 s
		# without dragging fires a preset sweet angle at 80% power.
		if _one_tap_armed and Time.get_ticks_msec() / 1000.0 < _one_tap_until and state == GameState.PLAYING and not is_launched and current_room == 1 and flicks_used_room == 0:
			_do_one_tap_launch()
			return
		if ui != null and ui.get_banner_active():
			ui.dismiss_banner()
			return
		# Point 263/267: mid-air nudge, plus the combo-gamble decision —
		# tap banks x8, hold gambles for x10.
		if is_launched and ragdoll != null and not get_tree().paused:
			var _t: float = Time.get_ticks_msec() / 1000.0
			var _tap: bool = (event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT) or (event is InputEventScreenTouch)
			# Point 267: release decides bank (tap) vs gamble (hold).
			if (event is InputEventMouseButton and not event.pressed) or (event is InputEventScreenTouch and not event.pressed):
				if _combo_gamble_holding:
					_combo_gamble_holding = false
					var _held: float = _t - _combo_gamble_hold_start
					_combo_gamble_hold_start = 0.0
					if _held < COMBO_GAMBLE_HOLD:
						_resolve_combo_gamble(false)
					else:
						_resolve_combo_gamble(true)
					return
			if _tap and event.pressed:
				# Gamble hold starts on press while the offer window is open.
				if _combo_gamble_until > 0.0 and not _combo_gamble_active:
					_combo_gamble_holding = true
					_combo_gamble_hold_start = _t
					return
				if _nudge_available and not _nudge_used and _t >= _nudge_cooldown_until and not _combo_gamble_active:
					_nudge_used = true
					_nudge_available = false
					_nudge_cooldown_until = _t + NUDGE_COOLDOWN
					_nudge_flare_until = _t + 0.35
					_nudge_side = 1 if event.position.x > ragdoll.get_center().x else -1
					var _impulse: Vector2 = Vector2(float(_nudge_side) * NUDGE_IMPULSE, -NUDGE_LIFT)
					ragdoll.apply_impulse(_impulse)
					fx_layer.gloss_streak(ragdoll.get_center(), _impulse.normalized(), 34.0, NVConfig.COLORS.cyan, 0.4)
					audio.play("style_up", pitch=1.8)
					return
	if state != GameState.PLAYING or is_launched or _launch_ready_at > 0.0 or get_tree().paused:
		return
	if event is InputEventMouseButton:
		if event.button_index == MOUSE_BUTTON_LEFT:
			if event.pressed:
				drag_start = event.position
				drag_end = event.position
				pull_anchor = _current_anchor()
				dragging = true
				_aim_down_frame = _frame
			else:
				_touch_drag = false
				_try_launch()
	elif event is InputEventScreenTouch:
		if event.pressed:
			drag_start = event.position
			drag_end = event.position
			pull_anchor = _current_anchor()
			dragging = true
			_aim_down_frame = _frame
			_touch_drag = true
		else:
			_touch_drag = false
			_try_launch()
	elif event is InputEventMouseMotion and dragging:
		drag_end = event.position
		# Point 298: dragging back to the origin cancels the aim cleanly.
		var _pull_len: float = (drag_end - pull_anchor).length()
		if not _aim_pulled_away and _pull_len > 14.0:
			_aim_pulled_away = true
		elif _aim_pulled_away and _pull_len < 8.0:
			dragging = false
			_aim_pulled_away = false
			_cancel_aim()

func _current_anchor() -> Vector2:
	if flicks_used_room == 0:
		return _room_slingshot   # first flick of the room: anchored at the slingshot
	return ragdoll.get_center()  # later flicks: anchored at the doll

# Point 298: cancel an active aim cleanly with a soft deflate sound.
func _cancel_aim() -> void:
	dragging = false
	_aim_pulled_away = false
	if ragdoll != null:
		ragdoll.clear_pull()
	audio.play("deflate")
	_update_hud()

# Point 192: one-tap first launch — preset sweet angle at 80% power.
func _do_one_tap_launch() -> void:
	_one_tap_armed = false
	var dir: Vector2 = (_room_exit - _room_slingshot)
	if dir.length() > 0.0:
		dir = dir.normalized()
	if dir.y > -0.3:
		dir = Vector2(dir.x, -0.6).normalized()
	var power: float = 0.8 * PHYSICS.max_launch * launch_power_mult
	var velocity: Vector2 = (dir * power).clamped(PHYSICS.max_launch)
	# Point 291: launch anticipation — 120 ms squash + rising creak,
	# then stretch-pop via _commit_launch().
	if ragdoll != null:
		ragdoll.squash_anticipate()
	audio.play("creak", pitch=0.8)
	_launch_queued = velocity
	_launch_ready_at = Time.get_ticks_msec() / 1000.0 + 0.12
	_update_hud()
	return

# Point 199: floating +1 / value popup at pickup (coin, gem, combo).
func _push_score_popup(pos: Vector2, value: int, color: Color, label: String = "") -> void:
	if fx_layer != null:
		fx_layer.damage_number(pos, value, color, true, label=label)

func _try_launch() -> void:
	if not dragging:
		return
	dragging = false
	var pull: Vector2 = drag_start - drag_end
	var dist: float = pull.length()
	# Point 195: 8 px deadzone — tiny pulls never launch.
	if dist < 8.0:
		_update_hud()
		return                          # cancelled, no flick spent
	# Point 169: touch pulls are scaled by the saved sensitivity setting.
	if _touch_drag:
		dist = dist * save.touch_sensitivity
	# Point 195: aim sensitivity curve — fine first 40 %, fast power after.
	var t: float = clamp(dist / PHYSICS.max_pull, 0.0, 1.0)
	var curved: float = t * t
	dist = curved * PHYSICS.max_pull
	# Release-velocity smoothing: blend with last frame to kill jitter.
	dist = lerp(dist, _drag_last_dist, 0.4)
	_drag_last_dist = dist
	if dist < PHYSICS.min_pull:
		_update_hud()
		return                          # cancelled, no flick spent
	# Point 121: funnel — first flick of the run.
	if flicks_used_room == 0:
		save.funnel_first_flick += 1
		save.save_data()
	# Point 82: dismiss the teach-by-playing ghost hand on the first launch with a fade.
	if current_room == 1 and not save.tutorial_seen:
		save.tutorial_seen = true
		save.save_data()
		# Point 151: fade the ghost hand out over 1s after first launch instead of instant vanish.
		var _now_fade: float = Time.get_ticks_msec() / 1000.0
		_hand_fade_start = _now_fade
		_hand_fade_until = _now_fade + 1.0
	var dir: Vector2 = pull
	if dir.length() > 0.0:
		dir = dir.normalized()
	var power: float = clamp(dist, 0.0, PHYSICS.max_pull) / PHYSICS.max_pull * PHYSICS.max_launch * launch_power_mult
	var velocity: Vector2 = dir * power
	velocity = velocity.clamped(PHYSICS.max_launch)

	# Release-timing reward: full-power upward (sweet-angle) launch gains a small speed
	# bonus, gold flash ring, and combo increment.
	var pull_frac: float = clamp(dist / PHYSICS.max_pull, 0.0, 1.0)
	if pull_frac > 0.9 and dir.y < -0.3:
		velocity = velocity * 1.10
		velocity = velocity.clamped(PHYSICS.max_launch * 1.15)
		fx_layer.ring(pull_anchor, 40.0, NVConfig.COLORS.gold, 0.2, 4.0)
		style_chain = clamp(style_chain + 1, 0, 8)
		# Point 186: combo pop — scale up on chain gain, decays visibly.
		_combo_pop = 1.0
		style_timer = 0.0
		# Point 164: combo milestone popups (voice-less) + capped coin shower.
		_check_combo_milestone()
		_update_hud()

	# First-10-seconds hook: opening room guarantees a huge launch + coin arc + confetti.
	if not _first_10s_hook_done and current_room == 1:
		var _elapsed: float = Time.get_ticks_msec() / 1000.0 - _run_start_time
		if _elapsed < 10.0:
			_first_10s_hook_done = true
			velocity = velocity * 1.25
			velocity = velocity.clamped(PHYSICS.max_launch * 1.3)
			for i in range(8):
				var _cpos: Vector2 = pull_anchor + dir * (40.0 + float(i) * 22.0)
				fx_layer.ring(_cpos, 12.0, NVConfig.COLORS.gold, 0.3, 2.0)
			fx_layer.confetti_burst(pull_anchor, 20, 300.0, 1.0, NVConfig.COLORS.gold)

	# Point 115: power flick — consume for one super-bounce launch.
	if power_flick > 0:
		power_flick = 0
		velocity = velocity * 1.5
		velocity = velocity.clamped(PHYSICS.max_launch * 1.5)
		fx_layer.ring(pull_anchor, 52.0, NVConfig.COLORS.gold, 0.3, 5.0)

	# Point 128: snapshot pre-flick state — one undo per room.
	_undo_snap_pos = ragdoll.get_center()
	_undo_snap_vel = ragdoll.get_velocity()
	_undo_snap_flicks = flicks_left
	_undo_available = true
	ui.set_undo_available(true)
	# Point 264: a fully charged pad launches 25 % harder with a chime.
	if _pad_full:
		velocity = velocity * PAD_LAUNCH_MULT
		velocity = velocity.clamped(PHYSICS.max_launch * 1.25)
		_pad_full = false
		audio.play("tick", pitch=1.6)   # pad-charge chime
	_pad_charge = 0.0

	# Point 291: launch anticipation — hold the crouch squash 120 ms with a
	# rising creak, then stretch-pop into launch via _commit_launch().
	if ragdoll != null:
		ragdoll.squash_anticipate()
	audio.play("creak", pitch=0.8)
	_launch_queued = velocity
	_launch_ready_at = Time.get_ticks_msec() / 1000.0 + 0.12
	_update_hud()
	return

# Point 291: launch anticipation — 120 ms squash + rising creak, then the
# stretch-pop launch. Runs once the anticipation window elapses.
func _commit_launch(velocity: Vector2) -> void:
	# Point 290: track the flight apex for the debug thumbnail pose.
	_flight_peak_y = ragdoll.get_center().y


	# Point 289: input-to-photon debug — release-to-launch frames, worst-case log
	_launch_frame = _frame
	var _i2p: int = _launch_frame - _aim_down_frame
	if _i2p > _input_to_photon_worst:
		_input_to_photon_worst = _i2p
	if _i2p > 2:
		print("input-to-photon over 2 frames: %d" % _i2p)

	ragdoll.launch(velocity)
	is_launched = true
	# Point 263: a fresh flight refills the single mid-air nudge.
	_nudge_available = true
	_nudge_used = false
	_trick_surfaces.clear()
	_trick_chain_floor = false
	_trick_skyline = false
	_roll_active = false
	_roll_dist = 0.0
	settled = false
	settle_timer = 0.0
	flight_timer = 0.0
	flick_impacts = 0
	flicks_left -= 1
	flicks_used_room += 1
	audio.play("launch_pop")
	audio.play("launch")
	_update_hud()

# --- Physics step ---

func _physics_process(delta: float) -> void:
	# Point 97: clamp delta on focus regain so a tab-away gap cannot jump the sim.
	if _delta_guard:
		delta = min(delta, 0.05)
		_delta_guard = false
	# Point 117: low-end perf guard — sample frame time each frame; on
	# sustained low frame rates cut flash, grain and ambient particles to
	# keep a 60 fps feel on weak devices.
	_frame_time_acc += delta
	_frame_samples += 1
	if _frame_samples >= 30:
		var _avg_frame: float = _frame_time_acc / float(_frame_samples)
		_frame_time_acc = 0.0
		_frame_samples = 0

	# Point 287: rolling frame-time sample for the F3 graph (last 60 frames).
	var _framems: float = delta * 1000.0
	if _dbg_frame_times.size() < 60:
		_dbg_frame_times.append(_framems)
	else:
		_dbg_frame_times[_dbg_frame_idx] = _framems
		_dbg_frame_idx = (_dbg_frame_idx + 1) % 60
	if _framems > _dbg_worst_frame_ms:
		_dbg_worst_frame_ms = _framems

	# Point 286: idle attract mode — title ghost demo after 20 s without input.
	if state == GameState.TITLE and not _attract_active:
		_attract_idle += delta
		if _attract_idle >= 20.0:
			_attract_idle = 0.0
			_attract_active = true
		if _avg_frame > 0.022 and not _low_end:
			_low_end = true
			save.reduce_flash = true
			if save.film_grain:
				save.film_grain = false
				save.save_data()
			if fx_layer != null:
				fx_layer.set_low_end(true)

	# Point 187: room transition wipe — sunset curtain, skippable with one tap.
	if _wipe_until > 0.0:
		_wipe_until = maxf(_wipe_until - delta, 0.0)
		ui.set_wipe_alpha(clampf(_wipe_until / 0.45, 0.0, 1.0))
		if not _wipe_skip_locked and (Input.is_action_just_pressed("ui_accept") or Input.is_mouse_button_just_pressed(MOUSE_BUTTON_LEFT)):
			_wipe_until = 0.0
		_wipe_skip_locked = false

	var now: float = Time.get_ticks_msec() / 1000.0
	if now < hitstop_until:
		return                          # hitstop freezes the simulation

	# Restore normal speed after a near-miss slow-mo window (point 45).
	if _slow_mo_until > 0.0 and now >= _slow_mo_until:
		_slow_mo_until = 0.0
		hazard_layer.time_scale(1.0)
		get_tree().time_scale = 1.0

	# Point 156: slow-mo last-life falling — brief slow motion when on the
	# last flick and falling, so the player has a moment to react.
	if flicks_left <= 1 and is_launched and not settled and _slow_mo_until <= 0.0:
		var _fall_vel: Vector2 = ragdoll.get_velocity()
		if _fall_vel.y > 60.0:
			_slow_mo_until = now + 0.6
			hazard_layer.time_scale(0.5)

	# Point 174: wind gusts — periodic sideways push with streaks (chaos rooms).
	if _wind_until <= 0.0 and is_launched and not settled and fx_layer != null:
		if randf() < 0.02:
			_wind_dir = Vector2(randf() * 2.0 - 1.0, 0.0).normalized()
			_wind_until = 1.5
			fx_layer.burst(ragdoll.get_center(), NVConfig.COLORS.cyan, 6, 200.0, 0.3, 2.0)
	if _wind_until > 0.0:
		_wind_until = maxf(_wind_until - delta, 0.0)
		ragdoll.apply_wind(_wind_dir, 70.0 * delta)
	# Point 264: pad charge — the ring fills over 1.2 s while the doll rests
	# on the pad; a full pad launches 25 % harder.
	if not is_launched:
		_pad_charge = clampf(_pad_charge + delta, 0.0, PAD_CHARGE_TIME)
		_pad_full = _pad_charge >= PAD_CHARGE_TIME
	# Point 265: wind gust telegraphs (endless) — a gust is telegraphed 1 s
	# early by drifting leaves + a banner arrow, then bends the flight.
	# Gusts never spawn over a hazard gap.
	if endless_mode and is_launched and not settled:
		if _gust_cooldown > 0.0:
			_gust_cooldown = maxf(_gust_cooldown - delta, 0.0)
		if _gust_cooldown <= 0.0 and _gust_telegraph_until <= 0.0:
			var _g_dir: Vector2 = Vector2(randf_range(-1.0, 1.0), 0.0)
			if _g_dir.length() < 0.4:
				_g_dir = Vector2(1.0, 0.0)
			_g_dir = _g_dir.normalized()
			if not _gust_over_gap(ragdoll.get_center(), _g_dir):
				_gust_dir = _g_dir
				_gust_telegraph_until = now + GUST_TELEGRAPH_TIME
				_gust_cooldown = randf_range(10.0, 20.0)
				ui.show_banner("WIND GUST", NVConfig.COLORS.cyan, "bends flight", 1.2)
	if _gust_telegraph_until > 0.0 and now >= _gust_telegraph_until:
		_gust_telegraph_until = 0.0
		_wind_dir = _gust_dir
		_wind_until = GUST_LAST
	# Point 206: shield active — pulse a cyan ring each second while it lasts.
	if _shield_active:
		_shield_ring_t += delta
		if _shield_ring_t > 1.0:
			_shield_ring_t = 0.0
			fx_layer.ring(ragdoll.get_center(), 44.0, NVConfig.COLORS.cyan, 0.6, 3.0)
		var _su: float = Time.get_ticks_msec() / 1000.0
		if _su >= _shield_until:
			_shield_active = false
			_shield_until = 0.0

	# Point 196: aim polling at the fixed 60 Hz physics tick — read mouse
	# state every physics frame instead of waiting for vsync-timed input
	# events, so click-to-launch stays under 50 ms and aim never depends on
	# event delivery. _try_launch() guards against double-fire with the
	# event path in _input().
	if state == GameState.PLAYING and not is_launched and _launch_ready_at <= 0.0 and not get_tree().paused:
		var _pressed: bool = Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT)
		if _pressed:
			drag_end = Input.get_mouse_position()
			if not dragging:
				dragging = true
				drag_start = drag_end
				pull_anchor = _current_anchor()
				_touch_drag = false
		elif dragging:
			dragging = false
			_try_launch()

	# Point 278: keyboard aim — arrow keys aim and charge (hold), Space launches.
	# Active only in one-hand keyboard mode (save.keyboard_mode).
	if save.keyboard_mode and state == GameState.PLAYING and not is_launched and _launch_ready_at <= 0.0 and not get_tree().paused:
		var _kb_dir: Vector2 = Vector2.ZERO
		if Input.is_key_pressed(KEY_LEFT):
			_kb_dir += Vector2(-1.0, 0.0)
		if Input.is_key_pressed(KEY_RIGHT):
			_kb_dir += Vector2(1.0, 0.0)
		if Input.is_key_pressed(KEY_UP):
			_kb_dir += Vector2(0.0, -1.0)
		if Input.is_key_pressed(KEY_DOWN):
			_kb_dir += Vector2(0.0, 1.0)
		if _kb_dir.length() > 0.0:
			_kb_dir = _kb_dir.normalized()
			if not _kb_aiming:
				_kb_aiming = true
				_kb_charge = 0.0
				dragging = true
				drag_start = _current_anchor()
				drag_end = drag_start
				pull_anchor = drag_start
				_aim_idle_until = 0.0
				_hint_escalation_stage = 0
				_ghost_arc_shown = false
			_kb_charge = clampf(_kb_charge + delta, 0.0, 1.5)
			var _kb_pull: float = min(_kb_charge * _kb_charge, 1.0) * PHYSICS.max_pull * launch_power_mult
			drag_end = drag_start - _kb_dir * _kb_pull

	# Point 226: hint escalation — 0-3s none, 3-5s cannon glow, then one ghost arc.
	# Any input cancels. Hints are visual only (never a text wall over 8 words).
	if state == GameState.PLAYING and not is_launched and not dragging and ragdoll != null:
		if _aim_idle_until == 0.0:
			_aim_idle_until = now + 3.0   # deadline: cannon glow
			_hint_escalation_stage = 0
		if _hint_escalation_stage == 0 and now >= _aim_idle_until:
			_hint_escalation_stage = 1
			_aim_idle_until = now + 2.0   # deadline: ghost arc (5 s total idle)
			fx_layer.ring(_room_slingshot, 20.0, NVConfig.COLORS.cyan, 0.25, 3.0)  # cannon glow
		elif _hint_escalation_stage == 1 and now >= _aim_idle_until and not _ghost_arc_shown:
			_hint_escalation_stage = 2
			_ghost_arc_shown = true
			_aim_idle_until = now + 1.2   # arc draw window
			var _to_exit: Vector2 = (_room_exit - _room_slingshot)
			if _to_exit.length() > 0.0:
				_ghost_arc_dir = _to_exit.normalized()
			if _ghost_arc_dir.y > -0.3:
				_ghost_arc_dir = Vector2(_ghost_arc_dir.x, -0.6).normalized()
			_ghost_arc_power = 0.8 * PHYSICS.max_launch * launch_power_mult
	elif not (state == GameState.PLAYING and not is_launched and not dragging):
		_aim_idle_until = 0.0
		_hint_escalation_stage = 0
		_ghost_arc_shown = false

	if state == GameState.PLAYING and not get_tree().paused:
		# Point 243: coin magnet radius from upgrade level (+15% pickup radius per level).
		var _mag_lvl: int = save.get_upgrade_level("magnet")
		var _mag_base: float = float(_mag_lvl) * 24.0 + 32.0 if _mag_lvl > 0 else 0.0
		# Point 297: coin magnet radius +10 % per combo tier.
		hazard_layer.magnet_radius = clampf(_mag_base * (1.0 + 0.10 * float(style_chain)), 0.0, 1000.0)
		hazard_layer.update(delta)      # drives the deterministic room clock

		# Point 292: teach pad — oversized pulsing ring on room 1's first pad
		# until the doll's first bounce.
		if current_room == 1 and not _first_bounce_done:
			if now >= _teach_pulse_at:
				_teach_pulse_at = now + 0.6
				if fx_layer != null:
					fx_layer.ring(_teach_pad_pos, 26.0, NVConfig.COLORS.cyan, 0.35, 4.0)

		# Point 291: launch anticipation — once the 120 ms window elapses,
		# commit the queued launch with the stretch-pop.
		if _launch_ready_at > 0.0 and now >= _launch_ready_at:
			_commit_launch(_launch_queued)
			_launch_queued = Vector2.ZERO
			_launch_ready_at = 0.0

		if is_launched and not settled:
			flight_timer += delta
			var speed: float = ragdoll.get_velocity().length()
			audio.wind_rush(true, speed)
			if speed < PHYSICS.settle_speed:
				settle_timer += delta
			else:
				settle_timer = 0.0
			if settle_timer >= PHYSICS.settle_time or flight_timer >= PHYSICS.max_flight:
				_on_settled()
			elif ragdoll.get_center().y > 760.0:
				_on_hazard_danger("pit", ragdoll.get_center())


		# Point 268: landing roll — sliding distance after touchdown scores style
		# points per metre with a dust trail; stopping cleanly near the goal
		# marker adds a precision bonus. A short downward ray confirms the doll
		# is on the floor, so flight dives never start a roll mid-flight.
		var _grounded: bool = false
		if ragdoll != null and is_launched and not settled:
			# Point 290: track the flight apex; pose the doll at peak when armed.
			var _doll_y: float = ragdoll.get_center().y
			_flight_peak_y = min(_flight_peak_y, _doll_y)
			if _thumbnail_armed:
				var _doll_vel: Vector2 = ragdoll.get_velocity()
				if _doll_vel.y > 60.0:
					# Past the apex — freeze the doll at the peak for the screenshot.
					ragdoll.place(Vector2(ragdoll.get_center().x, _flight_peak_y))
					get_tree().time_scale = 0.0
					_thumbnail_armed = false
					_thumbnail_pose = true
					ui.push_toast("THUMBNAIL POSE", "Screenshot ready — tap T to resume", NVConfig.COLORS.gold, "trophy")
			var _gr: Dictionary = get_world_2d().direct_space_state.intersect_ray(PhysicsRayQueryParameters2D.create(ragdoll.get_center(), ragdoll.get_center() + Vector2(0.0, 34.0)))
			_grounded = _gr.has("collider")
		if not _roll_active and _grounded and ragdoll != null:
			var _rv: Vector2 = ragdoll.get_velocity()
			if _rv.length() > PHYSICS.settle_speed:
				_roll_active = true
				_roll_dist = 0.0
				_roll_dust_t = 0.0
		if _roll_active and ragdoll != null:
			var _rv: Vector2 = ragdoll.get_velocity()
			if _rv.length() > PHYSICS.settle_speed:
				_roll_dist += _rv.length() * delta
				_roll_dust_t += delta
				if _roll_dust_t >= 0.12:
					_roll_dust_t = 0.0
					fx_layer.dust_burst(ragdoll.get_center(), NVConfig.COLORS.slate, 3, 60.0, 0.3)
			elif settled or not is_launched:
				_finalize_landing_roll()

		run_time += delta
		_room_timer += delta
		_session_time += delta
		# Point 135: session-depth toasts at 2/4/6 min with coin bonus (once per day/milestone).
		var _today: String = NVConfig.daily_seed_string()
		for _m in [2, 4, 6]:
			_key: String = "m%d" % [_m]
			if not _session_milestone_awarded.has(_key) and _session_time >= float(_m) * 60.0:
				_session_milestone_awarded[_key] = true
				_var_bonus: int = _m * 10
				coins_run += _var_bonus
				_session_coins += _var_bonus
				ui.push_toast("SESSION %d:00" % [_m], "+%d coins" % [_var_bonus], NVConfig.COLORS.gold, "trophy")
		# Point 121: funnel — reached 60 seconds in this run (once per run).
		if not _funnel_60s_done and run_time >= 60.0:
			_funnel_60s_done = true
			save.funnel_reached_60s += 1
			save.save_data()
		_update_hud()

func _on_settled() -> void:
	settled = true
	audio.wind_rush(false, 0.0)   # Point 295: scarf wind cuts on impact.
	is_launched = false
	ragdoll.freeze_at_rest()
	# Coyote grace: brief window after landing to still re-aim / nudge.
	_coyote_until = Time.get_ticks_msec() / 1000.0 + 0.15
	# Point 184: landing squash + dust burst — pooled caps (CAP_PARTICLES 400).
	var _land_speed: float = ragdoll.get_velocity().length()
	if ragdoll != null:
		ragdoll.squash_land(_land_speed)
		fx_layer.trail_ribbon_close()
	if _land_speed > 30.0:
		var _dust_count: int = clamp(6 + int(_land_speed / 50.0), 4, 20)
		fx_layer.dust_burst(ragdoll.get_center(), NVConfig.COLORS.slate, _dust_count, 100.0, 0.6)

	# Airtime bonus (point 33): reward long flights on landing.
	if flight_timer > 1.0:
		var _air_points: int = int(flight_timer * 50.0)
		score += _air_points
		fx_layer.damage_number(ragdoll.get_center(), _air_points, NVConfig.COLORS.cyan, label="AIRTIME +%d" % [_air_points])

	# Combo banking (point 32): a gentle landing banks the combo for safe points.
	if _land_speed < 140.0 and style_chain >= 2:
		var _bank: int = style_chain * 20
		score += _bank
		style_chain = 1
		style_mult = 1.0
		style_timer = 0.0
		_style_pulse_timer = 0.6
		fx_layer.damage_number(ragdoll.get_center(), _bank, NVConfig.COLORS.gold, label="BANKED +%d" % [_bank])
		ui.show_banner("COMBO BANKED", NVConfig.COLORS.gold, "Safe points", 1.8)

		# Point 77/294: landing grade stamp (PERFECT / GOOD / ROUGH) with
		# rotation jitter, plus a coin-multiplier callout beside it for the
		# next coin pickup.
		var _grade: String = ""
		var _grade_c: Color = NVConfig.COLORS.text
		var _grade_mult: float = 1.0
		var _grade_mult_label: String = ""
		if _land_speed < 60.0:
			_grade = "PERFECT"
			_grade_c = NVConfig.COLORS.cyan
			_grade_mult = 2.0
			_grade_mult_label = "x2 COINS"
		elif _land_speed < 140.0:
			_grade = "GOOD"
			_grade_c = NVConfig.COLORS.gold
			_grade_mult = 1.5
			_grade_mult_label = "x1.5 COINS"
		else:
			_grade = "ROUGH"
			_grade_c = NVConfig.COLORS.red
		if _grade != "":
			var _gnow: float = Time.get_ticks_msec() / 1000.0
			var _grot: float = randf_range(-0.45, 0.45)
			fx_layer.damage_number(ragdoll.get_center(), 0, _grade_c, true, label=_grade, scale=1.4, rot=_grot)
			if _grade_mult_label != "":
				fx_layer.damage_number(ragdoll.get_center() + Vector2(34.0, -10.0), 0, NVConfig.COLORS.gold, true, label=_grade_mult_label, scale=1.0, rot=randf_range(-0.25, 0.25))
			_grade_coin_mult = _grade_mult
			_grade_mult_until = _gnow + 10.0
			# Point 152: landing ring burst per grade (Perfect cyan, Good gold, Rough red).
			if not save.reduce_motion:
				var _ring_r: float = 28.0 if _grade == "PERFECT" else (34.0 if _grade == "GOOD" else 44.0)
				var _ring_w: float = 4.0 if _grade != "ROUGH" else 6.0
				fx_layer.ring(ragdoll.get_center(), _ring_r, _grade_c, 0.3, _ring_w)
				if _grade == "ROUGH":
					fx_layer.burst(ragdoll.get_center(), _grade_c, 10, 220.0, 0.5, 4.0)

	if flick_impacts >= 6:
		_unlock("pinball")
	best_flick_run = max(best_flick_run, flick_impacts)

	if exit_reached_this_room:
		_clear_room()
	elif flicks_left <= 0:
		# Point 113: capture the fail position for the near-miss retry check.
		_fail_pos = ragdoll.get_center()
		_wipeout("out_of_flicks")
	else:
		_update_hud()
	# else: doll rests; player may flick again

func _on_hazard_danger(kind: String, pos: Vector2) -> void:
	# Pit / laser: flick is already spent at launch; reset the doll to rest.
	if not is_launched:
		return
	# Point 113: remember where the failure happened (near-miss retry check).
	_fail_pos = ragdoll.get_center()
	_room_damaged = true
	is_launched = false
	audio.wind_rush(false, 0.0)   # Point 295: scarf wind cuts on impact.
	ragdoll.place(last_rest_pos)
	ragdoll.freeze_at_rest()
	settled = true
	exit_reached_this_room = false

	if kind == "pit" and pit_saves_left > 0 and not pit_save_used_ever:
		pit_saves_left -= 1
		pit_save_used_ever = true
		flicks_left += 1                # free pit save: no flick lost
		audio.play("helmet")
		fx_layer.ring(pos, 44.0, NVConfig.COLORS.violet, 0.4)

	if flicks_left <= 0:
		_wipeout("void" if kind == "pit" else "danger", pos, kind)
	else:
		_update_hud()

# --- Contacts ---

func _on_body_impact(node: Node, other: Node, speed: float, pos: Vector2, is_head: bool, other_kind: String) -> void:
	var now: float = Time.get_ticks_msec() / 1000.0
	if not is_launched or state != GameState.PLAYING:
		return
	if speed < 90.0:
		return
	_room_damaged = true
	# Point 173: impact → scared face.
	ragdoll.set_expression("scared")

	impacts_total += 1
	# Point 292: first-bounce teaching — the teach pad ring stops after the first bounce.
	if not _first_bounce_done:
		_first_bounce_done = true
	_check_goals()
	flick_impacts += 1
	# Point 239/236: a wall bounce is a ricochet — counts toward the 100-ricochet
	# mastery badge and the weekly ricochets goal.
	if other_kind == "wall":
		save.ricochets_total += 1
		_ricochets_run += 1
		_update_weekly_goal("ricochets", 1)
	best_flick_run = max(best_flick_run, flick_impacts)

	# Point 261: trick-shot callouts — name live multi-surface chains.
	# A "surface" is a distinct wall/floor/crate cell within the chain.
	if other_kind in ["wall", "floor", "crate"]:
		var _cell: Vector2 = Vector2(floor(pos.x / 20.0), floor(pos.y / 20.0))
		var _known: bool = false
		for _s in _trick_surfaces:
			if _s == _cell:
				_known = true
				break
		if not _known:
			_trick_surfaces.append(_cell)
			if pos.y < 150.0:
				_trick_skyline = true
			# Escalating popup size + pitch with the chain length.
			var _count: float = float(_trick_surfaces.size())
			if _count == 2.0 or _count == 3.0:
				var _name: String = "DOUBLE BANK"
				var _pitch: float = 1.2
				var _scale: float = 1.25
				if _trick_skyline:
					_name = "SKYLINE"
					_pitch = 1.5
					_scale = 1.6
				elif _count >= 3.0:
					_name = "TRIPLE BANK"
					_pitch = 1.4
					_scale = 1.5
				_callout_text = _name
				_callout_color = NVConfig.COLORS.gold
				_callout_scale = _scale
				_callout_until = now + 1.2
				ui.show_banner(_name, _callout_color, "", 1.0)
				audio.play("style_up", pitch=_pitch)
				fx_layer.gloss_streak(pos, Vector2(0.0, -1.0), 40.0, NVConfig.COLORS.gold, 0.5)
	if other_kind == "floor":
		_trick_chain_floor = true

	# Point 266: breakable crate walls — fast impact shatters the stack
	# (speed gate shown by cracks); slow hits bounce normally.
	if other_kind == "crate" and speed > CRATE_SHATTER_SPEED and hazard_layer != null:
		hazard_layer.destroy_wall(other)
		fx_layer.burst(pos, NVConfig.COLORS.gold, 10, 260.0, 0.5, 2.0)
		fx_layer.dust_burst(pos, NVConfig.COLORS.slate, 12, 160.0, 0.6)
		audio.play("crate_knock", pitch=1.4)

	var base: int = int(HAZARDS[other_kind]["score"] if HAZARDS.has(other_kind) else 20)
	var points: int = int(float(base) * style_mult * impact_mult)
	if is_head:
		points = int(float(points) * head_mult)
	score += points

	style_chain = clamp(style_chain + 1, 0, COMBO_GAMBLE_TARGET if _combo_gamble_active else COMBO_GAMBLE_CHAIN)
	# Point 186: combo pop — scale up on chain gain, decays visibly.
	_combo_pop = 1.0
	style_timer = 0.0
	# Point 164: combo milestone popups (voice-less) + capped coin shower.
	_check_combo_milestone()
	# Point 267: gambler reaches x10 during the fast-decay window — paid.
	if _combo_gamble_active and style_chain >= COMBO_GAMBLE_TARGET:
		_combo_gamble_active = false
		_combo_gamble_fast = false
		_combo_gamble_until = 0.0
		ui.push_toast("x10 REACHED", "gamble paid off", NVConfig.COLORS.gold, "trophy")
		audio.play("achievement")
	style_mult = clamp(1.0 + float(style_chain) / 4.0, 1.0, 8.0)
	# Point 104: refill combo meter on every impact.
	_combo_meter = clampf(_combo_meter + 15.0, 0.0, 100.0)

	var color: Color = _hazard_color(other_kind)
	fx_layer.burst(pos, color, 8)
	# Impact particles scaled by hit speed: dust puff + sparks on hard bounces.
	if speed >= 180.0:
		fx_layer.dust_burst(pos, NVConfig.COLORS.slate, 6, 80.0, 0.45)
		fx_layer.spark_burst(pos, ragdoll.get_velocity(), 6, 260.0, 0.4, color)
	# Point 59: bigger soft dust clouds on hard landings/slides (pooled one-shot emitters).
	# Point 68: volumetric-style layered translucent dust/smoke puffs with soft edges on impacts/slides.
	if other_kind == "floor" and speed >= 220.0:
		fx_layer.dust_burst(pos, NVConfig.COLORS.slate, 16, 140.0, 0.9)
		fx_layer.smoke_puff(pos, 28.0, NVConfig.COLORS.slate, 1.0)
	fx_layer.damage_number(pos, points, color, crit=(is_head or points >= 120), label="BONK +%d" % [points])
	# Point 127: haptics on hard bounces.
	if save.haptics and speed >= 200.0:
		portal.vibrate(60)
	if not save.reduce_motion and not save.reduce_flash:
		fx_layer.screen_flash(NVConfig.COLORS.white, 0.1, 0.08)
	# Point 241: impact squash/stretch on hard hits, scaled by speed (0.85 / 1.15,
	# recovers in 120 ms). Head hits get a star burst so they read clearly.
	if speed >= 180.0:
		ragdoll.squash_impact(speed, is_head)
		if is_head:
			fx_layer.star_burst(pos, NVConfig.COLORS.white, 10, 30.0, 260.0, 0.35)
	_add_shake(4.0)
	# A shattered crate already played its knock above; don't double-play it.
	if not (other_kind == "crate" and speed > CRATE_SHATTER_SPEED):
		audio.play(_hazard_sound(other_kind), pitch=clampf(speed / 300.0 + float(style_chain) * 0.08, 0.7, 2.0))

	if style_chain >= 4:
		_unlock("style_4")
		# Point 126: reduced motion cuts confetti everywhere FX fire.
		if not save.reduce_motion:
			fx_layer.confetti_burst(pos, 10, 220.0, 0.8, NVConfig.COLORS.gold)
	if style_chain >= 8:
		_unlock("style_8")
		if not save.reduce_motion:
			fx_layer.confetti_burst(pos, 18, 280.0, 1.0, NVConfig.COLORS.gold)
	if style_chain >= 4:
		# Point 78: combo counter flame/glow tiers at streak milestones.
		if style_chain == 4:
			fx_layer.ring(pos, 34.0, NVConfig.COLORS.gold, 0.4, 3.0)
			ui.show_banner("COMBO x4", NVConfig.COLORS.gold, "style up", 1.6)
		elif style_chain == 8:
			fx_layer.ring(pos, 44.0, NVConfig.COLORS.violet, 0.5, 4.0)
			if not save.reduce_motion and not save.reduce_flash:
				fx_layer.screen_flash(NVConfig.COLORS.violet, 0.15, 0.15)
			ui.show_banner("COMBO x8", NVConfig.COLORS.violet, "critical", 2.0)
		# Point 267: at x8 the run offers bank-or-gamble: bank x8 now, or hold
		# to gamble for x10 with faster decay; the window closes after 1 s.
		if style_chain >= 8 and style_chain <= 9 and not _combo_gamble_active and _combo_gamble_until <= 0.0:
			_combo_gamble_until = now + COMBO_GAMBLE_WINDOW
	if flick_impacts >= 6:
		_unlock("pinball")

	# Wrecking Ball: every 3rd impact scores double and pops coins.
	if int(stacks.get("wrecking_ball", 0)) > 0 and flick_impacts % 3 == 0:
		score += points
		coins_run += 3
		fx_layer.burst(pos, NVConfig.COLORS.gold, 6)

	_update_hud()
	# Preserve most of the velocity through bounces — harder hits retain more.
	ragdoll.retain_momentum(clampf(0.70 + speed / 1400.0, 0.60, 0.90))

func _on_hazard_contact(kind: String, pos: Vector2, impulse: float, other: Node) -> void:
	if state != GameState.PLAYING:
		return
	# Body-kind hazards (saw, spikes, crusher, ball, cannon, wall, floor) are
	# scored via _on_body_impact — hazard_contact is ignored for them to avoid
	# double scoring. Zone / sensor hazards are handled here:
	match kind:
		"pit":
			_on_hazard_danger("pit", pos)
		"laser":
			_on_hazard_danger("danger", pos)
		"fan":
			if is_launched:
				var v: Vector2 = ragdoll.get_velocity()
				v.y = min(v.y, -360.0 * fan_mult)
				ragdoll.launch(v)
				fx_layer.ring(pos, 26.0, NVConfig.COLORS.cyan, 0.25, 3.0)  # bounce pop shockwave
				audio.play("fan")
		"spring":
			if is_launched:
				var v: Vector2 = ragdoll.get_velocity()
				v.y = -420.0 * spring_mult
				ragdoll.launch(v)
				# Point 175: bounce pad squash + pitch-up on spring hit.
				ragdoll._pitch = 0.4
				hazard_layer.spring_hit(v.length())  # point 58: spring compression + overshoot
				fx_layer.ring(pos, 30.0, NVConfig.COLORS.gold, 0.25, 4.0)  # bounce pop shockwave
				audio.play("pad_boing")
		"coin", "gem", "exit", "saw", "spikes", "crusher", "cannon", "ball", "wall", "floor":
			pass  # handled by coin_collected / exit_reached / body_impact

func _on_near_miss(kind: String, pos: Vector2) -> void:
	score += int(SCORE.near_miss)
	style_timer = 0.0                   # keep the chain alive
	_near_miss_count += 1
	fx_layer.ring(pos, 26.0, NVConfig.COLORS.cyan, 0.3)
	# Point 76: near-miss whoosh streaks + tiny score popup.
	var _nm_vel: Vector2 = ragdoll.get_velocity()
	if _nm_vel.length_squared() < 0.01:
		_nm_vel = Vector2(1.0, 0.0)
	fx_layer.speed_lines(pos, _nm_vel, 5, 34.0, NVConfig.COLORS.cyan, 0.15)
	fx_layer.damage_number(pos, int(SCORE.near_miss), NVConfig.COLORS.cyan, true, label="+%d" % [int(SCORE.near_miss)])
	# Point 185/296: near-miss whoosh; a pass within 12 px dips time to 0.85x
	# for 0.4 s + whoosh, capped at once per 5 s.
	audio.play("whoosh")
	var _nm_dist: float = (ragdoll.get_center() - pos).length()
	var _nm_now: float = Time.get_ticks_msec() / 1000.0
	if _nm_dist < 12.0 and _nm_now >= _nm_slow_cooldown_until and _slow_mo_until <= 0.0:
		# Point 247: near-miss within 12 px — popup + small combo time refill.
		score += 5
		fx_layer.damage_number(pos, 5, NVConfig.COLORS.violet, true, label="+5 CLOSE")
		ui.push_toast("NEAR MISS", "+combo time", NVConfig.COLORS.cyan, "trophy")
		_combo_meter = clampf(_combo_meter + 15.0, 0.0, 100.0)
		fx_layer.ring(pos, 16.0, NVConfig.COLORS.violet, 0.15, 2.0)
		hazard_layer.time_scale(0.85)
		get_tree().time_scale = 0.85
		_slow_mo_until = _nm_now + 0.4
		_nm_slow_cooldown_until = _nm_now + 5.0
	_check_goals()
	_update_hud()

func _on_coin_collected(kind: String, pos: Vector2, value: int) -> void:
	# Point 294: spend a landing grade's coin multiplier on this pickup.
	var _coin_value: int = value
	if kind == "coin" or kind == "gem":
		var _gnow2: float = Time.get_ticks_msec() / 1000.0
		if _grade_mult_until > 0.0 and _gnow2 < _grade_mult_until:
			_coin_value = int(float(_coin_value) * _grade_coin_mult)
			_grade_mult_until = 0.0
	coins_run += _coin_value
	_session_coins += _coin_value        # point 102
	_update_weekly_goal("coins", value)  # point 236: weekly coins goal
		# Point 115: rare golden pickup — one super-bounce flick, gold-glow telegraphed.
		if kind == "power_flick":
			power_flick = 1
			fx_layer.ring(pos, 26.0, NVConfig.COLORS.gold, 0.3, 3.0)
			ui.push_toast("POWER FLICK", "Next launch is a super-bounce", NVConfig.COLORS.gold, "trophy")
			_update_hud()
			return
		# Point 123: coins collected in this room (all-coins mastery star).
		if kind == "coin" or kind == "gem":
			_coins_collected_room += int(value)
		# Point 104: refill combo meter on coin collect.
		_combo_meter = clampf(_combo_meter + 5.0, 0.0, 100.0)
	if kind == "gem":
		score += int(SCORE.gem)
	fx_layer.burst(pos, NVConfig.COLORS.gold, 5)
	# Point 297: ring pulses on a pickup chain.
	if style_chain >= 2 and not save.reduce_motion:
		fx_layer.ring(pos, 16.0 + float(style_chain) * 6.0, NVConfig.COLORS.cyan, 0.2, 3.0)
	# Point 199: floating +1 popup at pickup.
	_push_score_popup(pos, _coin_value, NVConfig.COLORS.gold, "")
	# Point 75: coin magnet sparkle trail + ring pulse on collect.
	var _mag: int = save.get_upgrade_level("magnet")
	# Point 194: oversized first targets pull with a wider magnet radius.
	if _target_scale_mult > 1.0:
		_mag += 1
	if _mag > 0:
		var _target: Vector2 = ragdoll.get_center()
		var _mdir: Vector2 = (_target - pos)
		if _mdir.length_squared() < 0.01:
			_mdir = Vector2(1.0, 0.0)
		_mdir = _mdir.normalized()
		for _m in range(3 + _mag * 2):
			fx_layer.trail(pos + _mdir * float(_m) * 12.0, NVConfig.COLORS.cyan, 1.5, 0.22)
		fx_layer.ring(pos, 18.0 + float(_mag) * 6.0, NVConfig.COLORS.cyan, 0.2, 2.0)
	audio.play("coin")
	if coins_run >= 100:
		_unlock("coin_100")
	_check_goals()
	_update_hud()

# Point 243: coin pulled into magnet chain — play a pitch-rising blip per coin.
func _on_coin_pulled(pos: Vector2, pitch: float) -> void:
	if not save.reduce_motion:
		audio.play("tick", pitch=pitch)

func _on_exit_reached() -> void:
	if state != GameState.PLAYING or exit_reached_this_room:
		return
	exit_reached_this_room = true
	# Point 248: hit-stop micro-freeze (40 ms) on goal clear.
	hitstop_until = Time.get_ticks_msec() / 1000.0 + 0.04
	# Point 198: after first room clear, fail-forward checkpoint resets.
	_checkpoint_pos = Vector2.ZERO
	# Point 134: room1 cleared — mark reach-saver as done for this attempt.
	if current_room == 1:
		save.room1_softened = false
		save.save_data()
	# Point 102: perfect landing — exit reached with zero impacts this room.
	if flick_impacts == 0:
		_session_perfects += 1
	# Point 162: perfect room — cleared with zero damage taken this room.
	if not _room_damaged and flicks_used_room > 0:
		var _rk: String = str(current_room)
		if not save.room_perfects.has(_rk):
			save.room_perfects[_rk] = true
			save.save_data()
	# Point 106: beat-the-ghost bonus.
	if _room_ghost_best.has(current_room):
		_var_room_clear_time: float = Time.get_ticks_msec() / 1000.0 - _room_start_time
		if _var_room_clear_time < float(_room_ghost_best[current_room]) * 0.95:
			coins_run += 25
			_session_coins += 25
			ui.push_toast("GHOST BEATEN", "+25 coins", NVConfig.COLORS.violet, "trophy")
	# Point 80: goal banner confetti burst pooled, web-safe.
	# Point 81/126: reduce-flash and reduced-motion dim confetti/strobes.
	if not save.reduce_motion and not save.reduce_flash:
		fx_layer.confetti_burst(ragdoll.get_center(), 24, 300.0, 1.0, NVConfig.COLORS.gold)
		fx_layer.confetti_burst(ragdoll.get_center(), 24, 340.0, 1.0, NVConfig.COLORS.cyan)
	if settled:
		_clear_room()
	else:
		is_launched = false
		settled = true
		ragdoll.freeze_at_rest()
		_clear_room()

# Point 244: landing prediction — ballistic sim of the doll's current velocity under
# gravity until it reaches floor level, drawn as a faint dot while airborne.
func _compute_landing_dot() -> void:
	if not is_launched or settled or ragdoll == null:
		_landing_dot_alpha = 0.0
		return
	var pos: Vector2 = ragdoll.get_center()
	var vel: Vector2 = ragdoll.get_velocity()
	var g: float = PHYSICS.gravity * gravity_mult
	var t: float = 0.0
	var step: float = 0.06
	var max_t: float = 2.5
	var ground: float = float(NVHazardLayer.FLOOR_Y)
	var hit: Vector2 = pos
	while t < max_t:
		pos = pos + vel * step
		vel = vel + Vector2(0.0, g) * step
		vel = vel * 0.988  # light drag, matches aim preview
		t += step
		if pos.y >= ground:
			hit = pos
			break
	hit = hit.clamp(Vector2(40.0, ground), Vector2(1240.0, ground - 1.0))
	var d: float = (ragdoll.get_center() - hit).length()
	# Fade at high speed (harder to read) and when far.
	var speed: float = ragdoll.get_velocity().length()
	var fade: float = clampf(1.0 - speed / 1100.0, 0.0, 1.0)
	_landing_dot_pos = hit
	_landing_dot_alpha = fade * 0.45

# Point 244: draw the faint landing dot.
func _draw_landing_dot(sz: Vector2, co: Vector2, zoom: float) -> void:
	if _landing_dot_alpha <= 0.0:
		return
	var sp: Vector2 = center + (_landing_dot_pos - center) * zoom
	draw_circle(sp, 4.0 * zoom, Color(NVConfig.COLORS.cyan.r, NVConfig.COLORS.cyan.g, NVConfig.COLORS.cyan.b, _landing_dot_alpha))
	draw_circle(sp, 2.0 * zoom, NVConfig.COLORS.white)

# Point 79: cannon fuse sparks + recoil smoke puff on fire.
# Point 81: dim the muzzle flash when reduce_flash is on.
func _on_cannon_fired(pos: Vector2, dir: Vector2) -> void:
	var d: Vector2 = dir
	if d.length_squared() < 0.001:
		d = Vector2(1.0, 0.0)
	d = d.normalized()
	var muzzle: Vector2 = pos + d * 16.0
	var dimmed: bool = save.reduce_flash
	fx_layer.spark_burst(muzzle, d, count=(3 if dimmed else 6), speed=260.0,
	                     color=NVConfig.COLORS.gold)
	fx_layer.smoke_puff(muzzle, radius=(12.0 if dimmed else 18.0),
	                    color=NVConfig.COLORS.slate, life=0.6)

func _clear_room() -> void:
	state = GameState.DRAFT
	hazard_layer.set_paused(true)

	# Point 114: streak flame — consecutive clears without failing build a
	# multiplier on clear points, shown as a flame count on the HUD.
	var _dirty: bool = false
	_room_streak += 1
	if _room_streak > save.best_streak:
		save.best_streak = _room_streak
		_dirty = true
	var streak_mult: float = clamp(1.0 + float(_room_streak - 1) * 0.25, 1.0, 3.0)
	var clear_points: int = int((500.0 * current_room + 150.0 * flicks_left) * streak_mult)
	score += clear_points
	coins_run += int(floor(float(clear_points) / 120.0))
	_session_coins += int(floor(float(clear_points) / 120.0))        # point 102
	rooms_cleared_run += 1
	_session_rooms += 1        # point 102: session rooms counter
	# Point 116: per-room best score (shown on room intro banners).
	var _rb_key: String = str(current_room)
	if score > int(save.room_best_scores.get(_rb_key, 0)):
		save.room_best_scores[_rb_key] = score
		_dirty = true
	# Point 123: mastery stars — clear / under par flicks / all coins.
	# Using undo caps the room at 2 stars (the 3rd star costs the undo).
	if current_room <= ROOMS_TOTAL:
		var _stars: int = 1
		if flicks_used_room <= 2:
			_stars += 1
		if _room_coin_total > 0 and _coins_collected_room == _room_coin_total:
			_stars += 1
		if _undo_used_this_room:
			_stars = min(_stars, 2)
		var _old_stars: int = int(save.room_stars.get(str(current_room), 0))
		if _stars > _old_stars:
			save.room_stars[str(current_room)] = _stars
			save.total_stars += _stars - _old_stars
			_dirty = true
			_check_star_unlocks()
	# Point 121: funnel — cleared room 1.
	if current_room == 1:
		save.funnel_room1_clear += 1
		_dirty = true
	# Point 139: mode play counts + NEW dot if unplayed today.
	var _today: String = NVConfig.daily_seed_string()
	var _mode_key: String = endless_mode and "endless" or (daily and "daily" or "rooms")
	if not save.mode_play_counts.has(_mode_key):
		save.mode_play_counts[_mode_key] = 0
	save.mode_play_counts[_mode_key] = int(save.mode_play_counts.get(_mode_key, 0)) + 1
	if save.mode_unplayed_today.has(_today) and not save.mode_unplayed_today[_today].has(_mode_key):
		save.mode_unplayed_today[_today][_mode_key] = false
	_dirty = true
	# Point 129: pace split — this room vs its best clear time.
	var _clear_time: float = _room_timer
	var _pace_best: float = float(save.room_best_times.get(str(current_room), 9999.0))
	_pace_split_text = ""
	_pace_split_color = NVConfig.COLORS.gold
	if _clear_time < _pace_best:
		save.room_best_times[str(current_room)] = _clear_time
		_dirty = true
		_pace_split_text = "NEW BEST PACE %0.1fs" % [_clear_time]
	elif _pace_best < 9999.0:
		var _pace_off: float = _clear_time - _pace_best
		if _pace_off > 0.0:
			_pace_split_text = "+%0.1fs vs best" % [_pace_off]
			_pace_split_color = NVConfig.COLORS.red
		else:
			_pace_split_text = "MATCHED BEST %0.1fs" % [_pace_best]
	if _dirty:
		save.save_data()
	_check_goals()
	# Point 109: ad-break countdown between runs — never mid-combo, never first 60s.
	if _session_time >= 60.0 and style_chain == 0 and not _ad_break_pending:
		_ad_break_pending = true
		_ad_countdown = 3.0
		_ad_skippable = false
	# Point 106: save ghost of best run for this room.
	_var_room_now: float = Time.get_ticks_msec() / 1000.0 - _room_start_time
	_var_ghost_best: float = float(_room_ghost_best.get(current_room, 9999.0))
	if _var_room_now < _var_ghost_best and _run_path.size() > 10:
		_room_ghost_best[current_room] = _var_room_now
		_room_ghosts[current_room] = _run_path.duplicate()
	# Point 165: keep this attempt's path as the faint previous-try ghost trail.
	_keep_ghost_last()

	_unlock("first_clear")
	if current_room == 4:
		_unlock("room_4")
	if style_chain >= 4:
		_unlock("style_4")
	if style_chain >= 8:
		_unlock("style_8")
	if flicks_used_room == 1:
		_unlock("one_flick")
	if current_room >= 6 and not pit_save_used_ever:
		_unlock("no_helmet")
	# Point 126: reduced motion cuts confetti everywhere FX fire.
	if not save.reduce_motion:
		fx_layer.confetti_burst(Vector2(640.0, 360.0), 20, 300.0, 1.0, NVConfig.COLORS.gold)
	# Point 127: haptics on clear.
	if save.haptics:
		portal.vibrate(40)

	# Point 101: one-more-room hook — tease the next room on the draft screen.
	var _next_name: String = ""
	var _teaser_kind: String = ""
	if not (current_room >= ROOMS_TOTAL and not endless_mode):
		var _seed_value: int = daily_key.hash() if daily else run_seed
		var _next_room: Dictionary = NVRoomGen.generate(_seed_value, current_room + 1)
		_next_name = endless_mode and "ENDLESS %d" % [endless_level + 1] or "ROOM %d" % [current_room + 1]
		if _next_room.has("hazards") and _next_room.hazards.size() > 0:
			_teaser_kind = String(_next_room.hazards[0]["kind"])

	if current_room >= ROOMS_TOTAL:
		if not endless_mode:
			# First time clearing all 8 rooms: win, then enter endless mode.
			_unlock("run_clear")
			save.endless_unlocked = true   # point 83: endless mode now open from title.
			save.save_data()
			endless_mode = true
			endless_level = 1
			ui.show_banner("ENDLESS MODE UNLOCKED", NVConfig.COLORS.gold, "Rooms keep getting harder", 3.0)
		else:
			endless_level += 1
		# Endless mode continues: draft for next room instead of ending the run.
		_draft_choices = _pick_draft_cards()
		_last_payout_text = "ROOM %d CLEARED   +%d pts   %d coins" % [current_room, clear_points, int(floor(float(clear_points) / 120.0))]
		ui.show_draft(_draft_choices, current_room, _last_payout_text, _can_reroll(), _next_name, _teaser_kind, _room_ghost_best.get(current_room, 0.0), _ad_countdown, _ad_skippable, _pace_split_text, _pace_split_color)
		return

	_last_payout_text = "ROOM %d CLEARED   +%d pts   %d coins" % [current_room, clear_points, int(floor(float(clear_points) / 120.0))]
	_draft_choices = _pick_draft_cards()
	ui.show_draft(_draft_choices, current_room, _last_payout_text, _can_reroll(), _next_name, _teaser_kind, _room_ghost_best.get(current_room, 0.0), _ad_countdown, _ad_skippable)
# --- Goals ladder (point 34) ---

func _gen_goals() -> void:
	_goals = []
	var room_target: int = clamp(current_room + 1, 2, ROOMS_TOTAL + endless_level)
	var pool: Array = [
		{"kind": "clear_room", "desc": "Clear Room %d" % [room_target], "target": room_target, "reward": 50},
		{"kind": "combo", "desc": "Reach combo x4", "target": 4, "reward": 40},
		{"kind": "coins", "desc": "Collect 30 coins", "target": 30, "reward": 30},
		{"kind": "impacts", "desc": "Land 8 impacts", "target": 8, "reward": 35},
		{"kind": "airtime", "desc": "Fly 2.0s in one launch", "target": 20, "reward": 35},
		{"kind": "near_miss", "desc": "Near-miss 3 hazards", "target": 3, "reward": 30},
	]
	# Scale targets with completed-goal count for a gentle ladder.
	var level: float = 1.0 + float(_goals_completed) * 0.35
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = run_seed * 131 + _goals_completed * 7919
	while _goals.size() < 3 and pool.size() > 0:
		var pick: int = rng.randi_range(0, pool.size() - 1)
		var g: Dictionary = pool.pop_at(pick)
		g["target"] = max(1, int(float(g["target"]) * level))
		g["progress"] = 0
		g["done"] = false
		_goals.append(g)

func _check_goals() -> void:
	var just_completed: Array = []
	for g in _goals:
		if g.has("done") and g.done:
			continue
		var done: bool = false
		match g.kind:
			"clear_room": done = rooms_cleared_run >= int(g.target)
			"combo": done = style_chain >= int(g.target)
			"coins": done = coins_run >= int(g.target)
			"impacts": done = impacts_total >= int(g.target)
			"airtime": done = _max_flight_single >= int(g.target)
			"near_miss": done = _near_miss_count >= int(g.target)
		if done:
			g.done = true
			_goals_completed += 1
			var reward: int = int(g.has("reward") and g.reward or 25)
			coins_run += reward
			_session_coins += reward        # point 102
			save.add_coins(reward)
			ui.push_toast("GOAL COMPLETE", String(g.desc), NVConfig.COLORS.gold, "trophy")
			_goal_completed.append(g)
	if _goal_completed.size() > 0:
		_update_hud()
		# When all 3 are done, roll a fresh ladder.
		var all_done: bool = true
		for g in _goals:
			if not g.has("done") or not g.done:
				all_done = false
		if all_done and _goals.size() > 0:
			_gen_goals()

# --- Point 232: play streak (consecutive days played, any mode) ---
# Called once per run start. Increments streak if yesterday, resets if a gap.
# Awards small coin bonus on day 2 / 3 / 7. Never punishes beyond reset.
func _check_play_streak() -> void:
	var today: String = NVConfig.daily_seed_string()
	if _play_streak_checked_today or save.play_last_date == today:
		return
	_play_streak_checked_today = true
	if save.play_last_date == "":
		# First ever play.
		save.play_streak = 1
	elif save.play_last_date == NVConfig._yesterday_string():
		save.play_streak += 1
	else:
		save.play_streak = 1
	save.play_last_date = today
	# Coin bonus on day 2 / 3 / 7.
	var bonus: int = 0
	match save.play_streak:
		2: bonus = 25
		3: bonus = 50
		7: bonus = 100
	if bonus > 0:
		save.add_coins(bonus)
		ui.push_toast("STREAK %d" % [save.play_streak], "+%d coins" % [bonus], NVConfig.COLORS.gold, "trophy")
	save.save_data()

# --- Point 238: comeback shield (returning after 24h+) ---
# Grants one free shield at run start, shown via welcome-back banner. One per day.
func _grant_comeback_shield() -> void:
	var today: String = NVConfig.daily_seed_string()
	if save.comeback_shield_date == today:
		return
	var yesterday: String = NVConfig._yesterday_string()
	# 24h+ absence: last play was not today and not yesterday (or never).
	if save.last_play_date == "" or save.last_play_date <= yesterday:
		_comeback_shield_granted = true
		_shield_active = true
		var _now: float = Time.get_ticks_msec() / 1000.0
		_shield_until = _now + 60.0
		save.comeback_shield_date = today
		save.save_data()
		ui.push_toast("WELCOME BACK", "Free shield granted", NVConfig.COLORS.gold, "trophy")

# --- Point 236: weekly goals (3 rotating goals, coin payout) ---
func _init_weekly_goals() -> void:
	var week: String = NVConfig.weekly_seed_string()
	if save.weekly_goal_week == week and save.weekly_goals.size() > 0:
		_weekly_goals = save.weekly_goals.duplicate()
		return
	# Generate 3 goals: distance, coins, ricochets.
	var _goals: Array = [
		{"id": "wg_distance", "kind": "distance", "target": 500, "progress": 0, "awarded": false, "coins": 100, "desc": "Reach 500 m in endless"},
		{"id": "wg_coins", "kind": "coins", "target": 150, "progress": 0, "awarded": false, "coins": 75, "desc": "Collect 150 coins in a run"},
		{"id": "wg_ricochets", "kind": "ricochets", "target": 25, "progress": 0, "awarded": false, "coins": 50, "desc": "25 wall ricochets in a run"},
	]
	# Shuffle for rotation variety.
	_goals.shuffle()
	# Keep only 3.
	while _goals.size() > 3:
		_goals.pop_back()
	_weekly_goals = _goals
	save.weekly_goal_week = week
	save.weekly_goals = _weekly_goals.duplicate()
	save.save_data()

# Update progress on a weekly goal kind. Call from _process / impact handlers.
func _update_weekly_goal(kind: String, amount: int) -> void:
	for g in _weekly_goals:
		if g.has("awarded") and g.awarded:
			continue
		if g.kind != kind:
			continue
		g.progress = min(int(g.target), int(g.progress) + amount)
		if g.progress >= int(g.target) and not g.awarded:
			_award_weekly_goal(g)
		break

func _award_weekly_goal(g: Dictionary) -> void:
	g.awarded = true
	var coins: int = int(g.has("coins") and g.coins or 50)
	save.add_coins(coins)
	ui.push_toast("WEEKLY GOAL", String(g.has("desc") and g.desc or ""), NVConfig.COLORS.violet, "trophy")
	save.save_data()

# --- Point 237: nearest unlock for end-screen tease ---
# Returns the single nearest unlock across scarves, modifiers, and rooms.
func _get_nearest_unlock() -> Dictionary:
	var result: Dictionary = {"id": "", "kind": "scarf", "name": "", "cost": 0, "needed": 0, "progress": 0.0}
	# 1. Next locked scarf by coin cost.
	for _sid in NVConfig.SKIN_ORDER:
		if not save.skins.has(_sid):
			var _skin: Dictionary = NVConfig.get_skin(_sid)
			var _cost: int = int(_skin.has("cost") and _skin["cost"] or 0)
			var _needed: int = max(0, _cost - save.coins)
			result = {"id": _sid, "kind": "scarf", "name": String(_skin.has("name") and _skin["name"] or _sid), "cost": _cost, "needed": _needed, "progress": clampf(1.0 - float(_needed) / float(max(1, _cost)), 0.0, 1.0)}
			return result
	# 2. Next meta upgrade not maxed.
	for _mid in NVConfig.META_ORDER:
		var _level: int = save.get_upgrade_level(_mid)
		var _meta: Dictionary = NVConfig.get_meta(_mid)
		if _level < _meta.max_level:
			var _cost: int = save.upgrade_cost(_mid)
			result = {"id": _mid, "kind": "modifier", "name": String(_meta.has("name") and _meta["name"] or _mid), "cost": _cost, "needed": max(0, _cost - save.coins), "progress": clampf(1.0 - float(max(0, _cost - save.coins)) / float(max(1, _cost)), 0.0, 1.0)}
			return result
	# 3. Next room not cleared.
	for _r in range(1, NVConfig.SCORE.rooms + 1):
		if _r > save.best_room:
			result = {"id": str(_r), "kind": "room", "name": "ROOM %d" % [_r], "cost": 0, "needed": 0, "progress": 1.0}
			return result
	return result

# --- Point 239: mastery badges ---
func _check_badges() -> void:
	# 100 ricochets.
	if save.ricochets_total >= 100 and not save.badges.has("ricochet_100"):
		save.badges["ricochet_100"] = true
		_unlock("badge_ricochet_100")
		ui.push_toast("BADGE: CENTURION", "100 ricochets", NVConfig.COLORS.gold, "trophy")
	# First x10 combo.
	if style_chain >= 10 and not save.badges.has("combo_10"):
		save.badges["combo_10"] = true
		_unlock("badge_combo_10")
		ui.push_toast("BADGE: CHAIN MASTER", "Combo x10", NVConfig.COLORS.violet, "trophy")
	# 500 m run (endless).
	if _distance_run >= 500.0 and not save.badges.has("distance_500"):
		save.badges["distance_500"] = true
		_unlock("badge_distance_500")
		ui.push_toast("BADGE: HALF KILO", "500 m run", NVConfig.COLORS.cyan, "trophy")
	save.save_data()

# --- Point 240: endless biome shift every 500 m ---
func _update_biome_shift() -> void:
	if not endless_mode:
		return
	if _distance_run >= _next_biome_shift:
		_next_biome_shift += 500.0
		# Cycle time-of-day band: dusk -> night -> dawn -> golden hour.
		var _tod: float = _time_of_day
		_tod = _tod + 0.25
		if _tod > 0.95:
			_tod = 0.0
		_time_of_day = clampf(_tod, 0.0, 0.95)
		_sunset_bands_dirty = true
		ui.show_banner("BIOME SHIFT", NVConfig.COLORS.cyan, "New skyline ahead", 2.5)

# --- Point 233: scarf collection page ---
func _scarf_collection_data() -> Dictionary:
	var skins: Array = []
	for _sid in NVConfig.SKIN_ORDER:
		var _skin: Dictionary = NVConfig.get_skin(_sid)
		var _owned: bool = save.skins.has(_sid)
		var _equipped: bool = _owned and save.equipped_skin == _sid
		var _cost: int = int(_skin.has("cost") and _skin["cost"] or 0)
		var _needed: int = max(0, _cost - save.coins)
		var _progress: float = 1.0
		if _cost > 0:
			_progress = clampf(float(save.coins) / float(_cost), 0.0, 1.0)
		# Unlock condition: coins (all scarves are coin-gated).
		var _cond: String = "%d coins" % [_cost]
		skins.append({
			"id": _sid,
			"name": String(_skin.has("name") and _skin["name"] or _sid),
			"desc": String(_skin.has("desc") and _skin["desc"] or ""),
			"cost": _cost,
			"owned": _owned,
			"equipped": _equipped,
			"affordable": save.coins >= _cost,
			"needed": _needed,
			"progress": _progress,
			"condition": _cond,
			"body": String(_skin.has("body") and _skin["body"] or "#35E8FF"),
			"scarf": String(_skin.has("scarf") and _skin["scarf"] or "#35E8FF"),
			"accent": String(_skin.has("accent") and _skin["accent"] or "#FFFFFF"),
		})
	return {"skins": skins, "coins": save.coins, "equipped": save.equipped_skin}

func _show_scarf_collection() -> void:
	_scarf_collection = true
	ui.show_scarf_collection(_scarf_collection_data())

func _on_scarf_equip(skin_id: String) -> void:
	if save.equip_skin(skin_id):
		if ragdoll != null:
			ragdoll.set_skin(NVConfig.get_skin(skin_id))
		ui.push_toast("SKIN EQUIPPED", NVConfig.get_skin(skin_id).has("name") and String(NVConfig.get_skin(skin_id).name) or skin_id, NVConfig.COLORS.cyan, "trophy")
		_show_scarf_collection()

# Point 102: session goal ladder (1/3/5/10 min goals, toast + coin bonus).

func _gen_session_goals() -> void:
	_session_goals = [
		{"minute": 1, "kind": "rooms", "target": 3, "desc": "Clear 3 rooms", "reward": 50, "done": false, "active": false},
		{"minute": 3, "kind": "coins", "target": 50, "desc": "Collect 50 coins", "reward": 75, "done": false, "active": false},
		{"minute": 5, "kind": "perfect", "target": 1, "desc": "1 perfect landing", "reward": 100, "done": false, "active": false},
		{"minute": 10, "kind": "rooms", "target": 10, "desc": "Clear 10 rooms", "reward": 150, "done": false, "active": false},
	]

func _session_goal_text() -> String:
	var found: bool = false
	var best_minute: int = 0
	var best_desc: String = ""
	for g in _session_goals:
		if g.has("done") and g.done:
			continue
		if not found or int(g.minute) < best_minute:
			found = true
			best_minute = int(g.minute)
			best_desc = String(g.desc)
	if not found:
		return ""
	return "SESSION GOAL (%d:00): %s" % [best_minute, best_desc]

func _tick_session_goals() -> void:
	# Point 118: reuse the completed-goals array instead of allocating one per frame.
	_goal_completed.clear()
	for g in _session_goals:
		if g.has("done") and g.done:
			continue
		if not (g.has("active") and g.active):
			if _session_time >= float(g.minute) * 60.0:
				g.active = true
		if not (g.has("active") and g.active):
			continue
		var done: bool = false
		match g.kind:
			"rooms": done = _session_rooms >= int(g.target)
			"coins": done = _session_coins >= int(g.target)
			"perfect": done = _session_perfects >= int(g.target)
		if done:
			g.done = true
			var reward: int = int(g.has("reward") and g.reward or 25)
			coins_run += reward
			_session_coins += reward
			save.add_coins(reward)
			save.save_data()
			ui.push_toast("SESSION GOAL", String(g.desc), NVConfig.COLORS.gold, "trophy")
			_goal_completed.append(g)
	if _goal_completed.size() > 0:
		_update_hud()

func _pick_draft_cards() -> Array:
	var eligible: Array = []
	for id in CARD_ORDER:
		if int(stacks.get(id, 0)) < NVConfig.get_card(id)["max_stack"]:
			eligible.append(id)

	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = run_seed * 131 + current_room * 104729

	var choices: Array = []
	var count: int = 3
	if int(stacks.get("card_sharp", 0)) > 0:
		count += 1
	while eligible.size() > 0 and choices.size() < count:
		var pick: int = rng.randi_range(0, eligible.size() - 1)
		choices.append(NVConfig.get_card(eligible[pick]))
		eligible.remove_at(pick)
	while choices.size() < count:
		choices.append({
			"id": "__coins__",
			"name": "Coin Payout",
			"rarity": "common",
			"color": "#FFD24A",
			"icon": "coin",
			"max_stack": 1,
			"tagline": "Instant coins",
			"desc": "+25 coins",
			"fx": {},
		})
	return choices

func _can_reroll() -> bool:
	return rerolls_left > 0

var rerolls_left: int = 0

func _on_card_chosen(index: int) -> void:
	if state != GameState.DRAFT:
		return
	var choice: Dictionary = _draft_choices[index]
	ui.hide_draft()

	if choice.has("id") and choice["id"] == "__coins__":
		coins_run += 25
		_session_coins += 25        # point 102
		audio.play("coin")
		fx_layer.damage_number(Vector2(640.0, 200.0), 25, NVConfig.COLORS.gold, label="+25 COINS")
	else:
		var id: String = choice["id"]
		stacks[id] = int(stacks.get(id, 0)) + 1
		_recompute_modifiers()
		ragdoll.set_physics(_physics_cfg())
		audio.play("card_pick")
		fx_layer.burst(Vector2(640.0, 200.0), NVConfig.hex(choice["color"]), 10)
		if id == "encore":
			flicks_bonus_next += 1

	_draft_choices = []
	_try_advance_room()

func _try_advance_room() -> void:
	# Point 109: ad-break countdown before next room.
	if _ad_break_pending and not _ad_skippable:
		return
	_ad_break_pending = false
	_ad_countdown = 0.0
	_ad_skippable = false
	# Point 133: interstitial pacing — min 180s between ads, none first 60s,
	# none mid-room/combo, only room-clear/run-end breaks.
	_now = Time.get_ticks_msec() / 1000.0
	if not _can_show_interstitial(_now):
		_ad_break_pending = false
		_ad_countdown = 0.0
		_ad_skippable = false
	if current_room >= ROOMS_TOTAL and not endless_mode:
		_end_run(victory: true)
	else:
		_advance_room()

# Point 133: interstitial pacing guard.
func _can_show_interstitial(now: float) -> bool:
	# None in the first 60 seconds of a run.
	if now - _run_start_time < 60.0:
		return false
	# None mid-combo (style chain active).
	if style_chain > 0:
		return false
	# Min 180 seconds between ads.
	if now - _last_ad_time < 180.0:
		return false
	# Log last ad locally (point 133).
	save.last_ad_frame = int(Time.get_ticks_msec())
	save.save_data()
	return true

func _on_next_pressed() -> void:
	# Point 101: one-more-room — skip the draft and start the next room with one tap.
	if state != GameState.DRAFT:
		return
	ui.hide_draft()
	_draft_choices = []
	_try_advance_room()

func _advance_room() -> void:
	# Point 187: sunset wipe into the next room; skippable with one tap.
	_wipe_until = 0.45
	_wipe_skip_locked = true
	current_room += 1
	_load_room(current_room)
	state = GameState.PLAYING
	ui.show_gameplay()

func _end_run(victory: bool) -> void:
	state = GameState.OVER
	hazard_layer.set_paused(true)
	audio.set_music_playing(false)
	portal.gameplay_stop()
	# Point 122: run ended — clear the continue offer.
	_clear_continue()
	# Point 124: weekly challenge — local best for this week key.
	if weekly:
		var _wk_best: int = int(save.weekly_best.get(weekly_key, 0))
		if score > _wk_best:
			save.weekly_best[weekly_key] = score
			save.save_data()

	var is_new_best: bool = save.record_run(score, rooms_cleared_run, impacts_total, coins_run, daily if daily else "", victory)

	# Distance new-best celebration (point 39).
	var dist_new_best: bool = false
	if _distance_run > float(_best_distance):
		_best_distance = int(_distance_run)
		dist_new_best = true
		# A new best means the record jingle can be earned again next run.
		save.pb_passed_notified = false
		save.pb_near_best_notified = false
		# Persist the endless best so it survives reloads (point 49).
		save.best_distance = _best_distance
		save.save_data()
		# Point 309: coin shower on the next run after a new personal best.
		save.comeback_coin_shower = true
		_ghost_path = _run_path.duplicate()

	if victory:
		_unlock("run_clear")
		if rooms_cleared_run >= 6 and not pit_save_used_ever:
			_unlock("no_helmet")
	else:
		audio.play("wipeout")
		fx_layer.screen_flash(NVConfig.COLORS.red, save.reduce_flash and 0.08 or 0.35, 0.4)
		_add_shake(12.0)

	if coins_run >= 100:
		_unlock("coin_100")
	var _daily_streak: int = save.daily_streak
	if daily:
		_unlock("daily_done")
		save.mark_daily_done(daily_key)
		# Point 86: daily streak (consecutive days with a daily run).
		_daily_streak = save.update_daily_streak(daily_key)
		# Point 107: record this daily score in the local top-5.
		save.record_daily_top5(score, daily_key)

	var reason: String = "ALL 8 ROOMS CLEARED" if victory else wipeout_reason
	# Point 230: next unlock progress — next locked scarf/skin and coins remaining.
	var _next_unlock_id: String = ""
	var _next_unlock_cost: int = 0
	var _next_unlock_needed: int = 0
	for _sid in NVConfig.SKIN_ORDER:
		if not save.skins.has(_sid):
			var _skin: Dictionary = NVConfig.get_skin(_sid)
			_next_unlock_id = _sid
			_next_unlock_cost = int(_skin.has("cost") and _skin["cost"] or 0)
			_next_unlock_needed = max(0, _next_unlock_cost - save.coins)
			break
	_last_over_data = {
		"victory": victory,
		"reason": reason,
		"score": score,
		"rooms": rooms_cleared_run,
		"distance": _distance_run,
		# Point 306: session best vs run distance chase bar.
		"session_best_distance": save.best_distance,
		"endless": endless_mode,
		"best_flick": best_flick_run,
		"time": run_time,
		"coins": coins_run,
		"best_score": save.best_score,
		"is_new_best": is_new_best,
		"daily": daily,
		"daily_streak": _daily_streak,
		# Point 92: rewarded revive offer, once per run, hooks only.
		"revive": not victory and not revive_used_this_run,
		# Point 110: exit survey response (stored locally).
		"exit_survey": _exit_survey,
		# Point 137: double-coins opt-in — once per run, supported-guarded.
		"double_coins_ok": not victory and not save.double_coins_this_run,
		# Point 209: rewarded continue — once per endless run from the last checkpoint.
		"continue_ok": endless_mode and not victory and not _continue_used_this_run and _checkpoint_pos.length_squared() > 0.0,
		# Point 163: revive offer cost shown on the game-over screen.
		"revive_cost": REVIVE_COST,
		# Point 177: score breakdown — style chain + total impacts this run.
		"style_mult": style_mult,
		"impacts": impacts_total,
		# Point 222: cause of death shown on the game-over screen (0.3s freeze precedes this).
		"death_cause": not victory and wipeout_reason or "",
		# Point 230: next scarf/unlock progress bar with exact remaining amount.
		"next_unlock_id": _next_unlock_id,
		"next_unlock_cost": _next_unlock_cost,
		"next_unlock_needed": _next_unlock_needed,
		# Point 237: single nearest unlock (scarf / modifier / room) for the
		# end-screen tease — never a list.
		"tease_unlock": _get_nearest_unlock(),
	}
	# Point 88: best-run celebration — banner + confetti (drawn by ui_layer).
	if is_new_best:
		audio.play("new_best")
		ui.show_banner("NEW BEST RUN!", NVConfig.COLORS.gold, "BEST SCORE %d" % [save.best_score], 4.0)

	# Point 104: high-combo end-run bonus coins.
	if not _combo_bonus_paid and _combo_meter >= 50.0:
		_var_bonus: int = int(_combo_meter / 10.0)
		coins_run += _var_bonus
		save.add_coins(_var_bonus)
		_combo_bonus_paid = true
		ui.push_toast("COMBO BONUS", "+%d coins" % [_var_bonus], NVConfig.COLORS.gold, "trophy")
	# Point 204: dying unbanked loses half the bankable bonus.
	if not victory and _combo_bank_available:
		var _kept: int = _combo_bank_value / 2
		coins_run += _kept
		save.add_coins(_kept)
		_combo_bank_available = false
		_combo_bank_value = 0
		ui.set_bank_available(false)
		ui.push_toast("BONUS LOST", "Kept half: +%dc" % [_kept], NVConfig.COLORS.red, "trophy")
	# Point 239: mastery badges — check once per run end, toast each new badge.
	_check_badges()
	_update_hud()

	# Point 165: remember this attempt's path for the faint ghost trail.
	_keep_ghost_last()

	ui.show_game_over(_last_over_data)

	if dist_new_best:
		ui.show_banner("NEW BEST DISTANCE: %dm" % [_best_distance], NVConfig.COLORS.gold, "ENDLESS DISTANCE", 3.0)

	# Point 207: ad timing gate — 3 deaths OR 90s gameplay, whichever later, 20s between ads.
	# gameplay_stop before the ad, gameplay_start after.
	var _now: float = Time.get_ticks_msec() / 1000.0
	var _ad_due: bool = (_deaths_total >= 3 and _session_time >= 90.0) and (_now - _last_ad_time >= 20.0)
	if not victory and not interstitial_shown and _ad_due:
		interstitial_shown = true
		_last_ad_time = _now
		portal.gameplay_stop()
		portal.show_interstitial()
		portal.gameplay_start()

func _wipeout(reason: String, hazard_pos: Vector2 = Vector2.ZERO, hazard_kind: String = "") -> void:
	wipeout_reason = reason
	# Point 273: capture death replay info for the 2s fatal-arc ghost.
	_death_replay_until = Time.get_ticks_msec() / 1000.0 + 2.0
	_death_hazard_pos = hazard_pos
	_death_hazard_kind = hazard_kind
	# Point 207: count session deaths for the ad timing gate.
	_deaths_total += 1
	_deaths_this_run += 1
	# Point 257: room-1 death marker for first-input analytics.
	if current_room == 1:
		_deaths_room1 += 1
	# Point 206: one-hit shield absorbs one hazard death and shatters with slow-mo.
	if _shield_active and reason != "out_of_flicks":
		_shield_active = false
		_shield_until = 0.0
		var _now: float = Time.get_ticks_msec() / 1000.0
		# Point 248: hit-stop micro-freeze (40 ms) on shield shatter.
		hitstop_until = _now + 0.04
		_slow_mo_until = _now + 2.5
		hazard_layer.time_scale(0.4)
		get_tree().time_scale = 0.4
		fx_layer.burst(ragdoll.get_center(), NVConfig.COLORS.cyan, 14, 300.0, 0.4, 3.0)
		var _safe: Vector2 = _checkpoint_pos.length_squared() > 0.0 and _checkpoint_pos or ragdoll.get_center()
		ragdoll.place(_safe)
		is_launched = false
		settled = true
		settle_timer = 0.0
		flight_timer = 0.0
		_combo_meter = maxf(_combo_meter * 0.5, 0.0)
		style_chain = max(0, int(style_chain * 0.5))
		_update_hud()
		ui.show_gameplay()
		ui.push_toast("SHIELD SHATTERED", "One hit absorbed — slow-mo", NVConfig.COLORS.cyan, "trophy")
		return
	# Point 198: fail-forward first minute — respawn at last pad, combo kept half.
	var _now: float = Time.get_ticks_msec() / 1000.0
	if _now < _fail_forward_until and _checkpoint_pos.length_squared() > 0.0:
		_room_streak = 0
		style_chain = max(0, int(style_chain * 0.5))
		_combo_meter = maxf(_combo_meter * 0.5, 0.0)
		_update_hud()
		ragdoll.place(_checkpoint_pos)
		is_launched = false
		settled = true
		settle_timer = 0.0
		flight_timer = 0.0
		if flicks_left <= 0:
			flicks_left = 1
		_update_hud()
		ui.show_gameplay()
		return
	# Point 113: near-miss retry — failing within one flick of the exit restarts
	# the same room instantly: no game-over screen, no ad break.
	if _fail_pos.distance_to(_room_exit) < 200.0 and flicks_used_room > 0:
		ui.push_toast("SO CLOSE!", "Instant retry — same room", NVConfig.COLORS.gold, "trophy")
		_load_room(current_room)
		state = GameState.PLAYING
		ui.show_gameplay()
		return
	# Point 114: failing breaks the streak flame.
	_room_streak = 0
	# Point 89: count deaths in this room; after 3, offer optional slow-mo assist.
	deaths_in_room += 1
	if deaths_in_room >= 3 and not slow_mo_offered:
		slow_mo_offered = true
		ui.show_banner("SLOW-MO AIM ASSIST — OPTIONAL", NVConfig.COLORS.gold, "Press S to toggle slow motion", 6.0)
	# Point 127: haptics on death.
	if save.haptics:
		portal.vibrate(100)
	# Point 222: death-to-retry — 0.3s freeze showing cause of death, then
	# instant retry (one tap / Enter on the result screen restarts, no extra
	# fade, ad, or score modal between death and retry).
	_death_cause = wipeout_reason
	_death_freeze_until = Time.get_ticks_msec() / 1000.0 + 0.3
	hitstop_until = _death_freeze_until
	ui.push_toast("DIED", wipeout_reason.upper(), NVConfig.COLORS.red, "trophy")
	# Point 284: comeback run guarantee — count consecutive sub-100m deaths (endless).
	if endless_mode and _distance_run < 10000.0:
		save.deaths_under_100_streak += 1
		if save.deaths_under_100_streak >= 3:
			save.comeback_guarantee_pending = true
			save.deaths_under_100_streak = 0
	else:
		save.deaths_under_100_streak = 0
	save.save_data()
	_end_run(victory: false)

# --- Pause / title / shop ---

func _pause_game() -> void:
	if state != GameState.PLAYING:
		return
	state = GameState.PAUSED
	get_tree().paused = true
	portal.gameplay_stop()
	_refresh_pause()
# Point 132: rewarded hint/extra-flick opt-in — supported-guarded, max 2/session.
func _on_hint_pressed() -> void:
	if save.hint_extra_flick_this_session >= 2:
		ui.push_toast("HINT", "Limit reached (2/session)", NVConfig.COLORS.red, "trophy")
		return
		# Point 255: duck music while the rewarded ad plays.
		audio.set_music_ducking(true)
		if not portal.show_rewarded_ad():
			audio.set_music_ducking(false)
			ui.push_toast("HINT", "Ad not available", NVConfig.COLORS.red, "trophy")
			return
	save.hint_extra_flick_this_session += 1
	save.hint_extra_flick_total += 1
	save.save_data()
	flicks_left += 1
	flicks_max += 1
	ui.push_toast("HINT", "+1 extra flick this room", NVConfig.COLORS.gold, "trophy")
	_update_hud()


func _resume_game() -> void:
	if state != GameState.PAUSED:
		return
	state = GameState.PLAYING
	get_tree().paused = false
	portal.gameplay_start()
	ui.hide_pause()
	_blur_paused = false

# Point 223: 3-2-1 ghost countdown ticks while the tree is paused (blur pause).
func _on_resume_countdown_tick() -> void:
	_resume_ticks -= 1
	ui.set_resume_countdown(float(_resume_ticks))
	if _resume_ticks <= 0:
		_resume_ticks = 0
		_blur_paused = false
		_resume_countdown_timer.stop()
		_resume_game()

func _goto_title() -> void:
	get_tree().paused = false
	var _was_mid_run: bool = state != GameState.TITLE
	state = GameState.TITLE
	audio.set_music_playing(false)
	portal.gameplay_stop()
	ui.hide_draft()
	ui.hide_pause()
	# Point 122: snapshot a quit run so the Continue card can resume it.
	if _was_mid_run:
		_save_continue()
	ui.show_title(_title_data())

func _open_shop() -> void:
	_shop_from = "over" if state == GameState.OVER else "title"
	ui.show_shop(_shop_data())

func _close_shop() -> void:
	if _shop_from == "over":
		ui.show_game_over(_last_over_data)
	else:
		ui.show_title(_title_data())

func _on_shop_buy(meta_id: String) -> void:
	if save.buy_upgrade(meta_id):
		_unlock("architect")
		audio.play("click")
		ui.update_shop(_shop_data())

func _on_shop_unlock_skin(skin_id: String) -> void:
	if save.unlock_skin(skin_id):
		_unlock("wardrobe")
		audio.play("click")
		ui.update_shop(_shop_data())
		if ui.get_screen() == "scarf":
			ui.show_scarf_collection(_scarf_collection_data())

func _on_shop_equip_skin(skin_id: String) -> void:
	if save.equip_skin(skin_id):
		ragdoll.set_skin(NVConfig.get_skin(skin_id))  # instant preview on the ragdoll
		audio.play("click")
		ui.update_shop(_shop_data())
		if ui.get_screen() == "scarf":
			ui.show_scarf_collection(_scarf_collection_data())

func _shop_data() -> Dictionary:
	var items: Array = []
	for id in NVConfig.META_ORDER:
		var meta: Dictionary = NVConfig.get_meta(id)
		var level: int = save.get_upgrade_level(id)
		var cost: int = save.upgrade_cost(id)
		items.append({
			"id": id,
			"name": meta["name"],
			"desc": meta["desc"],
			"icon": meta["icon"],
			"level": level,
			"max_level": meta["max_level"],
			"cost": cost,
			"affordable": cost >= 0 and save.coins >= cost,
			"maxed": level >= meta["max_level"],
		})
	var skins: Array = []
	for id in NVConfig.SKIN_ORDER:
		var skin: Dictionary = NVConfig.get_skin(id)
		skins.append({
			"id": id,
			"name": skin["name"],
			"desc": skin["desc"],
			"cost": int(skin["cost"]),
			"owned": save.skins.has(id),
			"equipped": save.equipped_skin == id,
			"affordable": save.coins >= int(skin["cost"]),
			"body": String(skin.has("body") and skin["body"] or "#35E8FF"),
			"scarf": String(skin.has("scarf") and skin["scarf"] or "#35E8FF"),
		})
	return {"coins": save.coins, "tab": "upgrades", "items": items, "skins": skins}

func _reroll_draft() -> void:
	if state != GameState.DRAFT or rerolls_left <= 0:
		return
	rerolls_left -= 1
	_draft_choices = _pick_draft_cards()
	ui.show_draft(_draft_choices, current_room, _last_payout_text, _can_reroll(), _next_name, _teaser_kind, _room_ghost_best.get(current_room, 0.0), _ad_countdown, _ad_skippable)

# --- Global keys ---

func _unhandled_key_input(event: InputEventKey) -> void:
	if not event.pressed:
		return
	# Point 227: keyboard input switches the active input device.
	_last_input_device = "keyboard"
	match event.keycode:
		KEY_ESCAPE, KEY_P:
			if state == GameState.PLAYING:
				if dragging:
					# Point 298: Esc cancels an active aim cleanly, soft deflate sound.
					_cancel_aim()
					return
				_pause_game()
			elif state == GameState.PAUSED:
				_resume_game()
		KEY_R:
			_restart_run()
		KEY_M:
			_toggle_mute()
		KEY_G:
			_toggle_ghost()
		KEY_S:
			if state == GameState.PLAYING:
				_toggle_slow_mo()
		KEY_U:
			_undo_flick()
		KEY_B:
			if state == GameState.PLAYING:
				_on_bank_pressed()
		# Point 278: keyboard mode — Space launches the charged aim arc; K toggles it.
		KEY_SPACE:
			if save.keyboard_mode and state == GameState.PLAYING and not is_launched and not get_tree().paused and _kb_aiming:
				_kb_aiming = false
				dragging = false
				_aim_idle_until = 0.0
				_hint_escalation_stage = 0
				_ghost_arc_shown = false
				_try_launch()
		KEY_K:
			save.keyboard_mode = not save.keyboard_mode
			save.save_data()
			if save.keyboard_mode:
				ui.push_toast("KEYBOARD MODE: ON", "Arrows aim › Space launch", NVConfig.COLORS.cyan)
			else:
				ui.push_toast("KEYBOARD MODE: OFF", "Drag to aim › release to launch", NVConfig.COLORS.dim)
			if get_tree().paused:
				_refresh_pause()
		# Point 220: F3 toggles the soak-test debug overlay (debug builds only).
		KEY_F3:
			if DEBUG_BUILD:
				_dbg_show = not _dbg_show
		# Point 290: portal thumbnail moment — debug pose at flight apex.
		KEY_T:
			if DEBUG_BUILD:
				if _thumbnail_pose:
					_thumbnail_pose = false
					get_tree().time_scale = 1.0
					ui.push_toast("THUMBNAIL CANCELLED", "Resumed", NVConfig.COLORS.dim)
				elif state == GameState.PLAYING and is_launched and ragdoll != null:
					_thumbnail_armed = true
					ui.push_toast("THUMBNAIL ARMED", "Pose at flight apex", NVConfig.COLORS.cyan)
		# Enter / Space on title and game over are handled by ui_layer.

func _toggle_mute() -> void:
	var muted: bool = not audio.is_muted()
	audio.set_muted(muted)
	if save.muted != muted:
		save.muted = muted
		save.save_data()

func _toggle_ghost() -> void:
	save.ghost_enabled = not save.ghost_enabled
	save.save_data()
	if state == GameState.PAUSED:
		ui.show_pause(_pause_data())

func _refresh_pause() -> void:
	if state == GameState.PAUSED:
		ui.show_pause(_pause_data())

func _on_exit_survey(response: String) -> void:
	# Point 110: store exit survey response locally and refresh the game-over screen.
	save.exit_survey = response
	save.save_data()
	_last_over_data["exit_survey"] = response
	ui.show_game_over(_last_over_data)

func _pause_data() -> Dictionary:
	return {
		"muted": audio.is_muted(),
		"room": current_room,
		"score": score,
		"ghost": save.ghost_enabled,
		"reduce_shake": save.reduce_shake,
		"reduce_flash": save.reduce_flash,
		"reduce_motion": save.reduce_motion,
		"high_contrast": save.high_contrast,
		"haptics": save.haptics,
		"large_text": save.large_text,
		# Point 280: current goals + bests on the pause screen.
		"goals": _goals,
		"best_score": save.best_score,
		"room_best": int(save.room_best_scores.get(str(current_room), 0)),
		"larger_aim_dots": save.larger_aim_dots,
		"touch_sensitivity": save.touch_sensitivity,
	"film_grain": save.film_grain,
	"slow_mo": slow_mo_active,
	"slow_mo_offered": slow_mo_offered,
	"session_goal": _session_goal_text(),
	"hint_available": false,
	}

func _toggle_shake() -> void:
	save.reduce_shake = not save.reduce_shake
	save.save_data()
	_refresh_pause()

func _toggle_flash() -> void:
	save.reduce_flash = not save.reduce_flash
	save.save_data()
	_refresh_pause()

func _toggle_dots() -> void:
	save.larger_aim_dots = not save.larger_aim_dots
	save.save_data()
	_refresh_pause()

func _toggle_film_grain() -> void:
	save.film_grain = not save.film_grain
	save.save_data()
	_refresh_pause()

# Point 126: reduced motion cuts shake / flash / confetti everywhere FX fire.
func _toggle_motion() -> void:
	save.reduce_motion = not save.reduce_motion
	save.save_data()
	_refresh_pause()

# Point 125: colourblind-safe hazards — shape/icon cues, not colour only.
func _toggle_high_contrast() -> void:
	save.high_contrast = not save.high_contrast
	save.save_data()
	if hazard_layer != null:
		hazard_layer.set_high_contrast(save.high_contrast)
	_refresh_pause()

# Point 127: mobile haptics via the guarded navigator.vibrate bridge.
func _toggle_haptics() -> void:
	save.haptics = not save.haptics
	save.save_data()
	_refresh_pause()

# Point 276: large-text mode — HUD and end-screen text at 130%, persisted, default off.
func _toggle_large_text() -> void:
	save.large_text = not save.large_text
	save.save_data()
	_refresh_pause()

# Point 137: double-coins rewarded once per run — supported-guarded, local opt-in counter.
func _on_double_coins_pressed() -> void:
	# Point 208: rewarded double-coins — once per run. If the ad is unavailable or fails,
	# grant nothing and return instantly; the button hides for this run.
	if save.double_coins_this_run:
		ui.push_toast("DOUBLE COINS", "Already used this run", NVConfig.COLORS.red, "trophy")
		return
		# Point 255: duck music while the rewarded ad plays.
		audio.set_music_ducking(true)
		if not portal.show_rewarded_ad():
			audio.set_music_ducking(false)
			ui.push_toast("DOUBLE COINS", "Ad not available", NVConfig.COLORS.red, "trophy")
			save.double_coins_this_run = true
		save.save_data()
		_last_over_data["double_coins_ok"] = false
		ui.show_game_over(_last_over_data)
		return
	var _bonus: int = coins_run        # original run coins; record_run already saved them once
	coins_run *= 2
	_session_coins = coins_run
	save.double_coins_this_run = true
	save.double_coins_opt_in_count += 1
	save.add_coins(_bonus)             # persist the doubled portion
	ui.push_toast("DOUBLE COINS", "Run coins doubled! +%dc" % [_bonus], NVConfig.COLORS.gold, "trophy")
	_last_over_data["coins"] = coins_run
	_last_over_data["double_coins_ok"] = false
	ui.show_game_over(_last_over_data)
	_update_hud()

# Point 204: bank-or-risk combo — lock bonus coins before a wipeout. Safe once banked.
func _on_bank_pressed() -> void:
	if not _combo_bank_available:
		return
	var _bonus: int = _combo_bank_value
	coins_run += _bonus
	_session_coins += _bonus
	save.add_coins(_bonus)
	save.save_data()
	_combo_banked += _bonus
	_combo_bank_available = false
	_combo_bank_value = 0
	style_chain = 1
	style_timer = 0.0
	style_mult = clamp(1.0 + float(style_chain) / 4.0, 1.0, 8.0)
	ui.set_bank_available(false)
	_update_hud()
	ui.push_toast("BANKED", "+%d coins locked in" % [_bonus], NVConfig.COLORS.gold, "trophy")

# Point 209: rewarded continue — once per endless run from the last checkpoint.
func _on_run_continue_pressed() -> void:
	if _continue_used_this_run:
		_restart_run()
		return
		# Point 255: duck music while the rewarded ad plays.
		audio.set_music_ducking(true)
		if not portal.show_rewarded_ad():
			audio.set_music_ducking(false)
			# Ad unavailable/failed — decline path: straight to retry, no penalty or delay.
			_restart_run()
			return
	_continue_used_this_run = true
	get_tree().paused = false
	state = GameState.PLAYING
	is_launched = false
	settled = true
	settle_timer = 0.0
	flight_timer = 0.0
	var _safe: Vector2 = _checkpoint_pos.length_squared() > 0.0 and _checkpoint_pos or ragdoll.get_center()
	ragdoll.place(_safe)
	_combo_meter = maxf(_combo_meter * 0.5, 0.0)
	_update_hud()
	ui.show_gameplay()
	portal.gameplay_start()
	ui.push_toast("CONTINUED", "Run continues from checkpoint", NVConfig.COLORS.gold, "trophy")

# Point 158: share score — copy seed+score to clipboard.
func _on_share_pressed() -> void:
	var _seed: String = weekly_key if weekly else (daily_key if daily else str(run_seed))
	var _msg: String = "Ragdoll Ricochet — score %d (seed %s)" % [score, _seed]
	portal.share(_msg)

# Point 141: first-10-seconds guided room — show drag cue, ricochet target, Nice bounce.
func _on_coach_mark_done(mark: String) -> void:
	if mark == "drag":
		_coach_drag_done = true
	elif mark == "release":
		_coach_release_done = true
	elif mark == "bounce":
		_coach_bounce_done = true
	# Persist coach completion.
	if _coach_drag_done and _coach_release_done and _coach_bounce_done and not _funnel_coach_completed:
		_funnel_coach_completed = true
		save.funnel_coach_completed = true
		save.save_data()
	_update_hud()

# Point 144: first-session goal ladder — check completion.
func _check_first_session_goal(kind: String) -> void:
	if save.session_goal_clear_room1 and save.session_goal_2_bounce and save.session_goal_10_coins and save.session_goal_try_daily_endless:
		return  # All done
	just_done = false
	if kind == "clear_room1" and not save.session_goal_clear_room1 and current_room == 1 and rooms_cleared_run > 0:
		save.session_goal_clear_room1 = true
		just_done = true
	if kind == "2_bounce" and not save.session_goal_2_bounce and flicks_used_room >= 2:
		save.session_goal_2_bounce = true
		just_done = true
	if kind == "10_coins" and not save.session_goal_10_coins and coins_run >= 10:
		save.session_goal_10_coins = true
		just_done = true
	if kind == "try_mode" and not save.session_goal_try_daily_endless and (daily or weekly or endless_mode):
		save.session_goal_try_daily_endless = true
		just_done = true
	if just_done:
		save.save_data()
		ui.push_toast("FIRST GOAL", "+10 coins", NVConfig.COLORS.gold, "trophy")
		save.add_coins(10)

# Point 143: failure help — after 2 fails same room, show cause-specific tip.
func _show_failure_help(cause: String) -> None:
	_fails_same_room_increment()
	if _fail_count_room < 2:
		return
	if save.failure_tip_shown:
		return  # Already shown this session
	var tip: String = save.keyboard_mode and "Charge less — tap Space sooner for a softer launch." or "Try a gentler pull — less power, more control."
	if cause == "too_hard":
		tip = save.keyboard_mode and "Ease off the charge — release Space earlier." or "Ease back on the pull — shorter drag = softer launch."
	elif cause == "too_soft":
		tip = save.keyboard_mode and "Hold longer — charge further to reach the exit." or "Pull a bit further — give the doll enough speed to reach the exit."
	elif cause == "hazard_timing":
		tip = "Wait for the hazard to move, then launch into the gap."
	elif cause == "missed_exit":
		tip = save.keyboard_mode and "Aim with the arrows and wait for the gap." or "Aim toward the glowing exit marker — it’s always at the far side."
	ui.push_toast("TIP", tip, NVConfig.COLORS.cyan, "trophy")
	save.failure_tip_shown = true
	save.save_data()
	# Offer free practice ghost.
	save.practice_ghost_available = true
	save.save_data()

func _fails_same_room_increment() -> None:
	_fail_count_room += 1
	save.fails_same_room = max(save.fails_same_room, _fail_count_room)
	save.save_data()

# Point 146: daily bonus chest — once per day, streak-scaled coins.
func _check_daily_bonus() -> None:
	var today: String = NVConfig.daily_seed_string()
	if save.last_daily_bonus_date == today:
		_daily_bonus_available = false
		return
	_daily_bonus_available = true
	# Scale slightly with comeback streak.
	var streak: int = save.comeback_days_since_last
	_daily_bonus_coins = 25 + min(streak * 5, 50)  # 25-75 coins based on streak

func _on_daily_bonus_pressed() -> None:
	if not _daily_bonus_available:
		return
	var today: String = NVConfig.daily_seed_string()
	save.coins += _daily_bonus_coins
	save.total_coins_earned += _daily_bonus_coins
	save.last_daily_bonus_date = today
	save.daily_bonus_streak += 1
	save.save_data()
	_daily_bonus_available = false
	ui.push_toast("DAILY BONUS", "+ %d coins" % [_daily_bonus_coins], NVConfig.COLORS.gold, "trophy")
	_update_hud()

# Point 149: near-miss close-to-best — check if run ended near best score.
func _check_near_miss_close() -> None:
	if victory_global():
		return  # Victory isn't a near-miss
	if save.near_miss_close_shown:
		return
	var score_gap: int = save.best_score - score
	if score_gap > 0 and score_gap <= 200:  # Within a few coins worth of points
		save.near_miss_close_best_score = score_gap
		save.near_miss_close_shown = true
		save.save_data()

func victory_global() -> bool:
	# Helper: check if last run was a victory.
	return _last_over_data.has("victory") and _last_over_data["victory"]

# Point 148: newcomer menu simplification — check if title should show limited modes.
func _title_limited_modes() -> bool:
	# Until first room1 clear, show only Play + Daily + mute.
	return not save.session_goal_clear_room1 and not save.funnel_room1_clear
# costs the 3rd mastery star (undo rooms cap at 2 stars).
func _undo_flick() -> void:
	if not _undo_available or _undo_used_this_room or state != GameState.PLAYING:
		return
	if not save.reduce_motion:
		fx_layer.ring(_undo_snap_pos, 26.0, NVConfig.COLORS.cyan, 0.3, 3.0)
	ragdoll.place(_undo_snap_pos)
	# Restore the pre-flick velocity so the doll continues from the snapshot.
	ragdoll.torso.linear_velocity = _undo_snap_vel
	ragdoll.torso.freeze = false
	is_launched = true
	settled = false
	settle_timer = 0.0
	flight_timer = 0.0
	flick_impacts = 0
	flicks_left = _undo_snap_flicks
	_undo_used_this_room = true
	_undo_available = false
	ui.set_undo_available(false)
	_update_hud()


func _toggle_slow_mo() -> void:
	# Point 89: optional slow-mo aim assist. Offered after 3 deaths in a
	# room; never forced — off by default, opt-in via S key or pause menu.
	if not slow_mo_offered:
		return
	slow_mo_active = not slow_mo_active
	var f: float = 0.5 if slow_mo_active else 1.0
	get_tree().time_scale = f
	if hazard_layer != null:
		hazard_layer.time_scale(f)
	if state == GameState.PAUSED:
		_refresh_pause()
	ui.show_banner(slow_mo_active and "SLOW-MO ON" or "SLOW-MO OFF", NVConfig.COLORS.cyan, "", 1.5)

# Point 92: rewarded revive. Calls the portal hook; offline / SDK-absent
# returns false and the run stays over — no real ads wired.
func _on_revive() -> void:
	if revive_used_this_run:
		return
		# Point 255: duck music while the rewarded ad plays.
		audio.set_music_ducking(true)
		var ok: bool = portal.show_rewarded_ad()
		if not ok:
			audio.set_music_ducking(false)
		if ok:
			_apply_revive()
		else:
			ui.push_toast("REVIVE", "Ad not available", NVConfig.COLORS.red, "trophy")

func _apply_revive() -> void:
	state = GameState.PLAYING
	get_tree().paused = false
	hazard_layer.set_paused(false)
	ragdoll.place(last_rest_pos)
	ragdoll.freeze_at_rest()
	settled = true
	is_launched = false
	exit_reached_this_room = false
	flicks_left = max(1, flicks_left)
	revive_used_this_run = true
	# Point 131: brief invulnerability after a rewarded revive.
	_revive_invuln_until = Time.get_ticks_msec() / 1000.0 + 3.0
	ui.show_gameplay()
	ui.show_banner("REVIVED", NVConfig.COLORS.gold, "3s invulnerable", 2.5)
	_update_hud()

# Point 85: open the progress map from the title screen.
func _show_map() -> void:
	if state == GameState.PLAYING or state == GameState.PAUSED:
		return
	ui.show_map({
		"best_room": save.best_room,
		"endless_unlocked": save.endless_unlocked,
		"room_tags": _room_tags(),
		# Point 123: mastery stars (1-3 per room), total unlocks scarf colours.
		"room_stars": save.room_stars,
		"total_stars": save.total_stars,
	})

# Point 105: room variety tag per progress-map dot (Bounce / Precision / Speed / Chaos).
func _room_tags() -> Array:
		var tags: Array = []
		var seed_value: int = daily_key.hash() if daily else run_seed
		for i in range(1, ROOMS_TOTAL + 1):
			var room: Dictionary = NVRoomGen.generate(seed_value, i)
			var tag: Dictionary = {}
			if room.has("tag"):
				tag = room["tag"]
			tags.append(tag)
		return tags

func _on_audio_enabled_changed(enabled: bool) -> void:
	audio.set_muted(not enabled)

# Point 255: duck music -12 dB while an ad/rewarded is active, restore after.
func _on_ad_state_changed(active: bool) -> void:
	if audio != null:
		audio.set_music_ducking(active)

# --- Scoring helpers ---

func _recompute_modifiers() -> void:
	gravity_mult = pow(0.91, float(int(stacks.get("feather_weight", 0))))
	launch_power_mult = pow(1.12, float(int(stacks.get("power_flick", 0)))) * pow(1.25, float(int(stacks.get("glass_cannon", 0)))) * (1.0 + 0.05 * float(save.get_upgrade_level("launch")))
	bounce_mult = pow(1.14, float(int(stacks.get("bouncy_bones", 0)))) * pow(0.85, float(int(stacks.get("glass_cannon", 0))))
	friction_mult = pow(0.80, float(int(stacks.get("slick_suit", 0))))
	mass_mult = pow(1.25, float(int(stacks.get("dense_bones", 0))))
	pickup_radius_mult = pow(1.60, float(int(stacks.get("coin_magnet", 0)))) * (1.0 + 0.15 * float(save.get_upgrade_level("magnet")))
	pickup_radius_bonus = 70.0 * float(int(stacks.get("long_arms", 0)))
	coin_mult = pow(1.25, float(int(stacks.get("payday", 0)))) * (1.0 + 0.08 * float(save.get_upgrade_level("payday")))
	fan_mult = pow(1.50, float(int(stacks.get("fan_club", 0))))
	impact_mult = pow(1.15, float(int(stacks.get("sharp_elbows", 0)))) * pow(1.20, float(int(stacks.get("dense_bones", 0))))
	head_mult = 2.0 if int(stacks.get("big_head", 0)) > 0 else 1.0
	# Point 203: one-run-only modifiers from a pick-1-of-2 offer.
	if _mod_low_gravity:
		gravity_mult *= 0.5
	if _mod_extra_bounce:
		bounce_mult *= 1.3
	if _mod_coin_magnet:
		pickup_radius_mult *= 1.5
	# Point 270: room mutator of the day — one rotating UTC-day rule.
	if _daily_mutator == "low_gravity":
		gravity_mult *= 0.5
	elif _daily_mutator == "bouncy_walls":
		bounce_mult *= 1.5

# Point 203: apply modifiers chosen in the previous run's offer, then clear them.
func _apply_next_run_modifiers() -> void:
	_mod_low_gravity = false
	_mod_coin_magnet = false
	_mod_extra_bounce = false
	for _id in _next_run_modifiers.keys():
		match _id:
			"low_gravity":
				_mod_low_gravity = true
			"coin_magnet":
				_mod_coin_magnet = true
			"extra_bounce":
				_mod_extra_bounce = true

# Point 203: pick-1-of-2 free modifiers every 3rd run — choice screen pauses the timer.
func _offer_modifier_choice() -> void:
	var _options: Array = [
		{"id": "low_gravity", "name": "LOW GRAVITY", "desc": "Fall slower for this run", "color": NVConfig.COLORS.cyan},
		{"id": "coin_magnet", "name": "COIN MAGNET", "desc": "Wider pickup radius this run", "color": NVConfig.COLORS.gold},
		{"id": "extra_bounce", "name": "EXTRA BOUNCE", "desc": "Bouncier landings this run", "color": NVConfig.COLORS.violet},
	]
	_options.shuffle()
	var _a: Dictionary = _options[0]
	var _b: Dictionary = _options[1]
	ui.show_modifier_choice(_a, _b)

# Point 203: apply the chosen modifier to the next run only, then unpause.
func _on_modifier_chosen(id: String) -> void:
	# Skip: no modifier, unpause and continue immediately.
	if id == "":
		get_tree().paused = false
		ui.show_gameplay()
		return
	var _info: Dictionary = {}
	match id:
		"low_gravity":
			_info = {"name": "LOW GRAVITY", "desc": "Fall slower this run", "color": NVConfig.COLORS.cyan}
		"coin_magnet":
			_info = {"name": "COIN MAGNET", "desc": "Wider pickup radius this run", "color": NVConfig.COLORS.gold}
		"extra_bounce":
			_info = {"name": "EXTRA BOUNCE", "desc": "Bouncier landings this run", "color": NVConfig.COLORS.violet}
	_next_run_modifiers[id] = _info
	ui.push_toast("MODIFIER", "+%s next run" % [String(_info.has("name") and _info.name or id)], NVConfig.COLORS.cyan, "trophy")
	get_tree().paused = false
	ui.show_gameplay()

# Point 205: mystery crate drops every ~400 m on a risky line (ahead and off-center).
func _rand_crate_kind() -> String:
	var _r: float = randf()
	if _r < 0.40:
		return "coins"
	if _r < 0.70:
		return "slow_mo"
	if _r < 0.85:
		return "shield"
	return "scarf"

func _spawn_crate() -> void:
	_crate_active = true
	_crate_revealed = false
	_crate_glow_t = 0.0
	_crate_next_distance = _distance_run + 400.0
	var _dir: Vector2 = ragdoll.get_velocity()
	if _dir.length_squared() < 0.01:
		_dir = Vector2(1.0, 0.0)
	_dir = _dir.normalized()
	var _side: Vector2 = Vector2(_dir.y, -_dir.x)
	_crate_pos = ragdoll.get_center() + _dir * 240.0 + _side * 90.0
	_crate_pos.x = clampf(_crate_pos.x, 160.0, 1120.0)
	_crate_pos.y = clampf(_crate_pos.y, 100.0, 620.0)
	_crate_kind = _rand_crate_kind()

func _reveal_crate() -> void:
	_crate_revealed = true
	_crate_active = false
	fx_layer.burst(_crate_pos, NVConfig.COLORS.gold, 14, 260.0, 0.5, 3.0)
	var _now: float = Time.get_ticks_msec() / 1000.0
	match _crate_kind:
		"coins":
			var _n: int = randi_range(25, 75)
			coins_run += _n
			_session_coins += _n
			save.add_coins(_n)
			ui.push_toast("CRATE", "+%d coins" % [_n], NVConfig.COLORS.gold, "trophy")
		"slow_mo":
			_slow_mo_until = _now + 8.0
			hazard_layer.time_scale(0.5)
			get_tree().time_scale = 0.5
			ui.push_toast("CRATE", "SLOW-MO 8 s", NVConfig.COLORS.cyan, "trophy")
		"shield":
			_shield_active = true
			_shield_until = _now + 60.0
			_shield_ring_t = 0.0
			ui.push_toast("CRATE", "SHIELD — absorbs one hit", NVConfig.COLORS.cyan, "trophy")
		"scarf":
			ui.push_toast("CRATE", "New scarf style", NVConfig.COLORS.violet, "trophy")

func _physics_cfg() -> Dictionary:
	return {
		"gravity": PHYSICS.gravity * gravity_mult,
		"gravity_mult": 1.0,
		"bounce": 0.30 * bounce_mult,
		"bounce_mult": 1.0,
		"friction": 0.25 * friction_mult,
		"friction_mult": 1.0,
		"linear_damp": PHYSICS.linear_damp,
		"angular_damp": PHYSICS.angular_damp,
		"mass_mult": mass_mult,
	}

func _hazard_color(kind: String) -> Color:
	if HAZARDS.has(kind):
		return NVConfig.hex(HAZARDS[kind]["color"])
	return NVConfig.COLORS["white"]

# Point 275: distinct audio shapes — pads round sine boings, hazards dry clicks,
# crates wood knocks; walls/floors stay soft so surfaces are identifiable ears-open.
func _hazard_sound(kind: String) -> String:
	match kind:
		"spikes": return "hazard_click"
		"saw": return "hazard_click"
		"cannon": return "hazard_click"
		"ball": return "hazard_click"
		"crusher": return "hazard_click"
		"laser": return "hazard_click"
		"spring": return "pad_boing"
		"crate": return "crate_knock"
		"fan": return "fan"
		_: return "bounce_soft"

func _unlock(id: String) -> void:
	if save.unlock_achievement(id):
		_session_unlocks += 1        # point 108: track unlock pacing
		var title: String = ""
		var desc: String = ""
		for a in NVConfig.ACHIEVEMENTS:
			if a.id == id:
				title = a.title
				desc = a.desc
				break
		audio.play("achievement")
		fx_layer.burst(Vector2(640.0, 200.0), NVConfig.COLORS.gold, 12)
		_add_shake(6.0)
		ui.push_toast(title, desc, NVConfig.COLORS.gold, "trophy")

func _add_shake(amt: float) -> void:
	if save.reduce_motion:
		return
	# Point 250: screen shake 0-100% slider controls intensity.
	var mult: float = save.reduce_shake and clampf(save.shake_level / 100.0, 0.0, 1.0) or 1.0
	amt = clampf(amt * mult, 0.0, 4.0)
	shake = maxf(shake, amt)

func _title_data() -> Dictionary:
	return {
		"best_score": save.best_score,
		"coins": save.coins,
		"muted": audio.is_muted(),
		"daily_best": int(save.daily_best.get(daily_key, 0)),
		"daily_key": daily_key,
		"endless_unlocked": save.endless_unlocked,
		"endless_best": save.best_distance,
		"equipped_skin": save.equipped_skin,
		"version": VERSION,
		"daily_streak": save.daily_streak,
		# Point 302: streak flame — shown on title.
		"play_streak": save.play_streak,
		"session_goal": _session_goal_text(),
		# Point 120: comeback chest — nonzero when returning the next day.
		"comeback_coins": _comeback_award(),
		"daily_top5": save.daily_top5,
		"daily_top5_date": save.daily_top5_date,
		# Point 122: continue card offer.
		"continue_room": save.continue_room,
		"continue_mode": save.continue_mode,
		# Point 124: weekly challenge card.
		"weekly_best": int(save.weekly_best.get(weekly_key, 0)),
		"weekly_days_left": NVConfig.weekly_days_left(),
		# Point 121: funnel counters (shown in the hidden debug readout).
		"funnel_start": save.funnel_start,
		"funnel_first_flick": save.funnel_first_flick,
		"funnel_room1_clear": save.funnel_room1_clear,
		"funnel_reached_60s": save.funnel_reached_60s,
		"funnel_sessions": save.funnel_sessions,
		# Point 138: 7-day comeback streak calendar.
		"comeback_days_since_last": save.comeback_days_since_last,
		"last_comeback_award_day": save.last_comeback_award_day,
		# Point 139: mode-card bests + play counts + NEW dot if unplayed today.
		"mode_play_counts": save.mode_play_counts,
		# Point 236: weekly goals — shown on the title card.
		"weekly_goals": save.weekly_goals,
		"mode_unplayed_today": save.mode_unplayed_today,
	}

# Point 120: comeback reward — returning the next day grants a small coin
# chest once per day, shown on the title screen. Idempotent: after the award
# is granted, save.last_play_date == today so repeated title shows add nothing.
func _comeback_award() -> int:
	var today: String = NVConfig.daily_seed_string()
	if save.last_play_date == "":
		save.last_play_date = today
		save.save_data()
		return 0
	if save.last_play_date != today:
		var award: int = 50
		save.coins += award
		save.last_play_date = today
		save.save_data()
		return award
	return 0

# Point 122: continue snapshot helpers — quit mid-run, one-tap resume on title.
func _save_continue() -> void:
	save.continue_mode = weekly and "weekly" or (daily and "daily" or (endless_mode and "endless" or "rooms"))
	save.continue_room = current_room
	save.continue_endless_level = endless_level
	save.continue_seed = run_seed
	save.continue_daily_key = daily_key
	save.continue_weekly_key = weekly_key
	save.continue_score = score
	save.continue_coins = coins_run
	save.continue_rooms = rooms_cleared_run
	save.continue_stacks = stacks.duplicate()
	save.save_data()

func _clear_continue() -> void:
	save.continue_mode = ""
	save.continue_room = 0
	save.continue_endless_level = 0
	save.continue_seed = 0
	save.continue_daily_key = ""
	save.continue_weekly_key = ""
	save.continue_score = 0
	save.continue_coins = 0
	save.continue_rooms = 0
	save.continue_stacks = {}
	save.save_data()

func _resume_continue() -> void:
	# Point 122: one-tap resume of a quit run — room, mode, score, stacks.
	if save.continue_room <= 0:
		return
	# Point 203: resumes are not fresh runs, so skip the modifier offer.
	_skip_modifier_offer = true
	var _mode: String = save.continue_mode
	var _daily_run: bool = _mode == "daily"
	var _weekly_run: bool = _mode == "weekly"
	daily_key = save.continue_daily_key
	weekly_key = save.continue_weekly_key
	_begin_run(_daily_run, _weekly_run)
	run_seed = save.continue_seed
	score = save.continue_score
	coins_run = save.continue_coins
	rooms_cleared_run = save.continue_rooms
	endless_mode = _mode == "endless"
	endless_level = save.continue_endless_level
	stacks = save.continue_stacks.duplicate()
	_recompute_modifiers()
	ragdoll.set_physics(_physics_cfg())
	_load_room(save.continue_room)
	state = GameState.PLAYING
	_run_start_time = Time.get_ticks_msec() / 1000.0
	_first_10s_hook_done = false
	_distance_run = 0.0
	_run_path = []
	_combo_meter = 0.0
	_combo_bonus_paid = false
	_room_start_time = Time.get_ticks_msec() / 1000.0
	_gen_goals()
	_room_timer = 0.0
	save.funnel_start += 1        # point 121: resumed run counts as started
	save.save_data()
	portal.gameplay_start()
	ui.show_gameplay()
	audio.set_music_playing(true)

# Point 123: total stars unlock scarf colours — reuse the existing unlocks system.
func _check_star_unlocks() -> void:
	var _tiers: Array = [[3, "blaze"], [6, "frost"], [9, "bolt"], [12, "noodle"]]
	for _t in _tiers:
		var _thr: int = int(_t[0])
		var _id: String = String(_t[1])
		if save.total_stars >= _thr and not save.skins.has(_id):
			save.unlock_skin_reward(_id)
			var _skin: Dictionary = NVConfig.get_skin(_id)
			var _name: String = _skin.has("name") and String(_skin["name"]) or _id
			ui.push_toast("SCARF COLOUR UNLOCKED", _name, NVConfig.COLORS.gold, "trophy")

func _update_hud() -> void:
	# Point 118: refill one cached dictionary instead of allocating a new one every frame.
	if _hud_cache == null:
		_hud_cache = {}
	_hud_cache.clear()
	_hud_cache["room"] = current_room
	_hud_cache["rooms_total"] = ROOMS_TOTAL
	_hud_cache["flicks"] = flicks_left
	_hud_cache["flick_max"] = flicks_max
	_hud_cache["score"] = score
	_hud_cache["style_mult"] = int(style_mult)
	_hud_cache["style_t"] = clampf(style_timer / 1.2, 0.0, 1.0)
	_hud_cache["coins"] = save.coins
	_hud_cache["best_score"] = save.best_score
	_hud_cache["time"] = run_time
	_hud_cache["touch_mode"] = false
	_hud_cache["muted"] = audio.is_muted()
	_hud_cache["daily"] = daily
	_hud_cache["hint_active"] = ""
	_hud_cache["goals"] = _goals
	# Point 114: streak flame count for the HUD.
	_hud_cache["streak"] = _room_streak
	_hud_cache["distance"] = _distance_run
	_hud_cache["best_distance"] = _best_distance
	_hud_cache["pb_distance"] = _pb_ghost_distance
	_hud_cache["pb_ahead"] = endless_mode and _pb_ghost_distance > 0.0 and _distance_run / 100.0 > _pb_ghost_distance
	_hud_cache["endless"] = endless_mode
	_hud_cache["style_pulse"] = _style_pulse_timer > 0.0
	_hud_cache["slow_mo_offered"] = slow_mo_offered
	_hud_cache["slow_mo_active"] = slow_mo_active
	_hud_cache["combo_meter"] = _combo_meter
	_hud_cache["combo_pop"] = _combo_pop
	_hud_cache["room_timer"] = _room_timer
	var _pace_key: String = str(current_room)
	var _pace_best: float = float(save.room_best_times.get(_pace_key, 9999.0))
	_hud_cache["pace_best"] = _pace_best
	_hud_cache["pace_ahead"] = not endless_mode and _pace_best < 9999.0 and _room_timer < _pace_best
	ui.set_hud(_hud_cache)

# --- Presentation step ---

func _process(delta: float) -> void:
	# Point 97: clamp delta on focus regain so a tab-away gap cannot jump the sim.
	if _delta_guard:
		delta = min(delta, 0.05)
		_delta_guard = false
	# Point 289: frame counter for the input-to-photon debug measurement.
	_frame += 1
	# Point 102: session clock runs while a session is active (not on title / game over).
	if state != GameState.TITLE and state != GameState.OVER:
		_session_time += delta
	_tick_session_goals()

	# Point 224: persist frequently — save on every change (inline) plus a 5 s
	# interval so tab kill / reload loses no progress.
	_autosave_timer += delta
	if _autosave_timer >= 5.0:
		_autosave_timer = 0.0
		if save != null:
			save.save_data()

	# Point 220: soak-test debug stats — sampled once per second (debug builds only).
	if DEBUG_BUILD:
		_dbg_tick += delta
		if _dbg_tick >= 1.0:
			_dbg_tick = 0.0
			_dbg_fps = int(Performance.get_monitor(Performance.TIME_FPS))
			_dbg_static_mb = float(Performance.get_monitor(Performance.MEMORY_STATIC)) / 1048576.0
			_dbg_draw_calls = VisualServer.get_draw_call_count() if VisualServer.has_method("get_draw_call_count") else -1
			_dbg_live_particles = fx_layer.get_live_count() if fx_layer != null else 0
			# Point 254: low-end FPS auto-quality — drop a tier when FPS < 45 for
			# 3 s, restore when FPS > 55 for 3 s.
			if _dbg_fps < 45:
				_fps_low_acc += 1.0
				_fps_hi_acc = 0.0
				if _fps_low_acc >= 3.0 and _quality_tier < 2:
					_fps_low_acc = 0.0
					_quality_tier += 1
					if fx_layer != null:
						fx_layer.set_quality_tier(_quality_tier)
			elif _dbg_fps > 55:
				_fps_hi_acc += 1.0
				_fps_low_acc = 0.0
				if _fps_hi_acc >= 3.0 and _quality_tier > 0:
					_fps_hi_acc = 0.0
					_quality_tier -= 1
					if fx_layer != null:
						fx_layer.set_quality_tier(_quality_tier)
			else:
				_fps_low_acc = 0.0
				_fps_hi_acc = 0.0
		# Point 260: soak + leak check v2 — during an endless soak, log the F3
		# overlay values to console every minute so steady climbs (leaks) are
		# visible before portal upload.
		if DEBUG_BUILD and state == GameState.PLAYING and endless_mode:
			_soak_log_acc += 1.0
			if _soak_log_acc >= 60.0:
				_soak_log_acc = 0.0
				print("SOAK %.0f min | FPS %d | static %.1f MB | particles %d | drawcalls %s" % [
					int(_session_time / 60.0), _dbg_fps, _dbg_static_mb, _dbg_live_particles,
					str(_dbg_draw_calls) if _dbg_draw_calls >= 0 else "n/a"])

	# Style chain decay.
	if style_chain > 0:
		style_timer += delta
		# Point 267: gambling makes the chain decay faster (0.7 s vs 1.2 s).
		var _decay_window: float = 0.7 if _combo_gamble_fast else 1.2
		if style_timer > _decay_window:
			style_chain -= 1
			style_timer = 0.0
			if style_chain == 0:
				# Point 299: combo pitch ladder reset — descending two-note cue.
				audio.play("combo_reset")
			style_mult = clamp(1.0 + float(style_chain) / 4.0, 1.0, 8.0)
			_update_hud()
			# Point 267: chain broke while gambling — offer lost, nothing banked.
			if style_chain == 0 and _combo_gamble_active:
				_combo_gamble_active = false
				_combo_gamble_fast = false
				_combo_gamble_until = 0.0
				ui.push_toast("GAMBLE LOST", "x8 was the safe bank", NVConfig.COLORS.red, "trophy")
				audio.play("wipeout", pitch=1.2)
	# Point 267: gamble offer expires unused — bank x8 by default.
	if _combo_gamble_until > 0.0 and not _combo_gamble_active and now >= _combo_gamble_until:
		_combo_gamble_until = 0.0
		ui.push_toast("BANKED x%d" % [style_chain], "offer expired", NVConfig.COLORS.gold, "trophy")
		audio.play("coin", pitch=1.1)

	# Point 104: combo meter decay (drains ~10 s to zero).
	if _combo_meter > 0.0:
		_combo_meter = maxf(_combo_meter - delta * 10.0, 0.0)
		# Point 246: combo timer tick in the last second (meter drains at 10/s).
		if _combo_meter < 10.0:
			_combo_tick_acc += delta
			if _combo_tick_acc >= 0.12:
				_combo_tick_acc = 0.0
				var pitch: float = 1.0 + (10.0 - _combo_meter) * 0.06
				audio.play("tick", pitch=clampf(pitch, 0.8, 1.7))
		# Point 186: combo pop decays visibly.
		if _combo_pop > 0.0:
			_combo_pop = clampf(_combo_pop - delta * 3.0, 0.0, 1.0)
	# Point 204: bank-or-risk combo — at combo x5+ enable BANK to lock bonus coins.
	if style_chain >= 5 and not _combo_bank_available:
		_combo_bank_available = true
		_combo_bank_value = style_chain * 5
		ui.set_bank_available(true)
	_update_hud()

	# Point 170: clipboard backup import (readText resolves after a user gesture).
	if _import_awaiting and portal.clipboard_ready():
		_import_awaiting = false
		var _code: String = portal.clipboard_take()
		if save.import_code(_code):
			ui.push_toast("SAVE RESTORED", "Backup imported from clipboard", NVConfig.COLORS.gold, "trophy")
			ui.show_title(_title_data())
		else:
			ui.push_toast("IMPORT FAILED", "Invalid backup code", NVConfig.COLORS.red, "trophy")

	# Point 108: unlock pacing — first scarf ~5 min, second ~20 min.
	_var_session_elapsed: float = Time.get_ticks_msec() / 1000.0 - _session_start_time
	if _var_session_elapsed > 300.0 and _session_unlocks == 0:
		_session_unlocks = 1
		_var_free_id: String = ""
		for _vid in NVConfig.META_ORDER:
			if int(stacks.get(_vid, 0)) == 0:
				_var_free_id = _vid
				break
		if _var_free_id != "":
			stacks[_var_free_id] = 1
			_recompute_modifiers()
			ragdoll.set_physics(_physics_cfg())
			ui.push_toast("FREE UNLOCK", NVConfig.get_meta(_var_free_id)["name"], NVConfig.COLORS.gold, "trophy")
	elif _var_session_elapsed > 1200.0 and _session_unlocks == 1:
		_session_unlocks = 2
		_var_free_id2: String = ""
		for _vid in NVConfig.META_ORDER:
			if int(stacks.get(_vid, 0)) == 0:
				_var_free_id2 = _vid
				break
		if _var_free_id2 != "":
			stacks[_var_free_id2] = 1
			_recompute_modifiers()
			ragdoll.set_physics(_physics_cfg())
			ui.push_toast("FREE UNLOCK", NVConfig.get_meta(_var_free_id2)["name"], NVConfig.COLORS.gold, "trophy")

	# Point 109: ad-break countdown between runs.
	if _ad_break_pending:
		_ad_countdown = maxf(_ad_countdown - delta, 0.0)
		if _ad_countdown <= 0.0 and not _ad_skippable:
			_ad_skippable = true
			ui.push_toast("AD BREAK", "Skip available", NVConfig.COLORS.dim, "trophy")

	# Trailing FX while the doll flies.
	# Point 183: pooled momentum trail ribbon — fades by speed (fast = bright,
	# slow = dim), no per-frame trail dots allocated.
	if is_launched:
		# Point 257: time-to-first-launch analytics marker.
		if not _launched_ever:
			_launched_ever = true
			_first_launch_ms = Time.get_ticks_msec() - _session_start_ms
		var _s_speed: float = ragdoll.get_velocity().length()
		fx_layer.trail_ribbon_step(ragdoll.get_center(), NVConfig.COLORS.cyan, _s_speed)
		# Point 242/293: speed lines only above 70 % of max speed, opacity scaled.
		var _sl_thresh: float = PHYSICS.max_launch * 0.7
		if _s_speed > _sl_thresh and not save.reduce_motion:
			var _sl_opacity: float = clampf((_s_speed - _sl_thresh) / (PHYSICS.max_launch * 0.3), 0.0, 1.0) * 0.12
			fx_layer.speed_lines(ragdoll.get_center(), ragdoll.get_velocity(), 8, 60.0, NVConfig.COLORS.cyan, _sl_opacity)
		# Point 244: landing prediction dot while airborne.
		_compute_landing_dot()

		# Distance + flight tracking (points 33, 39).
		_distance_run += _s_speed * delta
		# Point 285: personal-best proximity audio — heartbeat tick accelerates within
		# 10% of best distance; passing best plays the record jingle once per run.
		if endless_mode and _best_distance > 0:
			var _pb_frac: float = _distance_run / max(1.0, float(_best_distance))
			if not _pb_passed_played and _distance_run > float(_best_distance):
				_pb_passed_played = true
				save.pb_passed_notified = true
				audio.play("new_best")
				ui.push_toast("PERSONAL BEST", "New best distance!", NVConfig.COLORS.gold, "trophy")
			elif _pb_frac >= 0.9 and not _pb_passed_played:
				_pb_heartbeat_t += delta
				var _beat: float = 0.12 + (1.0 - _pb_frac) * 0.30
				if _pb_heartbeat_t >= _beat:
					_pb_heartbeat_t = 0.0
					if not _pb_heartbeat_played:
						_pb_heartbeat_played = true
						save.pb_near_best_notified = true
					audio.play("tick", pitch=clampf(1.0 + (1.0 - _pb_frac), 0.8, 1.8))
		# Point 269: rival marker at 75 % of personal best — passing it triggers
		# a fanfare sting + coins; beating the best stays the bigger moment.
		if endless_mode and not _rival_passed and _rival_distance > 0.0 and _distance_run >= _rival_distance * 100.0:
			_rival_passed = true
			coins_run += 50
			_session_coins += 50
			_update_hud()
			audio.play("win")
			ui.push_toast("RIVAL PASSED", "+50 coins", NVConfig.COLORS.gold, "trophy")
		# Point 236: weekly distance goal — accumulate whole meters.
		_weekly_distance_accum += _s_speed * delta
		while _weekly_distance_accum >= 1.0:
			_weekly_distance_accum -= 1.0
			_update_weekly_goal("distance", 1)
		# Point 240: endless biome shift every 500 m.
		if endless_mode:
			_update_biome_shift()
		# Ghost recording (points 46 + 165): trace flights for the best ghost and the
		# previous-attempt trail, capped to keep memory lean.
		_run_path.push_back(ragdoll.get_center())
		if _run_path.size() > 3000:
			_run_path.remove_at(0)
		# Point 273: record the last 2 s of flight for the death replay ghost.
		_death_path.push_back(ragdoll.get_center())
		if _death_path.size() > 120:
			_death_path.remove_at(0)
		# Distance banners every 100m (1 m = 100 px).
		while _distance_run >= _next_distance_banner * 100.0:
			ui.show_banner("%dm" % [int(_next_distance_banner)], NVConfig.COLORS.gold, "ENDLESS DISTANCE", 2.0)
			_next_distance_banner += 100.0
			# Point 304: milestone banners 500m/1000m/2500m — once per run each.
			if _distance_run >= 500.0 and not _ms_500_done:
				_ms_500_done = true
				ui.show_banner("500M MILESTONE", NVConfig.COLORS.gold, "HALF KILOMETER", 3.0)
				if fx_layer != null and not save.reduce_motion:
					fx_layer.confetti_burst(ragdoll.get_center(), 22, 300.0, 1.0, NVConfig.COLORS.gold)
			if _distance_run >= 1000.0 and not _ms_1000_done:
				_ms_1000_done = true
				ui.show_banner("1000M MILESTONE", NVConfig.COLORS.gold, "ONE KILOMETER", 3.0)
				if fx_layer != null and not save.reduce_motion:
					fx_layer.confetti_burst(ragdoll.get_center(), 30, 340.0, 1.0, NVConfig.COLORS.gold)
			if _distance_run >= 2500.0 and not _ms_2500_done:
				_ms_2500_done = true
				ui.show_banner("2500M MILESTONE", NVConfig.COLORS.gold, "TWO AND A HALF KILOMETERS", 3.0)
				if fx_layer != null and not save.reduce_motion:
					fx_layer.confetti_burst(ragdoll.get_center(), 44, 380.0, 1.0, NVConfig.COLORS.gold)
			# Point 205: mystery crate — spawn every ~400 m on a risky line, collect on contact.
			if not _crate_active and _distance_run >= _crate_next_distance:
				_spawn_crate()
			if _crate_active and not _crate_revealed:
				_crate_glow_t += delta
				if _crate_glow_t > 0.5:
					_crate_glow_t = 0.0
					fx_layer.ring(_crate_pos, 22.0, NVConfig.COLORS.gold, 0.5, 3.0)
				var _c_dist: float = (ragdoll.get_center() - _crate_pos).length()
				if _c_dist < 44.0:
					_reveal_crate()
				elif _crate_pos.x < ragdoll.get_center().x - 340.0:
					_crate_active = false
		# Best single-launch airtime, tenths of a second (point 33).
		var _flight_tenths: int = int(flight_timer * 10.0)
		if _flight_tenths > _max_flight_single:
			_max_flight_single = _flight_tenths
			_check_goals()

	# Adaptive music intensity: more speed/combo = more layers (point 37).
	if is_launched and not settled:
		var _m_speed: float = ragdoll.get_velocity().length()
		var _m_intensity: float = clampf((style_mult - 1.0) / 7.0 + clampf(_m_speed / 1000.0, 0.0, 0.5), 0.0, 1.0)
		audio.set_music_intensity(_m_intensity)

	# Point 270: coin rain mutator — coins shower down while it lasts.
	if _daily_mutator == "coin_rain":
		_coin_rain_t += delta
		if _coin_rain_t >= 0.35:
			_coin_rain_t = 0.0
			if randf() < 0.55:
				hazard_layer.spawn_pickup("coin", Vector2(randf_range(140.0, 1140.0), randf_range(80.0, 320.0)), 1, NVConfig.COLORS.gold)

	# Combo HUD pulse (point 32).
	if _style_pulse_timer > 0.0:
		_style_pulse_timer -= delta

	# Ambient warm dust/pollen drifting around the doll (low count, painterly).
	if _low_end:
		pass  # point 190: fx caps down on low-end devices
	elif _ambient_timer > 0.35 and ragdoll != null:
		_ambient_timer = 0.0
		var _amb_pos: Vector2 = ragdoll.get_center() + Vector2(rand_range(-60.0, 60.0), rand_range(-60.0, 60.0))
		var _amb_color: Color = NVConfig.COLORS["sunset_gold"].lerp(NVConfig.COLORS["sunset_pink"], randf())
		fx_layer.ambient(_amb_pos, _amb_color, 2, 20.0, 2.0)

	shake = maxf(shake - delta * 5.0, 0.0)

	# --- Camera: smooth follow with lookahead + zoom at high speed ---
	var target_cam: Vector2 = Vector2.ZERO
	var target_zoom: float = 1.0
	if is_launched and not settled:
		var vel: Vector2 = ragdoll.get_velocity()
		var speed: float = vel.length()
		# Lookahead: camera leads in direction of motion.
		var lookahead: Vector2 = vel.normalized() * min(speed * 0.15, 120.0)
		target_cam = ragdoll.get_center() + lookahead - Vector2(640.0, 360.0)
		# Point 70: speed zoom breathing + subtle overshoot on direction changes.
		var cam_dir: Vector2 = vel.normalized()
		if _cam_prev_dir.length() > 0.0 and cam_dir.dot(_cam_prev_dir) < 0.0:
			_cam_overshoot = -_cam_prev_dir * clampf(speed * 0.05, 4.0, 40.0)
		_cam_prev_dir = cam_dir
		target_cam += _cam_overshoot
		_cam_overshoot = _cam_overshoot.lerp(Vector2.ZERO, delta * 8.0)
		# Zoom breathing: oscillates faster and wider as speed grows.
		var breath: float = sin(Time.get_ticks_msec() / 1000.0 * (4.0 + speed * 0.002)) * 0.02
		target_zoom = 1.0 + clampf((speed - 400.0) / 600.0, 0.0, 0.35) + breath * clampf(speed / 1200.0, 0.0, 1.0)
		# Point 242: FOV kick — subtle 5% zoom-out above the speed threshold
		# to sell momentum, off in reduced-motion.
		if speed > 450.0 and not save.reduce_motion:
			target_zoom *= 0.95
	else:
		target_cam = _room_slingshot - Vector2(640.0, 360.0)
	# Smooth damp.
	_camera_offset = _camera_offset.lerp(target_cam, delta * 6.0)
	_camera_zoom = lerp(_camera_zoom, target_zoom, delta * 4.0)

	# Point 219: pass the camera rect (+ margin) to culling layers so
	# off-screen instances/particles are not drawn or simulated.
	var _view_rect: Rect2 = Rect2(_camera_offset, get_viewport_rect().size)
	if hazard_layer != null:
		hazard_layer.set_camera_rect(_view_rect)
	if fx_layer != null:
		fx_layer.set_camera_rect(_view_rect)

	# Cloud / bird animation time (paused under reduced motion — point 250).
	if not save.reduce_motion:
		_cloud_time += delta
		_bird_time += delta

func _draw() -> void:
	var sz: Vector2 = get_viewport_rect().size
	var center: Vector2 = sz * 0.5

	# Point 256: error boundary — friendly restart screen instead of a frozen
	# canvas when an unexpected script error occurs in release.
	if _error_state:
		var f: Font = ThemeDB.fallback_font
		draw_rect(Rect2(0.0, 0.0, sz.x, sz.y), NVConfig.COLORS["ink"])
		draw_string(f, Vector2(center.x - 160.0, center.y - 40.0), "Something went wrong", NVConfig.COLORS["text"], 32.0)
		draw_string(f, Vector2(center.x - 200.0, center.y + 4.0), _error_msg, NVConfig.COLORS["dim"], 18.0)
		draw_string(f, Vector2(center.x - 140.0, center.y + 52.0), "Tap to restart", NVConfig.COLORS["cyan"], 22.0)
		return

	# --- Camera transform: apply offset + zoom to all world drawing ---
	var cam: Vector2 = _camera_offset
	var zoom: float = _camera_zoom

	# --- Gradient sky: deep indigo top -> warm orange bottom, shifts to dusk over time ---
	# Gradient sky keyframes: dawn -> golden hour -> dusk -> night (point 44).
	var top: Color = NVConfig.COLORS["sunset_deep"].lerp(NVConfig.COLORS["ink"], _time_of_day * 0.5 + 0.35)
	var bottom: Color = NVConfig.COLORS["sunset_orange"].lerp(NVConfig.COLORS["sunset_deep"], _time_of_day * 0.6)
	if _time_of_day > 0.75:
		bottom = NVConfig.COLORS["sunset_deep"].lerp(NVConfig.COLORS["ink"], clampf((_time_of_day - 0.75) / 0.25, 0.0, 1.0))
	# Point 182: painterly sunset bands — cached once per time-of-day keyframe,
	# no per-frame Color construction or array allocation.
	if _sunset_bands_dirty or _sunset_bands.size() == 0:
		var band_step: float = 4.0 if not _low_end else 8.0
		var count: int = int(ceilf(sz.y / band_step))
		_sunset_bands = PackedColorArray()
		_sunset_bands.resize(count)
		for i in range(count):
			var t: float = float(i) * band_step / max(sz.y, 1.0)
			_sunset_bands[i] = top.lerp(bottom, clampf(t, 0.0, 1.0))
		_sunset_bands_dirty = false
	var band: float = 4.0 if not _low_end else 8.0
	var y: float = 0.0
	for c in _sunset_bands:
		draw_line(Vector2(0.0, y), Vector2(sz.x, y), c, band)
		y += band

	# --- Sun glow (top right) ---
	var sun_pos: Vector2 = Vector2(1020.0, 110.0)
	draw_circle(sun_pos, 70.0, Color(NVConfig.COLORS["sunset_gold"].r, NVConfig.COLORS["sunset_gold"].g, NVConfig.COLORS["sunset_gold"].b, 0.12))
	draw_circle(sun_pos, 34.0, Color(NVConfig.COLORS["sunset_gold"].r, NVConfig.COLORS["sunset_gold"].g, NVConfig.COLORS["sunset_gold"].b, 0.30))
	draw_circle(sun_pos, 14.0, NVConfig.COLORS["sunset_gold"])
	draw_circle(sun_pos, 6.0, Color(NVConfig.COLORS["sunset_gold"].r, NVConfig.COLORS["sunset_gold"].g, NVConfig.COLORS["sunset_gold"].b, 0.9))
	# Point 286: idle attract — muted ghost demo flight looping behind PLAY.
	if state == GameState.TITLE and _attract_active:
		_draw_attract_demo(sz, center)
	if state != GameState.TITLE:
		# Warm light rays through dust (point 60): cheap low-alpha spokes from the sun.
		var sun_glow: Color = NVConfig.COLORS["sunset_gold"]
		var ray_count: int = 8
		for r in range(ray_count):
			var ra: float = float(r) * (TAU / float(ray_count)) + _cloud_time * 0.15
			var rd: Vector2 = Vector2(cos(ra), sin(ra))
			var ray_c: Color = Color(sun_glow.r, sun_glow.g, sun_glow.b, 0.04)
			draw_line(sun_pos + rd * 20.0, sun_pos + rd * 130.0, ray_c, 2.0)
			draw_line(sun_pos + rd * 30.0, sun_pos + rd * 110.0, ray_c, 1.0)

	# Point 254: low quality tier skips parallax layers to save fill rate.
		if _quality_tier < 2 and state != GameState.TITLE:
			# --- Soft clouds (parallax layer 1, slow) ---
			var cloud_off: Vector2 = cam * 0.15
			var cloud_cycles: int = int(sz.x / 220.0) + 2
			for i in range(cloud_cycles):
				var cx: float = fposmod(float(i) * 220.0 + cloud_off.x, sz.x + 220.0) - 110.0
				var cy: float = 100.0 + 60.0 * sin(_cloud_time * 0.5 + float(i) * 1.3)
				var cw: float = 140.0 + 40.0 * sin(_cloud_time * 0.3 + float(i))
				var ch: float = 44.0
				# Point 69: depth-of-field feel — far parallax layers (clouds) slightly desaturated,
				# while the gameplay layer stays tack sharp.
				var cloud_color: Color = Color(NVConfig.COLORS["text"], (0.18 + 0.08 * sin(_cloud_time * 0.4 + float(i) * 0.7)) * _fac)
				cloud_color = cloud_color.lerp(Color(0.45, 0.48, 0.58, 1.0), 0.45)
				draw_circle(Vector2(cx, cy), ch * 0.5, cloud_color)
				draw_circle(Vector2(cx + cw * 0.4, cy - ch * 0.2), ch * 0.55, cloud_color)
				draw_circle(Vector2(cx + cw * 0.8, cy), ch * 0.5, cloud_color)
				draw_circle(Vector2(cx + cw * 0.4, cy + ch * 0.2), ch * 0.45, cloud_color)

			# --- Birds (parallax layer 2, medium) ---
			var bird_off: Vector2 = cam * 0.3
			var bird_cycles: int = int(sz.x / 300.0) + 2
			for i in range(bird_cycles):
				var bx: float = fposmod(float(i) * 300.0 + bird_off.x + _bird_time * 40.0, sz.x + 300.0) - 150.0
				var by: float = 140.0 + 40.0 * sin(_bird_time * 1.2 + float(i) * 2.1)
				var flap: float = sin(_bird_time * 10.0 + float(i) * 1.7)
				var bw: float = 18.0 + 6.0 * flap
				var bird_color: Color = Color(NVConfig.COLORS["ink"], 0.85 * _fac)
				# Simple bird silhouette: two curved wings
				draw_line(Vector2(bx, by), Vector2(bx - bw * 0.5, by - 6.0), bird_color, 2.0)
				draw_line(Vector2(bx - bw * 0.5, by - 6.0), Vector2(bx, by - 12.0), bird_color, 2.0)
				draw_line(Vector2(bx, by), Vector2(bx + bw * 0.5, by - 6.0), bird_color, 2.0)
				draw_line(Vector2(bx + bw * 0.5, by - 6.0), Vector2(bx, by - 12.0), bird_color, 2.0)

			# --- Parallax skyline silhouettes with lit windows ---
			var sky_off: Vector2 = cam * 0.5
			var skyline_y: float = 560.0
			var building_w: float = 90.0
			var building_gap: float = 20.0
			var building_count: int = int(sz.x / (building_w + building_gap)) + 2
			for i in range(building_count):
				var bx: float = fposmod(float(i) * (building_w + building_gap) + sky_off.x, sz.x + 200.0) - 100.0
				var bh: float = 120.0 + 80.0 * sin(float(i) * 1.7 + 0.5)
				# Point 51: noise-seeded skyline variation so stretches never repeat.
				var hash: int = abs(run_seed * 1009 + i * 131) % 1000
				var noise: float = (float(hash % 100) / 100.0) * 2.0 - 1.0
				bh += noise * 18.0
				bh = clampf(bh, 80.0, 220.0)
				# Point 300: silhouettes change at each sunset shift
				# (flat tops / tall spires / squat blocks).
				var _style_bh: float = bh
				var _sy: float = skyline_y - bh
				if _sunset_style == 1:
					_style_bh = bh * 1.3 + 14.0   # tall spires
					_sy = skyline_y - _style_bh
				elif _sunset_style == 2:
					_style_bh = bh * 0.7           # squat blocks
					_sy = skyline_y - _style_bh
				var rect: Rect2 = Rect2(bx, _sy, building_w, _style_bh)
				# Ink-style silhouette
				draw_rect(rect, Color(NVConfig.COLORS["ink"].r, NVConfig.COLORS["ink"].g, NVConfig.COLORS["ink"].b, _fac))
				draw_rect(rect, NVConfig.COLORS["sunset_deep"], false, _hc and 2.5 or 1.5)
				if _sunset_style == 1 and _sy > 0.0:
					var _ink: Color = Color(NVConfig.COLORS["ink"].r, NVConfig.COLORS["ink"].g, NVConfig.COLORS["ink"].b, _fac)
					draw_line(Vector2(bx, _sy), Vector2(bx + building_w * 0.5, _sy - 16.0), _ink, 2.0)
					draw_line(Vector2(bx + building_w * 0.5, _sy - 16.0), Vector2(bx + building_w, _sy), _ink, 2.0)
				# Lit windows (small warm squares)
				# Point 288: batch every lit skyline window into a single draw_primitive
				# call instead of one draw_rect per window (draw-call trim pass).
				var _win_pts: PackedVector2Array = []
				var _win_cols: PackedColorArray = []
				var _win_count: int = 0
				var wx: float = bx + 8.0
				while wx < bx + building_w - 8.0:
					var wy: float = _sy + 12.0
					while wy < _sy + _style_bh - 12.0:
						if sin(wx * 0.3 + wy * 0.2 + _cloud_time * 0.2) > 0.6:
							var _x2: float = wx + 5.0
							var _y2: float = wy + 5.0
							_win_pts.append(Vector2(wx, wy))
							_win_pts.append(Vector2(_x2, wy))
							_win_pts.append(Vector2(wx, _y2))
							_win_pts.append(Vector2(_x2, wy))
							_win_pts.append(Vector2(wx, _y2))
							_win_pts.append(Vector2(_x2, _y2))
							_win_cols.append(NVConfig.COLORS["sunset_gold"])
							_win_cols.append(NVConfig.COLORS["sunset_gold"])
							_win_cols.append(NVConfig.COLORS["sunset_gold"])
							_win_cols.append(NVConfig.COLORS["sunset_gold"])
							_win_cols.append(NVConfig.COLORS["sunset_gold"])
							_win_cols.append(NVConfig.COLORS["sunset_gold"])
							_win_count += 1
					wy += 14.0
					wx += 14.0
				if _win_pts.size() > 0:
					draw_primitive(_win_pts, _win_cols, [], null, Transform2D.IDENTITY)
			_dbg_trim_windows = _win_count
			if _win_count > 0 and not _dbg_trim_logged:
				_dbg_trim_logged = true
				print("Point 288: skyline windows batched — %d window draw_calls -> 1 draw_primitive call" % [_win_count])

			# Night stars (point 44 night keyframe; static field with slow parallax).
			if _time_of_day > 0.75:
				var star_alpha: float = clampf((_time_of_day - 0.75) / 0.25, 0.0, 0.7)
				for sp in _star_positions:
					var sx: float = fposmod(float(sp.x) + cam.x * 0.05, sz.x + 200.0) - 100.0
					var sy: float = float(sp.y)
					draw_rect(Rect2(sx, sy, 1.0, 1.0), Color(NVConfig.COLORS["text"], star_alpha * _fac))

			# --- Subtle halftone / brush texture overlay (low alpha, painterly feel) ---
			# Reused RNG (no per-frame allocation).
			_draw_rng.seed = 42 + int(_cloud_time * 2.0) % 1000
			for _ in range(24):
				var nx: float = float(_draw_rng.randi_range(0, int(sz.x)))
				var ny: float = float(_draw_rng.randi_range(0, int(sz.y)))
				var ns: float = float(_draw_rng.randi_range(2, 8))
				draw_rect(Rect2(nx, ny, ns, ns), Color(NVConfig.COLORS["ink"], 0.06 * _fac))

		# --- Foreground ground silhouette (fastest parallax) ---
		var ground_off: Vector2 = cam * 0.8
		var ground_y: float = 696.0
		# Point 74: sparse foreground grass/reed silhouettes at bottom edges.
		# Short tufts at the far left/right edges only, poking just above the ground
		# line; drawn before the ground slab so they never cover the play area.
		var _sway: float = sin(_cloud_time * 1.7) * 3.0
		for _gt in _grass_positions:
			var _edge: bool = bool(_gt["edge"])
			var _gx: float = float(_gt["x"])
			var _gh: float = float(_gt["h"])
			var _glean: float = _sway
			draw_line(Vector2(_gx, ground_y), Vector2(_gx + _glean, ground_y - _gh), Color(NVConfig.COLORS["ink"].r, NVConfig.COLORS["ink"].g, NVConfig.COLORS["ink"].b, _fac), 2.0)
			draw_line(Vector2(_gx, ground_y), Vector2(_gx + _glean * 0.5, ground_y - _gh * 0.6), Color(NVConfig.COLORS["sunset_deep"].r, NVConfig.COLORS["sunset_deep"].g, NVConfig.COLORS["sunset_deep"].b, _fac), 1.0)
		var ground_rect: Rect2 = Rect2(0.0, ground_y, sz.x, 24.0)
		draw_rect(ground_rect, Color(NVConfig.COLORS["ink"].r, NVConfig.COLORS["ink"].g, NVConfig.COLORS["ink"].b, _fac))
		draw_rect(ground_rect, NVConfig.COLORS["sunset_deep"], false, _hc and 2.5 or 1.5)
		# Point 52: fine ripple/grain detail texture on large surfaces, low alpha.
		# Reused RNG (no per-frame allocation).
		_draw_rng.seed = 1729 + int(_cloud_time * 2.0) % 1000
		for _ in range(16):
			var rx: float = float(_draw_rng.randi_range(0, int(sz.x)))
			var ry: float = ground_y + float(_draw_rng.randi_range(0, 24))
			var rs: float = float(_draw_rng.randi_range(1, 3))
			draw_rect(Rect2(rx, ry, rs, rs), Color(NVConfig.COLORS["ink"], 0.05 * _fac))
		# Rooftop detail on ground
		var gw: float = 60.0
		var gx: float = fposmod(ground_off.x, gw)
		while gx < sz.x:
			draw_line(Vector2(gx, ground_y), Vector2(gx + gw * 0.5, ground_y - 10.0), Color(NVConfig.COLORS["sunset_deep"].r, NVConfig.COLORS["sunset_deep"].g, NVConfig.COLORS["sunset_deep"].b, _fac), 2.0)
			draw_line(Vector2(gx + gw * 0.5, ground_y - 10.0), Vector2(gx + gw, ground_y), Color(NVConfig.COLORS["sunset_deep"].r, NVConfig.COLORS["sunset_deep"].g, NVConfig.COLORS["sunset_deep"].b, _fac), 2.0)
			gx += gw

		# Point 66: bounced-light tint — warm glow near the ground (undersides), cool sky above.
		var bounce_h: float = 34.0
		var bounce_rect: Rect2 = Rect2(0.0, ground_y - bounce_h, sz.x, bounce_h)
		draw_rect(bounce_rect, Color(NVConfig.COLORS["sunset_gold"], 0.06))

		var shake_offset: Vector2 = Vector2.ZERO
		if shake > 0.0:
			shake_offset = Vector2(randf_range(-shake, shake), randf_range(-shake, shake))

		# Apply camera offset to all world-space drawing below.
		var _hc: bool = save.high_contrast
		var _fac: float = _hc and 0.6 or 1.0
		var co: Vector2 = cam + shake_offset
		var c: Color = NVConfig.COLORS["cyan"]

		# Aim preview while dragging (14 ballistic dots).
		if dragging and state == GameState.PLAYING:
			var dist: float = drag_start.distance_to(drag_end)
			# Point 195: 8 px deadzone + aim curve (matches _try_launch).
			if dist < 8.0:
				dist = 0.0
			else:
				var _t: float = clamp(dist / PHYSICS.max_pull, 0.0, 1.0)
				dist = _t * _t * PHYSICS.max_pull
			var dir: Vector2 = drag_start - drag_end
			if dir.length() > 0.0:
				dir = dir.normalized()
			var power: float = clamp(dist, PHYSICS.min_pull, PHYSICS.max_pull) / PHYSICS.max_pull * PHYSICS.max_launch * launch_power_mult
			var vel: Vector2 = dir * power
			var p: Vector2 = center + (pull_anchor + co - center) * zoom
			var v: Vector2 = vel
			var g: Vector2 = Vector2(0.0, PHYSICS.gravity * gravity_mult)
			var pulse_time: float = Time.get_ticks_msec() / 1000.0
			# Breath: color shifts cyan->gold as pull nears max power.
			var pull_frac: float = clamp(dist / PHYSICS.max_pull, 0.0, 1.0)
			var dot_c: Color = NVConfig.COLORS["cyan"].lerp(NVConfig.COLORS["gold"], pull_frac)
			for i in range(14):
				p = p + v * 0.1
				v = v + g * 0.1 * (1.0 - 0.12 * 0.1)
				var pulse: float = 0.7 + 0.3 * sin(pulse_time * 8.0 + float(i) * 0.5)
				var dot_size: float = 2.5 * zoom * pulse
				if save.larger_aim_dots:
					dot_size *= 1.7
				# Point 271: trajectory confidence fade — dots fade with distance
				# and turn amber where prediction becomes unreliable past the
				# first bounce (index >= 8).
				var _dist_frac: float = float(i) / 13.0
				var _dot_alpha: float = (0.5 + 0.5 * pulse) * (1.0 - _dist_frac * 0.5) * 0.75
				var _dot_color: Color = dot_c
				if i >= 8:
					_dot_color = NVConfig.COLORS["gold"]
				draw_circle(center + (p - center) * zoom, dot_size, Color(_dot_color.r, _dot_color.g, _dot_color.b, _dot_alpha))
			draw_line(center + (pull_anchor + co - center) * zoom, center + (drag_end + co - center) * zoom, c, 2.0 * zoom)
			draw_circle(center + (pull_anchor + co - center) * zoom, 6.0 * zoom, c)
			draw_circle(center + (drag_end + co - center) * zoom, 5.0 * zoom, Color(c.r, c.g, c.b, 0.5))
			# Point 278: keyboard hint — arrows/Space guidance, keyboard mode only.
			if save.keyboard_mode:
				draw_text("ARROWS AIM   •   SPACE LAUNCH", DIM, 17.0, center + (drag_end + co - center) * zoom + Vector2(0.0, -14.0), center=true)

		# Point 200: dotted ghost arc — suggested shot, animates once on idle aim.
		if _ghost_arc_shown and _aim_idle_until > 0.0 and Time.get_ticks_msec() / 1000.0 < _aim_idle_until and not dragging and not is_launched and state == GameState.PLAYING:
			var _ga_now: float = Time.get_ticks_msec() / 1000.0
			var _ga_dir: Vector2 = _ghost_arc_dir
			var _ga_power: float = _ghost_arc_power
			var _ga_p: Vector2 = center + (_room_slingshot + co - center) * zoom
			var _ga_v: Vector2 = _ga_dir * _ga_power
			var _ga_g: Vector2 = Vector2(0.0, PHYSICS.gravity * gravity_mult)
			var _ga_pt: float = Time.get_ticks_msec() / 1000.0
			for _gi in range(10):
				var _ga_a: float = 0.35 + 0.25 * sin(_ga_pt * 6.0 + float(_gi) * 0.4)
				if _gi % 2 == 0:
					draw_circle(center + (_ga_p - center) * zoom, 2.5 * zoom, Color(NVConfig.COLORS["cyan"].r, NVConfig.COLORS["cyan"].g, NVConfig.COLORS["cyan"].b, _ga_a * 0.6))
				_ga_p = _ga_p + _ga_v * 0.1
				_ga_v = _ga_v + _ga_g * 0.1 * (1.0 - 0.12 * 0.1)
			var _ga_tip: Vector2 = _room_slingshot + _ga_dir * 70.0
			draw_line(center + (_room_slingshot + co - center) * zoom, center + (_ga_tip + co - center) * zoom, NVConfig.COLORS["cyan"], 2.0 * zoom)

		# Rest position marker (always visible when not launched).
		if not is_launched and state == GameState.PLAYING:
			var rp: Vector2 = center + (last_rest_pos + co - center) * zoom
			draw_rect(Rect2(rp - Vector2(12, 12) * zoom, Vector2(24, 24) * zoom), NVConfig.COLORS["dim"], false, (_hc and 3.0 or 2.0) * zoom)
			draw_circle(center + (last_rest_pos + co - center) * zoom, 4.0 * zoom, NVConfig.COLORS["cyan"])


		# Slingshot anchor visual (first flick anchor).
		if state == GameState.PLAYING:
			draw_circle(center + (_room_slingshot + co - center) * zoom, 10.0 * zoom, NVConfig.COLORS["cyan"])
			draw_circle(center + (_room_slingshot + co - center) * zoom, 6.0 * zoom, NVConfig.COLORS["white"])

			# Point 82: teach-by-playing ghost hand + arrow, room 1, first time only.
			# Shows drag-then-release visually with no text walls; fades out after first launch (point 151).
			var _now: float = Time.get_ticks_msec() / 1000.0
			if ((not save.tutorial_seen) or (_hand_fade_until > 0.0 and _now < _hand_fade_until)) and current_room == 1 and state == GameState.PLAYING and not is_launched and not dragging:
				var _t: float = _cloud_time
				var _pulse: float = 0.7 + 0.3 * sin(_t * 4.0)
				var _hand: Vector2 = center + (_room_slingshot + co - center) * zoom
				# Fade alpha: full while unseen, decays to zero over _hand_fade_duration after first launch.
				var _fade_alpha: float = 1.0
				if _hand_fade_until > 0.0 and _now >= _hand_fade_start:
					_fade_alpha = clampf(1.0 - (_now - _hand_fade_start) / _hand_fade_duration, 0.0, 1.0)
				var _cyan_f: Color = Color(NVConfig.COLORS["cyan"].r, NVConfig.COLORS["cyan"].g, NVConfig.COLORS["cyan"].b, NVConfig.COLORS["cyan"].a * _fade_alpha)
				var _white_f: Color = Color(NVConfig.COLORS["white"].r, NVConfig.COLORS["white"].g, NVConfig.COLORS["white"].b, _fade_alpha)
				var _gold_f: Color = Color(NVConfig.COLORS["gold"].r, NVConfig.COLORS["gold"].g, NVConfig.COLORS["gold"].b, _fade_alpha)
				# Ghost hand (palm + fingertip).
				draw_circle(_hand, 11.0 * zoom, _cyan_f)
				draw_circle(_hand, 7.0 * zoom, _white_f)
				# Pulsing hint ring around the hand.
				draw_circle(_hand, 18.0 * _pulse * zoom, Color(_cyan_f.r, _cyan_f.g, _cyan_f.b, 0.5 * _fade_alpha))
				# Release arrow pointing toward the exit.
				var _to_exit: Vector2 = (_room_exit - _room_slingshot)
				if _to_exit.length() > 0.0:
					_to_exit = _to_exit.normalized()
				var _arrow_end: Vector2 = _hand + _to_exit * 90.0 * zoom
				draw_line(_hand, _arrow_end, _gold_f, 3.0 * zoom)
				var _perp: Vector2 = Vector2(-_to_exit.y, _to_exit.x)
				draw_line(_arrow_end, _arrow_end - _to_exit * 14.0 + _perp * 9.0, _gold_f, 3.0 * zoom)
				draw_line(_arrow_end, _arrow_end - _to_exit * 14.0 - _perp * 9.0, _gold_f, 3.0 * zoom)
	# Point 254: low quality tier skips contact shadows.
		if _quality_tier < 2 and state != GameState.TITLE:
			# Contact shadow under the ragdoll (soft ellipse, smaller when higher in the air).
			if is_launched:
				var doll_pos: Vector2 = ragdoll.get_center()
				var shadow_screen: Vector2 = center + (doll_pos + co - center) * zoom
				var height_above_ground: float = 696.0 - doll_pos.y
				var shadow_scale: float = clampf(height_above_ground / 400.0, 0.25, 1.0)
				var shadow_alpha: float = 0.40 * shadow_scale
				draw_circle(shadow_screen, 16.0 * zoom * shadow_scale, Color(NVConfig.COLORS["ink"], shadow_alpha))
				draw_circle(shadow_screen, 26.0 * zoom * shadow_scale, Color(NVConfig.COLORS["ink"], shadow_alpha * 0.35))
				# Point 56: soft long shadow cast opposite the sun (consistent direction).
				var sun_dir: Vector2 = Vector2(1.0, -0.5).normalized()
				var cast: Vector2 = -sun_dir * 120.0 * shadow_scale
				var sh_alpha: float = shadow_alpha * 0.5
				for s in range(4):
					var f: float = float(s) / 3.0
					var ss: float = 18.0 * zoom * shadow_scale * (1.0 - f * 0.5)
					draw_circle(shadow_screen + cast * f, ss, Color(NVConfig.COLORS["ink"], sh_alpha * (1.0 - f) * 0.5))
				# Point 244: landing prediction dot while airborne.
				_draw_landing_dot(sz, co, zoom)

		# Ghost of best endless run (point 46): faint dotted trace of the best path.
		if save.ghost_enabled and _ghost_path.size() > 0 and state == GameState.PLAYING:
			var gco: Vector2 = cam + shake_offset
			var gcol: Color = NVConfig.COLORS["cyan"]
			gcol.a = 0.40
			for i in range(0, _ghost_path.size(), 6):
				var gp: Vector2 = center + (_ghost_path[i] + gco - center) * zoom
				draw_circle(gp, 2.0 * zoom, gcol)

		# Point 106: ghost of best run for this room — translucent replay.
		if save.ghost_enabled and _room_ghosts.has(current_room) and state == GameState.PLAYING:
			var _gp_path: Array = _room_ghosts[current_room]
			if _gp_path.size() > 0:
				var _gcol: Color = NVConfig.COLORS["violet"]
				_gcol.a = 0.30
				for _i in range(0, _gp_path.size(), 6):
					var _gp: Vector2 = center + (_gp_path[_i] + gco - center) * zoom
					draw_circle(_gp, 2.0 * zoom, _gcol)

		# Point 165: previous-attempt ghost trail — faint dots of the last try in this room.
		if save.ghost_enabled and _room_ghost_last.has(current_room) and state == GameState.PLAYING:
			var _lp_path: Array = _room_ghost_last[current_room]
			if _lp_path.size() > 0:
				var _lcol: Color = NVConfig.COLORS["cyan"]
				_lcol.a = 0.15
				for _li in range(0, _lp_path.size(), 6):
					var _lp: Vector2 = center + (_lp_path[_li] + gco - center) * zoom
					draw_circle(_lp, 2.0 * zoom, _lcol)

		# Point 273: death replay ghost — 2s translucent replay of the fatal arc,
		# with the killing hazard highlighted. Skippable by retry input.
		if _death_replay_until > 0.0 and Time.get_ticks_msec() / 1000.0 < _death_replay_until:
			var _dr_now: float = Time.get_ticks_msec() / 1000.0
			var _dr_alpha: float = clampf(1.0 - (_dr_now - (_death_replay_until - 2.0)) / 2.0, 0.0, 1.0)
			var _dcol: Color = NVConfig.COLORS["red"]
			_dcol.a = 0.35 * _dr_alpha
			for _di in range(0, _death_path.size(), 4):
				var _dp: Vector2 = center + (_death_path[_di] + gco - center) * zoom
				draw_circle(_dp, 3.0 * zoom, _dcol)
			# Highlight the killing hazard.
			if _death_hazard_pos.length_squared() > 0.01:
				var _hp: Vector2 = center + (_death_hazard_pos + gco - center) * zoom
				var _f2: Font = ThemeDB.fallback_font
				draw_string(_f2, _hp + Vector2(0.0, -14.0), "DEATH", NVConfig.COLORS["red"], 16)
				draw_circle(_hp, 10.0 * zoom, NVConfig.COLORS["red"], false, 3.0 * zoom)

		# Title / Game-over / Draft / Pause overlays are drawn by ui_layer; nothing extra here.

		# Exit edge arrow: point toward the portal when it's off-screen (point 35).
		# Point 272: pulses toward the off-screen goal with distance in metres;
		# disappears the moment it is on screen.
		if state == GameState.PLAYING and not exit_reached_this_room:
			var screen_size: Vector2 = get_viewport_rect().size
			var screen_center: Vector2 = screen_size * 0.5
			var exit_screen: Vector2 = screen_center + (_room_exit + co - screen_center) * zoom
			var margin: float = 24.0
			var off_screen: bool = exit_screen.x < margin or exit_screen.x > screen_size.x - margin or exit_screen.y < margin or exit_screen.y > screen_size.y - margin
			if off_screen:
				var dir: Vector2 = (exit_screen - screen_center).normalized()
				var edge: Vector2 = screen_center
				if dir.x > 0:
					edge.x = screen_size.x - margin
				elif dir.x < 0:
					edge.x = margin
				if dir.y > 0:
					edge.y = screen_size.y - margin
				elif dir.y < 0:
					edge.y = margin
				var perp: Vector2 = Vector2(-dir.y, dir.x)
				var head: Color = NVConfig.COLORS["gold"]
				var ink: Color = NVConfig.COLORS["ink"]
				var pulse: float = 0.85 + 0.3 * sin(Time.get_ticks_msec() / 1000.0 * 10.0)
				# Arrow shaft + head (chevron), ink-outlined for painterly readability.
				draw_line(edge - dir * 14.0 * pulse, edge + dir * 14.0 * pulse, head, 3.0)
				draw_line(edge + dir * 14.0 * pulse, edge + dir * 6.0 * pulse + perp * 9.0 * pulse, head, 3.0)
				draw_line(edge + dir * 14.0 * pulse, edge + dir * 6.0 * pulse - perp * 9.0 * pulse, head, 3.0)
				draw_line(edge - dir * 10.0 * pulse, edge - dir * 10.0 * pulse + perp * 6.0 * pulse, ink, 2.0)
				draw_line(edge - dir * 10.0 * pulse, edge - dir * 10.0 * pulse - perp * 6.0 * pulse, ink, 2.0)
				# Distance in metres (1 m = 100 px).
				var dist_m: int = int(floor(ragdoll.get_center().distance_to(_room_exit) / 100.0))
				var _f: Font = ThemeDB.fallback_font
				draw_string(_f, edge + dir * 20.0 + perp * -10.0, "%dm" % [dist_m], head, 20.0)
				# Point 181: instant objective arrow during the first 10 seconds — always visible
				# toward the exit, plus a one-line goal (title -> PLAY -> playing in 1 click).
				if state == GameState.PLAYING and not exit_reached_this_room and current_room == 1:
					var _elapsed: float = Time.get_ticks_msec() / 1000.0 - _run_start_time
					if _elapsed < 10.0:
						var gco: Vector2 = cam + shake_offset
						var doll_screen: Vector2 = center + (ragdoll.get_center() + gco - center) * zoom
						var exit_screen: Vector2 = center + (_room_exit + gco - center) * zoom
						var dir: Vector2 = (exit_screen - doll_screen)
						if dir.length_squared() > 0.01:
							dir = dir.normalized()
						else:
							dir = Vector2(1.0, 0.0)
						var head: Color = NVConfig.COLORS["gold"]
						var ink_c: Color = NVConfig.COLORS["ink"]
						var tip: Vector2 = doll_screen + dir * 110.0
						draw_line(doll_screen, tip, head, 3.0)
						draw_line(tip, tip - dir * 10.0 + Vector2(-dir.y, dir.x) * 9.0, head, 3.0)
						draw_line(tip, tip - dir * 10.0 - Vector2(-dir.y, dir.x) * 9.0, head, 3.0)
						draw_line(doll_screen, doll_screen - dir * 16.0 + Vector2(-dir.y, dir.x) * 9.0, ink_c, 2.0)
						draw_line(doll_screen, doll_screen - dir * 16.0 - Vector2(-dir.y, dir.x) * 9.0, ink_c, 2.0)

		# Point 264: pad charge ring — fills over 1.2 s while the doll rests on the pad.
		if not is_launched and ragdoll != null and _pad_charge > 0.0:
			var _pp: Vector2 = center + (ragdoll.get_center() + co - center) * zoom
			var _pr: float = 20.0 * zoom
			draw_circle(_pp, _pr, Color(NVConfig.COLORS["cyan"], 0.10))
			var _pct: float = clampf(_pad_charge / PAD_CHARGE_TIME, 0.0, 1.0)
			var _arc: PackedVector2Array = PackedVector2Array()
			for _s in range(17):
				var _a: float = -PI * 0.5 + TAU * _pct * float(_s) / 16.0
				_arc.append(_pp + Vector2(cos(_a), sin(_a)) * _pr)
			draw_polyline(_arc, NVConfig.COLORS.cyan, 2.5 * zoom)
			if _pad_full:
				var _pulse: float = 1.0 + 0.5 * sin(Time.get_ticks_msec() / 1000.0 * 12.0)
				draw_circle(_pp, _pr + 6.0 * _pulse * zoom, Color(NVConfig.COLORS["gold"], 0.6), false, 2.5 * zoom)

		# Point 265: wind gust telegraph — drifting leaves + direction arrow.
		if _gust_telegraph_until > 0.0:
			var _gt: float = Time.get_ticks_msec() / 1000.0
			_draw_rng.seed = 4242
			for _l in range(6):
				var _lx: float = float(_draw_rng.randi_range(40, int(sz.x) - 40))
				var _ly: float = 30.0 + 24.0 * sin(_gt * 4.0 + float(_l) * 1.3)
				var _lc: Color = Color(NVConfig.COLORS["text"].r, NVConfig.COLORS["text"].g, NVConfig.COLORS["text"].b, 0.35 + 0.25 * sin(_gt + float(_l)))
				draw_rect(Rect2(_lx, _ly, 5.0, 10.0), _lc)
			var _gx: float = center.x + _gust_dir.x * 34.0
			draw_line(Vector2(center.x, 64.0), Vector2(_gx, 64.0), NVConfig.COLORS.cyan, 3.0)
			draw_line(Vector2(_gx, 64.0), Vector2(_gx - _gust_dir.x * 8.0, 64.0 - 9.0), NVConfig.COLORS.cyan, 3.0)
			draw_line(Vector2(_gx, 64.0), Vector2(_gx - _gust_dir.x * 8.0, 64.0 + 9.0), NVConfig.COLORS.cyan, 3.0)
			ui.draw_text("WIND GUST", NVConfig.COLORS.cyan, 20.0, Vector2(center.x, 86.0), center=true)

		# Point 261: trick-shot callout popup — size and pitch escalate with the chain.
		var _ct: float = Time.get_ticks_msec() / 1000.0
		if _callout_until > 0.0 and _ct < _callout_until:
			var _cp: float = clampf(1.0 - (_callout_until - _ct) / 1.2, 0.0, 1.0)
			var _cs: float = lerpf(1.0, _callout_scale, _cp)
			var _ca: float = 1.0
			if _cp > 0.75:
				_ca = clampf(1.0 - (_cp - 0.75) / 0.25, 0.0, 1.0)
			var _f: Font = ThemeDB.fallback_font
			var _cp_pos: Vector2 = center
			if ragdoll != null and is_launched:
				_cp_pos = center + (ragdoll.get_center() + co - center) * zoom
			draw_string(_f, _cp_pos - Vector2(150.0, 16.0) * _cs, _callout_text, Color(_callout_color.r, _callout_color.g, _callout_color.b, _ca), 28.0 * _cs)

		# Point 267: combo decay choice — two icons, no text wall.
		if _combo_gamble_until > 0.0 and not _combo_gamble_active:
			var _cg: float = Time.get_ticks_msec() / 1000.0
			var _pulse: float = 0.85 + 0.3 * sin(_cg * 10.0)
			var _iw: float = 86.0 * _pulse
			var _cy: float = center.y + 110.0
			# Bank: coin stack.
			draw_rect(Rect2(center.x - _iw - 14.0, _cy - 34.0, _iw, 68.0), NVConfig.COLORS["panel"], true, 8.0)
			draw_rect(Rect2(center.x - _iw - 14.0, _cy - 34.0, _iw, 68.0), NVConfig.COLORS["gold"], false, 2.0)
			ui.draw_text("BANK", NVConfig.COLORS["gold"], 20.0, Vector2(center.x - 14.0 - _iw * 0.5, _cy - 4.0), center=true)
			ui.draw_text("x%d" % [style_chain], NVConfig.COLORS["text"], 26.0, Vector2(center.x - 14.0 - _iw * 0.5, _cy + 20.0), center=true)
			# Gamble: chip.
			draw_rect(Rect2(center.x + 14.0, _cy - 34.0, _iw, 68.0), NVConfig.COLORS["panel"], true, 8.0)
			draw_rect(Rect2(center.x + 14.0, _cy - 34.0, _iw, 68.0), NVConfig.COLORS["violet"], false, 2.0)
			ui.draw_text("GAMBLE", NVConfig.COLORS["violet"], 20.0, Vector2(center.x + 14.0 + _iw * 0.5, _cy - 4.0), center=true)
			ui.draw_text("x10", NVConfig.COLORS["text"], 26.0, Vector2(center.x + 14.0 + _iw * 0.5, _cy + 20.0), center=true)
			var _hleft: float = clampf((_combo_gamble_until - _ct) / COMBO_GAMBLE_WINDOW, 0.0, 1.0)
			draw_rect(Rect2(center.x - 100.0, _cy + 44.0, 200.0 * _hleft, 4.0), NVConfig.COLORS["dim"])

		# Point 269: rival marker — flag at 75 % of personal best distance.
		if endless_mode and not _rival_passed and _rival_distance > 0.0 and ragdoll != null:
			var _remain_m: float = _rival_distance - _distance_run / 100.0
			if _remain_m > 0.0:
				var _rp: Vector2 = center + (ragdoll.get_center() + Vector2(_remain_m * 100.0, -90.0) + co - center) * zoom
				draw_line(_rp, _rp - Vector2(0.0, 32.0), NVConfig.COLORS.cyan, 3.0)
				draw_rect(Rect2(_rp.x + 3.0, _rp.y - 40.0, 12.0, 10.0), NVConfig.COLORS.gold)
				draw_rect(Rect2(_rp.x + 3.0, _rp.y - 40.0, 5.0, 10.0), NVConfig.COLORS.red)
				ui.draw_text("RIVAL", NVConfig.COLORS.gold, 18.0, _rp + Vector2(16.0, -46.0))

		# Point 62: cinematic colour grade — gentle vignette (warm highlights, indigo shadows).
		draw_rect(Rect2(Vector2.ZERO, sz), Color(NVConfig.COLORS["ink"], 0.10))
		# Point 71: animated film grain over the colour grade (toggleable in settings, persisted via save.film_grain).
		if save.film_grain:
			# Reused RNG (no per-frame allocation).
			_draw_rng.seed = 7 + int(_cloud_time * 30.0) % 1000
			var grain_alpha: float = 0.035
			for _ in range(40):
				var gx: float = float(_draw_rng.randi_range(0, int(sz.x)))
				var gy: float = float(_draw_rng.randi_range(0, int(sz.y)))
				var gw2: float = float(_draw_rng.randi_range(1, 3))
				draw_rect(Rect2(gx, gy, gw2, gw2), Color(NVConfig.COLORS["ink"], grain_alpha))

	# Point 220: soak-test debug overlay — F3 toggles, debug builds only.
	if DEBUG_BUILD and _dbg_show:
		var f: Font = ThemeDB.fallback_font
		var dc: String = str(_dbg_draw_calls) if _dbg_draw_calls >= 0 else "n/a"
		var lines: Array[String] = [
			"SOAK DEBUG",
			"FPS: %d" % [_dbg_fps],
			"Draw calls: %s" % [dc],
			"Worst frame: %.1f ms" % [_dbg_worst_frame_ms],
			"Live particles: %d" % [_dbg_live_particles],
			"Static memory: %.1f MB" % [_dbg_static_mb],
			"Skyline trim: %d windows -> 1 call" % [_dbg_trim_windows],
		"Quality: %s" % ["HI" if _quality_tier == 0 else "MD" if _quality_tier == 1 else "LO"],
		# Point 221: cold-load timing (ms from app start to first frame).
		"Cold load: %d ms" % [int(save.ttf_ms)],
		]
		var pad: float = 8.0
		var line_h: float = 17.0
		var w: float = 230.0
		var h: float = pad * 2.0 + line_h * float(lines.size())
		draw_rect(Rect2(pad, pad, w, h), Color(NVConfig.COLORS["ink"], 0.80))
		var yy: float = pad + line_h * 0.45
		for l in lines:
			draw_string(f, Vector2(pad * 2.0, yy), l, NVConfig.COLORS["text"])
			yy += line_h
		# Point 287: rolling frame-time sparkline (last 60 frames).
		var _sy: float = yy + 6.0
		var _maxms: float = 33.0
		for i in range(_dbg_frame_times.size()):
			var _x: float = pad + 12.0 + float(i) * 3.2
			var _h: float = clampf(float(_dbg_frame_times[i]) / _maxms, 0.0, 1.0) * 26.0
			draw_rect(Rect2(_x, _sy - _h, 2.0, _h), NVConfig.COLORS["cyan"])
		draw_line(Vector2(pad + 10.0, _sy), Vector2(pad + 10.0 + float(_dbg_frame_times.size()) * 3.2, _sy), NVConfig.COLORS["dim"], 1.0)

# Point 286: muted ghost demo flight looping behind PLAY during idle attract mode.
# Drawn from _draw() on the title screen; no audio plays.
func _draw_attract_demo(sz: Vector2, center: Vector2) -> void:
	var _t: float = _cloud_time
	var _loop: float = fmod(_t, 4.0) / 4.0
	var _p: Vector2 = Vector2(140.0 + 840.0 * _loop, 560.0 - sin(_loop * PI) * 280.0)
	# Faint ballistic arc behind the ghost.
	var _a: Vector2 = Vector2(560.0, 260.0)
	var _start: Vector2 = Vector2(140.0, 560.0)
	var _d: Vector2 = (_a - _start).normalized()
	var _v: Vector2 = _d * 500.0
	var _pp: Vector2 = _start
	var _gg: Vector2 = Vector2(0.0, PHYSICS.gravity * gravity_mult)
	for _ in range(14):
		draw_circle(_pp, 2.0, Color(NVConfig.COLORS["cyan"], 0.20))
		_pp = _pp + _v * 0.1
		_v = _v + _gg * 0.1 * (1.0 - 0.12 * 0.1)
	# Ghost scarf trail (faint, loops with time).
	var _trail: PackedVector2Array = []
	var _sp: Vector2 = _p
	for k in range(8):
		_trail.append(_sp)
		_sp = _sp + Vector2(-12.0 * cos(_t + float(k) * 0.5), 4.0 * sin(_t + float(k)))
	if _trail.size() > 1:
		draw_polyline(_trail, Color(NVConfig.COLORS["cyan"], 0.50), 2.0)
	# Ghost doll at the current pose.
	draw_circle(_p, 7.0, NVConfig.COLORS["cyan"])
	draw_circle(_p, 3.0, NVConfig.COLORS["white"])

# Point 165: bounded ring buffer of per-room attempt paths (faint ghost trail).
func _keep_ghost_last() -> void:
	if _run_path.size() <= 10:
		return
	_room_ghost_last[current_room] = _run_path.duplicate()
	var _gk: Array = _room_ghost_last.keys()
	while _gk.size() > 12:
		_room_ghost_last.erase(_gk[0])
		_gk = _room_ghost_last.keys()

# Point 164: voice-less combo milestone popups at x5 / x10 / x20 with a capped shower.
# Point 267: combo decay choice — bank x8 now or hold to gamble for x10
# with faster decay. Decided by tap vs 0.5 s hold while the 1 s window is open.
func _resolve_combo_gamble(gamble: bool) -> void:
	_combo_gamble_until = 0.0
	if gamble:
		_combo_gamble_active = true
		_combo_gamble_fast = true
		# Stay at x8; one more bounce lands x10 before the fast decay breaks it.
		style_chain = COMBO_GAMBLE_TARGET - 1
		style_timer = 0.0
		style_mult = clamp(1.0 + float(style_chain) / 4.0, 1.0, 8.0)
		_update_hud()
		ui.push_toast("GAMBLING", "x10 target, fast decay", NVConfig.COLORS.violet, "trophy")
		audio.play("style_up", pitch=1.5)
		if ragdoll != null and not save.reduce_motion:
			fx_layer.ring(ragdoll.get_center(), 52.0, NVConfig.COLORS.violet, 0.5, 4.0)
	else:
		_combo_gamble_active = false
		_combo_gamble_fast = false
		style_chain = COMBO_GAMBLE_CHAIN
		style_timer = 0.0
		style_mult = clamp(1.0 + float(style_chain) / 4.0, 1.0, 8.0)
		_update_hud()
		ui.push_toast("BANKED x%d" % [COMBO_GAMBLE_CHAIN], "combo safe", NVConfig.COLORS.gold, "trophy")
		audio.play("coin", pitch=1.3)

# Point 268: landing roll scoring — style points per metre of slide plus a
# precision bonus for stopping cleanly near the goal marker.
func _finalize_landing_roll() -> void:
	if not _roll_active:
		return
	_roll_active = false
	var _metres: float = _roll_dist / 100.0
	var _points: int = int(_metres * float(ROLL_POINTS_PER_M))
	if _points > 0 and ragdoll != null:
		score += _points
		fx_layer.damage_number(ragdoll.get_center(), _points, NVConfig.COLORS.cyan, false, "ROLL +%dm" % [int(_metres)])
		ui.push_toast("ROLL +%dc" % [_points], "%.1f m slide" % [_metres], NVConfig.COLORS.cyan, "trophy")
		audio.play("coin", pitch=1.1)
	# Precision bonus: stopped cleanly near the goal marker.
	if ragdoll != null and _room_exit.distance_to(ragdoll.get_center()) < PRECISION_RADIUS:
		var _pbonus: int = 150
		score += _pbonus
		fx_layer.damage_number(ragdoll.get_center(), _pbonus, NVConfig.COLORS.gold, true, "PRECISION +%d" % [_pbonus])
		ui.push_toast("PRECISION BONUS", "+%dc near goal" % [_pbonus], NVConfig.COLORS.gold, "trophy")
		audio.play("win")
	_roll_dist = 0.0
	_roll_dust_t = 0.0
	_update_hud()

# Point 270: room mutator of the day — one rotating UTC-day rule, same for
# everyone, no server. Hashed from the UTC date string.
func _pick_daily_mutator() -> String:
	var _seed: String = NVConfig.daily_seed_string()
	var _h: int = 0
	for i in range(_seed.length()):
		_h = (_h * 31 + int(String(_seed.get(i)).codepoint_at(0))) % 1000000
	var _picks: Array = ["low_gravity", "bouncy_walls", "coin_rain"]
	return _picks[_h % _picks.size()]

# Point 265: never spawn a wind gust directly over a hazard gap (pit).
func _gust_over_gap(pos: Vector2, dir: Vector2) -> bool:
	if hazard_layer == null:
		return false
	var _ahead: Vector2 = pos + dir * 220.0
	for h in hazard_layer.get_hazards():
		if String(h.has("kind") and h["kind"] or "") != "pit":
			continue
		var _hpos: Vector2 = h.has("pos") and h["pos"] or Vector2.ZERO
		if (_hpos.x - _ahead.x).abs() < 110.0 and abs(_hpos.y - _ahead.y) < 40.0:
			if dir.x > 0.0 and _hpos.x > pos.x:
				return true
			if dir.x < 0.0 and _hpos.x < pos.x:
				return true
	return false

func _check_combo_milestone() -> void:
	if _combo_milestones_paid.has(style_chain) and not _combo_milestones_paid[style_chain]:
		_combo_milestones_paid[style_chain] = true
		ui.push_toast("COMBO x%d" % [style_chain], "", NVConfig.COLORS.gold, "trophy")
		fx_layer.confetti_burst(ragdoll.get_center(), 12, 300.0, 1.0, NVConfig.COLORS.gold)

# Point 170: save backup export — copy the code string to the clipboard.
func _on_backup_export() -> void:
	var _code: String = save.export_code()
	portal.clipboard_write(_code)
	ui.push_toast("SAVE CODE COPIED", "Paste to back up your save", NVConfig.COLORS.cyan, "trophy")

# Point 189: copy daily seed share text to the clipboard.
func _on_copy_daily_seed() -> void:
	var _key: String = daily_key
	var _best: int = int(save.daily_best.get(_key, 0))
	portal.clipboard_write("Ragdoll Ricochet Daily %s — best %d — beat it!" % [_key, _best])
	ui.push_toast("DAILY SEED COPIED", "Paste to share a challenge", NVConfig.COLORS.cyan, "trophy")

# Point 170: save backup import — read the clipboard code string.
func _on_backup_import() -> void:
	_import_awaiting = true
	portal.clipboard_request_read()
	ui.push_toast("IMPORT SAVE", "Reading clipboard…", NVConfig.COLORS.cyan, "trophy")

# Point 169 / 170: touch sensitivity slider value changed from the pause screen.
func _on_touch_sensitivity_changed(value: float) -> void:
	save.touch_sensitivity = clampf(value, 0.5, 2.0)
	save.save_data()

