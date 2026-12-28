extends CharacterBody3D
# Made up. A box with men in it.

const Net := preload("res://scripts/core/net.gd")
const Bay := preload("res://scripts/vehicles/troop_bay.gd")
const Crew := preload("res://scripts/vehicles/vehicle_crew.gd")
const Helicopter := preload("res://scripts/vehicles/helicopter.gd")
enum Kind { TANK, APC, TRUCK, HIND, CART }
const HULL := {Kind.TANK: Vector3(3.6, 2.6, 7.0), Kind.APC: Vector3(2.8, 2.4, 5.2), Kind.TRUCK: Vector3(2.5, 2.8, 6.4), Kind.HIND: Vector3(6, 3, 17), Kind.CART: Vector3(1.4, 1.4, 2.8)}

var kind := 0
var variant := -1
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
		add_child(heli)
	bay = Bay.new()
	bay.vehicle = self
	if the_kind == "TANK":
		bay.seats = 0
		for i in 6:
			bay.places.append({"at": Vector3(-0.3 if i % 2 == 0 else 0.3, 0.55, 0.15 + 0.12 * floori(i / 2.0))})
	add_child(bay)
	add_child(crew)

func ride_xf() -> Transform3D:
	return global_transform

static func visual_of(the_kind: int, _team: int, _variant := 0) -> Array:
	return ["res://made_up/%s.glb" % str(Kind.find_key(the_kind)).to_lower()]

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
	man.bay_hidden = false
	man.position = position + Vector3(-4, 0, 0)
	count()

func takes(man) -> void:
	bay.claimed.erase(man)
	bay.seated.append(man)
	man.carrier = self
	man.visible = false
	man.bay_hidden = true
	count()

func count() -> void:
	net_aboard = bay.seated.size() + bay.above.size()

# He runs the vehicle from now on and is no rider any more.
func mans(role: int, man) -> void:
	bay.seated.erase(man)
	bay.above.erase(man)
	man.carrier = self
	man.on_hull = false
	man.visible = false
	man.bay_hidden = true
	crew.known[role] = man
	crew.names[role] = man.record
	count()
