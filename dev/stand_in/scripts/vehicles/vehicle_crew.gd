extends RefCounted
# Made up. Driver and gunner. In a window that only shows a battle nobody is named here.
const Net := preload("res://scripts/core/net.gd")
const Record := preload("res://scripts/units/service_record.gd")
var known: Array = [null, null]
var men: Array:
	get: return [null, null] if Net.puppet() else known
var alive: Array = [true, true]
var count := 2
var names: Array = []              # on the vehicle's card, everywhere


func _init() -> void:
	for i in 2:
		names.append(Record.new())
		names[i].id = 9000 + i
		names[i].last = ["Dorn", "Gale"][i]

func seats() -> int:
	return count
