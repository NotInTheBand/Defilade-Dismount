extends Node3D
# Made up. A battle with a few vehicles and men, and what the player has chosen.

const Command := preload("res://scripts/ui/command.gd")
const Vehicle := preload("res://scripts/vehicles/vehicle.gd")
const Soldier := preload("res://scripts/units/soldier.gd")
const Numbers := preload("res://scripts/core/net_game.gd")

var command: Command
var net_game := Numbers.new()
var soldiers: Array = []
var vehicles: Array = []
var fighting := true


func _init() -> void:
	command = Command.new()
	command.game = self
	add_child(command)
	add_child(net_game)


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
		man.bay_hidden = not man.on_hull
		if man.on_hull and i - inside < v.bay.places.size():
			man.position = v.bay.places[i - inside]["at"] * Vehicle.HULL[v.kind]
	v.count()
	net_game.known[net_game.id_of(v)] = v
	return v


func soldier(team := 0) -> Soldier:
	var man := Soldier.new()
	add_child(man)
	man.be(soldiers.size(), team)
	soldiers.append(man)
	net_game.known[net_game.id_of(man)] = man
	return man


func human_team(team: int) -> bool:
	return team == 0
