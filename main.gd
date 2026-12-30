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
var interstitial_shown: bool = false

# Screen flow
var wipeout_reason: String = ""
var _draft_choices: Array = []
var _last_payout_text: String = ""
var _last_over_data: Dictionary = {}
var _shop_from: String = ""

func _ready() -> void:
	randomize()

	# --- Build the world tree (contract §main.gd) ---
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

	canvas = CanvasLayer.new()
	canvas.layer = 10
	add_child(canvas)

	ui = NVUILayer.new()
	ui.anchors_preset = Control.PRESET_FULL_RECT
	ui.process_mode = Node.PROCESS_MODE_ALWAYS
	canvas.add_child(ui)

	audio = NVGameAudio.new()
	add_child(audio)

	portal = load("res://src/portal.gd").new()

	# --- Signal wiring (exact signatures per CONTRACT.md) ---
	ragdoll.body_impact.connect(_on_body_impact)
	hazard_layer.hazard_contact.connect(_on_hazard_contact)
	hazard_layer.near_miss.connect(_on_near_miss)
	hazard_layer.coin_collected.connect(_on_coin_collected)
	hazard_layer.exit_reached.connect(_on_exit_reached)

	ui.play_pressed.connect(_start_run)
	ui.daily_pressed.connect(_start_daily_run)
	ui.shop_pressed.connect(_open_shop)
	ui.shop_closed.connect(_close_shop)
	ui.retry_pressed.connect(_restart_run)
	ui.title_pressed.connect(_goto_title)
	ui.card_chosen.connect(_on_card_chosen)
	ui.reroll_pressed.connect(_reroll_draft)
	ui.shop_buy.connect(_on_shop_buy)
	ui.shop_unlock_skin.connect(_on_shop_unlock_skin)
	ui.shop_equip_skin.connect(_on_shop_equip_skin)
	ui.pause_pressed.connect(_pause_game)
	ui.resume_pressed.connect(_resume_game)
	ui.mute_pressed.connect(_toggle_mute)

	portal.ad_state_changed.connect(ui.set_ad_busy)
	portal.audio_enabled_changed.connect(_on_audio_enabled_changed)
	portal.pause_requested.connect(_pause_game)
	portal.resume_requested.connect(_resume_game)

	# --- Subsystems ---
	save = NVSaveData.new()
	save.load_data()
	audio.set_muted(save.muted)

	ragdoll.build(NVConfig.get_skin(save.equipped_skin))
	_recompute_modifiers()
	ragdoll.set_physics(_physics_cfg())

		portal.boot()
	ui.show_title(_title_data())
	portal.notify_ready()

# --- Run flow ---

func _new_run(daily_run: bool) -> void:
	daily = daily_run
	daily_key = NVConfig.daily_seed_string()
	run_seed = daily_key.hash() if daily else Time.get_ticks_msec().to_int()
	score = 0
	coins_run = 0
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
	state = GameState.PLAYING
	_load_room(1)
	ui.show_gameplay()
	portal.gameplay_start()
	audio.set_music_playing(true)

func _start_run() -> void:
	if state == GameState.PLAYING:
		return
	_new_run(false)

func _start_daily_run() -> void:
	if state == GameState.PLAYING:
		return
	_new_run(true)

func _load_room(index: int) -> void:
	current_room = index
	var seed_value: int = daily_key.hash() if daily else run_seed
	var room: Dictionary = NVRoomGen.generate(seed_value, index)
	_room_slingshot = room.slingshot

	hazard_layer.load_room(room)
	hazard_layer.reset_near_miss()

	last_rest_pos = room.rest
	ragdoll.place(room.rest)
	ragdoll.set_physics(_physics_cfg())

	exit_reached_this_room = false
	is_launched = false
	settled = true
	settle_timer = 0.0
	flight_timer = 0.0
	flicks_used_room = 0
	flick_impacts = 0
	flicks_left = room.flicks + save.get_upgrade_level("flicks") + int(stacks.get("second_wind", 0)) + flicks_bonus_next
	flicks_bonus_next = 0
	flicks_max = flicks_left
	pit_saves_left = save.get_upgrade_level("helmet") + int(stacks.get("safety_helmet", 0))
	style_chain = style_base
	style_timer = 0.0
	_update_hud()

func _restart_run() -> void:
	if state == GameState.TITLE:
		return
	get_tree().paused = false
	_new_run(false)

# --- Input ---

func _input(event: InputEvent) -> void:
	if state != GameState.PLAYING or is_launched or get_tree().paused:
		return
	if event is InputEventMouseButton:
		if event.button_index == MOUSE_BUTTON_LEFT:
			if event.pressed:
				drag_start = event.position
				drag_end = event.position
				pull_anchor = _current_anchor()
				dragging = true
			else:
				_try_launch()
	elif event is InputEventScreenTouch:
		if event.pressed:
			drag_start = event.position
			drag_end = event.position
			pull_anchor = _current_anchor()
			dragging = true
		else:
			_try_launch()
	elif event is InputEventMouseMotion and dragging:
		drag_end = event.position

func _current_anchor() -> Vector2:
	if flicks_used_room == 0:
		return _room_slingshot   # first flick of the room: anchored at the slingshot
	return ragdoll.get_center()  # later flicks: anchored at the doll

func _try_launch() -> void:
	if not dragging:
		return
	dragging = false
	var pull: Vector2 = drag_start - drag_end
	var dist: float = pull.length()
	if dist < PHYSICS.min_pull:
		_update_hud()
		return                          # cancelled, no flick spent
	var dir: Vector2 = pull
	if dir.length() > 0.0:
		dir = dir.normalized()
	var power: float = clamp(dist, 0.0, PHYSICS.max_pull) / PHYSICS.max_pull * PHYSICS.max_launch * launch_power_mult
	var velocity: Vector2 = dir * power
	velocity = velocity.clamped(PHYSICS.max_launch)

	ragdoll.launch(velocity)
	is_launched = true
	settled = false
	settle_timer = 0.0
	flight_timer = 0.0
	flick_impacts = 0
	flicks_left -= 1
	flicks_used_room += 1
	audio.play("launch")
	_update_hud()

# --- Physics step ---

func _physics_process(delta: float) -> void:
	var now: float = Time.get_ticks_msec() / 1000.0
	if now < hitstop_until:
		return                          # hitstop freezes the simulation

	if state == GameState.PLAYING and not get_tree().paused:
		hazard_layer.update(delta)      # drives the deterministic room clock

		if is_launched and not settled:
			flight_timer += delta
			var speed: float = ragdoll.get_velocity().length()
			if speed < PHYSICS.settle_speed:
				settle_timer += delta
			else:
				settle_timer = 0.0
			if settle_timer >= PHYSICS.settle_time or flight_timer >= PHYSICS.max_flight:
				_on_settled()
			elif ragdoll.get_center().y > 760.0:
				_on_hazard_danger("pit", ragdoll.get_center())

		run_time += delta
		_update_hud()

func _on_settled() -> void:
	settled = true
	is_launched = false
	ragdoll.freeze_at_rest()

	if flick_impacts >= 6:
		_unlock("pinball")
	best_flick_run = max(best_flick_run, flick_impacts)

	if exit_reached_this_room:
		_clear_room()
	elif flicks_left <= 0:
		_wipeout("out_of_flicks")
	# else: doll rests; player may flick again

func _on_hazard_danger(kind: String, pos: Vector2) -> void:
	# Pit / laser: flick is already spent at launch; reset the doll to rest.
	if not is_launched:
		return
	is_launched = false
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
		_wipeout("void" if kind == "pit" else "danger")
	else:
		_update_hud()

# --- Contacts ---

func _on_body_impact(node: Node, speed: float, pos: Vector2, is_head: bool, other_kind: String) -> void:
	if not is_launched or state != GameState.PLAYING:
		return
	if speed < 90.0:
		return

	impacts_total += 1
	flick_impacts += 1
	best_flick_run = max(best_flick_run, flick_impacts)

	var base: int = int(HAZARDS[other_kind]["score"] if HAZARDS.has(other_kind) else 20)
	var points: int = int(float(base) * style_mult * impact_mult)
	if is_head:
		points = int(float(points) * head_mult)
	score += points

	style_chain = clamp(style_chain + 1, 0, 8)
	style_timer = 0.0
	style_mult = clamp(1.0 + float(style_chain) / 4.0, 1.0, 8.0)

	var color: Color = _hazard_color(other_kind)
	fx_layer.burst(pos, color, 8)
	fx_layer.damage_number(pos, points, color, crit=(is_head or points >= 120), label="BONK +%d" % [points])
	fx_layer.screen_flash(NVConfig.COLORS.white, 0.1, 0.08)
	_add_shake(4.0)
	audio.play(_hazard_sound(other_kind), pitch=clampf(speed / 300.0, 0.7, 1.5))

	if style_chain >= 4:
		_unlock("style_4")
	if style_chain >= 8:
		_unlock("style_8")
	if flick_impacts >= 6:
		_unlock("pinball")

	# Wrecking Ball: every 3rd impact scores double and pops coins.
	if int(stacks.get("wrecking_ball", 0)) > 0 and flick_impacts % 3 == 0:
		score += points
		coins_run += 3
		fx_layer.burst(pos, NVConfig.COLORS.gold, 6)

	_update_hud()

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
				audio.play("fan")
		"spring":
			if is_launched:
				var v: Vector2 = ragdoll.get_velocity()
				v.y = -420.0 * spring_mult
				ragdoll.launch(v)
				audio.play("spring")
		"coin", "gem", "exit", "saw", "spikes", "crusher", "cannon", "ball", "wall", "floor":
			pass  # handled by coin_collected / exit_reached / body_impact

func _on_near_miss(kind: String, pos: Vector2) -> void:
	score += int(SCORE.near_miss)
	style_timer = 0.0                   # keep the chain alive
	fx_layer.ring(pos, 26.0, NVConfig.COLORS.cyan, 0.3)
	_update_hud()

func _on_coin_collected(kind: String, pos: Vector2, value: int) -> void:
	coins_run += value
	if kind == "gem":
		score += int(SCORE.gem)
	fx_layer.burst(pos, NVConfig.COLORS.gold, 5)
	fx_layer.damage_number(pos, value, NVConfig.COLORS.gold, label="")
	audio.play("coin")
	if coins_run >= 100:
		_unlock("coin_100")
	_update_hud()

func _on_exit_reached() -> void:
	if state != GameState.PLAYING or exit_reached_this_room:
		return
	exit_reached_this_room = true
	if settled:
		_clear_room()
	else:
		is_launched = false
		settled = true
		ragdoll.freeze_at_rest()
		_clear_room()

func _clear_room() -> void:
	state = GameState.DRAFT
	hazard_layer.set_paused(true)

	var clear_points: int = 500 * current_room + 150 * flicks_left
	score += clear_points
	coins_run += int(floor(float(clear_points) / 120.0))
	rooms_cleared_run += 1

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

	if current_room >= ROOMS_TOTAL:
		if not endless_mode:
			# First time clearing all 8 rooms: win, then enter endless mode.
			_unlock("run_clear")
			endless_mode = true
			endless_level = 1
			ui.show_banner("ENDLESS MODE UNLOCKED", GOLD, "Rooms keep getting harder", 3.0)
		else:
			endless_level += 1
		# Endless mode continues: draft for next room instead of ending the run.
		_last_payout_text = "ROOM %d CLEARED   +%d pts   %d coins" % [current_room, clear_points, int(floor(float(clear_points) / 120.0))]
		ui.show_draft(_pick_draft_cards(), current_room, _last_payout_text, _can_reroll())
		return

	_last_payout_text = "ROOM %d CLEARED   +%d pts   %d coins" % [current_room, clear_points, int(floor(float(clear_points) / 120.0))]
	ui.show_draft(_pick_draft_cards(), current_room, _last_payout_text, _can_reroll())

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
	if current_room >= ROOMS_TOTAL and not endless_mode:
		_end_run(victory: true)
	else:
		_advance_room()

func _advance_room() -> void:
	current_room += 1
	_load_room(current_room)
	state = GameState.PLAYING
	ui.show_gameplay()

func _end_run(victory: bool) -> void:
	state = GameState.OVER
	hazard_layer.set_paused(true)
	audio.set_music_playing(false)

	var is_new_best: bool = save.record_run(score, rooms_cleared_run, impacts_total, coins_run, daily if daily else "", victory)

	if victory:
		_unlock("run_clear")
		if rooms_cleared_run >= 6 and not pit_save_used_ever:
			_unlock("no_helmet")
	else:
		audio.play("wipeout")
		fx_layer.screen_flash(NVConfig.COLORS.red, 0.35, 0.4)
		_add_shake(12.0)

	if coins_run >= 100:
		_unlock("coin_100")
	if daily:
		_unlock("daily_done")
		save.mark_daily_done(daily_key)

	var reason: String = "ALL 8 ROOMS CLEARED" if victory else wipeout_reason
	_last_over_data = {
		"victory": victory,
		"reason": reason,
		"score": score,
		"rooms": rooms_cleared_run,
		"best_flick": best_flick_run,
		"time": run_time,
		"coins": coins_run,
		"best_score": save.best_score,
		"is_new_best": is_new_best,
		"daily": daily,
	}
	ui.show_game_over(_last_over_data)

	if not victory and not interstitial_shown:
		interstitial_shown = true
		portal.show_interstitial()

func _wipeout(reason: String) -> void:
	wipeout_reason = reason
	_end_run(victory: false)

# --- Pause / title / shop ---

func _pause_game() -> void:
	if state != GameState.PLAYING:
		return
	state = GameState.PAUSED
	get_tree().paused = true
	ui.show_pause({"muted": audio.is_muted(), "room": current_room, "score": score})

func _resume_game() -> void:
	if state != GameState.PAUSED:
		return
	state = GameState.PLAYING
	get_tree().paused = false
	ui.hide_pause()

func _goto_title() -> void:
	get_tree().paused = false
	state = GameState.TITLE
	audio.set_music_playing(false)
	ui.hide_draft()
	ui.hide_pause()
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

func _on_shop_equip_skin(skin_id: String) -> void:
	if save.equip_skin(skin_id):
		ragdoll.set_skin(NVConfig.get_skin(skin_id))
		audio.play("click")
		ui.update_shop(_shop_data())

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
		})
	return {"coins": save.coins, "tab": "upgrades", "items": items, "skins": skins}

func _reroll_draft() -> void:
	if state != GameState.DRAFT or rerolls_left <= 0:
		return
	rerolls_left -= 1
	ui.show_draft(_pick_draft_cards(), current_room, _last_payout_text, _can_reroll())

# --- Global keys ---

func _unhandled_key_input(event: InputEventKey) -> void:
	if not event.pressed:
		return
	match event.keycode:
		KEY_ESCAPE, KEY_P:
			if state == GameState.PLAYING:
				_pause_game()
			elif state == GameState.PAUSED:
				_resume_game()
		KEY_R:
			_restart_run()
		KEY_M:
			_toggle_mute()
		# Enter / Space on title and game over are handled by ui_layer.

func _toggle_mute() -> void:
	var muted: bool = not audio.is_muted()
	audio.set_muted(muted)
	if save.muted != muted:
		save.muted = muted
		save.save_data()

func _on_audio_enabled_changed(enabled: bool) -> void:
	audio.set_muted(not enabled)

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

func _hazard_sound(kind: String) -> String:
	match kind:
		"spikes": return "spike"
		"saw": return "saw"
		"cannon": return "cannon"
		"ball": return "cannon"
		"crusher": return "crusher"
		"laser": return "laser"
		"spring": return "spring"
		"fan": return "fan"
		_: return "bounce_soft"

func _unlock(id: String) -> void:
	if save.unlock_achievement(id):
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
	shake = maxf(shake, amt)

func _title_data() -> Dictionary:
	return {
		"best_score": save.best_score,
		"coins": save.coins,
		"muted": audio.is_muted(),
		"daily_best": int(save.daily_best.get(daily_key, 0)),
		"daily_key": daily_key,
		"equipped_skin": save.equipped_skin,
	}

func _update_hud() -> void:
	ui.set_hud({
		"room": current_room,
		"rooms_total": ROOMS_TOTAL,
		"flicks": flicks_left,
		"flick_max": flicks_max,
		"score": score,
		"style_mult": int(style_mult),
		"style_t": clampf(style_timer / 1.2, 0.0, 1.0),
		"coins": save.coins,
		"best_score": save.best_score,
		"time": run_time,
		"touch_mode": false,
		"muted": audio.is_muted(),
		"daily": daily,
		"hint_active": "",
	})

# --- Presentation step ---

func _process(delta: float) -> void:
	# Style chain decay.
	if style_chain > 0:
		style_timer += delta
		if style_timer > 1.2:
			style_chain -= 1
			style_timer = 0.0
			style_mult = clamp(1.0 + float(style_chain) / 4.0, 1.0, 8.0)
			_update_hud()

	# Trailing FX while the doll flies.
	if is_launched:
		fx_layer.trail(ragdoll.get_center(), NVConfig.COLORS.cyan, 2.0, 0.15)

	shake = maxf(shake - delta * 5.0, 0.0)

func _draw() -> void:
	var sz: Vector2 = get_viewport_rect().size
	draw_rect(Rect2(Vector2.ZERO, sz), NVConfig.COLORS["bg"])

	var c: Color = NVConfig.COLORS["cyan"]
	var grid: Color = Color(c.r, c.g, c.b, 0.03)
	for gx in range(0, int(sz.x) + 64, 64):
		draw_line(Vector2(gx, 0.0), Vector2(gx, sz.y), grid, 1.0)
	for gy in range(0, int(sz.y) + 64, 64):
		draw_line(Vector2(0.0), Vector2(sz.x, gy), grid, 1.0)

	var shake_offset: Vector2 = Vector2.ZERO
	if shake > 0.0:
		shake_offset = Vector2(randf_range(-shake, shake), randf_range(-shake, shake))

	# Aim preview while dragging (14 ballistic dots).
	if dragging and state == GameState.PLAYING:
		var dist: float = drag_start.distance_to(drag_end)
		var dir: Vector2 = drag_start - drag_end
		if dir.length() > 0.0:
			dir = dir.normalized()
		var power: float = clamp(dist, PHYSICS.min_pull, PHYSICS.max_pull) / PHYSICS.max_pull * PHYSICS.max_launch * launch_power_mult
		var vel: Vector2 = dir * power
		var p: Vector2 = pull_anchor + shake_offset
		var v: Vector2 = vel
		var g: Vector2 = Vector2(0.0, PHYSICS.gravity * gravity_mult)
		for i in range(14):
			p = p + v * 0.1
			v = v + g * 0.1 * (1.0 - 0.12 * 0.1)
			draw_circle(p, 2.5, Color(c.r, c.g, c.b, 0.75))
		draw_line(pull_anchor + shake_offset, drag_end + shake_offset, c, 2.0)
		draw_circle(pull_anchor + shake_offset, 6.0, c)
		draw_circle(drag_end + shake_offset, 5.0, Color(c.r, c.g, c.b, 0.5))

	# Rest position marker (always visible when not launched).
	if not is_launched and state == GameState.PLAYING:
		draw_rect(Rect2(last_rest_pos - Vector2(12, 12), Vector2(24, 24)), NVConfig.COLORS["dim"], false, 2.0)
		draw_circle(last_rest_pos, 4.0, NVConfig.COLORS["cyan"])

	# Slingshot anchor visual (first flick anchor).
	if state == GameState.PLAYING:
		draw_circle(_room_slingshot, 10.0, NVConfig.COLORS["cyan"])
		draw_circle(_room_slingshot, 6.0, NVConfig.COLORS["white"])

	# Title / Game-over / Draft / Pause overlays are drawn by ui_layer; nothing extra here.
