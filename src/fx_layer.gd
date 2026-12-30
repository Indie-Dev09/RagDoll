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
const CAP_PARTICLES: int = 800
const CAP_NUMBERS: int = 90
const CAP_RINGS: int = 48
const CAP_BOLTS: int = 24
const CAP_AFTERIMAGES: int = 24
const CAP_TRAILS: int = 240
const CAP_SPEEDLINES: int = 100
const CAP_CONFETTI: int = 160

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

# Pools. Insertion order = age order; the oldest entry is dropped at cap.
var _particles: Array[Dictionary] = []
var _numbers: Array[Dictionary] = []
var _rings: Array[Dictionary] = []
var _bolts: Array[Dictionary] = []
var _afterimages: Array[Dictionary] = []
var _trails: Array[Dictionary] = []
var _speedlines: Array[Dictionary] = []
var _confetti: Array[Dictionary] = []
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
	_speedlines.clear()
	_confetti.clear()
	_flashes.clear()
	queue_redraw()

func _push(pool: Array[Dictionary], entry: Dictionary, cap: int) -> void:
	if pool.size() >= cap:
		pool.remove_at(0)
	pool.push_back(entry)
	queue_redraw()

func burst(pos: Vector2, color: Color, count: int = 12, speed: float = 180.0, life: float = 0.45, size: float = 3.0) -> void:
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

func spark(pos: Vector2, color: Color, direction: Vector2, count: int = 6, speed: float = 240.0, life: float = 0.3) -> void:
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

func damage_number(pos: Vector2, value, color: Color, crit: bool = false, label: String = "") -> void:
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
		"size": 36 if crit else 20,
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

# Ambient particles: slow drifting dust/pollen/fireflies, warm-lit, low count.
func ambient(pos: Vector2, color: Color = COLOR_GOLD, count: int = 3, speed: float = 25.0, life: float = 2.5) -> void:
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
		if nm["crit"]:
			var off: int = 3
			var oc: Color = Color(0.0, 0.0, 0.0, OUTLINE_ALPHA * a)
			draw_string(np + Vector2(-off, -off), text, _font, size, oc)
			draw_string(np + Vector2(off, -off), text, _font, size, oc)
			draw_string(np + Vector2(-off, off), text, _font, size, oc)
			draw_string(np + Vector2(off, off), text, _font, size, oc)
		draw_string(np, text, _font, size, Color(c.r, c.g, c.b, c.a * a))

	# 7. flash — full-viewport additive rect, fades out
	for fl in _flashes:
		t = fl["age"] / fl["life"]
		c = fl["color"]
		c.a = fl["alpha"] * (1.0 - t)
		draw_rect(get_viewport_rect(), c)
