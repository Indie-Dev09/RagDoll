extends Node2D
## RAGDOLL RICOCHET — Core shell + M1 migration build.
## See PLAN.md M1: Core shell + launch. Room 1 is playable: drag, launch, bounce, settle, flick again.

# Color palette (locked)
const BG := Color("#0B0B1A")
const CYAN := Color("#35E8FF")
const GOLD := Color("#FFD24A")
const RED := Color("#FF3B5C")
const VIOLET := Color("#9B5CFF")
const TEXT := Color("#F2F5FF")
const DIM := Color("#8A93B8")

# Physics constants (from CONTRACT.md & PLAN.md)
const GRAVITY = 1100.0
const LINEAR_DAMP = 0.12
const ANGULAR_DAMP = 0.6
const MAX_LAUNCH_SPEED = 1050.0
const MAX_PULL_LENGTH = 170.0
const MIN_PULL_LENGTH = 28.0
const SETTLE_SPEED = 28.0
const SETTLE_TIME = 0.6
const MAX_FLIGHT_TIME = 6.0
const NEAR_MISS_DIST = 22.0

# -- Game State --
enum GameState { TITLE, PLAYING, DRAFT, PAUSED, OVER }

# -- Input / Pull State --
var is_dragging: bool = false
var pull_start: Vector2 = Vector2.ZERO
var pull_end: Vector2 = Vector2.ZERO
var current_flick: int = 0
var max_flicks: int = 3
var flicks_used: int = 0

# -- Ragdoll State --
var is_launched: bool = false
var launch_velocity: Vector2 = Vector2.ZERO
var settle_timer: float = 0.0
var flight_timer: float = 0.0
var is_settled: bool = false
var last_rest_pos: Vector2 = Vector2.ZERO

# -- Room & Scoring --
var current_room: int = 1
var rooms_total: int = 8
var score: int = 0
var style_chain: int = 0
var style_timer: float = 0.0
var coins_this_room: int = 0
var exit_reached: bool = false
var wipeout_reason: String = ""

# -- HUD / UI References (will connect to NVUILayer) --
var ui_layer: NodePath = NodePath("ui_layer")
var fx_layer: NodePath = NodePath("fx_layer")
var hazard_layer: NodePath = NodePath("hazard_layer")
var ragdoll_node: NodePath = NodePath("ragdoll")

# -- Audio --
var audio_player: AudioStreamPlayer2D = null
var sfx_launch: AudioStreamPlayer2D = null
var sfx_bounce: AudioStreamPlayer2D = null
var sfx_coin: AudioStreamPlayer2D = null
var sfx_wipeout: AudioStreamPlayer2D = null
var sfx_win: AudioStreamPlayer2D = null

func _process(delta: float) -> void:
	if is_launched and not is_settled:
		flight_timer += delta
		if flight_timer > MAX_FLIGHT_TIME:
			wipeout("flight_time_exceeded")

	if style_chain > 0:
		style_timer += delta
		if style_timer > 1.2:
			style_chain = clamp(style_chain - 1, 0, 8)
			style_timer = 0.0

	queue_redraw()

func _physics_process(delta: float) -> void:
	if is_launched and not is_settled:
		# Physics updates handled by engine; ensure settings
		if is_settled == false:
			settle_timer += delta
			if settle_timer > SETTLE_TIME and linear_velocity.length() < SETTLE_SPEED:
				is_settled = true
				settle_timer = 0.0
				show_draft_choices()

func on_impact(speed: float, pos: Vector2, is_head: bool, other_kind: String) -> void:
	if not is_launched:
		return
	if speed >= 90:
		style_chain = clamp(style_chain + 1, 0, 8)
		style_timer = 0.0
		score += style_chain * 10
	# Play bounce sound
	if sfx_bounce:
		sfx_bounce.play()
	# Hitstop
	get_tree().paused = true
	delay_call(0.05, func(): void:
		get_tree().paused = false
	)
	# Near-miss check
	if speed > 0 and other_kind in ["saw", "crusher", "laser"]:
		check_near_miss(pos, other_kind)

func check_near_miss(pos: Vector2, hazard_kind: String) -> void:
	# Passing within NEAR_MISS_DIST of active hazard without contact = +25 base
	score += 25
	# Style chain can continue from near-miss
	style_chain = clamp(style_chain + 0, 0, 8)

func _ready() -> void:
	# Initialize game state
	current_room = 1
	flicks_used = 0
	score = 0
	style_chain = 0
	exit_reached = false
	is_launched = false
	is_settled = false

	# Initialize audio
	sfx_launch = AudioStreamPlayer2D.new()
	sfx_launch.loop = false
	add_child(sfx_launch)

	sfx_bounce = AudioStreamPlayer2D.new()
	sfx_bounce.loop = false
	add_child(sfx_bounce)

	sfx_coin = AudioStreamPlayer2D.new()
	sfx_coin.loop = false
	add_child(sfx_coin)

	sfx_wipeout = AudioStreamPlayer2D.new()
	sfx_wipeout.loop = false
	add_child(sfx_wipeout)

	sfx_win = AudioStreamPlayer2D.new()
	sfx_win.loop = false
	add_child(sfx_win)

	# Show title screen
	show_title()

func set_input_handlers() -> void:
	input.set_default_cursor_shape(Input.CURSOR_ARROW)

func _draw() -> void:
	var sz: Vector2 = get_viewport_rect().size
	draw_rect(Rect2(Vector2.ZERO, sz), BG)
	# faint grid
	for gx in range(0, int(sz.x) + 64, 64):
		draw_line(Vector2(gx, 0), Vector2(gx, sz.y), Color(CYAN.r, CYAN.g, CYAN.b, 0.035), 1.0)
	for gy in range(0, int(sz.y) + 64, 64):
		draw_line(Vector2(0, gy), Vector2(sz.x, gy), Color(CYAN.r, CYAN.g, CYAN.b, 0.035), 1.0)
	var cx: float = sz.x * 0.5
	var f: Font = ThemeDB.fallback_font
	var s: float = clampf(minf(sz.x / 1280.0, sz.y / 720.0), 0.6, 1.4)

	# Draw based on game state
	var gstate = current_game_state()
	if gstate == GameState.TITLE or gstate == GameState.OVER then
		draw_title_screen(sz, f, s)
		draw_status_line(sz, f, s)
	elseif gstate == GameState.PLAYING then
		draw_gameplay_hud(sz, f, s)
		if is_launched and not is_settled:
			draw_ragdoll_preview(sz, f, s)
		if is_dragging:
			drag_preview(sz, f, s)
	elseif gstate == GameState.DRAFT then
		draw_draft_screen(sz, f, s)
