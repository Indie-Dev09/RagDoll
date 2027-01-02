# src/ragdoll.gd — physics agent (owner: physics agent).
# class_name NVRagdoll extends Node2D
# One ragdoll: 6 rigid bodies (torso, head, 2 arms, 2 legs), 5 joints,
# freeze/launch lifecycle, contact reporting, procedural neon drawing.
# See docs/CONTRACT.md (§ragdoll.gd) and PLAN.md (§4).
# Verified statically only: no Godot binary in this environment (headless check deferred to the Linux VM).

extends Node2D
class_name NVRagdoll

# --- Body layout (locked by CONTRACT.md / PLAN.md §4) ---
const TORSO_RADIUS: float = 14.0
const TORSO_HEIGHT: float = 44.0
const HEAD_RADIUS: float = 15.0
const LIMB_RADIUS: float = 10.0
const ARM_LENGTH: float = 33.0
const LEG_LENGTH: float = 34.0

# Rest pose offsets relative to the torso center (pixels).
const HEAD_OFFSET: Vector2 = Vector2(0.0, -22.0)
const SHOULDER_L_OFFSET: Vector2 = Vector2(-12.0, -6.0)
const SHOULDER_R_OFFSET: Vector2 = Vector2(12.0, -6.0)
const HIP_L_OFFSET: Vector2 = Vector2(-9.0, 18.0)
const HIP_R_OFFSET: Vector2 = Vector2(9.0, 18.0)

# --- Impact reporting ---
const IMPACT_SPEED_FLOOR: float = 90.0
const IMPACT_DEDUPE_WINDOW: float = 0.08

# --- Joint tuning (limbs flop without exploding) ---
const NECK_REST_LENGTH: float = 1.5
const NECK_STIFFNESS: float = 9.0
const NECK_DAMPING: float = 2.6

# --- Visual tuning ---
const PULL_STRETCH: float = 0.14
const PULL_OFFSET: float = 5.0
const FLASH_MIN_TIME: float = 0.02
const SQUASH_TIME: float = 0.12
const STRETCH_SPEED_FLOOR: float = 150.0
const STRETCH_MAX_AXIS: float = 1.25
const LANDING_SPEED_FLOOR: float = 200.0
const LANDING_SPEED_CEIL: float = 40.0
const AIR_CONTROL: float = 45.0     # pixels/s^2, small mid-air curve that keeps momentum
const MOMENTUM_RETAIN: float = 0.92 # fraction of speed kept on each significant bounce

const COLOR_WHITE: Color = Color(1.0, 1.0, 1.0, 1.0)
const COLOR_PUPIL: Color = Color(0.18, 0.20, 0.28, 1.0)
const COLOR_RIM: Color = Color(1.0, 0.82, 0.45, 1.0)   # warm gold rim light (sun-facing edge)
const COLOR_INK: Color = Color(0.06, 0.06, 0.10, 1.0)   # dark ink outline

signal body_impact(node: Node, speed: float, pos: Vector2, is_head: bool, other_kind: String)
	# Emitted on significant contacts while the doll is live (speed >= 90 px/s).
	# De-duplicated per body within ~0.08 s.
	# other_kind = other.get_meta("kind", "wall") (hazard/wall/floor meta).

# --- Body references ---
var torso: RigidBody2D = null
var head: RigidBody2D = null
var arm_l: RigidBody2D = null
var arm_r: RigidBody2D = null
var leg_l: RigidBody2D = null
var leg_r: RigidBody2D = null

# --- Joint references (max 5 joints) ---
var joint_neck: Joint2D = null
var joint_shoulder_l: PinJoint2D = null
var joint_shoulder_r: PinJoint2D = null
var joint_hip_l: PinJoint2D = null
var joint_hip_r: PinJoint2D = null

# --- State ---
var _bodies: Array[RigidBody2D] = []
var _base_mass: Dictionary = {}
var _impact_time: Dictionary = {}  # body -> last impact time (seconds)

var _skin: Dictionary = {}
var _skin_body: Color = Color("#35E8FF")
var _skin_scarf: Color = Color("#35E8FF")
var _skin_accent: Color = Color("#FFFFFF")

# Gravity is applied manually per body (project default_gravity is 0, so gravity_scale alone would do nothing).
var _gravity: float = 1100.0
var _live: bool = false
var _facing: float = 1.0
var _pull_power: float = 0.0

var _flash_color: Color = COLOR_WHITE
var _flash_timer: float = 0.0
var _flash_time: float = 0.12

var _axis: float = 1.0   # torso draw scale along its axis (stretch/squash)
var _perp: float = 1.0   # torso draw scale across its axis
var _squash_timer: float = 0.0
# Point 241: impact squash/stretch — set by squash_impact() on hard hits,
# recovered over SQUASH_TIME (120 ms) in _physics_process.
var _impact_axis: float = 1.0
var _impact_perp: float = 1.0
var _impact_timer: float = 0.0
var _pitch: float = 0.0   # Point 175: pitch-up on bounce pad spring
var _prev_speed: float = 0.0
# Point 173: ragdoll expression face — neutral / happy / scared / dizzy, drawn in _draw().
var _expression: String = "neutral"
var _expression_until: float = 0.0

# Scarf trail: circular buffer of neck world positions (preallocated, no per-frame allocations).
var _scarf: PackedVector2Array = PackedVector2Array()
var _scarf_idx: int = 0
var _scarf_count: int = 0

func build(skin: Dictionary) -> void:
	# Create bodies + joints at rest (origin), frozen.
	_clear_ragdoll()
	_skin = _normalize_skin(skin)
	_skin_body = _skin.get("body")
	_skin_scarf = _skin.get("scarf")
	_skin_accent = _skin.get("accent")

	# Base physics from NVConfig.PHYSICS (project default_gravity is 0, so we apply gravity manually per body).
	_gravity = float(NVConfig.PHYSICS.get("gravity", 1100.0))
	var linear_damp: float = float(NVConfig.PHYSICS.get("linear_damp", 0.12))
	var angular_damp: float = float(NVConfig.PHYSICS.get("angular_damp", 0.6))

	# --- Bodies ---
	torso = _new_body("torso", Vector2.ZERO, _capsule_shape(TORSO_RADIUS, TORSO_HEIGHT), 1.0, linear_damp, angular_damp)
	head = _new_body("head", HEAD_OFFSET, _circle_shape(HEAD_RADIUS), 0.5, linear_damp, angular_damp)
	arm_l = _new_body("arm_l", SHOULDER_L_OFFSET, _capsule_shape(LIMB_RADIUS, ARM_LENGTH), 0.35, linear_damp, angular_damp)
	arm_r = _new_body("arm_r", SHOULDER_R_OFFSET, _capsule_shape(LIMB_RADIUS, ARM_LENGTH), 0.35, linear_damp, angular_damp)
	leg_l = _new_body("leg_l", HIP_L_OFFSET, _capsule_shape(LIMB_RADIUS, LEG_LENGTH), 0.4, linear_damp, angular_damp)
	leg_r = _new_body("leg_r", HIP_R_OFFSET, _capsule_shape(LIMB_RADIUS, LEG_LENGTH), 0.4, linear_damp, angular_damp)

	# --- Joints (5 max) ---
	joint_neck = _new_spring(torso, head, Vector2(0.0, -22.0), Vector2.ZERO, NECK_REST_LENGTH, NECK_STIFFNESS, NECK_DAMPING)
	joint_shoulder_l = _new_pin(torso, arm_l, SHOULDER_L_OFFSET)
	joint_shoulder_r = _new_pin(torso, arm_r, SHOULDER_R_OFFSET)
	joint_hip_l = _new_pin(torso, leg_l, HIP_L_OFFSET)
	joint_hip_r = _new_pin(torso, leg_r, HIP_R_OFFSET)

	# Rest pose at origin, frozen, zero velocity.
	for b in _bodies:
		b.linear_velocity = Vector2.ZERO
		b.angular_velocity = 0.0
		b.freeze = true
	_live = false
	_facing = 1.0
	_pull_power = 0.0
	_squash_timer = 0.0
	_axis = 1.0
	_perp = 1.0
	_prev_speed = 0.0

	# Prime the scarf buffer at the neck.
	var neck_w: Vector2 = head.global_position
	for i in range(14):
		_scarf[i] = neck_w
	_scarf_idx = 0
	_scarf_count = 14

func set_physics(cfg: Dictionary) -> void:
	# Apply gravity/bounce/friction/damp/mass modifiers from cards/meta.
	# cfg may carry effective values (gravity, bounce, friction, linear_damp, angular_damp, mass_mult)
	# and/or multipliers (gravity_mult, bounce_mult, friction_mult).
	if cfg == null:
		return

	var gravity: float = float(NVConfig.PHYSICS.get("gravity", 1100.0))
	if cfg.has("gravity"):
		gravity = float(cfg.get("gravity"))
	gravity *= float(cfg.get("gravity_mult", 1.0))
	_gravity = gravity

	var linear_damp: float = float(cfg.get("linear_damp", float(NVConfig.PHYSICS.get("linear_damp", 0.12))))
	var angular_damp: float = float(cfg.get("angular_damp", float(NVConfig.PHYSICS.get("angular_damp", 0.6))))
	var bounce: float = float(cfg.get("bounce", 0.30)) * float(cfg.get("bounce_mult", 1.0))
	var friction: float = float(cfg.get("friction", 0.25)) * float(cfg.get("friction_mult", 1.0))
	var mass_mult: float = float(cfg.get("mass_mult", 1.0))

	for b in _bodies:
		b.linear_damp = linear_damp
		b.angular_damp = angular_damp
		b.mass = float(_base_mass.get(b, 1.0)) * mass_mult
		var pm: PhysicsMaterial = b.physics_material_override
		if pm == null:
			pm = PhysicsMaterial.new()
			b.physics_material_override = pm
		pm.bounce = bounce
		pm.friction = friction

func place(pos: Vector2, facing: int = 1) -> void:
	# Rest pose at pos, frozen, zero velocity.
	if torso == null:
		return
	_facing = float(facing) if facing != 0 else 1.0
	var f: float = _facing

	torso.position = pos
	head.position = pos + HEAD_OFFSET
	arm_l.position = pos + Vector2(-12.0 * f, -6.0)
	arm_r.position = pos + Vector2(12.0 * f, -6.0)
	leg_l.position = pos + Vector2(-9.0 * f, 18.0)
	leg_r.position = pos + Vector2(9.0 * f, 18.0)

	for b in _bodies:
		b.linear_velocity = Vector2.ZERO
		b.angular_velocity = 0.0
		b.freeze = true
	_live = false
	_pull_power = 0.0
	_squash_timer = 0.0
	_axis = 1.0
	_perp = 1.0
	_prev_speed = 0.0

	var neck_w: Vector2 = head.global_position
	for i in range(14):
		_scarf[i] = neck_w
	_scarf_idx = 0
	_scarf_count = 14

func launch(velocity: Vector2) -> void:
	# Unfreeze, apply velocity to all bodies with small per-limb spread + head spin for flop.
	if torso == null:
		return
	_live = true
	var i: int = 0
	for b in _bodies:
		b.freeze = false
		if b == torso:
			b.linear_velocity = velocity
		else:
			var spread: Vector2 = Vector2(-velocity.y, velocity.x)
			if spread.length() > 0.0:
				spread = spread.normalized() * (8.0 + 6.0 * float(i % 3)) * (1.0 if i % 2 == 0 else -1.0)
			b.linear_velocity = velocity + spread
			i += 1
	head.angular_velocity = 8.0

	# Launch squash (purely visual).
	_squash_timer = SQUASH_TIME
	_axis = 0.60
	_perp = 1.30
	_pull_power = 0.0

func freeze_at_rest() -> void:
	# Freeze all bodies where they are.
	if torso == null:
		return
	for b in _bodies:
		b.freeze = true
		b.linear_velocity = Vector2.ZERO
		b.angular_velocity = 0.0
	_live = false

func get_center() -> Vector2:
	if torso == null:
		return Vector2.ZERO
	return torso.global_position

func get_velocity() -> Vector2:
	if torso == null:
		return Vector2.ZERO
	return torso.linear_velocity

# Point 174: apply a wind gust force to all non-frozen bodies.
func apply_wind(dir: Vector2, force: float) -> void:
	if torso == null:
		return
	for b in _bodies:
		if not b.freeze:
			b.linear_velocity += dir * force

# Point 263: apply a mid-air nudge impulse (toward the tap side) to all
# non-frozen limbs. One per flight, refilled only on a clean pad bounce.
func apply_impulse(vel: Vector2) -> void:
	if torso == null:
		return
	for b in _bodies:
		if not b.freeze:
			b.linear_velocity += vel

func is_live() -> bool:
	return _live

func set_live_physics(live: bool) -> void:
	if torso == null:
		return
	_live = live
	for b in _bodies:
		if live:
			b.freeze = false
		else:
			b.freeze = true
			b.linear_velocity = Vector2.ZERO
			b.angular_velocity = 0.0

func add_pull_power(v: float) -> void:
	# Visual: stretch the doll slightly toward the pull (aim) vector while aiming.
	_pull_power = clampf(float(v), 0.0, 1.0)

func clear_pull() -> void:
	_pull_power = 0.0

# Momentum preservation: keep most speed on each significant bounce so good angles
# carry through and the doll never hard-stops except on death surfaces.
func retain_momentum(factor: float) -> void:
	if torso == null:
		return
	for b in _bodies:
		if not b.freeze:
			b.linear_velocity = b.linear_velocity * factor

# Point 184: landing squash — compress the doll on impact, scaled by landing speed.
# Visual only; _physics_process lerps _axis/_perp back to normal over SQUASH_TIME.
func squash_land(speed: float) -> void:
	if torso == null:
		return
	var s: float = clampf(speed / 500.0, 0.4, 1.0)
	_squash_timer = SQUASH_TIME
	_axis = 0.45 + 0.35 * s
	_perp = 1.0 + 0.40 * (1.0 - s)
	set_expression("scared", 0.3)

# Point 241: impact squash/stretch — compress or stretch the doll on hard impacts,
# scaled by impact speed (torso axis 0.85 -> 1.15), recovers over SQUASH_TIME.
# Visual only; never touches physics. Head hits are starred by the caller.
func squash_impact(speed: float, is_head: bool) -> void:
	if torso == null:
		return
	var s: float = clampf(speed / 700.0, 0.0, 1.0)
	_impact_axis = 0.85 + 0.30 * s   # 0.85 (soft hit) -> 1.15 (hard hit)
	_impact_perp = 1.15 - 0.30 * s   # inverse: wide on squash, narrow on stretch
	_impact_timer = SQUASH_TIME
	if is_head:
		set_expression("dizzy", 0.5)

# Point 291: launch anticipation — crouch squash held for 120 ms before launch,
# recovered over SQUASH_TIME in _physics_process.
func squash_anticipate() -> void:
	if torso == null:
		return
	_squash_timer = SQUASH_TIME
	_axis = 0.50
	_perp = 1.40

func flash(color: Color, time: float = 0.12) -> void:
	# Brief tint applied to the drawing until the timer expires.
	_flash_color = color
	_flash_time = maxf(time, FLASH_MIN_TIME)
	_flash_timer = _flash_time

func set_skin(skin: Dictionary) -> void:
	# Live re-skin.
	_skin = _normalize_skin(skin)
	_skin_body = _skin.get("body")
	_skin_scarf = _skin.get("scarf")
	_skin_accent = _skin.get("accent")

func _physics_process(delta: float) -> void:
	# Update drawing state from body global positions. No per-frame allocations.
	if torso == null:
		return

	_flash_timer = maxf(_flash_timer - delta, 0.0)

	# Apply gravity manually to every non-frozen body (project default_gravity is 0).
	var gravity_step: Vector2 = Vector2(0.0, _gravity) * delta
	for b in _bodies:
		if not b.freeze:
			b.linear_velocity += gravity_step
	# Air control: small mid-air influence curves flight, keeps momentum.
	if _live:
		var accel: Vector2 = Vector2.ZERO
		if Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT):
			accel.x += 1.0
		if Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT):
			accel.x -= 1.0
		if accel.length() > 0.0:
			var a: Vector2 = accel.normalized() * AIR_CONTROL * delta
			for b in _bodies:
				if not b.freeze:
					b.linear_velocity = b.linear_velocity + a

	var speed: float = torso.linear_velocity.length()

	# Squash on launch/landing, stretch while fast. Visual only, never touches physics.
	var target_axis: float = 1.0
	var target_perp: float = 1.0
	if _impact_timer > 0.0:
		# Point 241: impact squash/stretch takes precedence over landing squash.
		_impact_timer = maxf(_impact_timer - delta, 0.0)
		var k: float = _impact_timer / SQUASH_TIME
		target_axis = lerp(1.0, _impact_axis, k)
		target_perp = lerp(1.0, _impact_perp, k)
	elif _squash_timer > 0.0:
		_squash_timer = maxf(_squash_timer - delta, 0.0)
		var k: float = _squash_timer / SQUASH_TIME
		target_axis = 0.60 + 0.40 * k
		target_perp = 1.30 - 0.30 * k
	elif speed > STRETCH_SPEED_FLOOR:
		var s: float = clampf((speed - STRETCH_SPEED_FLOOR) / 600.0, 0.0, 1.0)
		target_axis = 1.0 + (STRETCH_MAX_AXIS - 1.0) * s
		target_perp = 1.0 - 0.15 * s
	_axis = lerp(_axis, target_axis, delta * 8.0)
	_perp = lerp(_perp, target_perp, delta * 8.0)

	# Pitch-up on bounce pad (point 175): decays back to neutral.
	if _pitch > 0.005:
		_pitch = maxf(_pitch - delta * 3.0, 0.0)
	else:
		_pitch = 0.0

	if _prev_speed > LANDING_SPEED_FLOOR and speed < LANDING_SPEED_CEIL and _squash_timer <= 0.0:
		# Landing forgiveness: glancing (softer) landings squash less; head-on squash more.
		var landing_soft: float = clampf(speed / LANDING_SPEED_FLOOR, 0.35, 1.0)
		_squash_timer = 0.10 * landing_soft
	_prev_speed = speed

	# Scarf trail: record neck position each frame into the circular buffer.
	var neck_w: Vector2 = head.global_position
	_scarf[_scarf_idx] = neck_w
	_scarf_idx = (_scarf_idx + 1) % 14
	if _scarf_count < 14:
		_scarf_count += 1

	# Point 173: expression driven by current speed/state.
	if _expression_until > 0.0:
		_expression_until = maxf(_expression_until - delta, 0.0)
		if _expression_until <= 0.0:
			_expression = "neutral"
	elif speed > STRETCH_SPEED_FLOOR:
		_expression = "happy"
		_expression_until = 0.3
	else:
		_expression = "neutral"

# Point 173: set the face expression from outside (e.g. impact → scared).
func set_expression(expr: String, hold: float = 0.6) -> void:
	_expression = expr
	_expression_until = clampf(hold, 0.0, 3.0)

func _draw() -> void:
	# Draw bodies: skin colors, white core line, eyes rotated to head angle,
	# scarf polyline trailing opposite torso motion, accent on hands/feet.
	if torso == null:
		return

	var center: Vector2 = to_local(torso.global_position)
	var c_body: Color = _skin_body
	var c_scarf: Color = _skin_scarf
	var c_accent: Color = _skin_accent
	if _flash_timer > 0.0:
		var f: float = _flash_timer / _flash_time
		c_body = c_body.lerp(_flash_color, f)
		c_scarf = c_scarf.lerp(_flash_color, f)
		c_accent = c_accent.lerp(_flash_color, f)

	# Scarf polyline (oldest -> newest), trailing behind the neck.
	var count: int = _scarf_count
	if count > 1:
		var oldest: int = (_scarf_idx + 14 - count) % 14
		var prev: Vector2 = _draw_pt(to_local(_scarf[oldest]), center)
		for i in range(1, count):
			var cur: Vector2 = _draw_pt(to_local(_scarf[(oldest + i) % 14]), center)
			# Taper: widest at neck (newest), narrow at tail (oldest).
			var taper: float = float(i - 1) / float(max(count - 1, 1))
			var sw: float = lerp(2.0, 5.0, taper)
			draw_line(prev, cur, c_scarf, sw, true)
			prev = cur

	var vy: Vector2 = Vector2(0.0, 1.0).rotated(torso.global_rotation + _pitch * 0.5)

	# Legs first so the torso overlaps the hip connection.
	_draw_limb(leg_l, c_body, c_accent, LEG_LENGTH, center)
	_draw_limb(leg_r, c_body, c_accent, LEG_LENGTH, center)

	# Torso: squash on launch/landing, stretch while fast (axis = torso local Y).
	var half: float = TORSO_HEIGHT * 0.5 * _axis
	var r: float = TORSO_RADIUS * _perp
	var a: Vector2 = _draw_pt(torso.global_position + vy * half, center)
	var b: Vector2 = _draw_pt(torso.global_position - vy * half, center)
	# Ink outline.
	draw_line(a, b, COLOR_INK, r * 2.0 + 4.0, true)
	draw_circle(a, r + 2.0, COLOR_INK)
	draw_circle(b, r + 2.0, COLOR_INK)
	# Body fill.
	draw_line(a, b, c_body, r * 2.0, true)
	draw_circle(a, r, c_body)
	draw_circle(b, r, c_body)
	# Rim light on sun-facing edge (top-right).
	var rim_off: Vector2 = Vector2(1.5, -1.5)
	draw_line(a + rim_off, b + rim_off, COLOR_RIM, r * 0.6, true)
	# White core line.
	draw_line(a, b, COLOR_WHITE, 2.0, true)

	# Arms.
	_draw_limb(arm_l, c_body, c_accent, ARM_LENGTH, center)
	_draw_limb(arm_r, c_body, c_accent, ARM_LENGTH, center)

	# Head + two eye dots rotated to head angle, mirrored by facing.
	var hpos: Vector2 = _draw_pt(head.global_position, center)
	var hr: float = head.global_rotation
	var e1: Vector2 = Vector2(-6.0 * _facing, -10.0).rotated(hr)
	var e2: Vector2 = Vector2(6.0 * _facing, -10.0).rotated(hr)
	# Ink outline.
	draw_circle(hpos, HEAD_RADIUS + 2.0, COLOR_INK)
	# Body fill.
	draw_circle(hpos, HEAD_RADIUS, c_body)
	# Rim light on sun-facing edge.
	draw_circle(hpos + Vector2(1.5, -1.5), HEAD_RADIUS * 0.7, COLOR_RIM)
	draw_circle(hpos + e1, 3.0, COLOR_WHITE)
	draw_circle(hpos + e2, 3.0, COLOR_WHITE)
	draw_circle(hpos + e1, 1.25, COLOR_PUPIL)
	draw_circle(hpos + e2, 1.25, COLOR_PUPIL)
	# Point 173: expression mouth — happy arc up, scared small o, dizzy X.
	var mouth_off: Vector2 = Vector2(0.0, 7.0).rotated(hr)
	var mouth_center: Vector2 = hpos + mouth_off
	match _expression:
		"happy":
			draw_arc(mouth_center, 5.0, 2.0, -0.9, -2.2, COLOR_INK)
		"scared":
			draw_circle(mouth_center, 3.0, COLOR_INK)
		"dizzy":
			draw_line(mouth_center + Vector2(-3.0, -3.0).rotated(hr), mouth_center + Vector2(3.0, 3.0).rotated(hr), COLOR_INK, 2.0)
			draw_line(mouth_center + Vector2(3.0, -3.0).rotated(hr), mouth_center + Vector2(-3.0, 3.0).rotated(hr), COLOR_INK, 2.0)
		_:
			draw_arc(mouth_center, 5.0, 2.0, -3.9, -5.2, COLOR_INK)

func _draw_limb(body: RigidBody2D, body_color: Color, accent_color: Color, length: float, center: Vector2) -> void:
	# Capsule aligned to local Y (origin = shoulder/hip, +Y end = hand/foot).
	var vy: Vector2 = Vector2(0.0, 1.0).rotated(body.global_rotation)
	var half: float = length * 0.5
	var r: float = LIMB_RADIUS
	var p1: Vector2 = _draw_pt(body.global_position + vy * half, center)  # hand / foot
	var p2: Vector2 = _draw_pt(body.global_position - vy * half, center)  # joint
	# Ink outline.
	draw_line(p1, p2, COLOR_INK, r * 2.0 + 4.0, true)
	draw_circle(p1, r + 2.0, COLOR_INK)
	draw_circle(p2, r + 2.0, COLOR_INK)
	# Body fill.
	draw_line(p1, p2, body_color, r * 2.0, true)
	draw_circle(p1, r, body_color)
	draw_circle(p2, r, body_color)
	# Rim light on sun-facing edge.
	var rim_off: Vector2 = Vector2(1.5, -1.5)
	draw_line(p1 + rim_off, p2 + rim_off, COLOR_RIM, r * 0.6, true)
	# White core line.
	draw_line(p1, p2, COLOR_WHITE, 2.0, true)
	draw_circle(p1, 6.0, accent_color)  # accent on hands / feet

func _draw_pt(world: Vector2, center: Vector2) -> Vector2:
	# Convert world -> local, then apply the aim stretch (pull visual) about the torso center.
	var l: Vector2 = to_local(world) - center
	l.x *= 1.0 + PULL_STRETCH * _pull_power
	l.x += _facing * _pull_power * PULL_OFFSET
	return center + l

func _on_body_entered(our_body: RigidBody2D, other: Node2D) -> void:
	# Contact reporting: emit body_impact while live, speed >= 90, de-duped per body.
	if not _live:
		return
	if _bodies.has(other):
		return  # ignore self-contact between the doll's own bodies

	var now: float = float(Time.get_tick_msec()) / 1000.0
	var last: float = float(_impact_time.get(our_body, -1.0))
	if now - last < IMPACT_DEDUPE_WINDOW:
		return

	var speed: float = our_body.linear_velocity.length()
	if other is RigidBody2D:
		speed = max(speed, other.linear_velocity.length())
	elif other is AnimatableBody2D:
		speed = max(speed, other.linear_velocity.length())
	if speed < IMPACT_SPEED_FLOOR:
		return

	_impact_time[our_body] = now
	var pos: Vector2 = our_body.global_position
	var kind: String = String(other.get_meta("kind", "wall"))
	body_impact.emit(our_body, other, speed, pos, our_body == head, kind)

# --- Internals ---

func _clear_ragdoll() -> void:
	for child in get_children().duplicate():
		if child is RigidBody2D or child is Joint2D:
			child.queue_free()
	torso = null
	head = null
	arm_l = null
	arm_r = null
	leg_l = null
	leg_r = null
	joint_neck = null
	joint_shoulder_l = null
	joint_shoulder_r = null
	joint_hip_l = null
	joint_hip_r = null
	_bodies.clear()
	_base_mass.clear()
	_impact_time.clear()

func _new_body(name: String, pos: Vector2, shape: Shape2D, mass: float, linear_damp: float, angular_damp: float) -> RigidBody2D:
	var b: RigidBody2D = RigidBody2D.new()
	b.name = name
	b.position = pos
	b.collision_layer = 2   # ragdoll layer
	b.collision_mask = 1    # world / hazards layer
	b.contact_monitor = true
	b.max_contacts_reported = 4
	b.continuous_cd = false  # CCD off
	b.mode = RigidBody2D.MODE_RIGID
	b.mass = mass
	b.linear_damp = linear_damp
	b.angular_damp = angular_damp
	b.gravity_scale = 0.0   # gravity is applied manually in _physics_process (project default_gravity is 0)
	b.set_meta("kind", "ragdoll")
	b.add_child(shape)      # Shape2D child becomes the collision shape
	b.body_entered.connect(_on_body_entered.bind(b))
	add_child(b)
	_bodies.append(b)
	_base_mass[b] = mass
	return b

func _new_pin(a: RigidBody2D, b: RigidBody2D, offset: Vector2) -> PinJoint2D:
	var j: PinJoint2D = PinJoint2D.new()
	j.node_a = a.get_path()
	j.node_b = b.get_path()
	j.pin_offset = offset
	j.disable_collision = true
	add_child(j)
	return j

func _new_spring(a: RigidBody2D, b: RigidBody2D, anchor_a: Vector2, anchor_b: Vector2, rest_length: float, stiffness: float, damping: float) -> DampedSpringJoint2D:
	var j: DampedSpringJoint2D = DampedSpringJoint2D.new()
	j.node_a = a.get_path()
	j.node_b = b.get_path()
	j.anchor_a = anchor_a
	j.anchor_b = anchor_b
	j.rest_length = rest_length
	j.stiffness = stiffness
	j.damping = damping
	j.disable_collision = true
	add_child(j)
	return j

func _capsule_shape(radius: float, height: float) -> CapsuleShape2D:
	var s: CapsuleShape2D = CapsuleShape2D.new()
	s.radius = radius
	s.height = height
	return s

func _circle_shape(radius: float) -> CircleShape2D:
	var s: CircleShape2D = CircleShape2D.new()
	s.radius = radius
	return s

func _normalize_skin(skin: Dictionary) -> Dictionary:
	var out: Dictionary = {}
	if skin == null:
		skin = {}
	for key in ["body", "scarf", "accent"]:
		var c: Color = _default_skin_color(key)
		if skin.has(key):
			var trial: Color = Color()
			if trial.set_html(String(skin[key])):
				c = trial
		out[key] = c
	return out

func _default_skin_color(key: String) -> Color:
	match key:
		"body":
			return Color("#35E8FF")
		"scarf":
			return Color("#35E8FF")
		"accent":
			return Color("#FFFFFF")
		_:
			return Color("#FFFFFF")
