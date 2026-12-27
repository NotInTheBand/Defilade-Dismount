extends Node3D
# Made up. A battle with a few vehicles and men, and what the player has chosen.

const Command := preload("res://scripts/ui/command.gd")
const Vehicle := preload("res://scripts/vehicles/vehicle.gd")
const Soldier := preload("res://scripts/units/soldier.gd")

var command: Command
var soldiers: Array = []
var vehicles: Array = []
var fighting := true


func _init() -> void:
	command = Command.new()
	command.game = self
	add_child(command)


func vehicle(kind: String, team := 0, inside := 0, top := 0) -> Vehicle:
	var v := Vehicle.new()
	add_child(v)
	v.game = self
	v.be(kind, team)
	vehicles.append(v)
	for i in inside + top:
		var man := soldier(team)
		(v.bay.seated if i < inside else v.bay.above).append(man)
		man.carrier = v
		man.on_hull = i >= inside
		man.visible = man.on_hull
	v.count()
	return v


func soldier(team := 0) -> Soldier:
	var man := Soldier.new()
	add_child(man)
	man.be(soldiers.size(), team)
	soldiers.append(man)
	return man


# What the parts look up by number, because men and vehicles themselves can't be sent to another program.
class Numbers extends RefCounted:
	func id_of(what) -> int: return int(what.get_instance_id() & 0x7fffffff)
	func obj(id: int): return known.get(id)
	var known := {}
