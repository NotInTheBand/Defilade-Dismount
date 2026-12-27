extends CharacterBody3D
# Made up. A box with men in it.

const Net := preload("res://scripts/core/net.gd")
const Bay := preload("res://scripts/vehicles/troop_bay.gd")
enum Kind { TANK, APC, TRUCK, HIND }

var kind := 0
var team := 0
var dead := false
var bay: Bay
var crew
var heli
var net_aboard := 0
var net_puppet := false


func be(the_kind: String, the_team: int) -> void:
	kind = Kind[the_kind]
	team = the_team
	bay = Bay.new()
	bay.vehicle = self
	add_child(bay)

# All riders, also in a window that isn't told who is in the bay.
func riders() -> Array:
	return get_parent().soldiers.filter(func(man): return is_instance_valid(man) and man.carrier == self)

func lets_out(man) -> void:
	bay.inside.erase(man)
	bay.on_top.erase(man)
	man.carrier = null
	man.on_hull = false
	man.visible = true
	man.position = position + Vector3(-4, 0, 0)
	count()

func takes(man) -> void:
	bay.inside.append(man)
	man.carrier = self
	man.visible = false
	count()

func count() -> void:
	net_aboard = riders().size()
