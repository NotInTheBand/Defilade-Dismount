extends Node3D
# Made up. What the player has chosen, and the few orders the mod gives. Each order is noted in `told`, so tests can look.

const Net := preload("res://scripts/core/net.gd")

var game
var team := 0
var spectating := false
var selected_vehicles: Array = []
var selected_men: Array = []          # brains, not bodies
var told: Array = []
var not_mine: Array = []              # vehicles of an ally


func _mine(o) -> bool:
	return not not_mine.has(o)

func choose(v) -> void:
	selected_vehicles = [v] if v != null else []
	selected_men = []

# Everybody gets out, one a step, unless the vehicle flies: then all at once.
func unload_hull(v) -> bool:
	if int(v.team) != team or v.bay == null or v.bay.aboard() <= 0:
		return false
	told.append(["everyone", v])
	for man in v.riders():
		v.lets_out(man)
	return true

# Those of the chosen men who sit in `v` get out and stay behind it.
func _cover_hull(v) -> bool:
	var men := selected_men.map(func(brain): return brain.body).filter(func(man): return man.carrier == v)
	if v.heli != null or men.is_empty():
		return false
	told.append(["cover", v, men])
	for man in men:
		v.lets_out(man)
	return true

func _load(v) -> bool:
	told.append(["load", v, selected_men.map(func(brain): return brain.body)])
	for brain in selected_men:
		v.takes(brain.body)
	return true

func stop_held() -> bool:
	told.append(["stop", selected_men.map(func(brain): return brain.body), selected_vehicles.duplicate()])
	return true

func _threat_toward(at: Vector3, _team: int) -> Vector3:
	return at + Vector3(0, 0, 50)
