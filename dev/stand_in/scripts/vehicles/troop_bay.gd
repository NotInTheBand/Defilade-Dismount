extends Node3D
# Made up. In a window that only shows a battle, `inside` and `on_top` are empty and only the count is right.

const Net := preload("res://scripts/core/net.gd")
var vehicle
var seated: Array = []
var above: Array = []
var inside: Array:
	get: return [] if Net.puppet() else seated
var on_top: Array:
	get: return [] if Net.puppet() else above
var claimed := {}                 # men on their way here
var queue: Array = []             # [man, seconds until he is out]
var door := 0.0                   # seconds for one man to get out. 0: all at once
var walk := 0.0                   # seconds until a man who was called is in
var seats := 12
var places: Array = []             # on top: [{at: parts of the hull, x right, y up, z back}]


func aboard() -> int:
	return vehicle.net_aboard if Net.puppet() else inside.size() + on_top.size()

func inside_capacity() -> int: return seats
func free_seats() -> int: return maxi(inside_capacity() + top_capacity() - vehicle.riders().size(), 0)
func putting_out(man) -> bool: return not Net.puppet() and queue.any(func(waits): return waits[0] == man)

func unload(_toward: Vector3, only: Array = []) -> int:
	var men: Array = seated + above
	if not only.is_empty():
		men = men.filter(func(man): return only.has(man))
	for man in men:
		vehicle.lets_out(man)
	return men.size()

func keep_aboard(men: Array) -> int:
	var before := queue.size()
	queue = queue.filter(func(waits): return not men.has(waits[0]))
	return before - queue.size()

func step(seconds: float) -> void:
	for waits in queue.duplicate():
		waits[1] -= seconds
		if waits[1] <= 0.0:
			queue.erase(waits)
			if is_instance_valid(waits[0]):
				vehicle._is_out(waits[0])
	for man in claimed.keys():
		claimed[man] -= seconds
		if claimed[man] <= 0.0:
			vehicle.takes(man)
func top_capacity() -> int: return plan().size()
func plan() -> Array: return places
