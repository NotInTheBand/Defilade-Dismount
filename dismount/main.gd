extends Node
# Dismount: a window with the seats of the vehicles you have chosen.
#
# This file only connects the parts. It looks which vehicle is chosen, asks `game/aboard.gd` who sits in it, hands that
# to the window, and passes on what the player pressed to `game/orders.gd`. The parts are described in docs/building.md.
#
# A released build of Godot skips a call that doesn't exist and says nothing. So each part in `game` has a list `NEEDS` of
# what it uses of the game. If an update took something away, that part stays off and the player is told.

const NEEDS := {
	"res://scripts/core/game.gd": ["command", "vehicles"],
	"res://scripts/ui/command.gd": ["selected_vehicles", "selected_men", "spectating", "team", "_mine/1"],
	"res://scripts/vehicles/vehicle.gd": ["bay", "crew", "dead", "team"],
	"res://scripts/vehicles/troop_bay.gd": ["inside_capacity/0", "top_capacity/0"],
}
const PARTS := {
	"way": "game/way.gd", "plain": "game/plain.gd", "aboard": "game/aboard.gd", "orders": "game/orders.gd",
}
const WINDOW := "window/window.gd"
const DOOR := "door.gd"
const EVERY := 0.2                # seconds between two looks at who is aboard
const OPENS := ["When men are aboard", "For every vehicle", "Only with the key"]
const KEY := KEY_END

var api
var parts := {}                   # name -> object
var off := {}                     # name -> what it lacks in this version of the game
var window
var door                          # door.gd: other mods can ask us to rest, or to leave some units alone
var words := {}
var _checked := false
var _shown = null                 # the vehicle in the window. May have been deleted: ask is_instance_valid first
var _next = null                  # the one the player has just picked in the list
var _seen: Array = []             # numbers of the vehicles that were chosen at the last look
var _open := false
var _shut := false                # the player has closed it. Stays so until other vehicles are chosen
var _asked := false               # opened with the key or from the list, so it stays, also with nobody aboard
var _wait := 0.0                  # until the next look at the vehicle
var _beat := 0.0                  # until the orders under way are looked at again
var _to_tell := PackedStringArray()


func _mod_init(the_api) -> void:
	api = the_api
	process_mode = Node.PROCESS_MODE_ALWAYS
	for part in PARTS:
		var script: GDScript = api.load_script(PARTS[part])
		if script == null:
			off[part] = "The file %s is missing or damaged." % PARTS[part]
			continue
		parts[part] = script.new()
	for part in parts:
		if parts[part].has_method("setup"):
			parts[part].setup(api, parts)
	if parts.has("orders"):
		parts["orders"].news.connect(_news)
		parts["orders"].may = _may
	# In a program that only works out a battle there is nobody to look at a window. What has to answer there is in `way`.
	if DisplayServer.get_name() == "headless" and not bool(api.manifest.get("try_without_screen", false)):
		set_process(false)
		return
	words = api.load_json("text/en.json", {})
	api.register_setting("opens", {
		"type": "choice", "label": "Open the window", "options": OPENS, "default": OPENS[0],
		"description": "The window opens when you choose a vehicle. The End key opens and closes it at any time, with nothing chosen as a list of your vehicles. Shift and End lets you use it without a mouse: Tab, Space, Enter, Esc.",
	})
	var script: GDScript = api.load_script(WINDOW)
	if script == null:
		off["window"] = "The file %s is missing or damaged." % WINDOW
		return
	window = script.new()
	if window.has_method("setup"):
		window.setup(api, words)
	window.said.connect(_said)
	if window is Node:
		add_child(window)
	api.register_hotkey("window", KEY, "Seats of the chosen vehicles. With Shift: use them without a mouse", toggle)
	var opens: GDScript = api.load_script(DOOR)
	if opens == null:
		off["door"] = "The file %s is missing or damaged." % DOOR
		return
	door = opens.new()
	door.open(api)


func _process(delta: float) -> void:
	if api == null or window == null:
		return
	if not _to_tell.is_empty():
		_tell()
	var game = api.get_game()
	if game == null or not is_instance_valid(game) or not api.is_in_match():
		_close()
		_seen = []
		return
	if not _checked:
		_check()
	if off.has("main") or off.has("aboard"):
		return
	if parts.has("way") and not off.has("way"):
		parts["way"].tick(delta)
	_beat -= delta
	if _beat <= 0.0:
		_beat = EVERY
		if parts.has("orders") and not off.has("orders"):
			parts["orders"].tick()
	if _rests():
		_close()
		_seen = []
		_next = null
		return
	var some := chosen(game)
	var ids := some.map(func(v): return v.get_instance_id())
	if ids != _seen:
		_seen = ids
		_shut = false
		# Whoever comes from the list wants to see this one, also with nobody aboard.
		_asked = is_instance_valid(_next) and some.has(_next)
		if _asked:
			_shown = _next
		_next = null
		_wait = 0.0
	_wait -= delta
	if _wait > 0.0:
		return
	_wait = EVERY
	if not _shut:
		_look(game, some)


# The vehicles the player has chosen in the game, or in which all the chosen men sit. Of several, those that carry people.
func chosen(game) -> Array:
	var command = game.command
	if not _may_order(command):
		return []
	var some: Array = command.selected_vehicles if not command.selected_vehicles.is_empty() else _carriers(command.selected_men)
	var ours := []
	for v in some:
		if _is_ours(command, v) and not ours.has(v): # Another mod may choose one twice.
			ours.append(v)
	some = ours
	var carry := some.filter(_carries)
	return carry if not carry.is_empty() else some.slice(0, 1)


# As a battle ends, the game's part for orders can be gone before the battle. A spectator sees nothing here.
func _may_order(command) -> bool:
	return is_instance_valid(command) and not command.spectating


# What sits in other people's vehicles is not ours to tell.
func _is_ours(command, v) -> bool:
	return is_instance_valid(v) and not v.dead and int(v.team) == int(command.team) and command._mine(v) and _may(v)


# Whether another mod, such as a mission that leads some units itself, has nothing against it.
func _may(unit) -> bool:
	return door == null or door.may(unit)


func _rests() -> bool:
	return door != null and door.rests()


func _carries(v) -> bool:
	return is_instance_valid(v.bay) and int(v.bay.inside_capacity()) + int(v.bay.top_capacity()) > 0


# The vehicles around these men, or none if one of them is on foot.
func _carriers(men: Array) -> Array:
	var found := []
	for man in men:
		if not is_instance_valid(man) or not is_instance_valid(man.body) or not is_instance_valid(man.body.carrier):
			return []
		if not found.has(man.body.carrier):
			found.append(man.body.carrier)
	return found


# For the list: everything of the player's that can carry people, the chosen ones first.
func _fleet(game, some: Array) -> Array:
	if not _may_order(game.command):
		return []
	var rest: Array = game.vehicles.filter(func(v): return is_instance_valid(v) and not some.has(v) and _is_ours(game.command, v) and _carries(v))
	return parts["aboard"].fleet(some.filter(_carries) + rest, some)


func _look(game, some: Array) -> void:
	var fleet := _fleet(game, some)
	var men := {}
	for one in fleet:
		men[one["id"]] = one["men"]
	if not is_instance_valid(_shown) or not some.has(_shown):
		var full := some.filter(func(v): return men.get(v.get_instance_id(), 0) > 0)
		_shown = full[0] if not full.is_empty() else some[0] if not some.is_empty() else null
	var view: Dictionary = parts["aboard"].read(_shown) if _shown != null else {}
	if view.is_empty():
		view = {"id": 0, "name": "", "seats": []}
	view["fleet"] = fleet
	if not _asked and (view["id"] == 0 or not _opens_for(view)):
		_close()
		return
	_open = true
	# Its drawing is still being read.
	if view.get("soon", false):
		_wait = 0.0
	window.show(view)


func _opens_for(view: Dictionary) -> bool:
	match OPENS.find(str(api.get_setting("opens", OPENS[0]))):
		1:
			return true
		2:
			return false
	return int(view["riders"][0]) > 0 or not view.get("out", []).is_empty() \
			or view["fleet"].any(func(one): return one["chosen"] and one["men"] > 0)


func toggle() -> void:
	var game = api.get_game() if api != null else null
	if window == null or game == null or not api.is_in_match() or _rests() or off.has("main") or off.has("aboard"):
		return
	var by_keys := Input.is_key_pressed(KEY_SHIFT)
	if _open and not by_keys:
		_said({"do": "close"})
		return
	if not _open:
		var some := chosen(game)
		if some.is_empty() and _fleet(game, []).is_empty():
			api.notify(say("main.none"), "info", 3.0)
			return
		_shut = false
		_asked = true
		_look(game, some)
	if by_keys:
		window.take_keys()


func _said(message: Dictionary) -> void:
	var what := str(message.get("do", ""))
	if what == "close":
		_shut = true
		_close()
		return
	# The battle went on since the player saw the window: a vehicle may be lost or no longer chosen.
	var game = api.get_game()
	if game == null or not is_instance_valid(game) or not api.is_in_match() or _rests():
		return
	var some := chosen(game)
	var orders = parts.get("orders") if not off.has("orders") else null
	_wait = 0.0
	var why := ""
	if what in ["show", "choose"]:
		var v = instance_from_id(int(message["id"])) if is_instance_id_valid(int(message.get("id", 0))) else null
		if some.has(v):
			_shown = v
			_asked = true
		elif orders != null and _may_order(game.command) and is_instance_valid(v) and game.vehicles.has(v) and _is_ours(game.command, v):
			_next = v
			why = orders.choose(v)
	elif orders == null or not is_instance_valid(_shown) or not some.has(_shown):
		return
	else:
		var men: Array = parts["aboard"].men(_shown, message.get("men", []))
		match what:
			"out":
				why = orders.out(_shown, men)
			"everyone_out":
				why = orders.everyone(_shown)
			"stay":
				why = orders.stay(_shown, men)
			"back_in":
				why = orders.back_in(_shown, men)
			"land":
				why = orders.land(_shown)
	if why != "":
		api.notify(say(why), "warn", 5.0)


# What came of an order later, such as a man who didn't get out.
func _news(v, key: String) -> void:
	if is_instance_valid(v):
		api.notify(say(key), "info", 5.0)


# The words for a key. What isn't a key is said as it is.
func say(key: String) -> String:
	return str(words.get(key, key))


func _close() -> void:
	if window != null and _open:
		window.close()
	_open = false
	_shown = null
	_asked = false


func _check() -> void:
	_checked = true
	var lacks := missing(NEEDS)
	if lacks != "":
		off["main"] = lacks
	for part in parts:
		lacks = missing(parts[part].get_script().get_script_constant_map().get("NEEDS", {}))
		if lacks != "":
			off[part] = lacks
	for part in off:
		api.log_warn("%s: off. %s" % [part, off[part]])
	if off.is_empty():
		api.log_info("Ready.")
	elif off.has("main") or off.has("aboard"):
		_to_tell.append("Defilade has changed, so Dismount is off. Look for a newer version.")
	elif off.has("orders"):
		_to_tell.append("Defilade has changed, so Dismount only shows who is aboard. Look for a newer version.")


# "" if the game has everything in `needs`, otherwise the first thing it lacks.
func missing(needs: Dictionary) -> String:
	for path in needs:
		if not ResourceLoader.exists(path):
			return "The game has no %s in this version." % path
		var script: Script = load(path)
		var have := script.get_script_constant_map()
		for method in script.get_script_method_list():
			have["%s/%d" % [method["name"], method["args"].size()]] = true
		for property in script.get_script_property_list() + script.get_property_list():
			have[str(property["name"])] = true
		for need in needs[path]:
			if not have.has(need):
				return "%s has no %s in this version of the game." % [path, need]
	return ""


# DefiladeSE loads the mods before the menu that draws messages, and drops a message that comes too early.
func _tell() -> void:
	var se = api.get_se()
	if se.has_signal("toast_requested") and se.get_signal_connection_list("toast_requested").is_empty():
		return
	for line in _to_tell:
		api.notify(line, "warn", 12.0)
	_to_tell.clear()


func _mod_unload() -> void:
	_close()
	if door != null:
		door.close()
	door = null
	for part in parts:
		if parts[part].has_method("let_go"):
			parts[part].let_go()
	parts.clear()
	if is_instance_valid(window) and window is Node:
		window.queue_free()
	window = null
	api = null
