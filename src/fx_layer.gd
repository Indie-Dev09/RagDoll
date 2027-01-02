# src/fx_layer.gd — fx agent
# class_name NVFXLayer extends Node2D
# Owns: pooled, capped additive visual FX (particles, numbers, rings, bolts,
#       afterimages, trails, screen flash). Parent: world node; z_index set by
#       parent. Coordinates are screen/world (1280x720). Draws nothing permanent.
#
# Caps: particles 800, numbers 90, rings 48, bolts 24, afterimages 24, trails 240.
# When a pool is full the oldest entry is dropped so arrays never grow unbounded.
# Draw order (_draw): trails, afterimages, rings, particles, bolts, numbers, flash.

extends Node2D
class_name NVFXLayer

# --- Caps (docs/CONTRACT.md, section fx_layer.gd) ---
const CAP_PARTICLES: int = 400
const CAP_NUMBERS: int = 60
const CAP_RINGS: int = 48
const CAP_BOLTS: int = 24
const CAP_AFTERIMAGES: int = 24
const CAP_TRAILS: int = 120
const CAP_SPEEDLINES: int = 60
const CAP_CONFETTI: int = 80
const CAP_TRACK_MARKS: int = 40
const CAP_SMOKE_PUFFS: int = 24
const CAP_GLOSS_STREAKS: int = 18

# --- Tuning ---
const NUMBER_RISE_SPEED: float = 44.0   # pixels per second, upward
const PARTICLE_DRAG: float = 5.0        # velocity decay per second
const AFTERIMAGE_LIFE: float = 0.22     # seconds
const OUTLINE_ALPHA: float = 0.9        # dark outline alpha for crit numbers
const CONFETTI_GRAVITY: float = 420.0   # pixels per second squared
const CONFETTI_DRAG: float = 2.0        # velocity decay per second

# Palette shortcuts (mirrors NVConfig.COLORS; kept local so defaults stay constant).
const COLOR_CYAN: Color = Color(0.21, 0.91, 1.0, 1.0)   # #35E8FF
const COLOR_GOLD: Color = Color(1.0, 0.82, 0.29, 1.0)   # #FFD24A
const COLOR_SLATE: Color = Color(0.16, 0.19, 0.30, 1.0) # #2A2F4A
const COLOR_INK: Color = Color(0.06, 0.06, 0.10, 1.0)   # #0F0F1A

var _font: Font
# Point 179: low-end perf guard — when set, particle spawn counts are halved.
var _low_end: bool = false
# Point 254: render quality tier (0=high, 1=med, 2=low). Dropped automatically
# by main.gd when FPS stays under 45 for 3 s; each tier cuts particle counts.
var _quality_tier: int = 0

# Point 254: apply the quality tier to a spawn count — tier 1 halves, tier 2
# quarters (never below 1).
func _quality_count(count: int) -> int:
	return max(1, count >> _quality_tier)

# Point 254: set the render quality tier (0=high, 1=med, 2=low).
func set_quality_tier(tier: int) -> void:
	_quality_tier = clamp(int(tier), 0, 2)
# Point 219: off-screen culling — camera rect (+200px margin) passed from main.gd;
# particles outside it are not simulated or drawn.
var _camera_rect: Rect2 = Rect2(0.0, 0.0, 1280.0, 720.0)

# Point 219: set the camera rect (+ margin) for off-screen culling.
func set_camera_rect(rect: Rect2) -> void:
	_camera_rect = Rect2(rect.position - Vector2(200.0, 200.0), rect.size + Vector2(400.0, 400.0))

# Pools. Insertion order = age order; the oldest entry is dropped at cap.
var _particles: Array[Dictionary] = []
var _numbers: Array[Dictionary] = []
var _rings: Array[Dictionary] = []
var _bolts: Array[Dictionary] = []
var _afterimages: Array[Dictionary] = []
var _trails: Array[Dictionary] = []
# Point 183: momentum trail ribbon — pooled ribbon vertices, fade by speed.
var _ribbon: Array[Dictionary] = []
var _speedlines: Array[Dictionary] = []
var _confetti: Array[Dictionary] = []
var _track_marks: Array[Dictionary] = []
var _smoke_puffs: Array[Dictionary] = []
var _gloss_streaks: Array[Dictionary] = []
var _flashes: Array[Dictionary] = []

func _ready() -> void:
	_font = ThemeDB.fallback_font
	var mat: CanvasItemMaterial = CanvasItemMaterial.new()
	mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	set_custom_material(mat)

func clear() -> void:
	_particles.clear()
	_numbers.clear()
	_rings.clear()
	_bolts.clear()
	_afterimages.clear()
	_trails.clear()
	# Point 183: clear the ribbon pool.
	_ribbon.clear()
	_speedlines.clear()
	_confetti.clear()
	_track_marks.clear()
	_smoke_puffs.clear()
	_gloss_streaks.clear()
	_flashes.clear()
	queue_redraw()

# Point 220: read-only pool size for the soak-test debug overlay (live particles).
func get_live_count() -> int:
	return _particles.size()

func _push(pool: Array[Dictionary], entry: Dictionary, cap: int) -> void:
	if pool.size() >= cap:
		pool.remove_at(0)
	pool.push_back(entry)
	queue_redraw()

# Point 179: low-end mode halves particle spawn counts.
func set_low_end(low_end: bool) -> void:
	_low_end = low_end

func burst(pos: Vector2, color: Color, count: int = 12, speed: float = 180.0, life: float = 0.45, size: float = 3.0) -> void:
	count = _quality_count(count)
	if _low_end:
		count = max(1, count / 2)
	for _ in range(count):
		var dir: Vector2 = Vector2(rand_range(-1.0, 1.0), rand_range(-1.0, 1.0))
		if dir.length_squared() < 0.01:
			dir = Vector2(1.0, 0.0)
		dir = dir.normalized()
		var entry: Dictionary = {
			"pos": pos,
			"vel": dir * speed * (0.7 + randf() * 0.6),
			"color": color,
			"size": size * (0.7 + randf() * 0.6),
			"age": 0.0,
			"life": max(0.1, life * (0.8 + randf() * 0.4)),
		}
		_push(_particles, entry, CAP_PARTICLES)

# Point 241: head-hit star burst — particles radiate in sharp star spikes on
# hard hits to the head, so head impacts read clearly from body impacts.
func star_burst(pos: Vector2, color: Color, count: int = 8, radius: float = 26.0, speed: float = 240.0, life: float = 0.35) -> void:
	count = _quality_count(count)
	if _low_end:
		count = max(1, count / 2)
	var spike: float = TAU / float(max(count, 1))
	for i in range(count):
		var ang: float = float(i) * spike
		var dir: Vector2 = Vector2(cos(ang), sin(ang))
		var entry: Dictionary = {
			"pos": pos,
			"vel": dir * speed,
			"color": color,
			"size": 3.0,
			"age": 0.0,
			"life": life,
		}
		_push(_particles, entry, CAP_PARTICLES)

func spark(pos: Vector2, color: Color, direction: Vector2, count: int = 6, speed: float = 240.0, life: float = 0.3) -> void:
	count = _quality_count(count)
	var dir: Vector2 = direction
	if dir.length_squared() < 0.01:
		dir = Vector2(1.0, 0.0)
	dir = dir.normalized()
	for _ in range(count):
		var spread: float = rand_range(-0.4, 0.4)
		var d: Vector2 = dir.rotated(spread)
		var entry: Dictionary = {
			"pos": pos,
			"vel": d * speed * (0.8 + randf() * 0.4),
			"color": color,
			"size": 2.0 * (0.7 + randf() * 0.6),
			"age": 0.0,
			"life": max(0.05, life * (0.8 + randf() * 0.5)),
		}
		_push(_particles, entry, CAP_PARTICLES)

func damage_number(pos: Vector2, value, color: Color, crit: bool = false, label: String = "", scale: float = 1.0, rot: float = 0.0) -> void:
	var text: String
	if label != "":
		text = label
	elif value is int or value is float:
		text = str(int(value))
	else:
		text = str(value)
	var entry: Dictionary = {
		"pos": pos,
		"text": text,
		"color": color,
		"age": 0.0,
		"life": 1.2 if crit else 0.9,
		"drift": rand_range(-24.0, 24.0),
		"crit": crit,
		"size": int((36 if crit else 20) * clampf(scale, 0.5, 3.0)),
		"rot": rot,
	}
	_push(_numbers, entry, CAP_NUMBERS)

func afterimage(pos: Vector2, dir: Vector2, color: Color) -> void:
	var d: Vector2 = dir
	if d.length_squared() < 0.01:
		d = Vector2(1.0, 0.0)
	d = d.normalized()
	var entry: Dictionary = {
		"pos": pos,
		"dir": d,
		"color": color,
		"age": 0.0,
		"life": AFTERIMAGE_LIFE,
	}
	_push(_afterimages, entry, CAP_AFTERIMAGES)

func ring(pos: Vector2, radius: float, color: Color, life: float = 0.35, width: float = 4.0, fill: bool = false) -> void:
	var entry: Dictionary = {
		"pos": pos,
		"radius": max(1.0, radius),
		"color": color,
		"age": 0.0,
		"life": max(0.05, life),
		"width": max(1.0, width),
		"fill": fill,
	}
	_push(_rings, entry, CAP_RINGS)

# Point 176: portal swirl — concentric rings at a portal exit, capped by CAP_RINGS.
func portal_swirl(pos: Vector2, color: Color = NVConfig.COLORS.cyan, rings: int = 4) -> void:
	var r: float = 8.0
	for _ in range(rings):
		ring(pos, r, color, life=0.5, width=3.0)
		r += 10.0

func lightning(points: PackedVector2Array, color: Color, life: float = 0.18, width: float = 3.0) -> void:
	if points.size() < 2:
		return
	var entry: Dictionary = {
		"points": points,
		"color": color,
		"age": 0.0,
		"life": max(0.05, life),
		"width": max(1.0, width),
	}
	_push(_bolts, entry, CAP_BOLTS)

func trail(pos: Vector2, color: Color, radius: float = 3.0, life: float = 0.3) -> void:
	var entry: Dictionary = {
		"pos": pos,
		"color": color,
		"radius": max(0.5, radius),
		"age": 0.0,
		"life": max(0.05, life),
	}
	_push(_trails, entry, CAP_TRAILS)

# Point 183: pooled momentum trail ribbon — each step adds a ribbon vertex; fade by speed.
func trail_ribbon_step(pos: Vector2, color: Color, speed: float) -> void:
	var life: float = clampf(0.12 + speed / 1500.0, 0.06, 0.45)
	var entry: Dictionary = {
		"pos": pos,
		"color": color,
		"age": 0.0,
		"life": life,
		"speed": speed,
	}
	_push(_ribbon, entry, CAP_TRAILS)

# Point 184: close the momentum trail ribbon on landing; existing vertices fade out naturally.
func trail_ribbon_close() -> void:
	_ribbon.clear()
	queue_redraw()

# Speed lines: short streaks that trail behind the doll at high velocity.
func speed_lines(pos: Vector2, dir: Vector2, count: int = 8, length: float = 40.0, color: Color = COLOR_CYAN, life: float = 0.12) -> void:
	var d: Vector2 = dir
	if d.length_squared() < 0.01:
		d = Vector2(1.0, 0.0)
	d = d.normalized()
	var side: Vector2 = Vector2(-d.y, d.x)
	for _ in range(count):
		var t: float = randf()
		var entry: Dictionary = {
			"pos": pos - d * (16.0 + t * (length - 16.0)) + side * rand_range(-8.0, 8.0),
			"dir": d,
			"len": 10.0 + randf() * 22.0,
			"color": color,
			"age": 0.0,
			"life": max(0.05, life * (0.7 + randf() * 0.6)),
		}
		_push(_speedlines, entry, CAP_SPEEDLINES)

# Dust puff: muted particles that settle with gravity (landings, bounces).
func dust_burst(pos: Vector2, color: Color = COLOR_SLATE, count: int = 10, speed: float = 110.0, life: float = 0.6) -> void:
	count = _quality_count(count)
	for _ in range(count):
		var dir: Vector2 = Vector2(rand_range(-1.0, 1.0), rand_range(-1.0, 1.0))
		if dir.length_squared() < 0.01:
			dir = Vector2(1.0, 0.0)
		dir = dir.normalized()
		var entry: Dictionary = {
			"pos": pos,
			"vel": dir * speed * (0.5 + randf() * 0.9),
			"color": color,
			"size": 3.0 * (0.6 + randf() * 0.8),
			"age": 0.0,
			"life": max(0.3, life * (0.8 + randf() * 0.6)),
			"gravity": true,
			"drag_mult": 0.8,
		}
		_push(_particles, entry, CAP_PARTICLES)

# Directional spark burst (hard impacts, springs, fan hits).
func spark_burst(pos: Vector2, direction: Vector2, count: int = 8, speed: float = 320.0, life: float = 0.5, color: Color = COLOR_GOLD) -> void:
	count = _quality_count(count)
	var d: Vector2 = direction
	if d.length_squared() < 0.01:
		d = Vector2(1.0, 0.0)
	d = d.normalized()
	for _ in range(count):
		var spread: float = rand_range(-0.5, 0.5)
		var dd: Vector2 = d.rotated(spread)
		var entry: Dictionary = {
			"pos": pos,
			"vel": dd * speed * (0.7 + randf() * 0.6),
			"color": color,
			"size": 2.0 * (0.7 + randf() * 0.6),
			"age": 0.0,
			"life": max(0.2, life * (0.8 + randf() * 0.6)),
			"drag_mult": 0.3,
		}
		_push(_particles, entry, CAP_PARTICLES)

# Confetti burst: spinning rectangles with drift and gravity (room clears, chains).
func confetti_burst(pos: Vector2, count: int = 16, speed: float = 260.0, life: float = 1.0, color: Color = COLOR_GOLD) -> void:
	count = _quality_count(count)
	for _ in range(count):
		var dir: Vector2 = Vector2(rand_range(-1.0, 1.0), rand_range(-1.0, -0.3))
		if dir.length_squared() < 0.01:
			dir = Vector2(0.0, -1.0)
		dir = dir.normalized()
		var entry: Dictionary = {
			"pos": pos,
			"vel": dir * speed * (0.6 + randf() * 0.8),
			"rot": randf() * TAU,
			"rot_vel": rand_range(-8.0, 8.0),
			"color": color,
			"size": 6.0 + randf() * 10.0,
			"age": 0.0,
			"life": max(0.4, life * (0.7 + randf() * 0.6)),
		}
		_push(_confetti, entry, CAP_CONFETTI)

# Track marks: long-lived fading scrape lines left where the ragdoll slides or
# bounces hard (point 57). Pooled and capped; each mark fades to transparent.
func track_marks(pos: Vector2, dir: Vector2, length: float, color: Color = COLOR_SLATE, life: float = 2.5) -> void:
	var d: Vector2 = dir
	if d.length_squared() < 0.01:
		d = Vector2(1.0, 0.0)
	d = d.normalized()
	var entry: Dictionary = {
		"pos": pos,
		"dir": d,
		"len": max(8.0, length),
		"color": color,
		"age": 0.0,
		"life": max(0.5, life),
	}
	_push(_track_marks, entry, CAP_TRACK_MARKS)

# Smoke puff: layered translucent dust/smoke with soft edges on impacts and
# slides (point 68). Expands and fades out.
func smoke_puff(pos: Vector2, radius: float = 24.0, color: Color = COLOR_SLATE, life: float = 1.0) -> void:
	var entry: Dictionary = {
		"pos": pos,
		"radius": max(4.0, radius),
		"color": color,
		"age": 0.0,
		"life": max(0.3, life),
	}
	_push(_smoke_puffs, entry, CAP_SMOKE_PUFFS)

# Gloss streak: short moving reflection streak on metal hazards / cannon / coins
# (point 67). Drawn as a bright thin highlight that fades.
func gloss_streak(pos: Vector2, dir: Vector2, length: float = 28.0, color: Color = COLOR_CYAN, life: float = 0.35) -> void:
	var d: Vector2 = dir
	if d.length_squared() < 0.01:
		d = Vector2(1.0, 0.0)
	d = d.normalized()
	var entry: Dictionary = {
		"pos": pos,
		"dir": d,
		"len": max(6.0, length),
		"color": color,
		"age": 0.0,
		"life": max(0.1, life),
	}
	_push(_gloss_streaks, entry, CAP_GLOSS_STREAKS)

# Ambient particles: slow drifting dust/pollen/fireflies, warm-lit, low count.
func ambient(pos: Vector2, color: Color = COLOR_GOLD, count: int = 3, speed: float = 25.0, life: float = 2.5) -> void:
	count = _quality_count(count)
	for _ in range(count):
		var dir: Vector2 = Vector2(rand_range(-1.0, 1.0), rand_range(-1.0, 1.0))
		if dir.length_squared() < 0.01:
			dir = Vector2(1.0, 0.0)
		dir = dir.normalized()
		var entry: Dictionary = {
			"pos": pos,
			"vel": dir * speed * (0.4 + randf() * 0.8),
			"color": color,
			"size": 1.5 * (0.7 + randf() * 0.9),
			"age": 0.0,
			"life": max(1.0, life * (0.8 + randf() * 0.8)),
			"drag_mult": 0.2,
		}
		_push(_particles, entry, CAP_PARTICLES)

func screen_flash(color: Color, alpha: float = 0.2, life: float = 0.2) -> void:
	var entry: Dictionary = {
		"color": color,
		"alpha": clamp(alpha, 0.0, 1.0),
		"age": 0.0,
		"life": max(0.05, life),
	}
	_push(_flashes, entry, 1)
	queue_redraw()

# Point 219: true when a world position is outside the camera rect (+ margin).
func _culled(pos: Vector2) -> bool:
	return not _camera_rect.has_point(pos)

func update(delta: float) -> void:
	var alive: bool = false

	# --- particles ---
	for i in range(_particles.size() - 1, -1, -1):
		var p: Dictionary = _particles[i]
		p["age"] = p["age"] + delta
		var t: float = p["age"] / p["life"]
		if t >= 1.0:
			_particles.remove_at(i)
			continue
		# Point 219: skip simulating off-screen particles (they still age out).
		if _culled(p["pos"]):
			continue
		alive = true
		var pos: Vector2 = p["pos"]
		var vel: Vector2 = p["vel"]
		pos = pos + vel * delta
		var drag: float = PARTICLE_DRAG * float(p.get("drag_mult", 1.0))
		vel = vel * (1.0 - delta * drag)
		if p.has("gravity"):
			vel = vel + Vector2(0.0, 320.0) * delta
		p["pos"] = pos
		p["vel"] = vel

	# --- speedlines (short streaks behind fast doll) ---
	for i in range(_speedlines.size() - 1, -1, -1):
		var sl: Dictionary = _speedlines[i]
		sl["age"] = sl["age"] + delta
		if sl["age"] / sl["life"] >= 1.0:
			_speedlines.remove_at(i)
			continue
		alive = true

	# --- numbers (rise, fade, random horizontal drift) ---
	for i in range(_numbers.size() - 1, -1, -1):
		var n: Dictionary = _numbers[i]
		n["age"] = n["age"] + delta
		var t: float = n["age"] / n["life"]
		if t >= 1.0:
			_numbers.remove_at(i)
			continue
		alive = true
		var np: Vector2 = n["pos"]
		np = np + Vector2(n["drift"] * delta, -NUMBER_RISE_SPEED * delta)
		n["pos"] = np

	# --- rings ---
	for i in range(_rings.size() - 1, -1, -1):
		var rn: Dictionary = _rings[i]
		rn["age"] = rn["age"] + delta
		if rn["age"] / rn["life"] >= 1.0:
			_rings.remove_at(i)
			continue
		alive = true

	# --- afterimages ---
	for i in range(_afterimages.size() - 1, -1, -1):
		var im: Dictionary = _afterimages[i]
		im["age"] = im["age"] + delta
		if im["age"] / im["life"] >= 1.0:
			_afterimages.remove_at(i)
			continue
		alive = true

	# --- confetti (spinning rectangles) ---
	for i in range(_confetti.size() - 1, -1, -1):
		var cf: Dictionary = _confetti[i]
		cf["age"] = cf["age"] + delta
		if cf["age"] / cf["life"] >= 1.0:
			_confetti.remove_at(i)
			continue
		alive = true
		cf["pos"] = cf["pos"] + cf["vel"] * delta
		cf["vel"] = cf["vel"] * (1.0 - delta * CONFETTI_DRAG)
		cf["vel"] = cf["vel"] + Vector2(0.0, CONFETTI_GRAVITY) * delta
		cf["rot"] = cf["rot"] + cf["rot_vel"] * delta

	# --- track marks (persistent fading scrape lines) ---
	for i in range(_track_marks.size() - 1, -1, -1):
		var tm: Dictionary = _track_marks[i]
		tm["age"] = tm["age"] + delta
		if tm["age"] / tm["life"] >= 1.0:
			_track_marks.remove_at(i)
			continue
		alive = true

	# --- smoke puffs (expand and fade) ---
	for i in range(_smoke_puffs.size() - 1, -1, -1):
		var sp: Dictionary = _smoke_puffs[i]
		sp["age"] = sp["age"] + delta
		if sp["age"] / sp["life"] >= 1.0:
			_smoke_puffs.remove_at(i)
			continue
		alive = true

	# --- gloss streaks (short fading highlights) ---
	for i in range(_gloss_streaks.size() - 1, -1, -1):
		var gs: Dictionary = _gloss_streaks[i]
		gs["age"] = gs["age"] + delta
		if gs["age"] / gs["life"] >= 1.0:
			_gloss_streaks.remove_at(i)
			continue
		alive = true

	# --- bolts ---
	for i in range(_bolts.size() - 1, -1, -1):
		var bt: Dictionary = _bolts[i]
		bt["age"] = bt["age"] + delta
		if bt["age"] / bt["life"] >= 1.0:
			_bolts.remove_at(i)
			continue
		alive = true

	# --- trails ---
	for i in range(_trails.size() - 1, -1, -1):
		var tr: Dictionary = _trails[i]
		tr["age"] = tr["age"] + delta
		if tr["age"] / tr["life"] >= 1.0:
			_trails.remove_at(i)
			continue
		alive = true

	# Point 183: ribbon — age vertices, drop dead ones.
	for i in range(_ribbon.size() - 1, -1, -1):
		var r: Dictionary = _ribbon[i]
		r["age"] = r["age"] + delta
		if r["age"] / r["life"] >= 1.0:
			_ribbon.remove_at(i)
			continue
		alive = true

	# --- flashes ---
	for i in range(_flashes.size() - 1, -1, -1):
		var fl: Dictionary = _flashes[i]
		fl["age"] = fl["age"] + delta
		if fl["age"] / fl["life"] >= 1.0:
			_flashes.remove_at(i)
			continue
		alive = true

	if alive:
		queue_redraw()

func _draw() -> void:
	var t: float
	var c: Color
	var a: float

	# 1. trails — small fading additive dots
	for tr in _trails:
		t = tr["age"] / tr["life"]
		c = tr["color"]
		c.a = c.a * (1.0 - t)
		draw_circle(tr["pos"], tr["radius"] * (1.0 - t * 0.5), c)

	# Point 183: ribbon — fading connected line strip, width by speed.
	if _ribbon.size() > 1:
		for i in range(1, _ribbon.size()):
			var p0: Vector2 = _ribbon[i - 1]["pos"]
			var p1: Vector2 = _ribbon[i]["pos"]
			var t: float = _ribbon[i]["age"] / _ribbon[i]["life"]
			var c: Color = _ribbon[i]["color"]
			c.a = c.a * (1.0 - t)
			var speed: float = _ribbon[i].has("speed") and float(_ribbon[i]["speed"]) or 0.0
			var w: float = clampf(speed / 300.0, 1.0, 5.0)
			draw_line(p0, p1, c, w)

	# 1b. speedlines — short fading streaks behind the doll
	for sl in _speedlines:
		t = sl["age"] / sl["life"]
		c = sl["color"]
		c.a = c.a * (1.0 - t)
		var sl_dir: Vector2 = sl["dir"]
		var sl_len: float = sl["len"]
		var sl_start: Vector2 = sl["pos"]
		var sl_end: Vector2 = sl["pos"] + sl_dir * sl_len
		draw_line(sl_start, sl_end, c, 2.0)
		# motion blur: faint tail behind
		draw_line(sl_start, sl_start - sl_dir * sl_len * 0.5, Color(c.r, c.g, c.b, c.a * 0.4), 1.0)

	# 2. afterimages — fading disc plus direction arc
	for im in _afterimages:
		t = im["age"] / im["life"]
		c = im["color"]
		c.a = c.a * (1.0 - t)
		var r: float = 6.0 * (1.0 - t * 0.5)
		draw_circle(im["pos"], r, c)
		var tip: Vector2 = im["pos"] + im["dir"] * (16.0 * (1.0 - t * 0.25))
		draw_line(im["pos"], tip, c, 2.0)
		var ang: float = im["dir"].angle()
		draw_circle_arc(im["pos"], r * 1.5, ang - 0.7, ang + 0.7, c, 2.0)

	# 1c. confetti — spinning fading rectangles
	for cf in _confetti:
		t = cf["age"] / cf["life"]
		c = cf["color"]
		c.a = c.a * (1.0 - t)
		var cf_size: float = cf["size"] * (1.0 - t * 0.5)
		var cf_rot: float = cf["rot"]
		var cf_half: float = cf_size * 0.5
		var cf_pts: PackedVector2Array = PackedVector2Array([
			Vector2(-cf_half, -cf_half).rotated(cf_rot),
			Vector2(cf_half, -cf_half).rotated(cf_rot),
			Vector2(cf_half, cf_half).rotated(cf_rot),
			Vector2(-cf_half, cf_half).rotated(cf_rot),
		])
		var cf_center: Vector2 = cf["pos"]
		var cf_draw_pts: PackedVector2Array = PackedVector2Array()
		for cp in cf_pts:
			cf_draw_pts.append(cf_center + cp)
		# Close the polygon
		cf_draw_pts.append(cf_draw_pts[0])
		for seg in range(1, cf_draw_pts.size()):
			draw_line(cf_draw_pts[seg - 1], cf_draw_pts[seg], c, 2.0)

	# 1d. track marks — long-lived fading scrape lines (point 57)
	for tm in _track_marks:
		t = tm["age"] / tm["life"]
		c = tm["color"]
		c.a = c.a * (1.0 - t)
		var tm_dir: Vector2 = tm["dir"]
		var tm_len: float = tm["len"]
		var tm_start: Vector2 = tm["pos"]
		var tm_end: Vector2 = tm["pos"] + tm_dir * tm_len
		draw_line(tm_start, tm_end, c, 2.0)
		# soft fade edges: fainter parallel line beside it
		var side: Vector2 = Vector2(-tm_dir.y, tm_dir.x)
		draw_line(tm_start + side * 1.0, tm_end + side * 1.0, Color(c.r, c.g, c.b, c.a * 0.35), 1.0)

	# 1e. smoke puffs — layered translucent dust with soft edges (point 68)
	for sp in _smoke_puffs:
		t = sp["age"] / sp["life"]
		c = sp["color"]
		c.a = c.a * (1.0 - t) * 0.5
		var sr: float = sp["radius"] * (0.4 + 0.6 * t)
		draw_circle(sp["pos"], sr, c)
		draw_circle(sp["pos"], sr * 0.5, Color(c.r, c.g, c.b, c.a * 0.6))

	# 1f. gloss streaks — moving reflection highlights on metal (point 67)
	for gs in _gloss_streaks:
		t = gs["age"] / gs["life"]
		c = gs["color"]
		c.a = c.a * (1.0 - t)
		var gs_dir: Vector2 = gs["dir"]
		var gs_len: float = gs["len"]
		var gs_start: Vector2 = gs["pos"]
		var gs_end: Vector2 = gs["pos"] + gs_dir * gs_len
		draw_line(gs_start, gs_end, c, 2.0)
		draw_line(gs_start, gs_start - gs_dir * gs_len * 0.35, Color(c.r, c.g, c.b, c.a * 0.45), 1.0)

	# 3. rings — expanding arc, optional soft fill
	for rn in _rings:
		t = rn["age"] / rn["life"]
		var cr: float = rn["radius"] * t
		c = rn["color"]
		c.a = c.a * (1.0 - t)
		if rn["fill"]:
			draw_circle(rn["pos"], cr, Color(c.r, c.g, c.b, c.a * 0.30))
		draw_circle_arc(rn["pos"], cr, 0.0, 2.0 * PI, c, rn["width"])

	# 4. particles — fading dots
	for pt in _particles:
		# Point 219: skip drawing off-screen particles.
		if _culled(pt["pos"]):
			continue
		t = pt["age"] / pt["life"]
		c = pt["color"]
		c.a = c.a * (1.0 - t)
		draw_circle(pt["pos"], pt["size"] * (1.0 - t * 0.4), c)

	# 5. bolts — dim wide body plus bright thin core
	for bt in _bolts:
		t = bt["age"] / bt["life"]
		c = bt["color"]
		var ca: float = c.a * (1.0 - t)
		var pts: PackedVector2Array = bt["points"]
		var thick: float = bt["width"]
		for seg in range(1, pts.size()):
			draw_line(pts[seg - 1], pts[seg], Color(c.r, c.g, c.b, ca * 0.35), thick * 1.8)
		for seg in range(1, pts.size()):
			draw_line(pts[seg - 1], pts[seg], Color(c.r, c.g, c.b, ca), thick * 0.5)

	# 6. numbers — built-in font; crit = larger text with thick dark outline
	for nm in _numbers:
		t = nm["age"] / nm["life"]
		a = 1.0 - t
		c = nm["color"]
		var np: Vector2 = nm["pos"]
		var text: String = nm["text"]
		var size: int = nm["size"]
		var nr: float = float(nm.get("rot", 0.0))
		if nr != 0.0:
			draw_set_transform(np, nr, Vector2.ONE)
		if nm["crit"]:
			var off: int = 3
			var oc: Color = Color(0.0, 0.0, 0.0, OUTLINE_ALPHA * a)
			draw_string(np + Vector2(-off, -off), text, _font, size, oc)
			draw_string(np + Vector2(off, -off), text, _font, size, oc)
			draw_string(np + Vector2(-off, off), text, _font, size, oc)
			draw_string(np + Vector2(off, off), text, _font, size, oc)
		draw_string(np, text, _font, size, Color(c.r, c.g, c.b, c.a * a))
		if nr != 0.0:
			draw_set_transform(np, 0.0, Vector2.ONE)

	# 7. flash — full-viewport additive rect, fades out
	for fl in _flashes:
		t = fl["age"] / fl["life"]
		c = fl["color"]
		c.a = fl["alpha"] * (1.0 - t)
		draw_rect(get_viewport_rect(), c)
