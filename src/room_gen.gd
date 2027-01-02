extends RefCounted
class_name NVRoomGen
## RAGDOLL RICOCHET — seeded room generator.
## Pure data generation, no nodes, deterministic.
## All randomness flows through one RandomNumberGenerator seeded with
## seed_value * 7919 + room_index * 104729. Same seed => same room on every device.

const BOUNDS: Rect2 = Rect2(0, 0, 1280, 720)
const FLOOR_Y: float = 696.0          # bottom floor slab; 24 px floor left at the bottom
const FLOOR_H: float = 24.0

const ARCHETYPES: Array[String] = [
	"ramp",
	"pinball",
	"shaft",
	"grinder",
	"zigzag",
	"cavern",
	"crossfire",
	"gauntlet",
]

# Base flicks per room: rooms 1-2 get 4, the rest get 3 (CONTRACT.md).
const BASE_FLICKS: Array[int] = [4, 4, 3, 3, 3, 3, 3, 3]

# Slight background variation per room (0..2).
const THEMES: Array[int] = [0, 0, 1, 1, 1, 2, 2, 2]
# Point 105: room variety tags shown on the progress map.
const ROOM_TAGS: Dictionary = {
	"ramp": {"name": "BOUNCE", "color": "#35E8FF"},
	"pinball": {"name": "PRECISION", "color": "#FFD24A"},
	"shaft": {"name": "SPEED", "color": "#9B5CFF"},
	"grinder": {"name": "CHAOS", "color": "#FF3B5C"},
	"zigzag": {"name": "PRECISION", "color": "#FFD24A"},
	"cavern": {"name": "BOUNCE", "color": "#35E8FF"},
	"crossfire": {"name": "CHAOS", "color": "#FF3B5C"},
	"gauntlet": {"name": "SPEED", "color": "#9B5CFF"},
}

# Per-room hazard caps (CONTRACT.md).
const CAP_SAWS: int = 4
const CAP_CANNONS: int = 4
const CAP_CRUSHERS: int = 3
const CAP_LASERS: int = 3

# Distance constraints (CONTRACT.md).
const MIN_DIST_LAUNCH: float = 90.0   # hazards >= 90 px from slingshot / rest
const MIN_DIST_EXIT: float = 70.0     # hazards >= 70 px from exit
const MAX_EXIT_DIST: float = 750.0    # exit within ~750 px straight-line of launch

# Fixed launch geometry. slingshot is the room-1 flick anchor; rest is the
# default frozen pose (launch point for every flick). Exit is the portal.
const SLINGSHOT_POS: Vector2 = Vector2(140.0, 560.0)
const REST_POSITIONS: Array[Vector2] = [
	Vector2(200.0, 540.0),   # 1 ramp
	Vector2(220.0, 520.0),   # 2 pinball
	Vector2(600.0, 150.0),   # 3 shaft
	Vector2(300.0, 400.0),   # 4 grinder
	Vector2(400.0, 520.0),   # 5 zigzag
	Vector2(350.0, 420.0),   # 6 cavern
	Vector2(300.0, 400.0),   # 7 crossfire
	Vector2(400.0, 400.0),   # 8 gauntlet
]
const EXIT_POSITIONS: Array[Vector2] = [
	Vector2(760.0, 200.0),   # 1 ramp
	Vector2(640.0, 140.0),   # 2 pinball
	Vector2(1040.0, 600.0),  # 3 shaft
	Vector2(980.0, 200.0),   # 4 grinder
	Vector2(1040.0, 300.0),  # 5 zigzag
	Vector2(1000.0, 500.0),  # 6 cavern
	Vector2(640.0, 100.0),   # 7 crossfire
	Vector2(1040.0, 100.0),  # 8 gauntlet
]

# Coin scatter per room (always >= 4). Coin values 1-5.
const COIN_COUNTS: Array[int] = [6, 8, 8, 10, 10, 12, 12, 14]

static func _rng(seed_value: int, room_index: int) -> RandomNumberGenerator:
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = seed_value * 7919 + room_index * 104729
	return rng

static func _clamp_pos(pos: Vector2) -> Vector2:
	return Vector2(clamp(pos.x, 0.0, 1280.0), clamp(pos.y, 0.0, 720.0))

static func _clamp_rect(rect: Rect2) -> Rect2:
	var x: float = clamp(rect.position.x, 0.0, 1280.0 - rect.size.x)
	var y: float = clamp(rect.position.y, 0.0, 720.0 - rect.size.y)
	return Rect2(x, y, rect.size.x, rect.size.y)

static func _push_away(pos: Vector2, avoid: Vector2, min_dist: float) -> Vector2:
	var d: float = pos.distance_to(avoid)
	if d < min_dist and d > 0.0:
		var n: Vector2 = (pos - avoid).normalized()
		return avoid + n * min_dist
	if d < min_dist and d <= 0.0:
		return avoid + Vector2(1.0, 0.0) * min_dist
	return pos

static func _hazard(kind: String, pos: Vector2, size: Vector2, a: Vector2, b: Vector2, period: float, phase: float, dir: Vector2, angle: float, speed: float, state: Dictionary) -> Dictionary:
	return {
		"kind": kind,
		"pos": pos,
		"size": size,
		"a": a,
		"b": b,
		"period": period,
		"phase": phase,
		"dir": dir,
		"angle": angle,
		"speed": speed,
		"state": state,
	}

static func _enforce_distances(hazards: Array, rest: Vector2, slingshot: Vector2, exit_pos: Vector2) -> void:
	for i in range(hazards.size()):
		var h: Dictionary = hazards[i]
		var old: Vector2 = h.pos
		var p: Vector2 = old
		p = _push_away(p, rest, MIN_DIST_LAUNCH)
		p = _push_away(p, slingshot, MIN_DIST_LAUNCH)
		p = _push_away(p, exit_pos, MIN_DIST_EXIT)
		p = _clamp_pos(p)
		var delta: Vector2 = p - old
		if delta != Vector2.ZERO:
			h.pos = p
			if h.has("a") and h.a != Vector2.ZERO:
				h.a = h.a + delta
			if h.has("b") and h.b != Vector2.ZERO:
				h.b = h.b + delta
		hazards[i] = h

# ---------------------------------------------------------------------------
# Walls (axis-aligned Rect2 only; floor slab leaves a 24 px floor at the bottom)
# ---------------------------------------------------------------------------

static func _base_walls() -> Array[Rect2]:
	var walls: Array[Rect2] = []
	# Floor slab (24 px at the bottom).
	walls.append(Rect2(0.0, FLOOR_Y, 1280.0, FLOOR_H))
	# Ceiling.
	walls.append(Rect2(0.0, 0.0, 1280.0, 24.0))
	# Side walls.
	walls.append(Rect2(0.0, 0.0, 24.0, 720.0))
	walls.append(Rect2(1256.0, 0.0, 24.0, 720.0))
	return walls

static func _generate_walls(archetype: String, rng: RandomNumberGenerator) -> Array:
	var walls: Array = _base_walls()

	if archetype == "ramp":
		walls.append(_clamp_rect(Rect2(220.0, 500.0, 300.0, 24.0)))
		walls.append(_clamp_rect(Rect2(520.0, 380.0, 220.0, 24.0)))
		walls.append(_clamp_rect(Rect2(740.0, 270.0, 150.0, 24.0)))
	elif archetype == "pinball":
		walls.append(_clamp_rect(Rect2(300.0, 300.0, 80.0, 80.0)))
		walls.append(_clamp_rect(Rect2(520.0, 200.0, 80.0, 80.0)))
		walls.append(_clamp_rect(Rect2(740.0, 350.0, 80.0, 80.0)))
		walls.append(_clamp_rect(Rect2(920.0, 250.0, 80.0, 80.0)))
	elif archetype == "shaft":
		walls.append(_clamp_rect(Rect2(320.0, 300.0, 200.0, 24.0)))
		walls.append(_clamp_rect(Rect2(560.0, 450.0, 200.0, 24.0)))
		walls.append(_clamp_rect(Rect2(760.0, 200.0, 200.0, 24.0)))
		walls.append(_clamp_rect(Rect2(440.0, 580.0, 200.0, 24.0)))
	elif archetype == "grinder":
		walls.append(_clamp_rect(Rect2(420.0, 300.0, 200.0, 100.0)))
		walls.append(_clamp_rect(Rect2(700.0, 250.0, 150.0, 120.0)))
		walls.append(_clamp_rect(Rect2(540.0, 460.0, 240.0, 80.0)))
	elif archetype == "zigzag":
		walls.append(_clamp_rect(Rect2(300.0, 500.0, 180.0, 24.0)))
		walls.append(_clamp_rect(Rect2(520.0, 400.0, 180.0, 24.0)))
		walls.append(_clamp_rect(Rect2(740.0, 300.0, 180.0, 24.0)))
		walls.append(_clamp_rect(Rect2(920.0, 220.0, 180.0, 24.0)))
	elif archetype == "cavern":
		walls.append(_clamp_rect(Rect2(220.0, 450.0, 160.0, 24.0)))
		walls.append(_clamp_rect(Rect2(440.0, 350.0, 160.0, 24.0)))
		walls.append(_clamp_rect(Rect2(660.0, 280.0, 160.0, 24.0)))
		walls.append(_clamp_rect(Rect2(880.0, 420.0, 160.0, 24.0)))
	elif archetype == "crossfire":
		walls.append(_clamp_rect(Rect2(220.0, 300.0, 120.0, 24.0)))
		walls.append(_clamp_rect(Rect2(560.0, 300.0, 120.0, 24.0)))
		walls.append(_clamp_rect(Rect2(900.0, 300.0, 120.0, 24.0)))
		walls.append(_clamp_rect(Rect2(380.0, 480.0, 120.0, 24.0)))
		walls.append(_clamp_rect(Rect2(740.0, 480.0, 120.0, 24.0)))
	elif archetype == "gauntlet":
		walls.append(_clamp_rect(Rect2(220.0, 420.0, 140.0, 24.0)))
		walls.append(_clamp_rect(Rect2(440.0, 320.0, 140.0, 24.0)))
		walls.append(_clamp_rect(Rect2(660.0, 240.0, 140.0, 24.0)))
		walls.append(_clamp_rect(Rect2(880.0, 380.0, 140.0, 24.0)))
		walls.append(_clamp_rect(Rect2(420.0, 540.0, 200.0, 24.0)))

		# Point 266: breakable crate wall — one stack per generated room, placed
		# beside the coin arc / shortcut line. Fast impact shatters it (speed
		# gate shown by cracks); slow hits bounce normally.
		var _crate_rects: Array = [
			Rect2(420.0, 390.0, 40.0, 40.0),   # ramp
			Rect2(440.0, 340.0, 40.0, 40.0),   # pinball
			Rect2(470.0, 370.0, 40.0, 40.0),   # shaft
			Rect2(560.0, 360.0, 40.0, 40.0),   # grinder
			Rect2(560.0, 340.0, 40.0, 40.0),   # zigzag
			Rect2(500.0, 340.0, 40.0, 40.0),   # cavern
			Rect2(520.0, 340.0, 40.0, 40.0),   # crossfire
			Rect2(540.0, 320.0, 40.0, 40.0),   # gauntlet
		]
		var _ci: int = clamp(ARCHETYPES.find(archetype), 0, 7)
		var _crate_rect: Rect2 = _clamp_rect(_crate_rects[_ci])
		walls.append({"rect": _crate_rect, "kind": "crate", "crate": true, "hp": 3, "max_hp": 3, "crate_seed": rng.randf()})

		return walls

# ---------------------------------------------------------------------------
# Hazards (every dict carries the full canonical field set)
# ---------------------------------------------------------------------------

static func _generate_hazards(archetype: String, idx: int, rng: RandomNumberGenerator, rest: Vector2, slingshot: Vector2, exit_pos: Vector2) -> Array:
	var hazards: Array = []

	if archetype == "ramp":
		# One spring + one saw.
		hazards.append(_hazard("spring", Vector2(600.0, 300.0), Vector2(40.0, 20.0), Vector2.ZERO, Vector2.ZERO, 0.0, 0.0, Vector2(0.3, -0.9).normalized(), 0.0, 0.0, {"dir": Vector2(0.3, -0.9).normalized()}))
		hazards.append(_hazard("saw", Vector2(740.0, 180.0), Vector2(32.0, 32.0), Vector2(740.0, 180.0), Vector2(860.0, 240.0), 3.0, rng.randf(), Vector2(1.0, 0.0), 0.0, 100.0, {"rail": "horizontal"}))

	elif archetype == "pinball":
		var count: int = rng.randi_range(2, 3)
		for _ in range(count):
			var c: Vector2 = Vector2(rng.randi_range(300, 980), rng.randi_range(150, 500))
			hazards.append(_hazard("saw", c, Vector2(28.0, 28.0), c - Vector2(40.0, 0.0), c + Vector2(40.0, 0.0), 2.5, rng.randf(), Vector2(1.0, 0.0), 0.0, 90.0, {}))

	elif archetype == "shaft":
		var count: int = rng.randi_range(2, 4)
		for _ in range(count):
			var p: Vector2 = Vector2(rng.randi_range(300, 900), rng.randi_range(100, 550))
			hazards.append(_hazard("spikes", p, Vector2(60.0, 30.0), Vector2.ZERO, Vector2.ZERO, 0.0, 0.0, Vector2(0.0, 1.0), 0.0, 0.0, {"dir": "down"}))
		# Fans in the shaft help the doll cross the vertical drop (PLAN.md §5).
		hazards.append(_hazard("fan", Vector2(320.0, 400.0), Vector2(80.0, 80.0), Vector2.ZERO, Vector2.ZERO, 0.0, 0.0, Vector2.ZERO, 0.0, 300.0, {}))
		hazards.append(_hazard("fan", Vector2(760.0, 320.0), Vector2(80.0, 80.0), Vector2.ZERO, Vector2.ZERO, 0.0, 0.0, Vector2.ZERO, 0.0, 300.0, {}))

	elif archetype == "grinder":
		# Mid-boss: 2 crushers + 3 saws + 1-2 cannons.
		hazards.append(_hazard("crusher", Vector2(450.0, 100.0), Vector2(60.0, 40.0), Vector2.ZERO, Vector2.ZERO, 2.6, 0.0, Vector2.ZERO, 0.0, 0.0, {"phase": 0.0}))
		hazards.append(_hazard("crusher", Vector2(700.0, 80.0), Vector2(60.0, 40.0), Vector2.ZERO, Vector2.ZERO, 2.6, 1.3, Vector2.ZERO, 0.0, 0.0, {"phase": 1.3}))
		hazards.append(_hazard("saw", Vector2(500.0, 300.0), Vector2(30.0, 30.0), Vector2(420.0, 300.0), Vector2(580.0, 300.0), 2.0, 0.2, Vector2(1.0, 0.0), 0.0, 120.0, {}))
		hazards.append(_hazard("saw", Vector2(720.0, 250.0), Vector2(30.0, 30.0), Vector2(640.0, 250.0), Vector2(800.0, 250.0), 2.2, 0.7, Vector2(1.0, 0.0), 0.0, 110.0, {}))
		hazards.append(_hazard("saw", Vector2(600.0, 420.0), Vector2(30.0, 30.0), Vector2(520.0, 420.0), Vector2(680.0, 420.0), 2.4, 0.4, Vector2(1.0, 0.0), 0.0, 100.0, {}))
		var cannon_count: int = 1 + rng.randi_range(0, 1)
		hazards.append(_hazard("cannon", Vector2(350.0, 300.0), Vector2(20.0, 20.0), Vector2.ZERO, Vector2.ZERO, 2.0, 0.5, Vector2(1.0, 0.0), 0.0, 0.0, {}))
		if cannon_count > 1:
			hazards.append(_hazard("cannon", Vector2(900.0, 350.0), Vector2(20.0, 20.0), Vector2.ZERO, Vector2.ZERO, 2.2, 1.0, Vector2(-1.0, 0.0), 0.0, 0.0, {}))

	elif archetype == "zigzag":
		var count: int = rng.randi_range(1, 2)
		for _ in range(count):
			var p: Vector2 = Vector2(rng.randi_range(300, 950), rng.randi_range(150, 400))
			var a: Vector2 = p - Vector2(0.0, 60.0)
			var b: Vector2 = p + Vector2(0.0, 60.0)
			hazards.append(_hazard("laser", p, Vector2(6.0, 120.0), a, b, 2.4, rng.randf(), Vector2.ZERO, 0.0, 0.0, {"on_frac": 0.5}))

	elif archetype == "cavern":
		# Pits + springs (room 6, so pits are allowed).
		hazards.append(_hazard("pit", Vector2(400.0, 696.0), Vector2(120.0, 24.0), Vector2.ZERO, Vector2.ZERO, 0.0, 0.0, Vector2.ZERO, 0.0, 0.0, {}))
		hazards.append(_hazard("pit", Vector2(700.0, 696.0), Vector2(100.0, 24.0), Vector2.ZERO, Vector2.ZERO, 0.0, 0.0, Vector2.ZERO, 0.0, 0.0, {}))
		hazards.append(_hazard("spring", Vector2(520.0, 330.0), Vector2(40.0, 20.0), Vector2.ZERO, Vector2.ZERO, 0.0, 0.0, Vector2(0.0, -1.0), 0.0, 0.0, {}))
		hazards.append(_hazard("spring", Vector2(820.0, 260.0), Vector2(40.0, 20.0), Vector2.ZERO, Vector2.ZERO, 0.0, 0.0, Vector2(-0.4, -0.9).normalized(), 0.0, 0.0, {}))

	elif archetype == "crossfire":
		# 2-3 cannons + 2 saws.
		var cannon_count: int = 2 + (1 if rng.randf() < 0.5 else 0)
		hazards.append(_hazard("cannon", Vector2(150.0, 300.0), Vector2(20.0, 20.0), Vector2.ZERO, Vector2.ZERO, 2.0, 0.0, Vector2(1.0, 0.0), 0.0, 0.0, {}))
		hazards.append(_hazard("cannon", Vector2(1130.0, 300.0), Vector2(20.0, 20.0), Vector2.ZERO, Vector2.ZERO, 2.2, 1.1, Vector2(-1.0, 0.0), 0.0, 0.0, {}))
		if cannon_count > 2:
			hazards.append(_hazard("cannon", Vector2(640.0, 100.0), Vector2(20.0, 20.0), Vector2.ZERO, Vector2.ZERO, 2.5, 0.6, Vector2(0.0, 1.0), 0.0, 0.0, {}))
		hazards.append(_hazard("saw", Vector2(300.0, 450.0), Vector2(30.0, 30.0), Vector2(240.0, 450.0), Vector2(360.0, 450.0), 2.0, 0.3, Vector2(1.0, 0.0), 0.0, 100.0, {}))
		hazards.append(_hazard("saw", Vector2(980.0, 450.0), Vector2(30.0, 30.0), Vector2(920.0, 450.0), Vector2(1040.0, 450.0), 2.2, 0.8, Vector2(1.0, 0.0), 0.0, 90.0, {}))

	elif archetype == "gauntlet":
		# All types, tightened.
		hazards.append(_hazard("spikes", Vector2(300.0, 300.0), Vector2(60.0, 30.0), Vector2.ZERO, Vector2.ZERO, 0.0, 0.0, Vector2(0.0, 1.0), 0.0, 0.0, {"dir": "down"}))
		hazards.append(_hazard("saw", Vector2(500.0, 250.0), Vector2(30.0, 30.0), Vector2(420.0, 250.0), Vector2(580.0, 250.0), 1.8, 0.1, Vector2(1.0, 0.0), 0.0, 130.0, {}))
		hazards.append(_hazard("cannon", Vector2(120.0, 350.0), Vector2(20.0, 20.0), Vector2.ZERO, Vector2.ZERO, 1.8, 0.0, Vector2(1.0, 0.2).normalized(), 0.0, 0.0, {}))
		hazards.append(_hazard("cannon", Vector2(1160.0, 350.0), Vector2(20.0, 20.0), Vector2.ZERO, Vector2.ZERO, 2.0, 1.0, Vector2(-1.0, 0.2).normalized(), 0.0, 0.0, {}))
		hazards.append(_hazard("crusher", Vector2(640.0, 60.0), Vector2(50.0, 35.0), Vector2.ZERO, Vector2.ZERO, 2.2, 0.5, Vector2.ZERO, 0.0, 0.0, {}))
		hazards.append(_hazard("laser", Vector2(800.0, 300.0), Vector2(6.0, 120.0), Vector2(800.0, 200.0), Vector2(800.0, 400.0), 2.4, 0.7, Vector2.ZERO, 0.0, 0.0, {"on_frac": 0.5}))
		hazards.append(_hazard("fan", Vector2(300.0, 450.0), Vector2(80.0, 80.0), Vector2.ZERO, Vector2.ZERO, 0.0, 0.0, Vector2.ZERO, 0.0, 400.0, {}))
		hazards.append(_hazard("spring", Vector2(900.0, 500.0), Vector2(40.0, 20.0), Vector2.ZERO, Vector2.ZERO, 0.0, 0.0, Vector2(-0.5, -0.87).normalized(), 0.0, 0.0, {}))
		# Pits appear from room 6; the gauntlet (all types, tight) gets one.
		hazards.append(_hazard("pit", Vector2(800.0, 696.0), Vector2(100.0, 24.0), Vector2.ZERO, Vector2.ZERO, 0.0, 0.0, Vector2.ZERO, 0.0, 0.0, {}))

	_enforce_distances(hazards, rest, slingshot, exit_pos)
	return hazards

# ---------------------------------------------------------------------------
# Pickups (coin scatter along the flight arc + risky gem from room 2+)
# ---------------------------------------------------------------------------

static func _generate_pickups(idx: int, rng: RandomNumberGenerator, hazards: Array, slingshot: Vector2, exit_pos: Vector2, count_override: int = -1) -> Array:
	var pickups: Array = []
	var count: int = count_override if count_override >= 0 else COIN_COUNTS[idx]

	var dir: Vector2 = (exit_pos - slingshot).normalized()
	var span: float = slingshot.distance_to(exit_pos)
	var step: float = span / float(count + 1) if span > 0.0 else 0.0

	for i in range(1, count + 1):
		var base: Vector2 = slingshot + dir * (step * float(i))
		var jitter: Vector2 = Vector2(rng.randi_range(-30, 30), rng.randi_range(-40, 40))
		var pos: Vector2 = _clamp_pos(base + jitter)
		pos.y = clamp(pos.y, 60.0, 660.0)
		var value: int = rng.randi_range(1, 5)
		pickups.append({"kind": "coin", "pos": pos, "value": value})

	# Gem star in a risky spot from room 2+ (near the exit, nudged toward a hazard).
	if idx >= 1:
		var gem_pos: Vector2 = exit_pos + Vector2(rng.randi_range(-70, 70), rng.randi_range(-90, -10))
		if hazards.size() > 0:
			var nearest: Dictionary = hazards[0]
			var nearest_d: float = gem_pos.distance_to(hazards[0].pos)
			for h in hazards:
				var d: float = gem_pos.distance_to(h.pos)
				if d < nearest_d:
					nearest_d = d
					nearest = h
			var to_hazard: Vector2 = nearest.pos - gem_pos
			if to_hazard.length() > 0.0:
				gem_pos = gem_pos + to_hazard.normalized() * 40.0
		gem_pos = _clamp_pos(gem_pos)
		gem_pos.x = clamp(gem_pos.x, 100.0, 1180.0)
		gem_pos.y = clamp(gem_pos.y, 100.0, 600.0)
		pickups.append({"kind": "gem", "pos": gem_pos, "value": 25})

		# Point 262: risk-line coin — a second line on a dangerous arc pays 3x,
		# tinted gold-red; the safe line stays normal. Generated rooms only.
		if hazards.size() > 0:
			var risk_color: Color = NVConfig.COLORS["gold"].lerp(NVConfig.COLORS["red"], 0.5)
			for i in range(1, count + 1):
				var base: Vector2 = slingshot + dir * (step * float(i))
				var nearest: Dictionary = hazards[0]
				var nearest_d: float = base.distance_to(hazards[0].pos)
				for h in hazards:
					var d: float = base.distance_to(h.pos)
					if d < nearest_d:
						nearest_d = d
						nearest = h
				var to_hazard: Vector2 = nearest.pos - base
				if to_hazard.length() < 0.001:
					to_hazard = Vector2(1.0, 0.0)
				var pos: Vector2 = _clamp_pos(base + to_hazard.normalized() * 45.0)
				pos.y = clamp(pos.y, 60.0, 660.0)
				pickups.append({"kind": "coin", "pos": pos, "value": rng.randi_range(1, 5) * 3, "color": risk_color})

	# Rare golden power-up: one super-bounce flick (point 115). Pulsing gold
	# glow telegraphs it; granted in main.gd on coin_collected, consumed by _try_launch.
	if idx >= 2 and rng.randf() < clampf(0.05 + float(idx) * 0.01, 0.05, 0.12):
		var pf_pos: Vector2 = slingshot + dir * (span * 0.5)
		pf_pos += Vector2(rng.randi_range(-60, 60), rng.randi_range(-80, 20))
		pf_pos = _clamp_pos(pf_pos)
		pf_pos.x = clamp(pf_pos.x, 140.0, 1140.0)
		pf_pos.y = clamp(pf_pos.y, 120.0, 620.0)
		pickups.append({"kind": "power_flick", "pos": pf_pos})

	return pickups

# ---------------------------------------------------------------------------
# Entry point
# ---------------------------------------------------------------------------

static func generate(seed_value: int, room_index: int) -> Dictionary:
	assert(room_index >= 1)
	# Endless mode: rooms past 8 cycle through archetypes with escalating difficulty.
	var endless_level: int = max(0, room_index - 8)
	var idx: int = (room_index - 1) % 8
	var rng: RandomNumberGenerator = _rng(seed_value, room_index)
	var archetype: String = ARCHETYPES[idx]

	# Point 193: scripted first-30-seconds chain — hand-placed Rooms 1-2 so one
	# good launch flows pad -> coin arc -> wall ricochet -> goal in under 8 s,
	# then Room 2 repeats it tighter and faster. No hazards in either room
	# (hazards start from minute two / room 3+); endless rooms keep the generated archetype.
	if endless_level == 0 and room_index <= 2:
		return _scripted_room(room_index)

	var rest: Vector2 = REST_POSITIONS[idx]
	var exit_pos: Vector2 = EXIT_POSITIONS[idx]
	var slingshot: Vector2 = SLINGSHOT_POS if idx == 0 else rest

	# Exit within ~750 px straight-line of the launch point (playability).
	assert(rest.distance_to(exit_pos) <= MAX_EXIT_DIST + 4.0)

	var walls: Array = _generate_walls(archetype, rng)
	var hazards: Array = _generate_hazards(archetype, idx, rng, rest, slingshot, exit_pos)
	var pickups: Array = _generate_pickups(idx, rng, hazards, slingshot, exit_pos)

	# Endless mode: escalating difficulty past room 8.
	if endless_level > 0:
		hazards = _apply_endless_scaling(hazards, endless_level, rng)
		var coin_count: int = min(24, COIN_COUNTS[idx] + endless_level * 2)
		pickups = _generate_pickups(idx, rng, hazards, slingshot, exit_pos, coin_count)

	var base_flicks: int = BASE_FLICKS[idx]
	if endless_level > 0:
		base_flicks = max(2, base_flicks - endless_level / 3)

	return {
		"index": room_index,
		"archetype": archetype,
		"theme": THEMES[idx],
		"bounds": BOUNDS,
		"slingshot": slingshot,
		"rest": rest,
		"exit": exit_pos,
		"walls": walls,
		"hazards": hazards,
		"pickups": pickups,
		"flicks": base_flicks,
	"tag": ROOM_TAGS.get(archetype, {"name": "UNKNOWN", "color": "#8A93B8"}),
	}

# --- Endless mode difficulty scaling (rooms 9+) ---

static func _apply_endless_scaling(hazards: Array, endless_level: int, rng: RandomNumberGenerator) -> Array:
	var speed_mult: float = 1.0 + 0.3 * float(endless_level)
	var period_mult: float = 1.0 / (1.0 + 0.2 * float(endless_level))
	# Point 201: tune the endless arc so a typical run lands in the 60-120 s window,
	# ending near the player's personal best for the near-best tease.
	# Scale existing hazards: faster movers, shorter cycles.
	for i in range(hazards.size()):
		var h: Dictionary = hazards[i]
		if h.has("speed") and h.speed != null:
			h.speed = float(h.speed) * speed_mult
		if h.has("period") and h.period != null:
			h.period = max(0.6, float(h.period) * period_mult)
		hazards[i] = h
	# Add extra saws as endless level rises.
	var extra_count: int = endless_level
	for _ in range(extra_count):
		var p: Vector2 = Vector2(rng.randi_range(200, 1080), rng.randi_range(150, 550))
		hazards.append(_hazard("saw", p, Vector2(28.0, 28.0), p - Vector2(50.0, 0.0), p + Vector2(50.0, 0.0), 2.0 * period_mult, rng.randf(), Vector2(1.0, 0.0), 0.0, 100.0 * speed_mult, {"rail": "horizontal"}))
	return hazards


# Point 193: scripted first-30-seconds opening rooms. Hand-placed so one good
# launch flows pad -> coin arc -> wall ricochet -> goal in under 8 s; Room 2
# repeats the same chain tighter and faster. No hazards in either room
# (hazards begin from minute two / room 3+). Endless rooms are unaffected.
static func _scripted_room(room_index: int) -> Dictionary:
	if room_index == 1:
		# Pad -> coin arc -> ceiling backboard ricochet -> goal. Near-max power
		# up-right grazes the backboard near its apex, then drops into the exit.
		var slingshot: Vector2 = Vector2(140.0, 560.0)
		var rest: Vector2 = Vector2(200.0, 540.0)
		var exit_pos: Vector2 = Vector2(660.0, 340.0)
		var walls: Array[Rect2] = _base_walls()
		walls.append(Rect2(500.0, 160.0, 160.0, 24.0))  # ricochet backboard above the goal
		var pickups: Array = [
			{"kind": "coin", "pos": Vector2(290.0, 470.0), "value": 1},
			{"kind": "coin", "pos": Vector2(410.0, 400.0), "value": 1},
			{"kind": "coin", "pos": Vector2(530.0, 340.0), "value": 1},
			{"kind": "coin", "pos": Vector2(620.0, 290.0), "value": 1},
		]
		return {
			"index": 1,
			"archetype": "ramp",
			"theme": 0,
			"bounds": BOUNDS,
			"slingshot": slingshot,
			"rest": rest,
			"exit": exit_pos,
			"walls": walls,
			"hazards": [],
			"pickups": pickups,
			"flicks": BASE_FLICKS[0],
			"tag": ROOM_TAGS.get("ramp", {"name": "UNKNOWN", "color": "#8A93B8"}),
		}
	# Room 2: same chain, tighter arc, faster clear. Hit the backboard on the
	# way up, ricochet straight down into the goal.
	var rest: Vector2 = Vector2(220.0, 520.0)
	var exit_pos: Vector2 = Vector2(563.0, 380.0)
	var walls: Array[Rect2] = _base_walls()
	walls.append(Rect2(420.0, 200.0, 160.0, 24.0))  # ricochet backboard above the goal
	var pickups: Array = [
		{"kind": "coin", "pos": Vector2(320.0, 460.0), "value": 1},
		{"kind": "coin", "pos": Vector2(420.0, 400.0), "value": 1},
		{"kind": "coin", "pos": Vector2(490.0, 350.0), "value": 1},
		{"kind": "coin", "pos": Vector2(500.0, 240.0), "value": 1},
	]
	return {
		"index": 2,
		"archetype": "pinball",
		"theme": 0,
		"bounds": BOUNDS,
		"slingshot": rest,
		"rest": rest,
		"exit": exit_pos,
		"walls": walls,
		"hazards": [],
		"pickups": pickups,
		"flicks": BASE_FLICKS[1],
		"tag": ROOM_TAGS.get("pinball", {"name": "UNKNOWN", "color": "#8A93B8"}),
	}