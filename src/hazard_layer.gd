extends Node2D
class_name NVHazardLayer
## RAGDOLL RICOCHET — world agent.
## Turns a room dict into nodes, animates them, draws them, reports contacts.
## Parent: world node. z_index below FX, above background.
## Collision: solids layer 1 mask 2; sensors layer 3 mask 2 (detect ragdoll layer 2).

signal hazard_contact(kind: String, pos: Vector2, impulse: float, other: Node)
signal near_miss(kind: String, pos: Vector2)
signal coin_collected(kind: String, pos: Vector2, value: int)
signal exit_reached()

# Palette (locked, mirrors config).
const HAZARD_COLORS: Dictionary = {
	"spikes": Color("#FF3B5C"),
	"saw": Color("#FF3B5C"),
	"cannon": Color("#FF3B5C"),
	"ball": Color("#FF3B5C"),
	"fan": Color("#35E8FF"),
	"spring": Color("#FFD24A"),
	"crusher": Color("#FF3B5C"),
	"laser": Color("#9B5CFF"),
	"pit": Color("#9B5CFF"),
	"exit": Color("#FFD24A"),
	"wall": Color("#2A2F4A"),
}

const HAZARD_ORDER: Array[String] = ["spikes", "saw", "cannon", "ball", "fan", "spring", "crusher", "laser", "pit", "wall", "exit"]

# Caps per contract §hazard_layer.gd.
const CAP_BALLS: int = 16
const CAP_SAWS: int = 4
const CAP_CANNONS: int = 4
const CAP_CRUSHERS: int = 3
const CAP_LASERS: int = 3

# Cannon ball speed.
const BALL_SPEED: float = 240.0

# Crusher cycle: drop 0.12s, hold 0.15s, retract 0.5s, period 2.6s.
const CRUSHER_DROP: float = 0.12
const CRUSHER_HOLD: float = 0.15
const CRUSHER_RETRACT: float = 0.5

# Live state.
var t_sec: float = 0.0
var time_scale_factor: float = 1.0
var paused: bool = false
var flicks: int = 3

# Live hazard instances: { "kind", "node": Node, "pos": Vector2, "size": Vector2,
#   "a": Vector2, "b": Vector2, "period": float, "phase": float, "dir": Vector2,
#   "angle": float, "speed": float, "state": Dictionary, "on_frac": float }
var hazards: Array = []
# Active cannon ball nodes.
var cannon_balls: Array = []
# Collected coin/gem node ids (so each is collected once).
var collected_ids: Array = []

# -----------------------------------------------------------------------
# Room lifecycle
# -----------------------------------------------------------------------

func load_room(room: Dictionary) -> void:
	clear_room()

	var bounds: Rect2 = room.has("bounds") and room.bounds != null ? room.bounds : Rect2(0, 0, 1280, 720)
	var exit_pos: Vector2 = room.has("exit") and room.exit != null ? room.exit : Vector2(1080, 100)
	var flicks_val: int = room.has("flicks") ? int(room.flicks) : 3
	set_flicks(flicks_val)

	# Walls / floor (StaticBody2D colliders).
	for wall in room.walls:
		if wall is Rect2:
			create_wall(wall.position, wall.size)

	# Hazards (saw, crusher, cannon, laser, spikes, fan, spring, pit).
	for h in room.hazards:
		var kind: String = h.has("kind") ? String(h.kind) : ""
		var pos: Vector2 = h.has("pos") and h.pos != null ? h.pos : Vector2.ZERO
		var size: Vector2 = h.has("size") and h.size != null ? h.size : Vector2(32, 32)
		create_hazard(kind, pos, size, h)

	# Exit portal (Area2D sensor).
	create_exit(exit_pos)

	# Coins + gem (Area2D sensors).
	create_coins(room.pickups, bounds)

	reset_room_clock()

func clear_room() -> void:
	# Remove all hazard nodes and reset state.
	for child in get_children():
		child.queue_free()
	hazards.clear()
	cannon_balls.clear()
	collected_ids.clear()
	t_sec = 0.0

func set_flicks(flick_count: int) -> void:
	flicks = flick_count

func reset_room_clock() -> void:
	t_sec = 0.0

func get_hazards() -> Array:
	return hazards.duplicate()

func set_paused(paused: bool) -> void:
	self.paused = paused
	set_process(paused)
	set_physics_process(paused)

func add_flick_clear_bonus(v: int) -> void:
	flicks += int(v)

func time_scale(factor: float) -> void:
	time_scale_factor = clampf(factor, 0.0, 4.0)

# -----------------------------------------------------------------------
# Node creation
# -----------------------------------------------------------------------

func _make_collider(kind: String, pos: Vector2, size: Vector2, is_sensor: bool = false) -> Node:
	var node: Node
	if is_sensor:
		node = Area2D.new()
	else:
		node = StaticBody2D.new()
	node.position = pos
	node.set_meta("kind", kind)
	if not is_sensor:
		node.collision_layer = 1   # world/hazards
		node.collision_mask = 2    # ragdoll
		var shape: RectangleShape2D = RectangleShape2D.new()
		shape.size = size
		var coll: CollisionShape2D = CollisionShape2D.new()
		coll.shape = shape
		node.add_child(coll)
		node.connect("body_entered", Callable(self, "_on_hazard_body_entered").bind(node))
	else:
		node.collision_layer = 3   # detect ragdoll
		node.collision_mask = 2    # ragdoll layer
		node.connect("area_entered", Callable(self, "_on_sensor_area_entered").bind(node))
	add_child(node)
	return node

func create_wall(pos: Vector2, size: Vector2) -> void:
	var node: Node = _make_collider("wall", pos, size, false)
	node.name = "wall"

func create_hazard(kind: String, pos: Vector2, size: Vector2, hint: Dictionary) -> void:
	var node: Node
	var is_sensor: bool = kind in ["fan", "spring", "pit", "exit"]
	node = _make_collider(kind, pos, size, is_sensor)
	node.name = kind

	# Animatable movers (saw, crusher, cannon balls need AnimatableBody2D to push).
	if kind == "saw" or kind == "crusher" or kind == "cannon":
		# Rebuild as AnimatableBody2D for movement.
		node.queue_free()
		node = AnimatableBody2D.new()
		node.position = pos
		node.collision_layer = 1
		node.collision_mask = 2
		node.set_meta("kind", kind)
		var shape: RectangleShape2D = RectangleShape2D.new()
		shape.size = size
		var coll: CollisionShape2D = CollisionShape2D.new()
		coll.shape = shape
		node.add_child(coll)
		node.connect("body_entered", Callable(self, "_on_hazard_body_entered").bind(node))
		add_child(node)

	var h: Dictionary = {
		"kind": kind,
		"node": node,
		"pos": pos,
		"size": size,
		"a": hint.has("a") and hint.a != null ? hint.a : Vector2.ZERO,
		"b": hint.has("b") and hint.b != null ? hint.b : Vector2.ZERO,
		"period": hint.has("period") ? float(hint.period) : 0.0,
		"phase": hint.has("phase") ? float(hint.phase) : 0.0,
		"dir": hint.has("dir") and hint.dir != null ? hint.dir : Vector2.ZERO,
		"angle": hint.has("angle") ? float(hint.angle) : 0.0,
		"speed": hint.has("speed") ? float(hint.speed) : 0.0,
		"state": hint.has("state") ? hint.state : {},
		"on_frac": hint.has("on_frac") ? float(hint.on_frac) : 0.5,
		"last_cycle": 0.0,
		"balls_spawned": 0,
	}
	hazards.append(h)

func create_exit(pos: Vector2) -> void:
	var exit_node: Area2D = Area2D.new()
	exit_node.position = pos
	exit_node.collision_layer = 3
	exit_node.collision_mask = 2
	exit_node.set_meta("kind", "exit")
	var shape: CircleShape2D = CircleShape2D.new()
	shape.radius = 18.0
	var coll: CollisionShape2D = CollisionShape2D.new()
	coll.shape = shape
	exit_node.add_child(coll)
	exit_node.connect("area_entered", Callable(self, "_on_exit_area_entered").bind(exit_node))
	add_child(exit_node)
	var h: Dictionary = {
		"kind": "exit",
		"node": exit_node,
		"pos": pos,
		"size": Vector2(36, 36),
		"a": Vector2.ZERO,
		"b": Vector2.ZERO,
		"period": 0.0,
		"phase": 0.0,
		"dir": Vector2.ZERO,
		"angle": 0.0,
		"speed": 0.0,
		"state": {},
		"on_frac": 0.5,
		"last_cycle": 0.0,
		"balls_spawned": 0,
	}
	hazards.append(h)

func create_coins(pickups: Array, bounds: Rect2) -> void:
	for pickup in pickups:
		var kind: String = pickup.has("kind") ? String(pickup.kind) : ""
		var pos: Vector2 = pickup.has("pos") and pickup.pos != null ? pickup.pos : Vector2.ZERO
		var value: int = pickup.has("value") ? int(pickup.value) : 1
		if kind == "coin" or kind == "gem":
			var area: Area2D = Area2D.new()
			area.position = pos
			area.collision_layer = 3
			area.collision_mask = 2
			area.set_meta("kind", kind)
			area.set_meta("value", value)
			var shape: CircleShape2D = CircleShape2D.new()
			shape.radius = 10.0 if kind == "coin" else 14.0
			var coll: CollisionShape2D = CollisionShape2D.new()
			coll.shape = shape
			area.add_child(coll)
			area.connect("area_entered", Callable(self, "_on_coin_area_entered").bind(area))
			add_child(area)
			var h: Dictionary = {
				"kind": kind,
				"node": area,
				"pos": pos,
				"size": Vector2(20, 20),
				"value": value,
				"a": Vector2.ZERO,
				"b": Vector2.ZERO,
				"period": 0.0,
				"phase": 0.0,
				"dir": Vector2.ZERO,
				"angle": 0.0,
				"speed": 0.0,
				"state": {},
				"on_frac": 0.5,
				"last_cycle": 0.0,
				"balls_spawned": 0,
			}
			hazards.append(h)

# -----------------------------------------------------------------------
# Contact / overlap handlers
# -----------------------------------------------------------------------

func _on_hazard_body_entered(hazard_node: Node, body: Node) -> void:
	if not body.has_meta("kind"):
		return
	var body_kind: String = body.get_meta("kind", "")
	if body_kind != "ragdoll":
		return
	var kind: String = hazard_node.get_meta("kind", "wall")
	var pos: Vector2 = hazard_node.global_position
	var impulse: float = 0.0
	if body is RigidBody2D:
		impulse = body.linear_velocity.length()
	emit_signal("hazard_contact", kind, pos, impulse, body)

func _on_sensor_area_entered(sensor_node: Node, area: Area2D) -> void:
	if not area.has_meta("kind"):
		return
	var area_kind: String = area.get_meta("kind", "")
	if area_kind != "ragdoll":
		return
	var kind: String = sensor_node.get_meta("kind", "")
	var pos: Vector2 = sensor_node.global_position
	if kind == "coin" or kind == "gem":
		var node_id: int = sensor_node.get_instance_id()
		if node_id in collected_ids:
			return
		collected_ids.append(node_id)
		var value: int = sensor_node.get_meta("value", 1)
		sensor_node.hide()
		emit_signal("coin_collected", kind, pos, value)
	elif kind == "fan":
		# Fan is a zone; near-miss style push handled by main reading get_hazards().
		emit_signal("near_miss", "fan", pos)
	elif kind == "spring":
		emit_signal("near_miss", "spring", pos)
	elif kind == "pit":
		emit_signal("near_miss", "pit", pos)

func _on_coin_area_entered(coin_area: Area2D, area: Area2D) -> void:
	if not area.has_meta("kind"):
		return
	if area.get_meta("kind", "") != "ragdoll":
		return
	var node_id: int = coin_area.get_instance_id()
	if node_id in collected_ids:
		return
	collected_ids.append(node_id)
	var kind: String = coin_area.get_meta("kind", "coin")
	var value: int = coin_area.get_meta("value", 1)
	var pos: Vector2 = coin_area.global_position
	coin_area.hide()
	emit_signal("coin_collected", kind, pos, value)

func _on_exit_area_entered(exit_area: Area2D, area: Area2D) -> void:
	if not area.has_meta("kind"):
		return
	if area.get_meta("kind", "") != "ragdoll":
		return
	emit_signal("exit_reached")

# -----------------------------------------------------------------------
# Update / animation
# -----------------------------------------------------------------------

func update(delta: float) -> void:
	if paused:
		return
	t_sec += delta * time_scale_factor
	_update_movers(delta)
	_update_cannons(delta)
	_despawn_balls()
	queue_redraw()

func _update_movers(delta: float) -> void:
	for h in hazards:
		var kind: String = h.kind
		var node: Node = h.node
		if kind == "saw":
			_ping_pong(h, node, t_sec)
		elif kind == "crusher":
			_crusher_move(h, node, t_sec)

func _ping_pong(h: Dictionary, node: Node, t: float) -> void:
	var period: float = h.period
	if period <= 0:
		return
	var a: Vector2 = h.a
	var b: Vector2 = h.b
	var speed: float = h.speed
	var phase: float = h.phase
	# Position along rail from phase + t / period.
	var cyc: float = fposmod(t / period + phase, 1.0)
	# Triangle wave: 0->1 over first half, 1->0 over second half.
	var t0: float = cyc * 2.0
	if t0 > 1.0:
		t0 = 2.0 - t0
	var pos: Vector2 = a.lerp(b, t0)
	if node is AnimatableBody2D:
		node.position = pos
	h.pos = pos

func _crusher_move(h: Dictionary, node: Node, cyc_node: Node) -> void:
	# Placeholder kept for signature compatibility; crusher animated in _crusher_cycle.
	pass

func _crusher_cycle(h: Dictionary, node: Node, t: float) -> void:
	var period: float = h.period
	if period <= 0:
		period = 2.6
	var cyc: float = fposmod(t / period + h.phase, 1.0)
	var anchor: Vector2 = h.pos  # ceiling anchor
	var size: Vector2 = h.size
	var drop_dist: float = size.y
	var y: float = anchor.y
	if cyc < CRUSHER_DROP:
		# Dropping down.
		var td: float = cyc / CRUSHER_DROP
		y = anchor.y + drop_dist * td
	elif cyc < CRUSHER_DROP + CRUSHER_HOLD:
		# Holding at bottom.
		y = anchor.y + drop_dist
	else:
		# Retracting up.
		var tr: float = (cyc - CRUSHER_DROP - CRUSHER_HOLD) / CRUSHER_RETRACT
		y = anchor.y + drop_dist * (1.0 - clampf(tr, 0.0, 1.0))
	if node is AnimatableBody2D:
		node.position = Vector2(anchor.x, y)
	h.pos = Vector2(anchor.x, y)

func _update_cannons(delta: float) -> void:
	for h in hazards:
		if h.kind != "cannon":
			continue
		var period: float = h.period
		if period <= 0:
			continue
		var cyc: float = fposmod(t_sec / period + h.phase, 1.0)
		var prev_cyc: float = fposmod((t_sec - delta) / period + h.phase, 1.0)
		# Fire when cycle crosses 0 (wrapped).
		var fired: bool = false
		if prev_cyc > 0.9 and cyc < 0.1:
			fired = true
		if not fired:
			continue
		# Count this cannon's live balls.
		var live: int = 0
		for b in cannon_balls:
			if b.has_meta("cannon_id") and b.get_meta("cannon_id") == h.node.get_instance_id():
				live += 1
		if live >= 4:
			continue
		_spawn_cannon_ball(h)

func _spawn_cannon_ball(h: Dictionary) -> void:
	var ball: AnimatableBody2D = AnimatableBody2D.new()
	var radius: float = 14.0
	ball.position = h.pos
	ball.collision_layer = 1
	ball.collision_mask = 2
	ball.set_meta("kind", "ball")
	ball.set_meta("cannon_id", h.node.get_instance_id())
	var shape: CircleShape2D = CircleShape2D.new()
	shape.radius = radius
	var coll: CollisionShape2D = CollisionShape2D.new()
	coll.shape = shape
	ball.add_child(coll)
	ball.connect("body_entered", Callable(self, "_on_ball_body_entered").bind(ball))
	add_child(ball)
	cannon_balls.append(ball)
	var dir: Vector2 = h.dir
	if dir.length() == 0:
		dir = Vector2(1.0, 0.0)
	dir = dir.normalized()
	# Store velocity on the ball for movement.
	ball.set_meta("velocity", dir * BALL_SPEED)
	ball.set_meta("spawn_t", t_sec)
	# Track count.
	h.balls_spawned = h.has("balls_spawned") ? int(h.balls_spawned) + 1 : 1

func _despawn_balls() -> void:
	var bounds: Rect2 = Rect2(0, 0, 1280, 720)
	var i: int = 0
	while i < cannon_balls.size():
		var ball: Node = cannon_balls[i]
		var pos: Vector2 = ball.global_position
		if not _in_bounds_point(pos):
			ball.queue_free()
			cannon_balls.remove_at(i)
			continue
		i += 1

func _update_cannon_balls(delta: float) -> void:
	for i in range(cannon_balls.size() - 1, -1, -1):
		var ball: AnimatableBody2D = cannon_balls[i]
		if ball is AnimatableBody2D:
			var vel: Vector2 = ball.has_meta("velocity") and ball.velocity != null ? ball.velocity : Vector2.ZERO
			ball.position += vel * delta

func _on_ball_body_entered(ball: Node, body: Node) -> void:
	if body.has_meta("kind"):
		var bk: String = body.get_meta("kind", "")
		if bk == "ragdoll":
			emit_signal("hazard_contact", "ball", ball.global_position, ball.linear_velocity.length(), body)
		elif bk in ["wall", "floor"]:
			emit_signal("hazard_contact", "ball", ball.global_position, 0.0, body)

# -----------------------------------------------------------------------
# Accessors
# -----------------------------------------------------------------------

func _in_bounds_point(p: Vector2) -> bool:
	return p.x >= -50 and p.y >= -50 and p.x <= 1330 and p.y <= 770

# -----------------------------------------------------------------------
# Draw
# -----------------------------------------------------------------------

func _draw() -> void:
	var t: float = t_sec
	for h in hazards:
		var kind: String = h.kind
		var pos: Vector2 = h.has("pos") and h.pos != null ? h.pos : Vector2.ZERO
		var size: Vector2 = h.has("size") and h.size != null ? h.size : Vector2(32, 32)
		var color: Color = HAZARD_COLORS.has(kind) ? HAZARD_COLORS[kind] : Color("#FF3B5C")
		var glow: Color = Color(color.r, color.g, color.b, 0.35)

		if kind == "wall":
			var rect: Rect2 = Rect2(pos - size * 0.5, size)
			draw_rect(rect, Color("#2A2F4A"))
			draw_rect(rect, Color("#8A93B8"), false, 2.0)

		elif kind == "spikes":
			draw_spikes(pos, size, color, glow)

		elif kind == "saw":
			draw_saw(pos, size, t, color, glow)

		elif kind == "cannon":
			draw_cannon(pos, size, h.dir, color, glow)

		elif kind == "ball":
			draw_circle(pos, 14.0, color, glow)

		elif kind == "crusher":
			draw_crusher(h, pos, size, t, color, glow)

		elif kind == "laser":
			draw_laser(h, pos, size, t, color, glow)

		elif kind == "fan":
			draw_fan(pos, size, color, glow)

		elif kind == "spring":
			draw_spring(pos, size, color, glow)

		elif kind == "pit":
			draw_rect(Rect2(pos - size * 0.5, size), Color("#9B5CFF44"))
			draw_rect(Rect2(pos - size * 0.5, size), Color("#9B5CFF"), false, 2.0)

		elif kind == "exit":
			draw_exit(pos, size, t, color, glow)

	# Draw active cannon balls.
	for b in cannon_balls:
		draw_circle(b.global_position, 14.0, Color("#FF3B5C"), Color("#FF3B5C", 0.35))

func draw_spikes(pos: Vector2, size: Vector2, color: Color, glow: Color) -> void:
	var half: Vector2 = size * 0.5
	var pts: PackedVector2Array = PackedVector2Array([
		pos + Vector2(-half.x, half.y),
		pos + Vector2(0.0, -half.y),
		pos + Vector2(half.x, half.y),
		pos + Vector2(half.x * 0.33, half.y),
		pos + Vector2(0.0, -half.y * 0.5),
		pos + Vector2(-half.x * 0.33, half.y),
	])
	draw_colored_polygon(pts, color)
	draw_rect(Rect2(pos - half, size), glow, false, 1.0)

func draw_saw(pos: Vector2, size: Vector2, t: float, color: Color, glow: Color) -> void:
	var r: float = size.x * 0.5
	draw_circle(pos, r, glow)
	# Spinning blade outline.
	var teeth: int = 8
	var pts: PackedVector2Array = PackedVector2Array()
	for i in range(teeth * 2):
		var ang: float = float(i) / float(teeth * 2) * TAU + t * 4.0
		var rr: float = r if i % 2 == 0 else r * 0.6
		pts.append(pos + Vector2(cos(ang), sin(ang)) * rr)
	draw_polyline(pts, color, 2.0, true)
	draw_circle(pos, r * 0.25, color)

func draw_cannon(pos: Vector2, size: Vector2, dir: Vector2, color: Color, glow: Color) -> void:
	if dir.length() == 0:
		dir = Vector2(1.0, 0.0)
	draw_rect(Rect2(pos - size * 0.5, size), color)
	draw_rect(Rect2(pos - size * 0.5, size), glow, false, 1.0)
	# Muzzle flare direction indicator.
	var tip: Vector2 = pos + dir.normalized() * (size.x * 0.6)
	draw_line(pos, tip, Color("#FFD24A"), 2.0)

func draw_circle(pos: Vector2, r: float, color: Color, glow: Color) -> void:
	draw_circle(pos, r, glow)
	draw_circle(pos, r * 0.6, color)

func draw_crusher(h: Dictionary, pos: Vector2, size: Vector2, t: float, color: Color, glow: Color) -> void:
	var period: float = h.period
	if period <= 0:
		period = 2.6
	var cyc: float = fposmod(t / period + h.phase, 1.0)
	var half: Vector2 = size * 0.5
	# Telegraph shadow before drop.
	if cyc < CRUSHER_DROP + 0.05:
		var alpha: float = 1.0 - clampf(cyc / 0.05, 0.0, 1.0)
		draw_rect(Rect2(pos - half, size), Color(color.r, color.g, color.b, 0.18 * alpha))
	# Crusher body.
	var drop_dist: float = size.y
	var y: float = pos.y
	if cyc < CRUSHER_DROP:
		var td: float = cyc / CRUSHER_DROP
		y = pos.y + drop_dist * td
	elif cyc < CRUSHER_DROP + CRUSHER_HOLD:
		y = pos.y + drop_dist
	else:
		var tr: float = (cyc - CRUSHER_DROP - CRUSHER_HOLD) / CRUSHER_RETRACT
		y = pos.y + drop_dist * (1.0 - clampf(tr, 0.0, 1.0))
	draw_rect(Rect2(Vector2(pos.x - half.x, y - half.y), size), color)
	draw_rect(Rect2(Vector2(pos.x - half.x, y - half.y), size), glow, false, 1.0)

func draw_laser(h: Dictionary, pos: Vector2, size: Vector2, t: float, color: Color, glow: Color) -> void:
	var period: float = h.period
	if period <= 0:
		period = 2.4
	var on_frac: float = h.on_frac
	var cyc: float = fposmod(t / period + h.phase, 1.0)
	var on: bool = cyc < on_frac
	# Telegraph blink 0.25s before on.
	var pre: float = fposmod(t / period + h.phase + 0.25 / period, 1.0)
	var telegraph: bool = pre < 0.08
	var a: Vector2 = h.has("a") and h.a != null ? h.a : pos - Vector2(0, size.y * 0.5)
	var b: Vector2 = h.has("b") and h.b != null ? h.b : pos + Vector2(0, size.y * 0.5)
	if telegraph:
		draw_line(a, b, Color(color.r, color.g, color.b, 0.5), 2.0)
	if on:
		draw_line(a, b, color, 4.0)
		draw_line(a, b, Color(color.r, color.g, color.b, 0.4), 8.0)

func draw_fan(pos: Vector2, size: Vector2, color: Color, glow: Color) -> void:
	draw_rect(Rect2(pos - size * 0.5, size), glow)
	draw_rect(Rect2(pos - size * 0.5, size), color, false, 2.0)
	# Blades.
	var t: float = t_sec
	for i in range(4):
		var ang: float = float(i) * 0.5 * PI + t * 6.0
		var r: float = size.x * 0.5
		draw_line(pos, pos + Vector2(cos(ang), sin(ang)) * r, color, 2.0)

func draw_spring(pos: Vector2, size: Vector2, color: Color, glow: Color) -> void:
	var half: Vector2 = size * 0.5
	draw_rect(Rect2(pos - half, size), color)
	draw_rect(Rect2(pos - half, size), glow, false, 1.0)
	# Coil lines.
	for i in range(4):
		var yy: float = pos.y - half.y + float(i) * size.y / 3.0
		draw_line(Vector2(pos.x - half.x, yy), Vector2(pos.x + half.x, yy), Color("#FFD24A", 0.5), 1.0)

func draw_exit(pos: Vector2, size: Vector2, t: float, color: Color, glow: Color) -> void:
	var r: float = size.x * 0.5
	var pulse: float = 0.5 + 0.5 * sin(t * 6.0)
	draw_circle(pos, r * (0.7 + 0.3 * pulse), glow)
	draw_circle(pos, r * 0.5, color)
	draw_circle(pos, r * 0.25, Color("#F2F5FF"))
