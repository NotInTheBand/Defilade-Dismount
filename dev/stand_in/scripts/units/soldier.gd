extends CharacterBody3D
# Made up. A man with a name, a job and perhaps a vehicle around him.

class Brain extends Node:         # goes with him
	var body
	var suspended := false         # still climbing out: he hears nothing

const Class := preload("res://scripts/units/soldier_class.gd")
const Record := preload("res://scripts/units/service_record.gd")
const FIRST := ["Ada", "Ben", "Cleo", "Dan", "Eli", "Finn"]
const LAST := ["Marsh", "Okoro", "Petit", "Quill", "Rosen", "Sato", "Tran"]

var team := 0
var dead := false
var downed := false
var surrendered := false
var hull_body                     # not null while he walks along with a vehicle
var doing := ""                   # what he was told last: "cover", "stay", "go", "board"
var carrier
var on_hull := false
var brain := Brain.new()
var record = Record.new()
var cls := Class.new()
var hp := 100.0
var bay_hidden := false              # shut in, so nobody sees him
var evac_job = null                  # carried as a wounded man


func be(number: int, the_team: int) -> void:
	team = the_team
	brain.body = self
	add_child(brain)
	record.id = number + 1
	record.first = FIRST[number % FIRST.size()]
	record.last = LAST[number % LAST.size()]
