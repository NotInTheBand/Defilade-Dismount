extends Node3D
# Made up. A battle with a few vehicles and men, and what the player has chosen.

const Command := preload("res://scripts/ui/command.gd")
const Vehicle := preload("res://scripts/vehicles/vehicle.gd")
const Soldier := preload("res://scripts/units/soldier.gd")

var command: Command
var soldiers: Array = []
var fighting := true


func _init() -> void:
	command = Command.new()
	command.game = self
	add_child(command)


func vehicle(kind: String, team := 0, inside := 0, top := 0) -> Vehicle:
	var v := Vehicle.new()
	add_child(v)
	v.be(kind, team)
	for i in inside + top:
		var man := soldier(team)
		(v.bay.inside if i < inside else v.bay.on_top).append(man)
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
