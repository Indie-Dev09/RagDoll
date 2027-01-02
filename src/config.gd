extends RefCounted
class_name NVConfig
## RAGDOLL RICOCHET — static game data.
## Pure static metadata: no nodes, no runtime state. Values locked per AGENTS.md / PLAN.md / docs/CONTRACT.md.

# --- Locked palette (AGENTS.md §9, CONTRACT §config.gd) ---
const COLORS: Dictionary = {
	"bg": Color("#0B0B1A"),
	"panel": Color("#141428"),
	"cyan": Color("#35E8FF"),
	"gold": Color("#FFD24A"),
	"red": Color("#FF3B5C"),
	"violet": Color("#9B5CFF"),
	"text": Color("#F2F5FF"),
	"dim": Color("#8A93B8"),
	"slate": Color("#2A2F4A"),
	"white": Color("#FFFFFF"),
	# --- Sunset palette additions (deep indigo/violet shadows, warm orange-pink-gold light) ---
	"sunset_deep": Color("#1A1A2E"),     # deep indigo shadow
	"sunset_indigo": Color("#2E1A47"),   # deep violet shadow
	"sunset_orange": Color("#FF8C42"),   # warm orange light
	"sunset_pink": Color("#FF6B9D"),     # pink light
	"sunset_gold": Color("#FFD700"),     # gold light
	"ink": Color("#0F0F1A"),             # dark outline for ink-style edges
}

const RARITY_COLORS: Dictionary = {
	"common": "#35E8FF",
	"rare": "#FFD24A",
	"epic": "#C9A6FF",
}

const RARITY_WEIGHTS: Dictionary = {
	"common": 60,
	"rare": 30,
	"epic": 10,
}

# --- Cards (18 ids, PLAN.md §7). fx keys match what main.gd reads directly. ---
const CARD_ORDER: Array[String] = [
	"power_flick", "feather_weight", "bouncy_bones", "slick_suit", "coin_magnet",
	"payday", "fan_club", "sharp_elbows", "second_wind", "spring_boots",
	"big_head", "dense_bones", "long_arms", "encore", "safety_helmet",
	"glass_cannon", "card_sharp", "wrecking_ball",
]

const CARDS: Dictionary = {
	"power_flick": {
		"id": "power_flick", "name": "Power Flick", "rarity": "common",
		"color": "#35E8FF", "icon": "power", "max_stack": 4,
		"tagline": "Stronger launch", "desc": "+12% launch power per stack",
		"fx": {"launch_mult": 1.12},
	},
	"feather_weight": {
		"id": "feather_weight", "name": "Feather Weight", "rarity": "common",
		"color": "#35E8FF", "icon": "feather", "max_stack": 3,
		"tagline": "Lighter doll", "desc": "-9% gravity per stack",
		"fx": {"gravity_mult": 0.91},
	},
	"bouncy_bones": {
		"id": "bouncy_bones", "name": "Bouncy Bones", "rarity": "common",
		"color": "#35E8FF", "icon": "bounce", "max_stack": 3,
		"tagline": "Bouncier limbs", "desc": "+14% limb restitution per stack",
		"fx": {"bounce_mult": 1.14},
	},
	"slick_suit": {
		"id": "slick_suit", "name": "Slick Suit", "rarity": "common",
		"color": "#35E8FF", "icon": "slide", "max_stack": 2,
		"tagline": "Less friction", "desc": "-20% friction, slides farther",
		"fx": {"friction_mult": 0.80},
	},
	"coin_magnet": {
		"id": "coin_magnet", "name": "Coin Magnet", "rarity": "common",
		"color": "#35E8FF", "icon": "magnet", "max_stack": 3,
		"tagline": "Bigger reach", "desc": "+60% pickup radius per stack",
		"fx": {"pickup_mult": 1.60},
	},
	"payday": {
		"id": "payday", "name": "Payday", "rarity": "common",
		"color": "#35E8FF", "icon": "coin", "max_stack": 4,
		"tagline": "More coins", "desc": "+25% coins per stack",
		"fx": {"coin_mult": 1.25},
	},
	"fan_club": {
		"id": "fan_club", "name": "Fan Club", "rarity": "common",
		"color": "#35E8FF", "icon": "fan", "max_stack": 2,
		"tagline": "Stronger fans", "desc": "Fans 50% stronger; fan bonus x2",
		"fx": {"fan_mult": 1.50},
	},
	"sharp_elbows": {
		"id": "sharp_elbows", "name": "Sharp Elbows", "rarity": "rare",
		"color": "#FFD24A", "icon": "elbow", "max_stack": 3,
		"tagline": "Harder hits", "desc": "+15% impact score per stack",
		"fx": {"impact_mult": 1.15},
	},
	"second_wind": {
		"id": "second_wind", "name": "Second Wind", "rarity": "rare",
		"color": "#FFD24A", "icon": "wind", "max_stack": 2,
		"tagline": "Extra flick", "desc": "+1 flick per room",
		"fx": {"flicks_add": 1},
	},
	"spring_boots": {
		"id": "spring_boots", "name": "Spring Boots", "rarity": "rare",
		"color": "#FFD24A", "icon": "boot", "max_stack": 2,
		"tagline": "Super springs", "desc": "Springs 40% stronger; +1 style chain",
		"fx": {"spring_mult": 1.40},
	},
	"big_head": {
		"id": "big_head", "name": "Big Head", "rarity": "rare",
		"color": "#FFD24A", "icon": "head", "max_stack": 2,
		"tagline": "Headshots pay", "desc": "Head impacts score x2; head 15% larger",
		"fx": {"head_mult": 2.0, "head_size": 1.15},
	},
	"dense_bones": {
		"id": "dense_bones", "name": "Dense Bones", "rarity": "rare",
		"color": "#FFD24A", "icon": "weight", "max_stack": 2,
		"tagline": "Heavy doll", "desc": "+25% mass, +20% impact on hazards",
		"fx": {"mass_mult": 1.25, "impact_mult": 1.20},
	},
	"long_arms": {
		"id": "long_arms", "name": "Long Arms", "rarity": "rare",
		"color": "#FFD24A", "icon": "arm", "max_stack": 2,
		"tagline": "Long reach", "desc": "Pickup radius +70 px",
		"fx": {"pickup_bonus": 70},
	},
	"encore": {
		"id": "encore", "name": "Encore", "rarity": "epic",
		"color": "#C9A6FF", "icon": "encore", "max_stack": 1,
		"tagline": "Free flick", "desc": "Clearing a room refunds 1 flick",
		"fx": {"refund_flick": 1},
	},
	"safety_helmet": {
		"id": "safety_helmet", "name": "Safety Helmet", "rarity": "epic",
		"color": "#C9A6FF", "icon": "helmet", "max_stack": 2,
		"tagline": "Free pit save", "desc": "First pit fall each room is free",
		"fx": {"pit_saves_add": 1},
	},
	"glass_cannon": {
		"id": "glass_cannon", "name": "Glass Cannon", "rarity": "epic",
		"color": "#C9A6FF", "icon": "cannon", "max_stack": 1,
		"tagline": "Fast, fragile", "desc": "+25% launch power, -15% bounce",
		"fx": {"launch_mult": 1.25, "bounce_mult": 0.85},
	},
	"card_sharp": {
		"id": "card_sharp", "name": "Card Sharp", "rarity": "epic",
		"color": "#C9A6FF", "icon": "cards", "max_stack": 1,
		"tagline": "More choices", "desc": "Drafts show 4 cards instead of 3",
		"fx": {"choices_add": 1},
	},
	"wrecking_ball": {
		"id": "wrecking_ball", "name": "Wrecking Ball", "rarity": "epic",
		"color": "#C9A6FF", "icon": "ball", "max_stack": 2,
		"tagline": "Explosive hits", "desc": "Every 3rd impact explodes a coin burst and scores double",
		"fx": {"every_n_explode": 3},
	},
}

# --- Hazards (CONTRACT §config.gd; PLAN.md §5). Colors: danger only red/violet. ---
const HAZARD_ORDER: Array[String] = [
	"spikes", "saw", "cannon", "ball", "fan", "spring", "crusher", "laser", "pit", "wall", "exit",
]

const HAZARDS: Dictionary = {
	"spikes": {"name": "Spikes", "color": "#FF3B5C", "score": 60, "danger": true, "radius": 16.0, "desc": "Static triangular teeth on a slab"},
	"saw": {"name": "Buzzsaw", "color": "#FF3B5C", "score": 80, "danger": true, "radius": 18.0, "desc": "Slides back and forth on a rail"},
	"cannon": {"name": "Cannon", "color": "#FF3B5C", "score": 60, "danger": true, "radius": 14.0, "desc": "Fires a heavy ball every 2.0 s"},
	"ball": {"name": "Cannon Ball", "color": "#FF3B5C", "score": 70, "danger": true, "radius": 14.0, "desc": "Heavy cannonball, knocks the doll"},
	"fan": {"name": "Fan", "color": "#35E8FF", "score": 30, "danger": false, "radius": 40.0, "desc": "Updraft zone, pushes the doll up"},
	"spring": {"name": "Spring", "color": "#FFD24A", "score": 40, "danger": false, "radius": 16.0, "desc": "Bounce pad, 1.45x launch on contact"},
	"crusher": {"name": "Crusher", "color": "#FF3B5C", "score": 90, "danger": true, "radius": 20.0, "desc": "Drops from ceiling, slams and retracts"},
	"laser": {"name": "Laser Gate", "color": "#9B5CFF", "score": 0, "danger": true, "radius": 8.0, "desc": "Vertical beam, 1.2 s on / 1.2 s off"},
	"pit": {"name": "Void Pit", "color": "#9B5CFF", "score": 0, "danger": true, "radius": 24.0, "desc": "Gap in the floor, costs the flick"},
	"wall": {"name": "Wall", "color": "#2A2F4A", "score": 20, "danger": false, "radius": 8.0, "desc": "Solid floor/wall slab"},
	"exit": {"name": "Exit Portal", "color": "#FFD24A", "score": 0, "danger": false, "radius": 20.0, "desc": "Touch to clear the room"},
}

# --- Meta upgrades (Stunt School, PLAN.md §8) ---
const META_ORDER: Array[String] = ["launch", "flicks", "magnet", "payday", "helmet", "reroll", "style"]

const META_UPGRADES: Dictionary = {
	"launch": {"id": "launch", "name": "Launcher", "desc": "+5% launch power per level", "icon": "power", "max_level": 5, "costs": [50, 100, 180, 300, 480], "per_level_text": "+5% launch power"},
	"flicks": {"id": "flicks", "name": "Extra Flick", "desc": "+1 flick per room", "icon": "wind", "max_level": 2, "costs": [150, 400], "per_level_text": "+1 flick per room"},
	"magnet": {"id": "magnet", "name": "Magnet Glove", "desc": "+15% pickup radius per level", "icon": "magnet", "max_level": 5, "costs": [40, 90, 160, 260, 400], "per_level_text": "+15% pickup radius"},
	"payday": {"id": "payday", "name": "Payday", "desc": "+8% coins earned per level", "icon": "coin", "max_level": 5, "costs": [50, 100, 180, 300, 480], "per_level_text": "+8% coins earned"},
	"helmet": {"id": "helmet", "name": "Safety Helmet", "desc": "Start each run with 1 free pit save", "icon": "helmet", "max_level": 2, "costs": [200, 500], "per_level_text": "1 free pit save per run"},
	"reroll": {"id": "reroll", "name": "Card Scouter", "desc": "1 reroll per draft", "icon": "cards", "max_level": 2, "costs": [120, 320], "per_level_text": "1 reroll per draft"},
	"style": {"id": "style", "name": "Showman", "desc": "Start each room with +1 base style chain", "icon": "trophy", "max_level": 3, "costs": [140, 300, 560], "per_level_text": "+1 base style chain"},
}

# --- Skins (cosmetic only; PLAN.md §8) ---
const SKIN_ORDER: Array[String] = ["dusty", "blaze", "frost", "bolt", "noodle"]

const SKINS: Dictionary = {
	"dusty": {"id": "dusty", "name": "Dusty", "cost": 0, "body": "#35E8FF", "scarf": "#35E8FF", "accent": "#FFFFFF", "desc": "Default cyan stuntman"},
	"blaze": {"id": "blaze", "name": "Blaze", "cost": 120, "body": "#35E8FF", "scarf": "#FF8C42", "accent": "#FFD24A", "desc": "Orange scarf"},
	"frost": {"id": "frost", "name": "Frost", "cost": 200, "body": "#35E8FF", "scarf": "#9B5CFF", "accent": "#FFFFFF", "desc": "Ice-blue scarf"},
	"bolt": {"id": "bolt", "name": "Bolt", "cost": 300, "body": "#35E8FF", "scarf": "#FFD24A", "accent": "#35E8FF", "desc": "Gold scarf"},
	"noodle": {"id": "noodle", "name": "Noodle", "cost": 450, "body": "#35E8FF", "scarf": "#C9A6FF", "accent": "#FFFFFF", "desc": "Violet scarf"},
}

# --- Coin-sink cosmetics (point 281): trail colours + scarf patterns ---
const TRAIL_ORDER: Array[String] = ["cyan", "gold", "violet", "red", "amber"]

const TRAILS: Dictionary = {
	"cyan": {"id": "cyan", "name": "Cyan Trail", "cost": 0, "color": "#35E8FF", "desc": "Default arc colour"},
	"gold": {"id": "gold", "name": "Gold Trail", "cost": 40, "color": "#FFD24A", "desc": "Golden aim arc"},
	"violet": {"id": "violet", "name": "Violet Trail", "cost": 120, "color": "#9B5CFF", "desc": "Violet aim arc"},
	"red": {"id": "red", "name": "Red Trail", "cost": 200, "color": "#FF3B5C", "desc": "Crimson aim arc"},
	"amber": {"id": "amber", "name": "Amber Trail", "cost": 300, "color": "#FFB347", "desc": "Amber aim arc"},
}

const SCARF_PATTERN_ORDER: Array[String] = ["solid", "striped", "dotted", "braid"]

const SCARF_PATTERNS: Dictionary = {
	"solid": {"id": "solid", "name": "Solid Scarf", "cost": 0, "desc": "Clean scarf stream"},
	"striped": {"id": "striped", "name": "Striped Scarf", "cost": 80, "desc": "Band-coloured scarf"},
	"dotted": {"id": "dotted", "name": "Dotted Scarf", "cost": 160, "desc": "Dot-dash scarf"},
	"braid": {"id": "braid", "name": "Braid Scarf", "cost": 260, "desc": "Twisted scarf stream"},
}

# --- Achievements (12, PLAN.md §8) ---
const ACHIEVEMENTS: Array = [
	{"id": "first_clear", "title": "First Clear", "desc": "Clear any room", "coins": 50},
	{"id": "style_4", "title": "Style x4", "desc": "Reach a 4x style chain", "coins": 30},
	{"id": "style_8", "title": "Style x8", "desc": "Reach a max 8x style chain", "coins": 50},
	{"id": "room_4", "title": "The Grinder", "desc": "Clear room 4 (The Grinder)", "coins": 75},
	{"id": "run_clear", "title": "Stunt Legend", "desc": "Clear all 8 rooms", "coins": 100},
	{"id": "one_flick", "title": "One Flick", "desc": "Clear a room with one flick", "coins": 75},
	{"id": "pinball", "title": "Pinball", "desc": "6 impacts in one flick", "coins": 50},
	{"id": "coin_100", "title": "Coin Hoard", "desc": "Collect 100 coins in one run", "coins": 100},
	{"id": "daily_done", "title": "Daily Done", "desc": "Finish a Daily Gauntlet run", "coins": 100},
	{"id": "architect", "title": "Architect", "desc": "Buy any Stunt School upgrade", "coins": 50},
	{"id": "wardrobe", "title": "Wardrobe", "desc": "Unlock a skin", "coins": 50},
	{"id": "no_helmet", "title": "No Helmet", "desc": "Clear room 6+ without a helmet save", "coins": 75},
]

# --- Scoring constants (PLAN.md §6; CONTRACT §config.gd) ---
const SCORE: Dictionary = {
	"room_clear": 500,
	"flick_left": 150,
	"win": 5000,
	"gem": 250,
	"near_miss": 25,
	"consolation_coins": 25,
	"style_window": 1.2,
	"style_step": 4,
	"style_max": 8,
	"flicks_base": 3,
	"rooms": 8,
	"room_boss": 4,
	"room_final": 8,
	"coins_per_clear_point": 120,
}

# --- Physics start values (PLAN.md §4; CONTRACT §config.gd) ---
const PHYSICS: Dictionary = {
	"gravity": 1100.0,
	"linear_damp": 0.06,
	"angular_damp": 0.45,
	"max_pull": 170.0,
	"min_pull": 28.0,
	"max_launch": 1050.0,
	"settle_speed": 28.0,
	"settle_time": 0.6,
	"max_flight": 6.0,
	"near_miss_dist": 22.0,
}

# --- Helpers ---
static func hex(code: String) -> Color:
	var c: Color = Color()
	if c.set_html(code):
		return c
	return COLORS["white"]

static func daily_seed_string() -> String:
	var d: Dictionary = Time.get_datetime_dict_from_system()
	return "%04d-%02d-%02d" % [d.year, d.month, d.day]

static func today_string() -> String:
	return daily_seed_string()

# Point 232/238: yesterday's date string (system local), used by the play
# streak and the comeback shield. Computed here (on NVConfig) so main.gd can
# call it without reaching into save_data.gd internals.
static func _yesterday_string() -> String:
	var unix: int = int(Time.get_unix_time_from_system()) - 86400
	var d: Dictionary = Time.get_datetime_dict_from_unix(unix)
	return "%04d-%02d-%02d" % [d.year, d.month, d.day]

# Point 124: weekly challenge — Monday-based week key and days until next reset.
static func weekly_seed_string() -> String:
	var unix: int = int(Time.get_unix_time_from_system())
	var d: Dictionary = Time.get_datetime_dict_from_system()
	var weekday: int = int(d.get("weekday", 1))  # 1 = Monday ... 7 = Sunday
	var monday_unix: int = unix - (weekday - 1) * 86400
	var monday: Dictionary = Time.get_datetime_dict_from_unix(monday_unix)
	return "%04d-%02d-%02d" % [monday.year, monday.month, monday.day]

static func weekly_days_left() -> int:
	var d: Dictionary = Time.get_datetime_dict_from_system()
	var weekday: int = int(d.get("weekday", 1))
	var left: int = 7 - (weekday - 1)
	return left if left > 0 else 7

static func get_card(id: String) -> Dictionary:
	return CARDS[id] if CARDS.has(id) else {}

static func get_hazard(id: String) -> Dictionary:
	return HAZARDS[id] if HAZARDS.has(id) else {}

static func get_meta(id: String) -> Dictionary:
	return META_UPGRADES[id] if META_UPGRADES.has(id) else {}

static func get_skin(id: String) -> Dictionary:
	return SKINS[id] if SKINS.has(id) else {}
