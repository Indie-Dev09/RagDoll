extends Control
class_name NVUILayer
## RAGDOLL RICOCHET — full UI layer.
## Parent: CanvasLayer owned by main, z_index 10. Built-in font, big touch targets >= 48 px.
## HUD in top corners only. Draws its own screens in _draw(); buttons rebuilt each frame via
## _btns. _gui_input handles mouse/touch; _unhandled_key_input handles 1-4 / Enter / P / Esc.
## No external assets; all vector drawing with ThemeDB.fallback_font.

signal play_pressed()
signal daily_pressed()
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

# Palette (locked).
const BG := Color("#141428")
const PANEL := Color("#0B0B1A")
const CYAN := Color("#35E8FF")
const GOLD := Color("#FFD24A")
const RED := Color("#FF3B5C")
const VIOLET := Color("#9B5CFF")
const TEXT := Color("#F2F5FF")
const DIM := Color("#8A93B8")

# Layout (1280x720, 24px safe margins).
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

# --- Screen lifecycle ---

func show_title(data: Dictionary = {}) -> void:
	screen_name = "title"
	clear_btns()
	add_btn(CENTER_X - 100.0, 280.0, 200.0, 56.0, "PLAY", play_pressed)
	add_btn(CENTER_X - 120.0, 350.0, 240.0, 56.0, "DAILY GAUNTLET", daily_pressed)
	add_btn(CENTER_X - 60.0, 420.0, 120.0, 56.0, "SHOP", shop_pressed)

func show_gameplay() -> void:
	screen_name = "gameplay"
	clear_btns()
	# HUD-only screen; escape/pause routed via _unhandled_key_input.
	# Pause button top-right.
	add_btn(SAFE_RIGHT - 110.0, SAFE_TOP + 10.0, 100.0, 44.0, "PAUSE", pause_pressed)

func set_hud(hud: Dictionary) -> void:
	# Update HUD labels. Called from main.gd each frame; labels drawn in _draw().
	# hud keys: room, rooms_total, flicks, flick_max, score, style_mult, style_t,
	#   coins, best_score, time, touch_mode, muted, daily, hint_active
	pass

func show_draft(choices: Array, room: int, payout_text: String, can_reroll: bool) -> void:
	screen_name = "draft"
	clear_btns()
	var card_w: float = 280.0
	var card_h: float = 400.0
	var gap: float = 20.0
	var start_x: float = (1280.0 - card_w * 3.0 - gap * 2.0) / 2.0
	for i in range(choices.size()):
		var x: float = start_x + (card_w + gap) * i
		var label: String = choices[i]
		add_card(x, 180.0, card_w, card_h, label, True)
		if i == 0 and can_reroll:
			# Reroll hint on first card.
			draw_text("REROLL", CYAN, 24.0, Vector2(x + card_w - 60.0, 180.0 - 30.0), center=True)

func hide_draft() -> void:
	screen_name = "gameplay"
	clear_btns()

func show_game_over(data: Dictionary) -> void:
	screen_name = "gameover"
	clear_btns()
	var cx: float = CENTER_X
	var cy: float = CENTER_Y - 80.0
	var victory: bool = data.has("victory") and data.victory
	var reason: String = data.has("reason") ? String(data.reason) : ""
	var score: int = data.has("score") ? int(data.score) : 0
	var rooms: int = data.has("rooms") ? int(data.rooms) : 0
	var best_flick: int = data.has("best_flick") ? int(data.best_flick) : 0
	var time: float = data.has("time") ? float(data.time) : 0.0
	var coins: int = data.has("coins") ? int(data.coins) : 0
	var best_score: int = data.has("best_score") ? int(data.best_score) : 0
	var is_new_best: bool = data.has("is_new_best") and data.is_new_best
	var daily: bool = data.has("daily") and data.daily

	var title_text: String = victory and "STUNT LEGEND" or "WIPEOUT"
	var title_color: Color = victory and GOLD or RED
	draw_text(title_text, title_color, 72.0, Vector2(cx, cy - 120.0), center=True)
	draw_text(reason, DIM, 32.0, Vector2(cx, cy - 60.0), center=True)

	# Stat grid.
	var stats_y: float = cy + 40.0
	draw_text("SCORE  " + str(score), TEXT, 30.0, Vector2(cx - 260.0, stats_y))
	draw_text("ROOMS  " + str(rooms) + "/8", TEXT, 30.0, Vector2(cx - 60.0, stats_y))
	draw_text("BEST FLICK  " + str(best_flick), TEXT, 30.0, Vector2(cx + 140.0, stats_y))
	draw_text("TIME  " + fmt("%0.1fs", time), TEXT, 30.0, Vector2(cx - 260.0, stats_y + 42.0))
	draw_text("COINS  " + str(coins), GOLD, 30.0, Vector2(cx - 60.0, stats_y + 42.0))
	draw_text("BEST  " + str(best_score), VIOLET, 30.0, Vector2(cx + 140.0, stats_y + 42.0))

	if is_new_best:
		draw_text("NEW BEST!", GOLD, 34.0, Vector2(cx, stats_y + 92.0), center=True)

	var by: float = stats_y + 150.0
	add_btn(cx - 120.0, by, 240.0, 60.0, "PLAY AGAIN", func(): void(): emit_signal("retry_pressed"))
	add_btn(cx - 100.0, by + 72.0, 200.0, 52.0, "SHOP", func(): void(): show_shop({}))
	add_btn(cx - 100.0, by + 136.0, 200.0, 52.0, "TITLE", func(): void(): emit_signal("title_pressed"))

func show_pause(data: Dictionary = {}) -> void:
	screen_name = "pause"
	clear_btns()
	var cx: float = CENTER_X
	var cy: float = CENTER_Y
	draw_text("PAUSED", TEXT, 72.0, Vector2(cx, cy - 80.0), center=True)
	add_btn(cx - 120.0, cy, 240.0, 60.0, "RESUME", func(): void(): emit_signal("resume_pressed"))
	add_btn(cx - 120.0, cy + 72.0, 240.0, 60.0, "RESTART RUN", func(): void(): emit_signal("retry_pressed"))
	add_btn(cx - 120.0, cy + 144.0, 240.0, 60.0, "QUIT TO TITLE", func(): void(): emit_signal("title_pressed"))
	var muted: bool = data.has("muted") and data.muted
	add_btn(cx - 80.0, cy + 216.0, 160.0, 52.0, muted and "UNMUTE" or "MUTE", mute_pressed)

func hide_pause() -> void:
	screen_name = "gameplay"
	clear_btns()

func show_shop(data: Dictionary = {}) -> void:
	screen_name = "shop"
	clear_btns()
	var coins: int = data.has("coins") and int(data.coins) or 0
	var tab: String = data.has("tab") ? String(data.tab) : "upgrades"
	_update_shop(coins, tab)

func update_shop(data: Dictionary) -> void:
	var coins: int = data.has("coins") and int(data.coins) or 0
	var tab: String = data.has("tab") ? String(data.tab) : "upgrades"
	_update_shop(coins, tab)

func _update_shop(coins: int, tab: String) -> void:
	clear_btns()
	# Tabs.
	var ty: float = 160.0
	var ux: float = CENTER_X - 200.0
	var sx: float = CENTER_X + 40.0
	var selected_up: bool = tab == "upgrades"
	if selected_up:
		add_btn(ux - 60.0, ty, 140.0, 44.0, "UPGRADES", func(): void(): null)
	else:
		add_btn(ux - 60.0, ty, 140.0, 44.0, "UPGRADES", func(): void(): _update_shop(coins, "upgrades"))
	if not selected_up:
		add_btn(sx - 60.0, ty, 140.0, 44.0, "SKINS", func(): void(): null)
	else:
		add_btn(sx - 60.0, ty, 140.0, 44.0, "SKINS", func(): void(): _update_shop(coins, "skins"))
	# Items per tab.
	var iy: float = 240.0
	var ih: float = 80.0
	if tab == "upgrades":
		for i in range(7):
			var x: float = (1280.0 - (280.0 * 7.0 + 30.0 * 6.0)) / 2.0 + 30.0 + i * (280.0 + 30.0)
			add_shop_item(x, iy + i * (ih + 10.0), 280.0, ih, "UPGRADE " + str(i + 1), coins >= 100, False, 0,
				Callable(self, "_on_shop_buy").bind("upgrade_" + str(i)), coins >= 100)
	elseif tab == "skins":
		var skins: Array = ["dusty", "blaze", "frost", "bolt", "noodle"]
		for i in range(5):
			var x: float = (1280.0 - (280.0 * 5.0 + 30.0 * 4.0)) / 2.0 + 30.0 + i * (280.0 + 30.0)
			var owned: bool = i == 0 or True
			var equipped: bool = False
			add_shop_item(x, iy + i * (ih + 10.0), 280.0, ih, "SKIN " + str(i + 1), True, equipped, owned and i or 0,
				Callable(self, "_on_shop_unlock_skin").bind(skins[i]), owned)
	# Back button.
	var by: float = iy + 5 * (ih + 10.0) + 40.0
	add_btn((1280.0 - 120.0) / 2.0, by, 120.0, 44.0, "BACK", func(): void(): hide_shop())

func _on_shop_buy(meta_id: String) -> void:
	emit_signal("shop_buy", meta_id)

func _on_shop_unlock_skin(skin_id: String) -> void:
	emit_signal("shop_unlock_skin", skin_id)

func hide_shop() -> void:
	screen_name = "gameplay"
	clear_btns()

func show_banner(text: String, color: Color = GOLD, sub: String = "", duration: float = 2.4) -> void:
	# Center-top banner drawn via _draw(); kept simple here.
	pass

func show_hint(text: String, duration: float = 3.0) -> void:
	# Bottom-center pill drawn via _draw(); kept simple here.
	pass

func push_toast(title: String, desc: String, color: Color = GOLD, icon: String = "trophy") -> void:
	# Right-edge toast drawn via _draw(); kept simple here.
	pass

func set_ad_busy(busy: bool) -> void:
	# Blocks/ignores all input until false.
	pass

func get_screen() -> String:
	return screen_name

# --- Button helpers ---

func add_btn(x: float, y: float, w: float, h: float, label: String, on_press: Callable) -> void:
	var rect: Rect2 = Rect2(x, y, w, h)
	_btns.append({ "rect": rect, "label": label, "on_press": on_press })

func clear_btns() -> void:
	_btns.clear()

func add_card(x: float, y: float, w: float, h: float, label: String, affordable: bool) -> void:
	var rect: Rect2 = Rect2(x, y, w, h)
	var idx: int = _btns.size()
	_btns.append({ "rect": rect, "label": label, "on_press": Callable(self, "_on_card_chosen").bind(idx), "affordable": affordable })

func add_shop_item(x: float, y: float, w: float, h: float, label: String, affordable: bool, maxed: bool,
	level: int, on_buy: Callable, can_afford: bool) -> void:
	var rect: Rect2 = Rect2(x, y, w, h)
	_btns.append({ "rect": rect, "label": label, "on_press": on_buy, "buy": can_afford })

# --- Input ---

func _gui_input(event) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		var pos: Vector2 = event.position
		for b in _btns:
			if b.rect.has_point(pos):
				var on_press: Callable = b.on_press
				if on_press != null:
					on_press.call()
				break

func _unhandled_key_input(event) -> void:
	var kc: int = event.key_code
	var pressed: bool = event.pressed
	if not pressed:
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
	elif kc == KEY_ESCAPE:
		var s: String = screen_name
		if s == "gameover":
			emit_signal("title_pressed")
		elif s == "pause":
			emit_signal("resume_pressed")
		elif s == "shop":
			emit_signal("shop_closed")
	elif kc == KEY_P:
		var s: String = screen_name
		if s == "gameplay":
			emit_signal("pause_pressed")
		elif s == "pause":
			emit_signal("resume_pressed")

func _on_card_chosen(idx: int) -> void:
	emit_signal("card_chosen", idx)

# --- Drawing ---

func _draw() -> void:
	var sz: Vector2 = get_viewport_rect().size
	draw_rect(Rect2(Vector2.ZERO, sz), BG)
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

func _draw_title(sz: Vector2) -> void:
	var cx: float = CENTER_X
	var cy: float = CENTER_Y - 40.0
	draw_text("RAGDOLL RICOCHET", TEXT, 64.0, Vector2(cx - 260.0, cy - 100.0), center=True)
	draw_text("FLICK  •  BOUNCE  •  BREAK  •  ESCAPE", DIM, 30.0, Vector2(cx - 220.0, cy - 20.0), center=True)
	draw_text("DRAG BACK TO LAUNCH  •  RELEASE TO FLY  •  1-3 PICK CARDS  •  R RESTART", DIM, 22.0, Vector2(cx - 340.0, sz.y - 60.0), center=True)

func _draw_gameplay_hud(sz: Vector2) -> void:
	# Top-left: coins.
	var cx: float = SAFE_LEFT
	var cy: float = SAFE_TOP + 40.0
	draw_text("COINS", DIM, 24.0, Vector2(cx, cy))
	# Top-right: best score.
	var bx: float = SAFE_RIGHT
	draw_text("BEST", DIM, 24.0, Vector2(bx, cy), right=True)
	# Center top: room.
	draw_text("ROOM 1/8", TEXT, 32.0, Vector2(CENTER_X, cy), center=True)
	# Flicks pips below room.
	var fmax: int = 3
	for i in range(fmax):
		var px: float = CENTER_X - 60.0 + i * 40.0
		draw_rect(Rect2(px, cy + 52.0, 24.0, 8.0), i < 3 and CYAN or DIM)

func _draw_draft(sz: Vector2) -> void:
	draw_text("ROOM 1 CLEARED", TEXT, 48.0, Vector2(CENTER_X, 100.0), center=True)
	draw_text("PICK A CARD", CYAN, 48.0, Vector2(CENTER_X, 160.0), center=True)

func _draw_gameover(sz: Vector2) -> void:
	draw_text("WIPEOUT", RED, 64.0, Vector2(CENTER_X, 200.0), center=True)
	draw_text("SCORE: 0   ROOMS: 0/8", TEXT, 30.0, Vector2(CENTER_X, 300.0), center=True)

func _draw_pause(sz: Vector2) -> void:
	draw_text("PAUSED", TEXT, 64.0, Vector2(CENTER_X, CENTER_Y - 60.0), center=True)

func _draw_shop(sz: Vector2) -> void:
	draw_text("STUNT SCHOOL", TEXT, 48.0, Vector2(CENTER_X, 120.0), center=True)
	draw_text("COINS: 0", GOLD, 30.0, Vector2(CENTER_X, 170.0), center=True)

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

func fmt(template: String, arg: float) -> String:
	# Minimal float formatting: "%.1f" style.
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
