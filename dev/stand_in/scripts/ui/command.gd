extends Node3D
# Made up. What the player has chosen, and the few orders the mod gives. Each order is noted in `told`, so tests can look.

const Net := preload("res://scripts/core/net.gd")
const Cover := preload("res://scripts/ai/hull_walk.gd")

var game
var team := 0
var spectating := false
var selected_vehicles: Array = []
var selected_men: Array = []          # brains, not bodies
var squad_held := false
var net_held = null
var _held_with := {}
var refuses := false                  # true: no order is followed
var told: Array = []
var not_mine: Array = []              # vehicles of an ally


func _mine(o) -> bool:
	return not not_mine.has(o)

func choose(v) -> void:
	selected_vehicles = [v] if v != null else []
	selected_men = []

# Chooses squads and vehicles. `look`: the number of the one the camera goes to, or -1.
func hold_units(_squads: Array, hulls: Array, additive: bool, look := -1) -> void:
	if refuses:
		return
	if not additive:
		selected_men.clear()
		selected_vehicles.clear()
	selected_vehicles.append_array(hulls)
	told.append(["choose", hulls, look])

# Everybody gets out, one a step, unless the vehicle flies: then all at once.
func unload_hull(v) -> bool:
	if refuses or int(v.team) != team or v.bay == null or v.bay.aboard() <= 0:
		return false
	told.append(["everyone", v])
	for man in v.bay.seated + v.bay.above:
		if is_instance_valid(man):
			v.lets_out(man)
	return true

# Those of the chosen men who sit in `v` get out and stay behind it.
func _cover_hull(v) -> bool:
	var men := selected_men.map(func(brain): return brain.body).filter(func(man): return man.carrier == v)
	if refuses or not Cover.can_cover(v) or men.is_empty():
		return false
	told.append(["cover", v, men])
	for man in men:
		man.doing = "cover"
		man.hull_body = v
		v.lets_out(man)
	return true

# Something the player does by hand.
func _with_hand(what: Callable, args: Array) -> void:
	what.callv(args)

func _load(v) -> bool:
	if refuses:
		return false
	told.append(["load", v, selected_men.map(func(brain): return brain.body)])
	for brain in selected_men:
		brain.body.doing = "board"
		brain.body.hull_body = null
		if v.bay.walk > 0.0:
			v.bay.claimed[brain.body] = v.bay.walk
		else:
			v.takes(brain.body)
	selected_men.clear()
	return true

func mount_top(_v) -> bool: return false

func land_hull(v) -> bool:
	told.append(["land", v])
	return v.heli != null

func _order_men_to(at: Vector3, _face := Vector3.ZERO, _spots = null) -> void:
	told.append(["go", selected_men.map(func(brain): return brain.body), at])
	for brain in selected_men:
		brain.set_meta(&"his_ms", brain.get_meta(&"his_ms", 0) + 1)
		brain.body.doing = "go"
		brain.body.hull_body = null
		for v in game.vehicles:
			v.bay.claimed.erase(brain.body)

func stop_held() -> bool:
	told.append(["stop", selected_men.map(func(brain): return brain.body), selected_vehicles.duplicate()])
	var some := false
	for brain in selected_men:
		if brain.suspended or brain.body.carrier != null:
			continue
		some = true
		brain.body.doing = "stay"
		brain.body.hull_body = null
	return some or Net.puppet()

func _threat_toward(at: Vector3, _team: int) -> Vector3:
	return at + Vector3(0, 0, 50)
