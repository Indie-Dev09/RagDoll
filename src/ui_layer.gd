extends Control
class_name NVUILayer
## RAGDOLL RICOCHET — full UI layer (ui agent, docs/CONTRACT.md §ui_layer.gd).
## Parent: CanvasLayer owned by main, z_index 10. Procedural vector UI, built-in font,
## big touch targets >= 48 px. HUD in top corners only. Draws its own screens in _draw();
## _btns rebuilt each frame; _gui_input handles mouse/touch; _unhandled_key_input handles
## 1-4 / Enter / P / Esc. No external assets; all vector drawing with ThemeDB.fallback_font.

signal play_pressed()
signal daily_pressed()
signal endless_pressed()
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
signal ghost_pressed()
signal shake_pressed()
signal flash_pressed()
signal dots_pressed()
signal grain_pressed()

# --- Palette (locked) ---
const BG := Color("#141428")
const PANEL := Color("#0B0B1A")
const CYAN := Color("#35E8FF")
const GOLD := Color("#FFD24A")
const RED := Color("#FF3B5C")
const VIOLET := Color("#9B5CFF")
const TEXT := Color("#F2F5FF")
const DIM := Color("#8A93B8")
const SLATE := Color("#2A2F4A")

# --- Layout (1280x720, 24px safe margins) ---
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

# --- Animated transient state ---
var _banner_text: String = ""
var _banner_sub: String = ""
var _banner_color: Color = GOLD
var _banner_timer: float = 0.0
var _banner_duration: float = 2.4

var _hint_text: String = ""
var _hint_timer: float = 0.0
var _hint_duration: float = 3.0

# Toasts: array of {title, desc, color, icon, timer, duration, x_offset}
var _toasts: Array = []
const TOAST_MAX: int = 3
const TOAST_DURATION: float = 3.8

# Ad busy blocker.
var _ad_busy: bool = false

# Last chosen hover card index (draft).
var _hover_card: int = -1
var _muted: bool = false
var _ghost: bool = false
var _shake: bool = false
var _flash: bool = false
var _dots: bool = false
var _payout_text: String = ""
var _title_best_score: int = 0
var _title_coins: int = 0
var _title_daily_best: int = 0
var _title_daily_key: String = ""
var _title_endless_unlocked: bool = false
var _title_endless_best: int = 0

# --- Screen lifecycle ---

func show_title(data: Dictionary = {}) -> void:
	screen_name = "title"
	clear_btns()
	_btns.clear()
	var cx: float = CENTER_X
	var cy: float = CENTER_Y - 20.0
	# Title data (per-mode bests shown on the mode cards).
	_title_best_score = data.has("best_score") and int(data["best_score"]) or 0
	_title_coins = data.has("coins") and int(data["coins"]) or 0
	_title_daily_best = data.has("daily_best") and int(data["daily_best"]) or 0
	_title_daily_key = data.has("daily_key") and String(data["daily_key"]) or ""
	_title_endless_unlocked = data.has("endless_unlocked") and data.endless_unlocked
	_title_endless_best = data.has("endless_best") and int(data["endless_best"]) or 0
	_muted = data.has("muted") and data.muted
	# Three big mode cards (point 83): Rooms / Endless / Daily Seed.
	var card_w: float = 300.0
	var card_h: float = 280.0
	var gap: float = 40.0
	var total_w: float = card_w * 3.0 + gap * 2.0
	var start_x: float = (1280.0 - total_w) / 2.0
	var card_y: float = cy + 40.0
	add_btn(start_x, card_y, card_w, card_h, "ROOMS", play_pressed)
	add_btn(start_x + (card_w + gap), card_y, card_w, card_h, "ENDLESS", endless_pressed)
	add_btn(start_x + (card_w + gap) * 2.0, card_y, card_w, card_h, "DAILY SEED", daily_pressed)
	# Mute button (top right).
	add_btn(SAFE_RIGHT - 56.0, SAFE_TOP + 6.0, 48.0, 48.0, muted_icon(_muted), mute_pressed)

func show_gameplay() -> void:
	screen_name = "gameplay"
	clear_btns()
	add_btn(SAFE_RIGHT - 110.0, SAFE_TOP + 8.0, 100.0, 44.0, "PAUSE", pause_pressed)
	add_btn(SAFE_RIGHT - 56.0, SAFE_TOP + 8.0, 48.0, 44.0, muted_icon(_muted), mute_pressed)

func set_hud(hud: Dictionary) -> void:
	# Update HUD labels. Called from main.gd each frame; labels drawn in _draw().
	# hud keys: room, rooms_total, flicks, flick_max, score, style_mult, style_t,
	#   coins, best_score, time, touch_mode, muted, daily, hint_active
	pass  # state is read directly from the dict each frame in _draw via _hud cache
	_hud = hud

var _hud: Dictionary = {}

func show_draft(choices: Array, room: int, payout_text: String, can_reroll: bool) -> void:
	screen_name = "draft"
	_payout_text = payout_text
	clear_btns()
	var cx: float = CENTER_X
	var card_w: float = 280.0
	var card_h: float = 400.0
	var gap: float = 24.0
	var count: float = float(choices.size())
	var total_w: float = card_w * count + gap * (count - 1.0)
	var start_x: float = (1280.0 - total_w) / 2.0
	for i in range(choices.size()):
		var x: float = start_x + (card_w + gap) * float(i)
		var choice: Dictionary = choices[i]
		var label: String = String(choice["name"]) if choice.has("name") else "CARD"
		add_card(x, 150.0, card_w, card_h, label, true, i)
		# Reroll hint above first card.
		if i == 0 and can_reroll:
			add_btn(x + card_w - 56.0, 100.0, 48.0, 44.0, "RR", reroll_pressed)
	# Reroll button (primary, bottom center).
	if can_reroll:
		add_btn(cx - 120.0, 620.0, 240.0, 56.0, "REROLL", reroll_pressed)

func hide_draft() -> void:
	screen_name = "gameplay"
	clear_btns()
	_hover_card = -1

func show_game_over(data: Dictionary) -> void:
	screen_name = "gameover"
	clear_btns()
	var cx: float = CENTER_X
	var cy: float = CENTER_Y - 60.0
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
	draw_text(title_text, title_color, 72.0, Vector2(cx, cy - 130.0), center=true)
	draw_text(reason, DIM, 30.0, Vector2(cx, cy - 70.0), center=true)
	# Result card panel (point 47).
	var card: Rect2 = Rect2(cx - 310.0, cy - 140.0, 620.0, 320.0)
	draw_rect(card, PANEL, true, 10.0)
	draw_rect(card, title_color, false, 2.0)

	# Stat grid.
	var stats_y: float = cy + 20.0
	draw_text("SCORE  " + str(score), TEXT, 28.0, Vector2(cx - 250.0, stats_y))
	draw_text("ROOMS  " + str(rooms), TEXT, 28.0, Vector2(cx - 40.0, stats_y))
	draw_text("BEST FLICK  " + str(best_flick), TEXT, 28.0, Vector2(cx + 190.0, stats_y))
	draw_text("TIME  " + fmt("%0.1fs", time), TEXT, 28.0, Vector2(cx - 250.0, stats_y + 40.0))
	var endless: bool = data.has("endless") and data.endless
	if endless:
		var dist_m: int = int(floor(float(data.has("distance") and data.distance or 0.0) / 100.0))
		draw_text("DIST  %dm" % [dist_m], GOLD, 28.0, Vector2(cx - 250.0, stats_y + 80.0))
	draw_text("COINS  " + str(coins), GOLD, 28.0, Vector2(cx - 40.0, stats_y + 40.0))
	draw_text("BEST  " + str(best_score), VIOLET, 28.0, Vector2(cx + 190.0, stats_y + 40.0))

	if is_new_best:
		draw_text("NEW BEST!", GOLD, 34.0, Vector2(cx, stats_y + 115.0), center=true)

	var by: float = stats_y + 160.0
	add_btn(cx - 130.0, by, 260.0, 60.0, "PLAY AGAIN", retry_pressed)
	add_btn(cx - 110.0, by + 76.0, 220.0, 52.0, "SHOP", Callable(self, "show_shop").bind({}))
	add_btn(cx - 110.0, by + 140.0, 220.0, 52.0, "TITLE", title_pressed)

func show_pause(data: Dictionary = {}) -> void:
	screen_name = "pause"
	clear_btns()
	var cx: float = CENTER_X
	var cy: float = CENTER_Y
	_muted = data.has("muted") and data.muted
	_ghost = data.has("ghost") and data.ghost
	draw_text("PAUSED", TEXT, 72.0, Vector2(cx, cy - 100.0), center=true)
	add_btn(cx - 130.0, cy - 20.0, 260.0, 60.0, "RESUME", resume_pressed)
	add_btn(cx - 130.0, cy + 52.0, 260.0, 60.0, "RESTART RUN", retry_pressed)
	add_btn(cx - 130.0, cy + 124.0, 260.0, 60.0, "QUIT TO TITLE", title_pressed)
	add_btn(cx - 170.0, cy + 196.0, 160.0, 52.0, muted and "UNMUTE" or "MUTE", mute_pressed)
	add_btn(cx + 10.0, cy + 196.0, 160.0, 52.0, _ghost and "GHOST: ON" or "GHOST: OFF", ghost_pressed)
	_shake = data.has("reduce_shake") and data.reduce_shake
	_flash = data.has("reduce_flash") and data.reduce_flash
	_dots = data.has("larger_aim_dots") and data.larger_aim_dots
	_grain = data.has("film_grain") and data.film_grain
	add_btn(cx - 240.0, cy + 256.0, 160.0, 52.0, _shake and "SHAKE: ON" or "SHAKE: OFF", shake_pressed)
	add_btn(cx - 80.0, cy + 256.0, 160.0, 52.0, _flash and "FLASH: ON" or "FLASH: OFF", flash_pressed)
	add_btn(cx + 80.0, cy + 256.0, 160.0, 52.0, _dots and "DOTS: ON" or "DOTS: OFF", dots_pressed)
	add_btn(cx + 240.0, cy + 256.0, 160.0, 52.0, _grain and "GRAIN: ON" or "GRAIN: OFF", grain_pressed)

func hide_pause() -> void:
	screen_name = "gameplay"
	clear_btns()

func show_shop(data: Dictionary = {}) -> void:
	screen_name = "shop"
	clear_btns()
	_update_shop(data)

func update_shop(data: Dictionary) -> void:
	if screen_name != "shop":
		return
	_update_shop(data)

func _update_shop(data: Dictionary) -> void:
	clear_btns()
	var coins: int = data.has("coins") and int(data.coins) or 0
	var tab: String = data.has("tab") ? String(data.tab) : "upgrades"
	var cx: float = CENTER_X
	draw_text("STUNT SCHOOL", TEXT, 48.0, Vector2(cx, 70.0), center=true)
	draw_text("COINS  " + str(coins), GOLD, 30.0, Vector2(cx, 118.0), center=true)
	# Tabs.
	var ty: float = 168.0
	var ux: float = cx - 150.0
	var sx: float = cx + 10.0
	var selected_up: bool = tab == "upgrades"
	add_btn(ux - 70.0, ty, 140.0, 46.0, "UPGRADES", selected_up ? null : Callable(self, "_update_shop_tab").bind(coins, "upgrades"))
	add_btn(sx - 70.0, ty, 140.0, 46.0, "SKINS", not selected_up ? null : Callable(self, "_update_shop_tab").bind(coins, "skins"))
	# Items.
	var iy: float = 236.0
	var ih: float = 100.0
	var gap: float = 18.0
	if tab == "upgrades":
		var items: Array = data.has("items") and data.items or []
		for i in range(items.size()):
			var item: Dictionary = items[i]
			var x: float = cx - 260.0 + float(i) * 180.0
			if x > 1200.0:
				break
			var level: int = item.has("level") and int(item["level"]) or 0
			var max_level: int = item.has("max_level") and int(item["max_level"]) or 0
			var cost: int = item.has("cost") and int(item["cost"]) or 0
			var affordable: bool = item.has("affordable") and item["affordable"] or false
			var maxed: bool = item.has("maxed") and item["maxed"] or false
			var name: String = item.has("name") and String(item["name"]) or "Upgrade"
			var desc: String = item.has("desc") and String(item["desc"]) or ""
			add_shop_item(x, iy, 160.0, ih, name, desc, level, max_level, cost, affordable, maxed,
				Callable(self, "_on_shop_buy").bind(item.has("id") and String(item["id"]) or ""), affordable and not maxed)
	else:
		var skins: Array = data.has("skins") and data.skins or []
		for i in range(skins.size()):
			var skin: Dictionary = skins[i]
			var x: float = cx - 220.0 + float(i) * 180.0
			if x > 1160.0:
				break
			var name: String = skin.has("name") and String(skin["name"]) or "Skin"
			var desc: String = skin.has("desc") and String(skin["desc"]) or ""
			var cost: int = skin.has("cost") and int(skin["cost"]) or 0
			var owned: bool = skin.has("owned") and skin["owned"] or false
			var equipped: bool = skin.has("equipped") and skin["equipped"] or false
			var affordable: bool = skin.has("affordable") and skin["affordable"] or false
			add_shop_item(x, iy, 160.0, ih, name, desc, owned and 1 or 0, 1, cost, affordable, not owned,
				owned and (equipped and null or Callable(self, "_on_shop_equip_skin").bind(skin.has("id") and String(skin["id"]) or "")) or Callable(self, "_on_shop_unlock_skin").bind(skin.has("id") and String(skin["id"]) or ""),
				affordable or owned)
	# Back button.
	add_btn(cx - 60.0, iy + ih + 24.0, 120.0, 46.0, "BACK", Callable(self, "hide_shop"))

func _update_shop_tab(coins: int, tab: String) -> void:
	update_shop({"coins": coins, "tab": tab})

func hide_shop() -> void:
	screen_name = "gameplay"
	clear_btns()

func show_banner(text: String, color: Color = GOLD, sub: String = "", duration: float = 2.4) -> void:
	_banner_text = text
	_banner_sub = sub
	_banner_color = color
	_banner_timer = 0.0
	_banner_duration = duration

func show_hint(text: String, duration: float = 3.0) -> void:
	_hint_text = text
	_hint_timer = 0.0
	_hint_duration = duration

func push_toast(title: String, desc: String, color: Color = GOLD, icon: String = "trophy") -> void:
	if _toasts.size() >= TOAST_MAX:
		_toasts.remove_at(0)
	var offset: float = 0.0
	for t in _toasts:
		offset += 80.0
	_toasts.append({"title": title, "desc": desc, "color": color, "icon": icon, "timer": 0.0, "duration": TOAST_DURATION, "x": offset})

func set_ad_busy(busy: bool) -> void:
	_ad_busy = busy

func get_screen() -> String:
	return screen_name

# --- Button helpers ---

func add_btn(x: float, y: float, w: float, h: float, label: String, on_press: Callable) -> void:
	if on_press == null:
		return
	var rect: Rect2 = Rect2(x, y, w, h)
	_btns.append({"rect": rect, "label": label, "on_press": on_press})

func clear_btns() -> void:
	_btns.clear()

func add_card(x: float, y: float, w: float, h: float, label: String, affordable: bool, index: int) -> void:
	var rect: Rect2 = Rect2(x, y, w, h)
	_btns.append({"rect": rect, "label": label, "on_press": Callable(self, "_on_card_chosen").bind(index), "card": true, "index": index})

func add_shop_item(x: float, y: float, w: float, h: float, name: String, desc: String, level: int, max_level: int, cost: int, affordable: bool, maxed: bool, on_buy: Callable, can_act: bool) -> void:
	var rect: Rect2 = Rect2(x, y, w, h)
	_btns.append({"rect": rect, "label": name, "desc": desc, "level": level, "max_level": max_level, "cost": cost,
		"affordable": affordable, "maxed": maxed, "on_press": on_buy, "can_act": can_act, "shop_item": true})

# --- Muted icon (procedural) ---

func muted_icon(muted: bool) -> String:
	return muted and "MUTE" or "SOUND"

# --- Input ---

func _gui_input(event: InputEvent) -> void:
	if _ad_busy:
		return
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		var pos: Vector2 = event.position
		for b in _btns:
			if b.has("rect") and b.rect.has_point(pos):
				var on_press: Callable = b.on_press
				if on_press != null:
					on_press.call()
				break
	elif event is InputEventScreenTouch and event.pressed:
		var pos: Vector2 = event.position
		for b in _btns:
			if b.has("rect") and b.rect.has_point(pos):
				var on_press: Callable = b.on_press
				if on_press != null:
					on_press.call()
				break

func _unhandled_key_input(event: InputEventKey) -> void:
	if not event.pressed or _ad_busy:
		return
	var kc: int = event.key_code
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

func _on_shop_buy(meta_id: String) -> void:
	emit_signal("shop_buy", meta_id)

func _on_shop_unlock_skin(skin_id: String) -> void:
	emit_signal("shop_unlock_skin", skin_id)

func _on_shop_equip_skin(skin_id: String) -> void:
	emit_signal("shop_equip_skin", skin_id)

# --- Timing ---

func _process(delta: float) -> void:
	# Banner decay.
	if _banner_timer > 0.0:
		_banner_timer += delta
		if _banner_timer >= _banner_duration:
			_banner_timer = 0.0
			_banner_text = ""
	# Hint decay.
	if _hint_timer > 0.0:
		_hint_timer += delta
		if _hint_timer >= _hint_duration:
			_hint_timer = 0.0
			_hint_text = ""
	# Toasts decay.
	var i: int = 0
	while i < _toasts.size():
		var t: Dictionary = _toasts[i]
		t.timer = float(t.timer) + delta
		if t.timer >= t.duration:
			_toasts.remove_at(i)
		else:
			i += 1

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
	# Transient overlays (drawn on top of any screen).
	_draw_banner(sz)
	_draw_hint(sz)
	_draw_toasts(sz)
	# Ad busy blocker.
	if _ad_busy:
		_draw_rect(Rect2(Vector2.ZERO, sz), Color(BG, 0.55))
		draw_text("AD", RED, 48.0, Vector2(CENTER_X, CENTER_Y), center=true)

# Draw one mode card on the title screen (point 83).
# unlocked: when false the card is dimmed and shows a lock hint; input is still
# guarded on the main side (_start_endless_run refuses while locked).
func _draw_mode_card(x: float, y: float, w: float, h: float, title: String, sub: String, color: Color, unlocked: bool) -> void:
	var panel: Rect2 = Rect2(x, y, w, h)
	draw_rect(panel, PANEL, true, 12.0)
	draw_rect(panel, unlocked and color or DIM, false, 3.0)
	draw_text(title, unlocked and TEXT or DIM, 34.0, Vector2(x + w * 0.5, y + 72.0), center=true)
	draw_text(sub, unlocked and color or DIM, 26.0, Vector2(x + w * 0.5, y + 124.0), center=true)
	if not unlocked:
		draw_text("LOCKED", RED, 24.0, Vector2(x + w * 0.5, y + 174.0), center=true)
		draw_text("CLEAR ALL 8 ROOMS", DIM, 17.0, Vector2(x + w * 0.5, y + 204.0), center=true)

func _draw_title(sz: Vector2) -> void:
	var cx: float = CENTER_X
	var cy: float = CENTER_Y - 40.0
	draw_text("RAGDOLL RICOCHET", TEXT, 64.0, Vector2(cx, cy - 100.0), center=true)
	draw_text("FLICK  •  BOUNCE  •  BREAK  •  ESCAPE", DIM, 28.0, Vector2(cx, cy - 24.0), center=true)
	# Three mode cards (point 83): Rooms / Endless / Daily Seed, each with its best.
	var card_w: float = 300.0
	var card_h: float = 280.0
	var gap: float = 40.0
	var total_w: float = card_w * 3.0 + gap * 2.0
	var start_x: float = (1280.0 - total_w) / 2.0
	var card_y: float = cy + 40.0
	_draw_mode_card(start_x, card_y, card_w, card_h, "ROOMS", "BEST %d" % [_title_best_score], VIOLET, true)
	_draw_mode_card(start_x + (card_w + gap), card_y, card_w, card_h, "ENDLESS", "BEST %dm" % [_title_endless_best], GOLD, _title_endless_unlocked)
	_draw_mode_card(start_x + (card_w + gap) * 2.0, card_y, card_w, card_h, "DAILY SEED", "BEST %d" % [_title_daily_best], DIM, true)
	draw_text("DRAG BACK TO LAUNCH  •  RELEASE TO FLY  •  1-3 PICK CARDS  •  R RESTART", DIM, 20.0, Vector2(cx, sz.y - 44.0), center=true)

func _draw_gameplay_hud(sz: Vector2) -> void:
	# Top-left: room + flicks.
	var cx: float = SAFE_LEFT
	var cy: float = SAFE_TOP + 6.0
	var room: int = _hud.has("room") and int(_hud["room"]) or 1
	var rooms_total: int = _hud.has("rooms_total") and int(_hud["rooms_total"]) or 8
	var room_text: String = room > rooms_total and "ROOM %d" % [room] or "ROOM %d/%d" % [room, rooms_total]
	draw_text_ink(room_text, TEXT, 28.0, Vector2(cx, cy))
	# Flick pips below room.
	var flicks: int = _hud.has("flicks") and int(_hud["flicks"]) or 3
	var flick_max: int = _hud.has("flick_max") and int(_hud["flick_max"]) or 3
	for i in range(flick_max):
		var px: float = cx + float(i) * 26.0
		var filled: bool = i < flicks
		draw_rect(Rect2(px, cy + 36.0, 20.0, 7.0), filled and CYAN or DIM)

	# Goals ladder (point 34): bottom-left, always visible.
	var goals: Array = _hud.has("goals") and _hud["goals"] or []
	var gy: float = cy + 58.0
	if goals.size() > 0:
		draw_text("GOALS", DIM, 18.0, Vector2(cx, gy))
		gy += 22.0
		var gw: float = 150.0
		for g in goals:
			var desc: String = String(g.has("desc") and g["desc"] or "Goal")
			var prog: int = int(g.has("progress") and g["progress"] or 0)
			var tgt: int = int(g.has("target") and g["target"] or 1)
			var done: bool = g.has("done") and g["done"]
			var pct: float = clampf(float(prog) / float(max(1, tgt)), 0.0, 1.0)
			var gcolor: Color = done and GOLD or TEXT
			draw_text(desc, gcolor, 19.0, Vector2(cx, gy))
			draw_rect(Rect2(cx + 172.0, gy + 3.0, gw, 5.0), DIM)
			draw_rect(Rect2(cx + 172.0, gy + 3.0, gw * pct, 5.0), gcolor)
			if done:
				draw_text("DONE", GOLD, 16.0, Vector2(cx + 334.0, gy))
			gy += 20.0
	# Top-right: score + style + coins.
	var rx: float = SAFE_RIGHT
	var score: int = _hud.has("score") and int(_hud["score"]) or 0
	var style_mult: float = _hud.has("style_mult") and float(_hud["style_mult"]) or 1.0
	var coins: int = _hud.has("coins") and int(_hud["coins"]) or 0
	var best_score: int = _hud.has("best_score") and int(_hud["best_score"]) or 0
	draw_text_ink("SCORE  " + str(score), TEXT, 26.0, Vector2(rx, cy), right=true)
	var style_color: Color = style_mult >= 4.0 and GOLD or CYAN
	draw_text("STYLE  x%d" % [int(style_mult)], style_color, 26.0, Vector2(rx, cy + 32.0), right=true)
	draw_text("COINS  " + str(coins), GOLD, 26.0, Vector2(rx, cy + 60.0), right=true)
	draw_text("BEST  " + str(best_score), VIOLET, 20.0, Vector2(rx, cy + 90.0), right=true)
	# Style chain bar under style chip.
	var style_t: float = _hud.has("style_t") and float(_hud["style_t"]) or 0.0
	var bar_w: float = 120.0
	draw_rect(Rect2(rx - bar_w, cy + 56.0, bar_w, 5.0), DIM)
	draw_rect(Rect2(rx - bar_w, cy + 56.0, bar_w * clampf(style_t, 0.0, 1.0), 5.0), style_color)
	# Time (daily).
	var time: float = _hud.has("time") and float(_hud["time"]) or 0.0
	draw_text("TIME  " + fmt("%0.1fs", time), DIM, 20.0, Vector2(rx, cy + 114.0), right=true)
	# Distance (endless mode; point 39).
	var endless: bool = _hud.has("endless") and _hud["endless"]
	if endless:
		var dist_m: int = int(floor(float(_hud.has("distance") and _hud["distance"] or 0.0) / 100.0))
		draw_text("DIST  %dm" % [dist_m], GOLD, 20.0, Vector2(rx, cy + 138.0), right=true)
		var best_dist: int = _hud.has("best_distance") and int(_hud["best_distance"]) or 0
		if best_dist > 0:
			draw_text("BEST  %dm" % [best_dist], VIOLET, 20.0, Vector2(rx, cy + 162.0), right=true)
	# Hint pill (bottom center).
	if _hint_timer > 0.0 and _hint_text != "":
		_draw_hint_pill(_hint_text)

func _draw_draft(sz: Vector2) -> void:
	var cx: float = CENTER_X
	var room: int = _hud.has("room") and int(_hud["room"]) or 1
	draw_text("ROOM %d CLEARED" % [room], TEXT, 48.0, Vector2(cx, 70.0), center=true)
	var payout: String = _payout_text
	if payout != "":
		draw_text(payout, GOLD, 26.0, Vector2(cx, 116.0), center=true)
	draw_text("PICK A CARD", CYAN, 36.0, Vector2(cx, 154.0), center=true)
	draw_text("1-2-3-4 pick  •  REROLL swaps", DIM, 18.0, Vector2(cx, sz.y - 40.0), center=true)

func _draw_gameover(sz: Vector2) -> void:
	# Static content drawn in show_game_over; keep minimal here for dynamic values.
	var cx: float = CENTER_X
	var cy: float = CENTER_Y - 60.0

func _draw_pause(sz: Vector2) -> void:
	var cx: float = CENTER_X
	var cy: float = CENTER_Y

func _draw_shop(sz: Vector2) -> void:
	# Static content drawn in _update_shop; keep minimal here.
	pass

func _draw_banner(sz: Vector2) -> void:
	if _banner_timer <= 0.0 or _banner_text == "":
		return
	var alpha: float = clampf(1.0 - (_banner_timer / _banner_duration), 0.0, 1.0)
	var c: Color = Color(_banner_color.r, _banner_color.g, _banner_color.b, alpha)
	var sc: Color = Color(TEXT.r, TEXT.g, TEXT.b, alpha)
	var cx: float = CENTER_X
	draw_text(_banner_text, c, 56.0, Vector2(cx, 120.0), center=true)
	if _banner_sub != "":
		draw_text(_banner_sub, sc, 26.0, Vector2(cx, 166.0), center=true)

func _draw_hint(sz: Vector2) -> void:
	if _hint_timer <= 0.0 or _hint_text == "":
		return
	_draw_hint_pill(_hint_text)

func _draw_hint_pill(text: String) -> void:
	var f: Font = ThemeDB.fallback_font
	if f == null:
		return
	var w: float = f.get_string_size(text, 24.0).x + 40.0
	var cx: float = CENTER_X
	var rect: Rect2 = Rect2(cx - w * 0.5, 640.0, w, 40.0)
	draw_rect(rect, PANEL, true, 4.0)
	_draw_rect_outline(rect, CYAN, 2.0)
	draw_text(text, TEXT, 24.0, Vector2(cx, 656.0), center=true)

func _draw_toasts(sz: Vector2) -> void:
	var start_y: float = 100.0
	var i: int = 0
	while i < _toasts.size():
		var t: Dictionary = _toasts[i]
		var timer: float = float(t.timer)
		var duration: float = float(t.duration)
		var alpha: float = 1.0
		if timer > duration - 0.8:
			alpha = clampf(1.0 - (timer - (duration - 0.8)) / 0.8, 0.0, 1.0)
		var x: float = float(t.x)
		var y: float = start_y + float(i) * 80.0
		var c: Color = t.has("color") and t["color"] or GOLD
		var tc: Color = Color(c.r, c.g, c.b, alpha)
		var rect: Rect2 = Rect2(1280.0 - 320.0 + (1.0 - alpha) * 60.0, y, 296.0, 64.0)
		draw_rect(rect, PANEL, true, 6.0)
		_draw_rect_outline(rect, c, 2.0)
		var icon: String = t.has("icon") and String(t["icon"]) or "trophy"
		draw_text(icon + "  " + (t.has("title") and String(t["title"]) or ""), tc, 22.0, Vector2(rect.x + 16.0, rect.y + 10.0))
		draw_text(t.has("desc") and String(t["desc"]) or "", Color(TEXT.r, TEXT.g, TEXT.b, alpha * 0.9), 16.0, Vector2(rect.x + 16.0, rect.y + 34.0))
		i += 1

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

# Ink-outlined numeral for painterly HUD readability (point 31).
func draw_text_ink(text: String, color: Color, size: float, pos: Vector2, center: bool = false, right: bool = false) -> void:
	var ink: Color = BG
	draw_text(text, ink, size, pos + Vector2(2.0, 2.0), center, right)
	draw_text(text, color, size, pos, center, right)

func fmt(template: String, arg: float) -> String:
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

func _draw_rect_outline(rect: Rect2, color: Color, width: float = 1.0) -> void:
	var tl: Vector2 = rect.position
	var tr: Vector2 = rect.position + Vector2(rect.size.x, 0.0)
	var bl: Vector2 = rect.position + Vector2(0.0, rect.size.y)
	var br: Vector2 = rect.position + rect.size
	draw_line(tl, tr, color, width)
	draw_line(tr, br, color, width)
	draw_line(br, bl, color, width)
	draw_line(bl, tl, color, width)
