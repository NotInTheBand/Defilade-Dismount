extends Node
# Dismount: a window with the seats of the vehicle you have chosen.
#
# This file only connects the parts. It looks which vehicle is chosen, asks `game/aboard.gd` who sits in it, hands that
# to the window, and passes on what the player pressed to `game/orders.gd`. The parts are described in docs/building.md.
#
# A released build of Godot skips a call that doesn't exist and says nothing. So each part in `game` has a list `NEEDS` of
# what it uses of the game. If an update took something away, that part stays off and the player is told.

const NEEDS := {
	"res://scripts/core/game.gd": ["command"],
	"res://scripts/ui/command.gd": ["selected_vehicles", "selected_men", "spectating", "team", "_mine/1"],
	"res://scripts/vehicles/vehicle.gd": ["bay", "crew", "dead", "team"],
}
const PARTS := {
	"way": "game/way.gd", "plain": "game/plain.gd", "aboard": "game/aboard.gd", "orders": "game/orders.gd",
}
const WINDOW := "window/window.gd"
const EVERY := 0.2                # seconds between two looks at who is aboard
const OPENS := ["When men are aboard", "For every vehicle", "Only with the key"]
const KEY := KEY_END

var api
var parts := {}                   # name -> object
var off := {}                     # name -> what it lacks in this version of the game
var window
var words := {}
var _checked := false
var _shown = null                 # the vehicle in the window. May have been deleted: ask is_instance_valid first
var _shut = null                  # the chosen vehicle whose window the player has closed
var _asked := false               # opened with the key, so it stays, also with nobody aboard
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
	# In a program that only works out a battle there is nobody to look at a window. What has to answer there is in `way`.
	if DisplayServer.get_name() == "headless" and not bool(api.manifest.get("try_without_screen", false)):
		set_process(false)
		return
	words = api.load_json("text/en.json", {})
	api.register_setting("opens", {
		"type": "choice", "label": "Open the window", "options": OPENS, "default": OPENS[0],
		"description": "The window opens beside the vehicle you choose. The End key opens and closes it at any time. Shift and End lets you use it without a mouse: Tab, Space, Enter, Esc.",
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
	api.register_hotkey("window", KEY, "Seats of the chosen vehicle. With Shift: use them without a mouse", toggle)


func _process(delta: float) -> void:
	if api == null or window == null:
		return
	if not _to_tell.is_empty():
		_tell()
	var game = api.get_game()
	if game == null or not is_instance_valid(game) or not api.is_in_match():
		_close()
		_shut = null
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
	var v = chosen(game)
	if v == null:
		_close()
		_shut = null
		return
	if _shut != null and (not is_instance_valid(_shut) or _shut != v):
		_shut = null
	var other: bool = not is_instance_valid(_shown) or _shown != v
	if other:
		_asked = false
	_wait -= delta
	if _wait > 0.0 and not other:
		return
	_wait = EVERY
	if _shut == null:
		_look(v)


# The one vehicle the player has chosen, if it is theirs. Otherwise null: what sits in other people's vehicles is not ours to tell.
func chosen(game):
	var command = game.command
	if command == null or not is_instance_valid(command) or command.spectating:
		return null
	var found = null
	if command.selected_vehicles.size() == 1:
		found = command.selected_vehicles[0]
	elif command.selected_vehicles.is_empty():
		found = _carries_all(command.selected_men)
	if found == null or not is_instance_valid(found) or found.dead or int(found.team) != int(command.team) or not command._mine(found):
		return null
	return found


# The vehicle in which all of these men sit, or null.
func _carries_all(men: Array):
	var found = null
	for man in men:
		if not is_instance_valid(man) or not is_instance_valid(man.body):
			return null
		var carrier = man.body.carrier
		if not is_instance_valid(carrier) or (found != null and carrier != found):
			return null
		found = carrier
	return found


func _look(v) -> void:
	var view: Dictionary = parts["aboard"].read(v)
	if view.is_empty() or not (_asked or _opens_for(view)):
		_close()
		return
	_shown = v
	if view.get("soon", false):
		_wait = 0.0
	window.show(view)


func _opens_for(view: Dictionary) -> bool:
	match OPENS.find(str(api.get_setting("opens", OPENS[0]))):
		1:
			return true
		2:
			return false
	return int(view["riders"][0]) > 0 or not view.get("out", []).is_empty()


func toggle() -> void:
	var game = api.get_game() if api != null else null
	if window == null or game == null or not api.is_in_match() or off.has("main") or off.has("aboard"):
		return
	var v = chosen(game)
	if v == null:
		api.notify(say("main.choose"), "info", 3.0)
		return
	var open: bool = is_instance_valid(_shown) and _shown == v
	if Input.is_key_pressed(KEY_SHIFT):
		if not open:
			_open(v)
		window.take_keys()
		return
	if open:
		_said({"do": "close"})
		return
	_open(v)


func _open(v) -> void:
	_shut = null
	_asked = true
	_look(v)


func _said(message: Dictionary) -> void:
	if str(message.get("do", "")) == "close":
		_shut = _shown
		_close()
		return
	var orders = parts.get("orders")
	if orders == null or off.has("orders") or not is_instance_valid(_shown):
		return
	# The battle went on since the player saw the window: the vehicle may be lost or no longer be the chosen one.
	var game = api.get_game()
	if game == null or chosen(game) != _shown:
		return
	var men: Array = parts["aboard"].men(_shown, message.get("men", []))
	var why := ""
	match str(message.get("do", "")):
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
	_wait = 0.0


# What came of an order later, such as a man who didn't get out.
func _news(v, key: String) -> void:
	if is_instance_valid(v):
		api.notify(say(key), "info", 5.0)


# The words for a key. What isn't a key is said as it is.
func say(key: String) -> String:
	return str(words.get(key, key))


func _close() -> void:
	if window != null and _shown != null:
		window.close()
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
	for part in parts:
		if parts[part].has_method("let_go"):
			parts[part].let_go()
	parts.clear()
	if is_instance_valid(window) and window is Node:
		window.queue_free()
	window = null
	api = null
