extends RefCounted
# Made up. Driver and gunner. In a window that only shows a battle nobody is named here.
const Net := preload("res://scripts/core/net.gd")
var known: Array = [null, null]
var men: Array:
	get: return [null, null] if Net.puppet() else known
