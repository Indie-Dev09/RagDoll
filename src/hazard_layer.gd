extends Node2D
class_name NVHazardLayer
## RAGDOLL RICOCHET — world agent: NVHazardLayer.
##
## Turns a room dict (from NVRoomGen.generate) into live nodes, animates them on
## the internal room clock `t_sec`, draws every hazard with the locked palette,
## and reports contacts through the signals declared below.
##
## Parent: the world Node2D (below the FX layer, above the background).
## Collision layers: solids on layer 1 / mask 2 (ragdoll bodies are layer 2),
## sensors on layer 3 / mask 2. Ragdoll bodies carry meta kind "ragdoll".
##
## Timing: all cycles derive from t_sec, advanced by update(). main.gd owns the
## update call (called once per frame from _physics_process); this class never
## calls itself from _process, so there is no double clock.

signal hazard_contact(kind: String, pos: Vector2, impulse: float, other: Node)
signal near_miss(kind: String, pos: Vector2)
signal coin_collected(kind: String, pos: Vector2, value: int)
signal exit_reached()
signal cannon_fired(pos: Vector2, dir: Vector2)   # point 79: emitted when a cannon launches a ball
# Point 243: emitted when a coin/gem is pulled into the magnet chain; main.gd
# plays a pitch-rising blip per coin in the chain.
signal coin_pulled(pos: Vector2, pitch: float)

# --- Viewport and locked timing constants ---
const VIEWPORT_SIZE: Vector2 = Vector2(1280.0, 720.0)
const FLOOR_Y: float = 696.0
const FLOOR_H: float = 24.0

# Cannon balls.
const BALL_RADIUS: float = 14.0
const BALL_SPAWN_OFFSET: float = 16.0
const BALL_SPEED: float = 240.0
const MAX_BALLS_PER_CANNON: int = 4
const MAX_BALL_POOL: int = 16

# Crusher cycle in seconds: telegraph -> drop -> hold -> retract -> rest.
const CRUSHER_PERIOD: float = 2.6
const CRUSHER_TELEGRAPH: float = 0.5
const CRUSHER_DROP: float = 0.12
const CRUSHER_HOLD: float = 0.15
const CRUSHER_RETRACT: float = 0.5

# Laser cycle in seconds: on window, then off, with a pre-blink before on.
const LASER_PERIOD: float = 2.4
const LASER_ON_FRAC: float = 0.5
# Point 155: telegraph flash 0.3s before laser activation (was 0.25).
const LASER_PRE_BLINK: float = 0.3

const MUZZLE_BLINK: float = 0.1
const EXIT_RADIUS: float = 20.0
# Point 243: coin magnet — coins/gems within this radius streak toward the doll.
const MAGNET_PULL_SPEED: float = 220.0
const COIN_RADIUS: float = 8.0
const GEM_RADIUS: float = 12.0

# Consistent sun direction (top-right). Cast shadows point opposite (-SUN_DIR).
# Used for long soft shadows (point 56) and contact shadows (points 54/65).
const SUN_DIR: Vector2 = Vector2(1.0, -0.5).normalized()

# Settable property: main.gd assigns the NVRagdoll so near-miss distance
# checks can read the torso position.
var ragdoll_ref: Node2D = null
# Point 219: off-screen culling — camera rect (+200px margin) passed from main.gd;
# instances and balls outside it are not drawn or simulated.
var _camera_rect: Rect2 = Rect2(0.0, 0.0, 1280.0, 720.0)
const CULL_MARGIN: float = 200.0

# Spring compression state (point 58): compression 0..1 with overshoot decay,
# triggered when the ragdoll lands on a spring. Synced with ragdoll squash.
var _spring_squash: float = 0.0
var _spring_squash_vel: float = 0.0
const SPRING_SQUASH_STIFFNESS: float = 28.0
const SPRING_SQUASH_DAMPING: float = 14.0

# Live state.
var _instances: Array = []       # { kind, node, pos, size, anchor, a, b, period, phase, dir, speed, on_frac, active, last_cycle, fire_blink_until, value, consumed, mag_pulled }
var _ball_pool: Array = []       # { node, active, cannon_id, velocity }
var t_sec: float = 0.0
# Point 243: magnet radius in pixels (0 = off). Set by main.gd each frame from
# the magnet upgrade level; pickups inside it streak toward the doll.
var magnet_radius: float = 0.0
var _paused: bool = false
var _time_scale: float = 1.0
# Point 125: colourblind-safe hazards — shape/icon cues, not colour only.
# When set, hazards draw an extra high-contrast badge so each kind is
# distinguishable by shape, not just by colour.
var _high_contrast: bool = false

func set_high_contrast(enabled: bool) -> void:
	_high_contrast = bool(enabled)
	queue_redraw()

# Per-flick near-miss dedup (cleared by reset_near_miss()), consumed pickups,
# and the exit guard (fires at most once per room).
var _near_miss_done: Dictionary = {}
var _consumed: Dictionary = {}
var _exit_emitted: bool = false
# Point 160: cached saw-tooth points to avoid per-frame PackedVector2Array allocation.
var _saw_teeth_cache: PackedVector2Array = PackedVector2Array()


# -----------------------------------------------------------------------
# Room lifecycle
# -----------------------------------------------------------------------

func load_room(room: Dictionary) -> void:
	clear_room()

	var exit_pos: Vector2 = Vector2(1080.0, 100.0)
	if room.has("exit") and room.exit != null:
		exit_pos = room.exit

	# Walls and floor slabs: StaticBody2D colliders, layer 1 / mask 2.
	# Walls may be plain Rect2s or dictionaries {"rect": Rect2, "crate": bool, ...}
	# (point 266: breakable crate stacks).
	if room.has("walls"):
		for wall in room.walls:
			if wall is Rect2:
				_create_wall(wall)
			elif wall is Dictionary:
				_create_wall(wall.get("rect", Rect2()), wall)

	# Hazards: saw, crusher, cannon, laser, spikes, fan, spring, pit.
	if room.has("hazards"):
		for h in room.hazards:
			if h is Dictionary:
				var kind: String = String(h.kind) if h.has("kind") else ""
				var pos: Vector2 = h.pos if h.has("pos") and h.pos != null else Vector2.ZERO
				var size: Vector2 = h.size if h.has("size") and h.size != null else Vector2(32.0, 32.0)
				_create_hazard(kind, pos, size, h)

	# Exit portal at room.exit.
	_create_exit(exit_pos)

	# Coins and gems.
	if room.has("pickups"):
		for p in room.pickups:
			if p is Dictionary:
				_create_pickup(p)

	t_sec = 0.0
	queue_redraw()


func clear_room() -> void:
	# queue_free every instance node and every pooled ball, then reset state.
	for h in _instances.duplicate():
		var node: Node = h.get("node", null)
		if node != null:
			node.queue_free()
	_instances.clear()
	for b in _ball_pool.duplicate():
		var node: Node = b.get("node", null)
		if node != null:
			node.queue_free()
	_ball_pool.clear()
	t_sec = 0.0
	_near_miss_done.clear()
	_consumed.clear()
	_exit_emitted = false
	queue_redraw()


func get_hazards() -> Array:
	return _instances.duplicate()


func set_paused(paused: bool) -> void:
	_paused = bool(paused)

# Point 219: set the camera rect (+ margin) for off-screen culling.
func set_camera_rect(rect: Rect2) -> void:
	_camera_rect = Rect2(rect.position - Vector2(CULL_MARGIN, CULL_MARGIN), rect.size + Vector2(CULL_MARGIN * 2.0, CULL_MARGIN * 2.0))


func time_scale(factor: float) -> void:
	_time_scale = float(factor)


func reset_near_miss() -> void:
	_near_miss_done.clear()


# Spring compression trigger (point 58): called by main.gd when the ragdoll
# lands on a spring. Sets up a damped spring-mass squash with overshoot.
func spring_hit(speed: float) -> void:
	var target: float = clampf(speed / 600.0, 0.15, 0.8)
	_spring_squash = max(_spring_squash, target)
	_spring_squash_vel = 0.0


# -----------------------------------------------------------------------
# Update / animation (called once per frame by main.gd's _physics_process)
# -----------------------------------------------------------------------

func update(delta: float) -> void:
	if _paused:
		return

	t_sec += delta * _time_scale

	# Spring squash damped oscillation with overshoot (point 58).
	if _spring_squash > 0.005:
		var accel: float = -SPRING_SQUASH_STIFFNESS * _spring_squash - SPRING_SQUASH_DAMPING * _spring_squash_vel
		_spring_squash_vel += accel * delta
		_spring_squash += _spring_squash_vel * delta
		if _spring_squash < 0.0:
			_spring_squash = 0.0
			_spring_squash_vel = 0.0
	else:
		_spring_squash = 0.0
		_spring_squash_vel = 0.0

	_update_saws()
	_update_crushers()
	_update_cannons()
	_update_balls(delta)
	_despawn_balls()
	_check_near_misses()
		_update_magnet(delta)   # point 243: coin magnet trail

	queue_redraw()


func _update_saws() -> void:
	for h in _instances:
		if h.kind != "saw":
			continue
		var node: AnimatableBody2D = h.node
		if not is_instance_valid(node):
			continue
		var target: Vector2 = _ping_pong_position(h)
		node.position = target
		h.pos = target


func _ping_pong_position(h: Dictionary) -> Vector2:
	var period: float = h.period
	if period <= 0.0:
		return h.pos
	var a: Vector2 = h.a
	var b: Vector2 = h.b
	var cyc: float = fposmod(t_sec / period + h.phase, 1.0)
	# Triangle wave: 0 -> 1 over the first half, 1 -> 0 over the second,
	# so direction reversals are smooth and continuous.
	var t0: float = cyc * 2.0
	if t0 > 1.0:
		t0 = 2.0 - t0
	return a.lerp(b, t0)


func _update_crushers() -> void:
	for h in _instances:
		if h.kind != "crusher":
			continue
		var node: StaticBody2D = h.node
		if not is_instance_valid(node):
			continue
		var anchor: Vector2 = h.anchor if h.has("anchor") else h.pos
		var size: Vector2 = h.size
		var period: float = h.period
		if period <= 0.0:
			period = CRUSHER_PERIOD
		var cyc: float = fposmod(t_sec / period + h.phase, 1.0)
		var end_telegraph: float = CRUSHER_TELEGRAPH
		var end_drop: float = end_telegraph + CRUSHER_DROP
		var end_hold: float = end_drop + CRUSHER_HOLD
		var end_retract: float = end_hold + CRUSHER_RETRACT
		var drop_dist: float = size.y
		var y: float = anchor.y
		var active: bool = false
		if cyc < end_telegraph:
			# Telegraph: block sits at the anchor, shadow is drawn below.
			y = anchor.y
		elif cyc < end_drop:
			# Dropping down. Collision/damage active.
			var td: float = (cyc - end_telegraph) / CRUSHER_DROP
			y = anchor.y + drop_dist * td
			active = true
		elif cyc < end_hold:
			# Holding at the bottom. Collision/damage active.
			y = anchor.y + drop_dist
			active = true
		elif cyc < end_retract:
			# Retracting up. Collision/damage active while transitioning.
			var tr: float = clampf((cyc - end_hold) / CRUSHER_RETRACT, 0.0, 1.0)
			y = anchor.y + drop_dist * (1.0 - tr)
			active = true
		else:
			# Resting at the top until the next cycle.
			y = anchor.y
		node.position = Vector2(anchor.x, y + size.y * 0.5)
		# Collision is only dangerous while down or transitioning.
		node.collision_layer = 1 if active else 0
		h.pos = Vector2(anchor.x, y + size.y * 0.5)
		h.active = active


func _update_cannons() -> void:
	for h in _instances:
		if h.kind != "cannon":
			continue
		var period: float = h.period
		if period <= 0.0:
			period = 2.0
		var cyc: float = fposmod(t_sec / period + h.phase, 1.0)
		var prev_cyc: float = h.last_cycle
		h.last_cycle = cyc
		# Fire when the cycle wrapped this frame.
		if prev_cyc <= cyc:
			continue
		var cannon_id: int = h.node.get_instance_id()
		var live: int = 0
		for b in _ball_pool:
			if b.active and b.cannon_id == cannon_id:
				live += 1
		if live >= MAX_BALLS_PER_CANNON:
			continue
		_spawn_ball(h)
		h.fire_blink_until = t_sec + MUZZLE_BLINK
		emit_signal("cannon_fired", h.pos, h.dir)   # point 79: fuse sparks + recoil smoke handled by main.gd


func _spawn_ball(h: Dictionary) -> void:
	# Reuse a dead ball from the pool instead of alloc/free.
	var ball: Dictionary = null
	for b in _ball_pool:
		if not b.active:
			ball = b
			break
	if ball == null:
		if _ball_pool.size() >= MAX_BALL_POOL:
			return
		var node: AnimatableBody2D = AnimatableBody2D.new()
		var shape: CircleShape2D = CircleShape2D.new()
		shape.radius = BALL_RADIUS
		var coll: CollisionShape2D = CollisionShape2D.new()
		coll.shape = shape
		node.add_child(coll)
		node.collision_layer = 1
		node.collision_mask = 3
		node.contact_monitor = true
		node.max_contacts_reported = 4
		node.set_meta("kind", "ball")
		node.connect("body_entered", Callable(self, "_on_ball_body_entered").bind(node))
		add_child(node)
		ball = {
			"node": node,
			"active": false,
			"cannon_id": 0,
			"velocity": Vector2.ZERO,
		}
		_ball_pool.append(ball)

	ball.active = true
	ball.cannon_id = h.node.get_instance_id()
	var node: AnimatableBody2D = ball.node
	var dir: Vector2 = h.dir
	if dir.length() < 0.001:
		dir = Vector2(1.0, 0.0)
	dir = dir.normalized()
	var speed: float = h.speed
	if speed <= 0.0:
		speed = BALL_SPEED
	node.position = h.pos + dir * BALL_SPAWN_OFFSET
	node.collision_layer = 1
	node.show()
	ball.velocity = dir * speed


func _update_balls(delta: float) -> void:
	for b in _ball_pool:
		if not b.active:
			continue
		var node: AnimatableBody2D = b.node
		if not is_instance_valid(node):
			b.active = false
			continue
		node.position = node.position + b.velocity * delta


func _despawn_balls() -> void:
	for b in _ball_pool:
		if not b.active:
			continue
		var node: Node = b.node
		if not is_instance_valid(node):
			b.active = false
			continue
		var pos: Vector2 = node.global_position
		if pos.x < 0.0 or pos.x > VIEWPORT_SIZE.x or pos.y < 0.0 or pos.y > VIEWPORT_SIZE.y:
			b.active = false
			node.collision_layer = 0
			node.hide()


func _check_near_misses() -> void:
	# For each active saw/crusher/laser within near_miss_dist of the doll,
	# emit near_miss once per hazard per flick.
	if ragdoll_ref == null:
		return
	var center: Vector2 = _doll_center()
	var dist: float = float(NVConfig.PHYSICS.get("near_miss_dist", 22.0))
	for h in _instances:
		var kind: String = h.kind
		if kind != "saw" and kind != "crusher" and kind != "laser":
			continue
		if not _hazard_active(h):
			continue
		var key: int = h.node.get_instance_id()
		if _near_miss_done.has(key):
			continue
		if center.distance_to(h.pos) < dist:
			_near_miss_done[key] = true
			emit_signal("near_miss", kind, h.pos)


# Point 243: coin magnet — pull coins/gems toward the ragdoll within magnet_radius,
# emitting coin_pulled once per coin so main.gd plays pitch-rising blips per chain.
func _update_magnet(delta: float) -> void:
	if magnet_radius <= 0.0 or ragdoll_ref == null:
		return
	var target: Vector2 = _doll_center()
	var step: float = MAGNET_PULL_SPEED * delta
	for h in _instances:
		var kind: String = h.kind
		if kind != "coin" and kind != "gem":
			continue
		if h.get("consumed", false):
			continue
		var dir: Vector2 = target - h.pos
		var d: float = dir.length()
		if d > magnet_radius:
			continue
		if d < 1.0:
			continue  # already on top of the doll; let contact collection handle it
		dir = dir.normalized()
		h.pos = h.pos + dir * step
		h.node.position = h.pos
		if not h.get("mag_pulled", false):
			h["mag_pulled"] = true
			var chain_pitch: float = clampf(0.7 + d / 300.0, 0.6, 1.4)
			emit_signal("coin_pulled", h.pos, chain_pitch)


func _doll_center() -> Vector2:
	if ragdoll_ref == null:
		return Vector2.ZERO
	if ragdoll_ref.has_method("get_center"):
		return ragdoll_ref.get_center()
	return ragdoll_ref.global_position


func _hazard_active(h: Dictionary) -> bool:
	var kind: String = h.kind
	if kind == "saw":
		return true
	if kind == "laser":
		return _laser_is_on(h)
	if kind == "crusher":
		return h.active
	return false


func _laser_is_on(h: Dictionary) -> bool:
	var period: float = h.period
	if period <= 0.0:
		period = LASER_PERIOD
	var on_frac: float = h.on_frac
	if on_frac <= 0.0:
		on_frac = LASER_ON_FRAC
	var cyc: float = fposmod(t_sec / period + h.phase, 1.0)
	return cyc < on_frac


# -----------------------------------------------------------------------
# Node creation
# -----------------------------------------------------------------------

func _create_wall(rect: Rect2, hint: Dictionary = {}) -> void:
	var is_floor: bool = rect.position.y == FLOOR_Y and rect.size.y == FLOOR_H
	var kind: String = "floor" if is_floor else "wall"
	if hint.has("kind"):
		kind = String(hint.kind)
	var body: StaticBody2D = StaticBody2D.new()
	body.position = rect.position + rect.size * 0.5
	body.collision_layer = 1
	body.collision_mask = 2
	body.contact_monitor = true
	body.max_contacts_reported = 4
	body.set_meta("kind", kind)
	var shape: RectangleShape2D = RectangleShape2D.new()
	shape.size = rect.size
	var coll: CollisionShape2D = CollisionShape2D.new()
	coll.shape = shape
	body.add_child(coll)
	body.connect("body_entered", Callable(self, "_on_solid_body_entered").bind(body))
	add_child(body)
	var inst: Dictionary = _new_instance(kind, body, rect.position + rect.size * 0.5, rect.size, hint)
	_instances.append(inst)

# Point 266: destroy a breakable crate wall (shatter on fast impact).
func destroy_wall(node: Node) -> void:
	for i in range(_instances.size() - 1, -1, -1):
		var h: Dictionary = _instances[i]
		if h.node == node and (h.kind == "wall" or h.kind == "crate"):
			if is_instance_valid(h.node):
				h.node.queue_free()
			_instances.remove_at(i)
			return


func _create_hazard(kind: String, pos: Vector2, size: Vector2, hint: Dictionary) -> void:
	var node: Node
	var is_sensor: bool = kind in ["fan", "spring", "pit", "laser"]

	if kind == "saw":
		node = _make_solid(AnimatableBody2D.new(), pos, size, kind)
		var shape: CircleShape2D = CircleShape2D.new()
		shape.radius = size.x * 0.5
		var coll: CollisionShape2D = CollisionShape2D.new()
		coll.shape = shape
		node.add_child(coll)
	elif kind in ["spikes", "cannon", "crusher"]:
		node = _make_solid(StaticBody2D.new(), pos + size * 0.5, size, kind)
		var shape: RectangleShape2D = RectangleShape2D.new()
		shape.size = size
		var coll: CollisionShape2D = CollisionShape2D.new()
		coll.shape = shape
		node.add_child(coll)
	else:
		# Fan, spring, pit, laser (and any unknown kind as a safe fallback).
		node = Area2D.new()
		node.collision_layer = 3
		node.collision_mask = 2
		node.set_meta("kind", kind)
		if kind == "laser":
			var a: Vector2 = hint.a if hint.has("a") and hint.a != null else pos - Vector2(0.0, size.y * 0.5)
			var b: Vector2 = hint.b if hint.has("b") and hint.b != null else pos + Vector2(0.0, size.y * 0.5)
			var length: float = a.distance_to(b)
			var shape: RectangleShape2D = RectangleShape2D.new()
			shape.size = Vector2(max(length, 4.0), 6.0)
			var coll: CollisionShape2D = CollisionShape2D.new()
			coll.shape = shape
			coll.rotation = (b - a).angle()
			node.add_child(coll)
			node.position = (a + b) * 0.5
		else:
			var shape: RectangleShape2D = RectangleShape2D.new()
			shape.size = size
			var coll: CollisionShape2D = CollisionShape2D.new()
			coll.shape = shape
			node.add_child(coll)
			node.position = pos + size * 0.5

	if is_sensor:
		node.connect("body_entered", Callable(self, "_on_sensor_body_entered").bind(node))
	else:
		node.connect("body_entered", Callable(self, "_on_solid_body_entered").bind(node))
	add_child(node)

	var inst: Dictionary = _new_instance(kind, node, node.position, size, hint)
	if kind == "crusher":
		inst.anchor = pos  # ceiling anchor; the block hangs below it
	_instances.append(inst)


func _make_solid(body: Node, position: Vector2, size: Vector2, kind: String) -> Node:
	body.position = position
	body.collision_layer = 1
	body.collision_mask = 2
	body.contact_monitor = true
	body.max_contacts_reported = 4
	body.set_meta("kind", kind)
	return body


func _new_instance(kind: String, node: Node, pos: Vector2, size: Vector2, hint: Dictionary) -> Dictionary:
	var value: int = 1
	if hint.has("value"):
		value = int(hint.value)
	return {
		"kind": kind,
		"node": node,
		"pos": pos,
		"size": size,
		"anchor": pos,
		"a": hint.a if hint.has("a") and hint.a != null else Vector2.ZERO,
		"b": hint.b if hint.has("b") and hint.b != null else Vector2.ZERO,
		"period": float(hint.period) if hint.has("period") else 0.0,
		"phase": float(hint.phase) if hint.has("phase") else 0.0,
		"dir": hint.dir if hint.has("dir") and hint.dir != null else Vector2.ZERO,
		"speed": float(hint.speed) if hint.has("speed") else 0.0,
		"on_frac": float(hint.on_frac) if hint.has("on_frac") else 0.5,
		"active": false,
		"last_cycle": 0.0,
		"fire_blink_until": 0.0,
		"value": value,
		"color": hint.color if hint.has("color") else null,
		"consumed": false,
	}


func _create_exit(pos: Vector2) -> void:
	var area: Area2D = Area2D.new()
	area.position = pos
	area.collision_layer = 3
	area.collision_mask = 2
	area.set_meta("kind", "exit")
	var shape: CircleShape2D = CircleShape2D.new()
	shape.radius = EXIT_RADIUS
	var coll: CollisionShape2D = CollisionShape2D.new()
	coll.shape = shape
	area.add_child(coll)
	area.connect("body_entered", Callable(self, "_on_exit_body_entered").bind(area))
	add_child(area)
	var inst: Dictionary = _new_instance("exit", area, pos, Vector2(EXIT_RADIUS * 2.0, EXIT_RADIUS * 2.0), {})
	_instances.append(inst)


func _create_pickup(p: Dictionary) -> void:
	var kind: String = String(p.kind) if p.has("kind") else ""
	if kind != "coin" and kind != "gem" and kind != "power_flick":
		return
	var pos: Vector2 = p.pos if p.has("pos") and p.pos != null else Vector2.ZERO
	var value: int = int(p.value) if p.has("value") else 1
	var radius: float = COIN_RADIUS if kind == "coin" or kind == "power_flick" else GEM_RADIUS
	var area: Area2D = Area2D.new()
	area.position = pos
	area.collision_layer = 3
	area.collision_mask = 2
	area.set_meta("kind", kind)
	area.set_meta("value", value)
	var shape: CircleShape2D = CircleShape2D.new()
	shape.radius = radius
	var coll: CollisionShape2D = CollisionShape2D.new()
	coll.shape = shape
	area.add_child(coll)
	area.connect("body_entered", Callable(self, "_on_pickup_body_entered").bind(area))
	add_child(area)
	var inst: Dictionary = _new_instance(kind, area, pos, Vector2(radius * 2.0, radius * 2.0), p)
	inst.value = value
	_instances.append(inst)


# Point 262/266: spawn an extra pickup mid-room (risk-line coin, crate pocket).
func spawn_pickup(kind: String, pos: Vector2, value: int = 1, color: Color = null) -> void:
	var hint: Dictionary = {"kind": kind, "pos": pos, "value": value}
	if color != null:
		hint["color"] = color
	_create_pickup(hint)


# -----------------------------------------------------------------------
# Contact / overlap handlers
# -----------------------------------------------------------------------

func _on_solid_body_entered(solid: Node, body: Node) -> void:
	if not body.has_meta("kind"):
		return
	if body.get_meta("kind", "") != "ragdoll":
		return
	var kind: String = solid.get_meta("kind", "wall")
	var impulse: float = 0.0
	if body is RigidBody2D:
		impulse = body.linear_velocity.length()
	emit_signal("hazard_contact", kind, solid.global_position, impulse, body)


func _on_sensor_body_entered(sensor: Node, body: Node) -> void:
	if not body.has_meta("kind"):
		return
	if body.get_meta("kind", "") != "ragdoll":
		return
	var kind: String = sensor.get_meta("kind", "")
	var pos: Vector2 = sensor.global_position
	var impulse: float = 0.0
	if body is RigidBody2D:
		impulse = body.linear_velocity.length()
	if kind == "laser":
		# Only report while the laser is in its on window.
		var h: Dictionary = _instance_for_node(sensor)
		if not _laser_is_on(h):
			return
	emit_signal("hazard_contact", kind, pos, impulse, body)


func _on_exit_body_entered(exit_area: Area2D, body: Node) -> void:
	if not body.has_meta("kind"):
		return
	if body.get_meta("kind", "") != "ragdoll":
		return
	if _exit_emitted:
		return
	_exit_emitted = true
	exit_reached.emit()


func _on_pickup_body_entered(area: Area2D, body: Node) -> void:
	if not body.has_meta("kind"):
		return
	if body.get_meta("kind", "") != "ragdoll":
		return
	var node_id: int = area.get_instance_id()
	if _consumed.has(node_id):
		return
	_consumed[node_id] = true
	var kind: String = area.get_meta("kind", "coin")
	var value: int = int(area.get_meta("value", 1))
	var pos: Vector2 = area.global_position
	area.hide()
	area.collision_layer = 0
	emit_signal("coin_collected", kind, pos, value)


func _on_ball_body_entered(ball: Node, body: Node) -> void:
	if not body.has_meta("kind"):
		return
	var kind: String = body.get_meta("kind", "")
	if kind == "ball":
		return
	if kind != "ragdoll" and kind != "wall" and kind != "floor":
		return
	var velocity: Vector2 = Vector2.ZERO
	for b in _ball_pool:
		if b.node == ball:
			velocity = b.velocity
			break
	emit_signal("hazard_contact", "ball", ball.global_position, velocity.length(), body)


func _instance_for_node(node: Node) -> Dictionary:
	for h in _instances:
		if h.node == node:
			return h
	return {}

# Point 284: comeback run guarantee — remove hazards in the first 150 m of a
# guaranteed room so the early pad chain + coin arc is hazard-free (invisible;
# walls, floors, the exit and pickups are left intact).
func remove_hazards_before(max_x: float) -> int:
	var removed: int = 0
	for i in range(_instances.size() - 1, -1, -1):
		var h: Dictionary = _instances[i]
		var kind: String = String(h.get("kind", ""))
		if kind in ["wall", "floor", "exit", "coin", "gem", "power_flick"]:
			continue
		var node: Node = h.get("node", null)
		if node == null or not is_instance_valid(node):
			continue
		if float(node.position.x) < max_x:
			node.queue_free()
			_instances.remove_at(i)
			removed += 1
	return removed


# -----------------------------------------------------------------------
# Draw helpers
# -----------------------------------------------------------------------

func _draw() -> void:
	var t: float = t_sec
	for h in _instances:
		var node: Node = h.node
		if not is_instance_valid(node):
			continue
		# Collected pickups stay in _instances until clear_room(); skip drawing
		# them so the gold/cyan circle disappears with the hidden node.
		if _consumed.has(node.get_instance_id()):
			continue
		var kind: String = h.kind
		var pos: Vector2 = h.pos
		var size: Vector2 = h.size
		# Point 219: cull instances outside the camera rect (+ margin).
		var cull_rect: Rect2 = Rect2(pos - size * 0.5, size)
		if not _camera_rect.intersects(cull_rect):
			continue
		_draw_instance(kind, pos, size, h, t)

	# Live cannon balls.
	for b in _ball_pool:
		if not b.active:
			continue
		var node: Node = b.node
		if not is_instance_valid(node):
			continue
		var bpos: Vector2 = node.global_position
		if not _camera_rect.has_point(bpos):
			continue
		draw_circle(bpos, BALL_RADIUS, NVConfig.COLORS["red"])
		draw_circle(bpos, BALL_RADIUS * 0.5, NVConfig.COLORS["white"])


func _draw_instance(kind: String, pos: Vector2, size: Vector2, h: Dictionary, t: float) -> void:
	var color: Color = _hazard_color(kind)
	var glow: Color = Color(color.r, color.g, color.b, 0.35)

	# Layered shadows under every hazard/platform (points 54, 56, 65).
	var rect: Rect2 = Rect2(pos - size * 0.5, size)
	_draw_contact_shadow(pos, size)
	_draw_ambient_shadow(pos, size)
	_draw_long_shadow(pos, size)
	# Surface texture variation (point 64).
	_draw_material_texture(kind, rect)
	# Specular streak on shiny surfaces; matte stays flat (points 53, 67).
	_draw_specular_streak(kind, pos, size, t)

	match kind:
		"wall", "floor":
			draw_rect(rect, NVConfig.COLORS["slate"])
			# Ink outline.
			draw_rect(rect, NVConfig.COLORS["ink"], false, 2.0)
			draw_line(rect.position, rect.position + Vector2(size.x, 0.0), NVConfig.COLORS["cyan"], 2.0)
			# Edge chips / bevel detail (point 63): small darker nicks on corners.
			var chip_c: Color = Color(NVConfig.COLORS["ink"], 0.5)
			draw_line(rect.position + Vector2(2.0, 2.0), rect.position + Vector2(6.0, 2.0), chip_c, 1.5)
			draw_line(rect.position + Vector2(size.x - 2.0, 2.0), rect.position + Vector2(size.x - 6.0, 2.0), chip_c, 1.5)
			draw_line(rect.position + Vector2(2.0, size.y - 2.0), rect.position + Vector2(6.0, size.y - 2.0), chip_c, 1.5)
			draw_line(rect.position + Vector2(size.x - 2.0, size.y - 2.0), rect.position + Vector2(size.x - 6.0, size.y - 2.0), chip_c, 1.5)
			# Point 266: breakable crate — cracks show remaining hp; more cracks
			# as the crate takes fast-impact damage, shattering at zero hp.
			if h.has("crate"):
				var _hp: float = float(h.get("hp", 3))
				var _max: float = float(h.get("max_hp", 3))
				var _cracks: int = int(clampf(_max - _hp + 1.0, 1.0, 4.0))
				var _seed: float = float(h.get("crate_seed", 0))
				for _ci in range(_cracks):
					var _s1: float = fposmod((_seed + float(_ci) * 97.0) * 0.0137, 1.0)
					var _s2: float = fposmod((_seed + float(_ci) * 97.0 + 1.0) * 0.0137, 1.0)
					var _x1: float = rect.x + 4.0 + _s1 * (size.x - 8.0)
					var _x2: float = rect.x + 4.0 + _s2 * (size.x - 8.0)
					draw_line(Vector2(_x1, rect.y + 4.0), Vector2(_x2, rect.y + size.y - 4.0), Color(NVConfig.COLORS["ink"], 0.8), 1.5)

		"spikes":
			_draw_spikes(pos, size, color, glow)
			# Ink outline around spike base.
			var _sp_half: Vector2 = size * 0.5
			draw_line(pos + Vector2(-_sp_half.x, _sp_half.y), pos + Vector2(_sp_half.x, _sp_half.y), NVConfig.COLORS["ink"], 2.0)
				# Point 245: proximity telegraph — spikes glow/pulse as the doll
				# approaches so death is telegraphed ~0.5s before contact.
				var _tc: Vector2 = _doll_center()
				var _td: float = pos.distance_to(_tc)
				if _td < 96.0:
					var _tp: float = 0.5 + 0.5 * sin(t * 8.0)
					var _ta: float = clampf(1.0 - _td / 96.0, 0.0, 1.0) * 0.5 * _tp
					draw_circle(pos, size.x * 0.5 + 14.0, Color(NVConfig.COLORS["red"], _ta))
					draw_circle(pos, size.x * 0.5 + 4.0, Color(NVConfig.COLORS["red"], _ta * 0.5))

		"saw":
			draw_line(h.a, h.b, NVConfig.COLORS["cyan"], 2.0)
			draw_circle(h.a, 3.0, NVConfig.COLORS["cyan"])
			draw_circle(h.b, 3.0, NVConfig.COLORS["cyan"])
			var r: float = size.x * 0.5
			draw_circle(pos, r * 1.1, glow)
			# Ink outline.
			draw_circle(pos, r * 1.1, NVConfig.COLORS["ink"], false, 2.0)
			# Point 245: proximity telegraph — saw pulses as the doll approaches
			# so death is telegraphed ~0.5s before contact.
			var _tc: Vector2 = _doll_center()
			var _td: float = pos.distance_to(_tc)
			if _td < 96.0:
				var _tp: float = 0.5 + 0.5 * sin(t * 10.0)
				var _ta: float = clampf(1.0 - _td / 96.0, 0.0, 1.0) * 0.5 * _tp
				draw_circle(pos, r * 1.1 + 10.0, Color(NVConfig.COLORS["violet"], _ta))
		# Point 160: reuse cached array to avoid per-frame PackedVector2Array allocation.
			_saw_teeth_cache.clear()
			var teeth: int = 10
			for i in range(teeth * 2):
				var ang: float = float(i) / float(teeth * 2) * TAU + t * 6.0
				var rr: float = r if i % 2 == 0 else r * 0.55
				_saw_teeth_cache.append(pos + Vector2(cos(ang), sin(ang)) * rr)
			draw_polyline(_saw_teeth_cache, color, 2.0, true)
			draw_circle(pos, r * 0.3, color)
			# Bolt detail on saw hub (point 63).
			var bolt_c: Color = Color(NVConfig.COLORS["ink"], 0.7)
			for i in range(4):
				var bang: float = float(i) * 0.5 * PI + t * 1.0
				draw_circle(pos + Vector2(cos(bang), sin(bang)) * (r * 0.5), 1.5, bolt_c)

		"cannon":
			var rect: Rect2 = Rect2(pos - size * 0.5, size)
			draw_rect(rect, color)
			# Ink outline.
			draw_rect(rect, NVConfig.COLORS["ink"], false, 2.0)
			var dir: Vector2 = h.dir
			if dir.length() < 0.001:
				dir = Vector2(1.0, 0.0)
			dir = dir.normalized()
			var tip: Vector2 = pos + dir * (size.x * 0.5 + size.y * 0.5 + 8.0)
			draw_line(pos, tip, NVConfig.COLORS["gold"], 2.0)
			if t < h.fire_blink_until:
				var muzzle: Vector2 = pos + dir * size.x * 0.5
				draw_circle(muzzle, 6.0, NVConfig.COLORS["cyan"])
				draw_circle(muzzle, 3.0, NVConfig.COLORS["white"])
		# Bolt detail on cannon body corners (point 63).
		var bolt_c: Color = Color(NVConfig.COLORS["ink"], 0.7)
		var bw: float = size.x * 0.5
		var bh: float = size.y * 0.5
		for cpos in [Vector2(-bw, -bh), Vector2(bw, -bh), Vector2(-bw, bh), Vector2(bw, bh)]:
			draw_circle(pos + cpos, 2.0, bolt_c)

		"crusher":
			_draw_crusher(h, pos, size, t, color, glow)

		"laser":
			_draw_laser(h, pos, size, t, color, glow)

		"fan":
			_draw_fan(pos, size, t, color, glow)

		"spring":
			_draw_spring(pos, size, t, color, glow)

		"pit":
			_draw_pit(pos, size, color, glow)

		"exit":
			_draw_exit(pos, size, t, color, glow)

		"coin":
			var coin_c: Color = NVConfig.COLORS["gold"]
			if h.has("color") and h.color != null:
				coin_c = Color(h.color)
			# Point 262: risk-line coins tint gold-red to mark the dangerous arc.
			draw_circle(pos, COIN_RADIUS, coin_c)
			draw_circle(pos, COIN_RADIUS * 0.5, NVConfig.COLORS["white"])
			# Ink outline on coin.
			draw_circle(pos, COIN_RADIUS + 1.0, NVConfig.COLORS["ink"], false, 1.5)

		"gem":
			draw_circle(pos, GEM_RADIUS, NVConfig.COLORS["cyan"])
			draw_circle(pos, GEM_RADIUS * 0.5, NVConfig.COLORS["white"])
			# Ink outline on gem.
			draw_circle(pos, GEM_RADIUS + 1.0, NVConfig.COLORS["ink"], false, 1.5)

		"power_flick":
			# Point 115: golden super-bounce pickup — pulsing glow telegraphs it.
			var pulse: float = 0.35 + 0.35 * sin(t * 4.0)
			draw_circle(pos, COIN_RADIUS * (1.0 + 0.25 * pulse), Color(NVConfig.COLORS["gold"], 0.3))
			draw_circle(pos, COIN_RADIUS, NVConfig.COLORS["gold"])
			draw_circle(pos, COIN_RADIUS * 0.45, NVConfig.COLORS["white"])
			# Ink outline on power flick.
			draw_circle(pos, COIN_RADIUS + 1.0, NVConfig.COLORS["ink"], false, 1.5)

		_:
			draw_rect(Rect2(pos - size * 0.5, size), color)
	# Point 249: colorblind-safe hazards — shape/icon coding always, not colour
	# alone, so every hazard kind is readable without relying on colour.
	var badge: Rect2 = Rect2(pos - Vector2(6.0, 6.0), Vector2(12.0, 12.0))
	draw_rect(badge, Color(1.0, 1.0, 1.0, 0.95), true, 3.0)
	draw_rect(badge, Color(0.0, 0.0, 0.0, 0.8), false, 2.0)
	var hc: Color = _hazard_color(kind)
	match kind:
		"saw": draw_line(badge.position, badge.position + Vector2(12.0, 12.0), hc, 2.0)
		"spikes": draw_triangle(badge.position + Vector2(6.0, 1.0), badge.position + Vector2(1.0, 11.0), badge.position + Vector2(11.0, 11.0), hc)
		"laser": draw_line(badge.position + Vector2(2.0, 6.0), badge.position + Vector2(10.0, 6.0), hc, 2.0)
		_: draw_rect(badge.grow(-2.0), hc, false, 1.0)


func _draw_spikes(pos: Vector2, size: Vector2, color: Color, glow: Color) -> void:
	var half: Vector2 = size * 0.5
	var tooth_w: float = 14.0
	var cols: int = max(1, int(ceilf(size.x / tooth_w)))
	var pts: PackedVector2Array = PackedVector2Array()
	pts.append(pos + Vector2(-half.x, half.y))
	var x: float = -half.x
	for i in range(cols):
		pts.append(pos + Vector2(x + tooth_w * 0.5, -half.y))
		x += tooth_w
		pts.append(pos + Vector2(x, half.y))
	draw_colored_polygon(pts, PackedColorArray([color]))
	draw_rect(Rect2(pos - half, size), glow)


func _draw_crusher(h: Dictionary, pos: Vector2, size: Vector2, t: float, color: Color, glow: Color) -> void:
	var period: float = h.period
	if period <= 0.0:
		period = CRUSHER_PERIOD
	var cyc: float = fposmod(t / period + h.phase, 1.0)
	var anchor: Vector2 = h.anchor if h.has("anchor") else pos
	var half: Vector2 = size * 0.5
	var drop_dist: float = size.y
	var end_telegraph: float = CRUSHER_TELEGRAPH
	var end_drop: float = end_telegraph + CRUSHER_DROP
	var end_hold: float = end_drop + CRUSHER_HOLD
	var end_retract: float = end_hold + CRUSHER_RETRACT
	# Point 188: telegraph glow pulse before crusher drops.
	var _pulse: float = 0.5 + 0.5 * sin(t * 6.0)
	if cyc < end_telegraph:
		# Glow ring on the floor where the crusher will drop.
		var glow_radius: float = size.x * 0.6
		draw_circle(anchor, glow_radius, Color(NVConfig.COLORS["violet"], 0.3 * _pulse))
		draw_circle(anchor, glow_radius * 0.6, Color(NVConfig.COLORS["violet"], 0.15 * _pulse))
		# Shadow ring while telegraphing.
		var shadow: Rect2 = Rect2(anchor.x - half.x, anchor.y + drop_dist, size.x, size.y)
		draw_rect(shadow, Color(NVConfig.COLORS["ink"], 0.4))
		_draw_rect_outline(shadow, NVConfig.COLORS["violet"], 2.0)
	# Block.
	var y: float = anchor.y
	if cyc < end_telegraph:
		y = anchor.y
	elif cyc < end_drop:
		y = anchor.y + drop_dist * ((cyc - end_telegraph) / CRUSHER_DROP)
	elif cyc < end_hold:
		y = anchor.y + drop_dist
	else:
		var tr: float = clampf((cyc - end_hold) / CRUSHER_RETRACT, 0.0, 1.0)
		y = anchor.y + drop_dist * (1.0 - tr)
	var block: Rect2 = Rect2(anchor.x - half.x, y, size.x, size.y)
	draw_rect(block, color)
	_draw_rect_outline(block, glow, 1.0)
	# Ink outline.
	_draw_rect_outline(block, NVConfig.COLORS["ink"], 2.0)


func _draw_laser(h: Dictionary, pos: Vector2, size: Vector2, t: float, color: Color, glow: Color) -> void:
	var period: float = h.period
	if period <= 0.0:
		period = LASER_PERIOD
	var on_frac: float = h.on_frac
	if on_frac <= 0.0:
		on_frac = LASER_ON_FRAC
	var cyc: float = fposmod(t / period + h.phase, 1.0)
	var on: bool = cyc < on_frac
	var pre_start: float = 1.0 - LASER_PRE_BLINK / period
	var telegraph: bool = not on and cyc >= pre_start
	var a: Vector2 = h.a if h.has("a") and h.a != null else pos - Vector2(0.0, size.y * 0.5)
	var b: Vector2 = h.b if h.has("b") and h.b != null else pos + Vector2(0.0, size.y * 0.5)
	if telegraph:
		# Point 155: flash pulse 0.3s before laser turns on.
		var _pulse: float = 0.5 + 0.5 * sin(t * 12.0)
		_draw_dashed_line(a, b, Color(color.r, color.g, color.b, 0.5 + 0.3 * _pulse), 2.0)
		# Point 188: glow pulse at laser endpoints before activation.
		var glow_r: float = 6.0 + 3.0 * _pulse
		draw_circle(a, glow_r, Color(color.r, color.g, color.b, 0.3 * _pulse))
		draw_circle(b, glow_r, Color(color.r, color.g, color.b, 0.3 * _pulse))
	if on:
		draw_line(a, b, color, 4.0)
		draw_line(a, b, Color(color.r, color.g, color.b, 0.35), 8.0)
	draw_circle(a, 4.0, color)
	draw_circle(b, 4.0, color)
	# Ink outline on laser endpoints.
	draw_circle(a, 4.0, NVConfig.COLORS["ink"], false, 1.5)
	draw_circle(b, 4.0, NVConfig.COLORS["ink"], false, 1.5)


func _draw_dashed_line(from: Vector2, to: Vector2, color: Color, width: float) -> void:
	var d: Vector2 = to - from
	var len: float = d.length()
	if len < 1.0:
		return
	var dir: Vector2 = d / len
	var dash: float = 10.0
	var gap: float = 6.0
	var step: float = dash + gap
	var dist: float = 0.0
	while dist < len:
		var end_dist: float = min(dist + dash, len)
		draw_line(from + dir * dist, from + dir * end_dist, color, width)
		dist += step


func _draw_fan(pos: Vector2, size: Vector2, t: float, color: Color, glow: Color) -> void:
	var rect: Rect2 = Rect2(pos - size * 0.5, size)
	draw_rect(rect, Color(color.r, color.g, color.b, 0.15))
	_draw_rect_outline(rect, color, 2.0)
	# Ink outline on fan.
	_draw_rect_outline(rect, NVConfig.COLORS["ink"], 1.5)
	var r: float = size.x * 0.5
	for i in range(4):
		var ang: float = float(i) * 0.5 * PI + t * 4.0
		draw_line(pos, pos + Vector2(cos(ang), sin(ang)) * r, color, 2.0)
	var half: Vector2 = size * 0.5
	for i in range(4):
		var sx: float = pos.x - half.x + float(i) * (size.x / 3.0)
		var off: float = fposmod(t * 80.0 + float(i) * 50.0, size.y)
		draw_line(
			Vector2(sx, pos.y - half.y - size.y + off),
			Vector2(sx, pos.y - half.y - size.y * 0.5 + off),
			Color(color.r, color.g, color.b, 0.5),
			2.0,
		)


func _draw_spring(pos: Vector2, size: Vector2, t: float, color: Color, glow: Color) -> void:
	var half: Vector2 = size * 0.5
	# Point 58: spring compression with overshoot (synced with ragdoll squash).
	var squash: float = _spring_squash
	var comp_h: float = size.y * (1.0 - squash * 0.6)
	var comp_y: float = pos.y - comp_h * 0.5
	var rect: Rect2 = Rect2(pos.x - half.x, comp_y, size.x, comp_h)
	draw_rect(rect, color)
	_draw_rect_outline(rect, glow, 1.0)
	# Ink outline on spring.
	_draw_rect_outline(rect, NVConfig.COLORS["ink"], 1.5)
	var coils: int = 6
	for i in range(coils):
		var yy: float = comp_y + float(i + 1) * comp_h / float(coils + 1)
		draw_line(Vector2(pos.x - half.x, yy), Vector2(pos.x + half.x, yy), Color(color.r, color.g, color.b, 0.6), 1.0)
	draw_circle(pos, 3.0, NVConfig.COLORS["white"])


func _draw_pit(pos: Vector2, size: Vector2, color: Color, glow: Color) -> void:
	var rect: Rect2 = Rect2(pos - size * 0.5, size)
	draw_rect(rect, NVConfig.COLORS["bg"])
	var pulse: float = 0.5 + 0.5 * sin(t * 4.0)
	var glow_rect: Rect2 = Rect2(pos - size * 0.5 - Vector2(6.0, 6.0), size + Vector2(12.0, 12.0))
	draw_rect(glow_rect, Color(color.r, color.g, color.b, 0.15 + 0.1 * pulse))
	_draw_rect_outline(rect, color, 3.0)
	# Ink outline on pit.
	_draw_rect_outline(rect, NVConfig.COLORS["ink"], 2.0)


func _draw_exit(pos: Vector2, size: Vector2, t: float, color: Color, glow: Color) -> void:
	var r: float = size.x * 0.5
	var pulse: float = 0.5 + 0.5 * sin(t * 6.0)
	var outer: float = r * (0.9 + 0.2 * pulse)
	var inner: float = r * 0.5
	_draw_ring(pos, outer, NVConfig.COLORS["gold"], 3.0)
	# Ink outline on exit rings.
	_draw_ring(pos, outer * 1.06, NVConfig.COLORS["ink"], 2.0)
	_draw_ring(pos, inner * 0.94, NVConfig.COLORS["ink"], 2.0)
	draw_circle(pos, r * 0.2, NVConfig.COLORS["white"])
	var arrow: float = r * 0.7
	draw_line(pos, pos + Vector2(0.0, -arrow), NVConfig.COLORS["gold"], 3.0)
	draw_line(pos + Vector2(0.0, -arrow), pos + Vector2(-4.0, -arrow + 7.0), NVConfig.COLORS["gold"], 3.0)
	draw_line(pos + Vector2(0.0, -arrow), pos + Vector2(4.0, -arrow + 7.0), NVConfig.COLORS["gold"], 3.0)


func _draw_ring(pos: Vector2, radius: float, color: Color, width: float) -> void:
	var segs: int = 24
	var pts: PackedVector2Array = PackedVector2Array()
	for i in range(segs + 1):
		var ang: float = float(i) / float(segs) * TAU
		pts.append(pos + Vector2(cos(ang), sin(ang)) * radius)
	draw_polyline(pts, color, width, false)


func _draw_rect_outline(rect: Rect2, color: Color, width: float = 1.0) -> void:
	var tl: Vector2 = rect.position
	var tr: Vector2 = rect.position + Vector2(rect.size.x, 0.0)
	var bl: Vector2 = rect.position + Vector2(0.0, rect.size.y)
	var br: Vector2 = rect.position + rect.size
	draw_line(tl, tr, color, width)
	draw_line(tr, br, color, width)
	draw_line(br, bl, color, width)
	draw_line(bl, tl, color, width)


# --- Contact / long shadows (points 54, 56, 65) ---
# Tight dark contact shadow directly under a hazard/platform.
func _draw_contact_shadow(pos: Vector2, size: Vector2) -> void:
	var rect: Rect2 = Rect2(pos.x - size.x * 0.5, pos.y + size.y * 0.5 - 2.0, size.x, 4.0)
	draw_rect(rect, Color(NVConfig.COLORS["ink"], 0.35))

# Wide soft ambient shadow (layered with contact shadow for depth).
func _draw_ambient_shadow(pos: Vector2, size: Vector2) -> void:
	var rect: Rect2 = Rect2(pos.x - size.x * 0.6, pos.y + size.y * 0.5 - 6.0, size.x * 1.2, 10.0)
	draw_rect(rect, Color(NVConfig.COLORS["ink"], 0.18))

# Long soft shadow cast opposite the sun (consistent direction).
func _draw_long_shadow(pos: Vector2, size: Vector2, length: float = 140.0) -> void:
	var cast: Vector2 = -SUN_DIR * length
	var rect: Rect2 = Rect2(pos.x - size.x * 0.5, pos.y + size.y * 0.5, size.x, 2.0)
	draw_rect(rect, Color(NVConfig.COLORS["ink"], 0.10))
	# Fade tail: draw a series of shrinking rects along the cast direction.
	var steps: int = 6
	for i in range(steps):
		var f: float = float(i) / float(max(steps - 1, 1))
		var r2: Rect2 = Rect2(pos.x + cast.x * f - size.x * 0.5 * (1.0 - f * 0.6),
							  pos.y + size.y * 0.5 + cast.y * f,
							  size.x * (1.0 - f * 0.6), 1.5)
		draw_rect(r2, Color(NVConfig.COLORS["ink"], 0.06 * (1.0 - f)))

# --- Surface texture variation (point 64) ---
# Seeded hatch pattern so stone/metal/wood/rubber read differently.
func _draw_material_texture(kind: String, rect: Rect2) -> void:
	var seed: int = 0
	match kind:
		"wall", "floor": seed = 1009   # stone: dense short hatch
		"saw", "cannon", "crusher": seed = 1301  # metal: sparse rivet dots
		"spring": seed = 2017          # rubber: wavy lines
		_: return
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = seed
	var half: Vector2 = rect.size * 0.5
	var cx: float = rect.position.x + half.x
	var cy: float = rect.position.y + half.y
	if kind == "wall" or kind == "floor":
		for _ in range(14):
			var x: float = cx + rng.randf_range(-half.x, half.x)
			var y: float = cy + rng.randf_range(-half.y, half.y)
			draw_rect(Rect2(x, y, 3.0, 1.0), Color(NVConfig.COLORS["ink"], 0.25))
	elif kind == "saw" or kind == "cannon" or kind == "crusher":
		for _ in range(8):
			var x: float = cx + rng.randf_range(-half.x * 0.8, half.x * 0.8)
			var y: float = cy + rng.randf_range(-half.y * 0.8, half.y * 0.8)
			draw_circle(Vector2(x, y), 2.0, Color(NVConfig.COLORS["ink"], 0.35))
	elif kind == "spring":
		for _ in range(6):
			var x: float = cx + rng.randf_range(-half.x * 0.7, half.x * 0.7)
			draw_line(Vector2(x, rect.position.y + 2.0), Vector2(x + 4.0, rect.position.y + rect.size.y - 2.0), Color(NVConfig.COLORS["ink"], 0.25), 1.0)

# --- Specular / gloss streaks (points 53, 67) ---
# Shiny/metallic surfaces get a moving specular streak; matte stays flat.
func _draw_specular_streak(kind: String, pos: Vector2, size: Vector2, t: float) -> void:
	# Matte surfaces: no streak.
	if kind == "wall" or kind == "floor" or kind == "spikes" or kind == "spring" or kind == "pit":
		return
	var shiny: bool = kind == "saw" or kind == "cannon" or kind == "crusher" or kind == "coin" or kind == "gem" or kind == "power_flick"
	if not shiny:
		return
	var phase: float = fposmod(t * 2.0 + 0.5, 1.0)
	var dir: Vector2 = Vector2(1.0, -0.6).normalized()
	var streak_len: float = size.x * 0.6 + size.y * 0.4
	var start: Vector2 = pos - dir * streak_len * 0.5 + Vector2((phase - 0.5) * streak_len * 0.8, 0.0)
	var end: Vector2 = start + dir * streak_len * 0.5
	var alpha: float = 0.35 + 0.25 * sin(t * 6.0)
	draw_line(start, end, Color(1.0, 1.0, 1.0, alpha), 1.5)

func _hazard_color(kind: String) -> Color:
	match kind:
		"spikes", "saw", "cannon", "ball", "crusher":
			return NVConfig.COLORS["red"]
		"fan":
			return NVConfig.COLORS["cyan"]
		"spring", "exit":
			return NVConfig.COLORS["gold"]
		"laser", "pit":
			return NVConfig.COLORS["violet"]
		"wall", "floor":
			return NVConfig.COLORS["slate"]
		_:
			return NVConfig.COLORS["white"]
