extends Node3D
# Made up. In a window that only shows a battle, `inside` and `on_top` are empty and only the count is right.

const Net := preload("res://scripts/core/net.gd")
var vehicle
var inside: Array = []
var on_top: Array = []


func aboard() -> int:
	return vehicle.net_aboard if Net.puppet() else inside.size() + on_top.size()

func inside_capacity() -> int: return 12
func top_capacity() -> int: return plan().size()
func plan() -> Array: return []
