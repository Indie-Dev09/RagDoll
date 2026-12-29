# src/hazard_layer.gd — world agent
# class_name NVHazardLayer extends Node2D
# Owns: 8 hazard types, room loading, cycling, contact signals, deterministic updates
# Parent: world node. z_index below FX, above background.

signal hazard_contact(kind: String, pos: Vector2, impulse: float, other: Node)
signal near_miss(kind: String, pos: Vector2)
signal coin_collected(kind: String, pos: Vector2, value: int)
signal exit_reached()

# Hazard definitions per PLAN.md §5
# Colors: spikes/saw/cannon/ball/crusher red #FF3B5C; fan cyan #35E8FF; spring/exit gold #FFD24A; laser/pit violet #9B5CFF

const HAZARD_COLORS = {
	"spikes": Color("#FF3B5C"),
	"saw": Color("#FF3B5C"),
	"cannon": Color("#FF3B5C"),
	"ball": Color("#FF3B5C"),
	"fan": Color("#35E8FF"),
	"spring": Color("#FFD24A"),
	"crusher": Color("#FF3B5C"),
	"laser": Color("#9B5CFF"),
	"pit": Color("#9B5CFF"),
	"exit": Color("#FFD24A")
}

const HAZARD_ORDER = ["spikes", "saw", "cannon", "ball", "fan", "spring", "crusher", "laser", "pit", "exit"]

func load_room(room: Dictionary) -> void:
	# Clear old hazards
	clear_room()
	
	# Extract room data
	var bounds = room.bounds
	var exit_pos = room.exit
	var slingshot = room.slingshot
	var rest = room.rest
	
	# Load walls/floor from room.walls
	for wall in room.walls:
		create_wall(wall.position, wall.size)
	
	# Load hazards from room.hazards
	for h in room.hazards:
		create_hazard(h.kind, h.pos, h.size, h)
	
	# Create exit portal
	create_exit(exit_pos)
	
	# Create coins and gem
	create_coins(room.pickups, bounds)
	
	# Set base flicks
	set_flicks(room.flicks)
	
	# Reset internal clock
	reset_room_clock()

func clear_room() -> void:
	# Remove all hazard nodes and reset state
	# Implementation: remove children, reset timers, etc.
	pass

func update(delta: float) -> void:
	# Advance room clock, animate hazards
	# Move saws, drop crushers, fire cannons, spawn balls
	# Deterministic: all cycles derive from internal room clock t_sec
	t_sec += delta
	
	# Example hazard updates (deterministic per seed)
	for child in get_children():
		if child.has_method("update_hazard"):
			child.update_hazard(t_sec)
	
	# Call from main._process
	# Performance: no per-frame node creation except cannon balls from a small pool
	# Caps: 16 balls, 4 saws, 4 cannons, 3 crushers, 3 lasers per room

func create_hazard(kind: String, pos: Vector2, size: Vector2, hint: Dictionary) -> void:
	# Create a hazard node of the given kind at pos
	var hazard_node = Node2D.new()
	hazard_node.name = kind
	hazard_node.position = pos
	
	# Set collision properties based on kind
	var collision_shape
	if kind == "spikes" or kind == "pit":
		# StaticBody2D with polygon shape
		var static = StaticBody2D.new()
		static.position = pos
		static.collision_layer = 1  # world layer
		static.collision_mask = 2    # ragdoll layer
		add_child(static)
		
	elif kind == "saw":
		# AnimatableBody2D sliding on rail
		var saw = AnimatableBody2D.new()
		saw.position = pos
		saw.collision_layer = 1
		saw.collision_mask = 2
		add_child(saw)
		
	elif kind == "crusher":
		# Drops from ceiling with telegraph
		var crusher = StaticBody2D.new()
		crusher.position = pos
		crusher.collision_layer = 1
		crusher.collision_mask = 2
		add_child(crusher)
		
	elif kind == "laser":
		# Vertical beam with on/off cycling
		var laser = Node2D.new()
		laser.position = pos
		laser.collision_layer = 1
		laser.collision_mask = 2
		add_child(laser)
		
	elif kind == "fan":
		# Updraft zone (area2D)
		var fan = Area2D.new()
		fan.position = pos
		fan.collision_layer = 3    # detect ragdoll
		fan.collision_mask = 2     # ragdoll layer
		add_child(fan)
		
	elif kind == "spring":
		# Bounce pad
		var spring = Area2D.new()
	 spring.position = pos
	 spring.collision_layer = 3
	 spring.collision_mask = 2
	 add_child(spring)
	
	elif kind == "exit":
		# Gold exit portal (Area2D)
		var exit_node = Area2D.new()
		exit_node.position = pos
		exit_node.collision_layer = 3
		exit_node.collision_mask = 2
		add_child(exit_node)
	
	printerr("Hazard created: " + kind)

func create_exit(pos: Vector2) -> void:
	# Create the gold exit portal
	var exit_area = Area2D.new()
	exit_area.position = pos
	exit_area.collision_layer = 3
	exit_area.collision_mask = 2
	# Add exit signal emission area
	# In full implementation: emit exit_reached() when ragdoll enters
	add_child(exit_area)

func create_coins(pickups: Array, bounds: Rect2) -> void:
	# Create coin sensors from room pickups data
	for pickup in pickups:
		if pickup.kind == "coin":
			var coin = Area2D.new()
			coin.position = pickup.pos
			coin.collision_layer = 3
			coin.collision_mask = 2
			coin.value = pickup.value or 1
			add_child(coin)
		elif pickup.kind == "gem":
			var gem = Area2D.new()
			gem.position = pickup.pos
			gem.collision_layer = 3
			gem.collision_mask = 2
			gem.value = 25  # gem star value
			add_child(gem)

func set_flicks(flick_count: int) -> void:
# Set base flicks for the room (3 normally, 4 for rooms 1-2)
	pass

func reset_room_clock() -> void:
# Reset internal room clock t_sec = 0 on load_room
	t_sec = 0.0

# Internal room clock - advanced by update(delta)
var t_sec: float = 0.0

func _ready() -> void:
	# Initialize hazard state
	pass

func _process(delta: float) -> void:
	# Called from main; advance cycles, move hazards, etc.
	update(delta)

func _draw() -> void:
# Draw all hazards in _draw() with palette
# Red for spikes/saw/cannon/ball/crusher, violet for laser/pit, 
# cyan for fan, gold for spring/exit, slate for walls/floor
# Use queue_redraw() from update()
pass