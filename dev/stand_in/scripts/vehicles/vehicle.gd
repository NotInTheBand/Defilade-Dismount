extends CharacterBody3D
# Made up. A box with men in it.

const Net := preload("res://scripts/core/net.gd")
const Bay := preload("res://scripts/vehicles/troop_bay.gd")
const Crew := preload("res://scripts/vehicles/vehicle_crew.gd")
const Helicopter := preload("res://scripts/vehicles/helicopter.gd")
enum Kind { TANK, APC, TRUCK, HIND }

var kind := 0
var team := 0
var dead := false
var bay: Bay
var crew := Crew.new()
var heli
var game: Node
var net_aboard := 0
var net_puppet: bool:
	get: return Net.puppet()


func be(the_kind: String, the_team: int) -> void:
	kind = Kind[the_kind]
	team = the_team
	if the_kind == "HIND":
		heli = Helicopter.new()
	bay = Bay.new()
	bay.vehicle = self
	add_child(bay)

# All riders, also in a window that isn't told who is in the bay.
func riders() -> Array:
	return get_parent().soldiers.filter(func(man): return is_instance_valid(man) and man.carrier == self)

# At once, or `door` seconds after the last one.
func lets_out(man) -> void:
	if bay.door <= 0.0:
		_is_out(man)
	elif bay.queue.all(func(waits): return waits[0] != man):
		bay.queue.append([man, bay.door * (bay.queue.size() + 1)])

func _is_out(man) -> void:
	bay.seated.erase(man)
	bay.above.erase(man)
	man.carrier = null
	man.on_hull = false
	man.visible = true
	man.position = position + Vector3(-4, 0, 0)
	count()

func takes(man) -> void:
	bay.claimed.erase(man)
	bay.seated.append(man)
	man.carrier = self
	man.visible = false
	count()

func count() -> void:
	net_aboard = riders().size()
