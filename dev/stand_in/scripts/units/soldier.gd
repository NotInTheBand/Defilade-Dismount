extends CharacterBody3D
# Made up. A man with a name, a job and perhaps a vehicle around him.

class Brain extends RefCounted:
	var body
	var suspended := false         # still climbing out: he hears nothing

class Record extends RefCounted:
	var first := ""
	var last := ""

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
var record := Record.new()


func be(number: int, the_team: int) -> void:
	team = the_team
	brain.body = self
	record.first = FIRST[number % FIRST.size()]
	record.last = LAST[number % LAST.size()]
