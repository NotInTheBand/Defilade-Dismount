extends RefCounted
# What the window's buttons do: one man, some or everybody out, back in, and a helicopter down.
# Every order here is one that the player can give with the game's own controls, and it goes the same way.
# Nothing moves a man by itself.
#
# An answer is "" when the order went out, otherwise the key of a text that says why not.
# What only shows later goes out through `news`.
#
# In many battles this window only shows what another program works out (`_is_shown`). There nobody answers an order:
# whether it was followed shows only in what the men do. So everything here goes by the men themselves and the clock.

signal news(vehicle, key: String)

# Without these the whole part is off.
const NEEDS := {
	"res://scripts/ui/command.gd": ["team", "spectating", "_mine/1"],
	"res://scripts/vehicles/vehicle.gd": ["dead", "team", "bay", "heli", "crew", "game", "net_puppet"],
	"res://scripts/vehicles/troop_bay.gd": ["aboard/0"],
	"res://scripts/vehicles/helicopter.gd": ["airborne/0", "State"],
	"res://scripts/vehicles/vehicle_crew.gd": ["men"],
	"res://scripts/units/soldier.gd": ["carrier", "dead", "downed", "surrendered", "team", "brain"],
}
# Without one of these only that order is off.
const FOR := {
	"everyone": {"res://scripts/ui/command.gd": ["unload_hull/1"]},
	"out": {
		"res://scripts/ui/command.gd": ["selected_men", "selected_vehicles", "_held_with", "squad_held", "net_held",
			"_with_hand/2", "_cover_hull/1", "stop_held/0", "_threat_toward/2"],
		"res://scripts/vehicles/troop_bay.gd": ["unload/2", "putting_out/1"],
		"res://scripts/units/soldier.gd": ["hull_body"],
	},
	"back_in": {
		"res://scripts/ui/command.gd": ["selected_men", "selected_vehicles", "_held_with", "squad_held", "net_held",
			"_with_hand/2", "_load/1", "mount_top/1"],
		"res://scripts/vehicles/troop_bay.gd": ["free_seats/0", "claimed"],
	},
	"stay": {
		"res://scripts/ui/command.gd": ["selected_men", "selected_vehicles", "_held_with", "squad_held", "net_held",
			"_with_hand/2", "_order_men_to/3"],
		"res://scripts/vehicles/troop_bay.gd": ["keep_aboard/1"],
	},
	"land": {"res://scripts/ui/command.gd": ["land_hull/1"]},
	"choose": {"res://scripts/ui/command.gd": ["hold_units/4", "selected_vehicles"]},
}

const HIS := &"his_ms" # Changes when the player gives a man an order, and then we leave him alone.
const SETTLE := 0.8 # Seconds from a man's first step on the ground until he is told to stay there.
const LOOK_AGAIN := 1.8 # Seconds after that, in case the letter came too early.
const TRY_FOR := 4.0 # So long he is told, where the answer is known at once.
const REACH := 60.0 # Metres from which a man is still offered to come back.
const COMING := 40.0 # Seconds until a man on his way back in counts as not coming.

var _parts := {}
var _off := {} # Order: true if this version of the game lacks something it needs. Looked up when first asked.
var _clock := 0.0
var _last := -1
var _leaving := {} # The man's number: {man, vehicle, until, his, hold, landed, told}
var _coming := {} # The man's number: {man, vehicle, until}
var _outside := {} # The vehicle's number: the men who left it on our word.


func setup(_api, parts: Dictionary) -> void:
	_parts = parts
	_off = {}
	# In the battle's own program these are all that is left of us.
	var way = parts.get("way")
	if way != null:
		way.answer("out", func(v, men: Array, _more): out_here(v, men))
		way.answer("stay", func(v, men: Array, _more): _stay_here(v, men))


func let_go() -> void:
	_leaving.clear()
	_coming.clear()
	_outside.clear()
	_parts = {}


func _is_off(order: String) -> bool:
	if not _off.has(order):
		_off[order] = lacks(FOR[order]) != ""
	return _off[order]


# "" if the game has all of `needs`, otherwise the first name it lacks.
static func lacks(needs: Dictionary) -> String:
	for path in needs:
		if not ResourceLoader.exists(path):
			return path
		var script: Script = load(path)
		var have := {}
		var at := script
		while at != null:
			have.merge(at.get_script_constant_map())
			for method in at.get_script_method_list():
				have["%s/%d" % [method["name"], method["args"].size()]] = true
			for property in at.get_script_property_list():
				have[str(property["name"])] = true
			at = at.get_base_script()
		for need in needs[path]:
			if not have.has(need):
				return "%s: %s" % [path, need]
	return ""


# ---- Asked by the window's view

# "" if this man can be sent out by himself.
func why_not(v, man) -> String:
	var why := _wrong_vehicle(v)
	if why != "":
		return why
	why = _wrong_man(man)
	if why != "":
		return why
	if not _is_aboard(v, man):
		return "why.not_aboard"
	if int(man.team) != int(v.team):
		return "why.prisoner"
	if _is_crew(v, man):
		return "why.crew"
	if is_leaving(v, man):
		return "why.leaving"
	if _is_off("out"):
		return "why.update"
	if v.heli != null and int(v.bay.aboard()) != 1:
		if v.heli.airborne():
			return "why.air"
		if _is_shown(v) and _way() == "asked":
			return "why.helicopter_everyone"
	return ""


# "" if everybody can be sent out.
func why_not_all(v) -> String:
	var why := _wrong_vehicle(v)
	if why != "":
		return why
	if _is_off("everyone"):
		return "why.update"
	if int(v.bay.aboard()) <= 0:
		return "why.nobody"
	return ""


# True from our word until he stands on the ground.
func is_leaving(v, man) -> bool:
	if not is_instance_valid(man) or not is_instance_valid(v):
		return false
	var note = _leaving.get(man.get_instance_id())
	if note != null and is_same(note["vehicle"], v) and note["landed"] < 0.0:
		return true
	# Somebody pressed the game's own button.
	return not _is_shown(v) and not _is_off("out") and v.bay != null and v.bay.putting_out(man)


func is_coming(v, man) -> bool:
	if not is_instance_valid(man):
		return false
	var note = _coming.get(man.get_instance_id())
	return note != null and is_same(note["vehicle"], v)


# The men who left this vehicle on our word and could come back.
func back_in_who(v) -> Array:
	var men := []
	if _is_off("back_in") or _wrong_vehicle(v) != "" or not _outside.has(v.get_instance_id()):
		return men
	for man in _outside[v.get_instance_id()]:
		if _wrong_man(man) == "" and not _is_carried(man) \
				and man.global_position.distance_to(v.global_position) <= REACH:
			men.append(man)
	return men


func can_land(v) -> bool:
	if _is_off("land") or _wrong_vehicle(v) != "" or v.heli == null or not v.heli.airborne():
		return false
	var states: Dictionary = v.heli.get_script().get_script_constant_map().get("State", {})
	return not int(v.heli.state) in [states.get("LANDING", -1), states.get("CRASHING", -1), states.get("ROPING", -1)]


# ---- Orders

func out(v, men: Array) -> String:
	var go := []
	var first := ""
	for man in men:
		var why := why_not(v, man)
		if why == "" and not go.has(man):
			go.append(man)
		elif first == "":
			first = why
	if go.is_empty():
		return first if first != "" else _wrong_vehicle(v) if _wrong_vehicle(v) != "" else "why.nobody"
	var aboard := int(v.bay.aboard())
	if go.size() >= aboard and (aboard > 1 or v.heli != null):
		return everyone(v)
	var hold := false
	var gone := false
	if v.heli != null:
		gone = _send_out(v, go) if _is_shown(v) else out_here(v, go)
	else:
		# They get out into the cover of the hull, and once each stands there he is told to stay (`_tell_to_stay`).
		# Without that they would go on walking beside the vehicle.
		var command = _command(v)
		hold = _as_if_chosen(command, _brains(go), func(): return command._cover_hull(v))
		gone = hold
		if not gone and not _is_shown(v):
			gone = out_here(v, go)
	if not gone:
		return "why.refused"
	_note_leaving(v, go, hold)
	return ""


# These men out, where the battle itself runs. Also called for `way.gd` in a battle's own program.
func out_here(v, men: Array) -> bool:
	if _is_off("out") or _is_shown(v) or v.bay == null:
		return false
	var command = _command(v)
	var enemy: Vector3 = command._threat_toward(v.global_position, int(v.team)) if command != null else Vector3.INF
	return int(v.bay.unload(enemy, men)) > 0


# The same, asked of the battle's own program. Only for helicopters: the game itself has no such order for them.
func _send_out(v, men: Array) -> bool:
	return _parts["way"].send("out", v, men, {}, func():
		for man in men:
			if is_instance_valid(man):
				_leaving.erase(man.get_instance_id())
		news.emit(v, "why.helicopter_everyone"))


func _stay_here(v, men: Array) -> bool:
	return not _is_off("stay") and not _is_shown(v) and v.bay != null and int(v.bay.keep_aboard(men)) > 0


func everyone(v) -> String:
	var why := why_not_all(v)
	if why != "":
		return why
	var men := _riders(v)
	if not _command(v).unload_hull(v):
		return "why.refused"
	_note_leaving(v, men, false)
	return ""


# For men who are getting out, and for men on their way back in: stay where you are.
func stay(v, men: Array) -> String:
	var why := _wrong_vehicle(v)
	if why != "":
		return why
	if _is_off("stay"):
		return "why.update"
	var waiting := []
	var done := false
	for man in men:
		if _wrong_man(man) != "":
			continue
		if is_coming(v, man) and not _is_carried(man):
			var command = _command(v)
			var here: Vector3 = man.global_position
			_as_if_chosen(command, _brains([man]), func():
				command._order_men_to(here, Vector3.ZERO, null)
				return true)
			_coming.erase(man.get_instance_id())
			done = true
		elif is_leaving(v, man) and _is_aboard(v, man):
			waiting.append(man)
	if waiting.is_empty():
		pass
	elif not _is_shown(v):
		if _stay_here(v, waiting):
			done = true
			for man in waiting:
				if not v.bay.putting_out(man):
					_leaving.erase(man.get_instance_id())
	elif _way() == "battle" and _parts["way"].send("stay", v, waiting):
		_parts["way"].forget(waiting)
		done = true
		for man in waiting:
			# Whoever is at the door already gets out all the same, and is told to stay there as before.
			_leaving[man.get_instance_id()]["until"] = _clock + 3.0
			_leaving[man.get_instance_id()]["quiet"] = true
	return "" if done else "why.too_late"


func back_in(v, men: Array) -> String:
	var why := _wrong_vehicle(v)
	if why != "":
		return why
	if _is_off("back_in"):
		return "why.update"
	if v.heli != null and v.heli.airborne():
		return "why.air_in"
	var able := back_in_who(v)
	var go := men.filter(func(man): return able.has(man) and not is_coming(v, man))
	if go.is_empty():
		return "why.too_far"
	var free := int(v.bay.free_seats())
	if free <= 0:
		return "why.full"
	var too_many := go.size() > free
	go = go.slice(0, free)
	var command = _command(v)
	var brains := _brains(go)
	if not _as_if_chosen(command, brains, func(): return command._load(v)) \
			and not _as_if_chosen(command, brains, func(): return command.mount_top(v)):
		return "why.refused"
	for man in go:
		_leaving.erase(man.get_instance_id())
		_coming[man.get_instance_id()] = {"man": man, "vehicle": v, "until": _clock + COMING}
	if too_many:
		news.emit(v, "news.only_some")
	return ""


func land(v) -> String:
	if not can_land(v):
		var why := _wrong_vehicle(v)
		return why if why != "" else "why.no_landing"
	return "" if _command(v).land_hull(v) else "why.refused"


# Chooses this one vehicle in place of what was chosen before. The camera stays where it is.
func choose(v) -> String:
	return _choose(v, -1)


# Chooses it, too, and takes the camera there.
func look_at(v) -> String:
	return _choose(v, 0)


func _choose(v, look: int) -> String:
	var why := _wrong_vehicle(v)
	if why != "":
		return why
	if _is_off("choose"):
		return "why.update"
	var command = _command(v)
	command.hold_units([], [v], false, look)
	return "" if command.selected_vehicles.has(v) else "why.refused"


# ---- What comes of them. About five times a second, also while the window is closed.

func tick() -> void:
	var now := Time.get_ticks_msec()
	var passed := clampf((now - _last) / 1000.0, 0.0, 1.0) if _last >= 0 else 0.0
	_last = now
	if _leaving.is_empty() and _coming.is_empty():
		return
	var tree := Engine.get_main_loop() as SceneTree
	if tree != null and tree.paused:
		return
	step(passed * Engine.time_scale)


func step(seconds: float) -> void:
	_clock += seconds
	var still := {}
	var landed := {}
	for id in _leaving.keys():
		var note: Dictionary = _leaving[id]
		var v = note["vehicle"]
		var man = note["man"]
		if _wrong_man(man) != "" or _wrong_vehicle(v) != "":
			_leaving.erase(id)
		elif _is_aboard(v, man):
			if _clock > note["until"] and (_is_shown(v) or not v.bay.putting_out(man)):
				_leaving.erase(id)
				if not note.has("quiet"):
					still[v.get_instance_id()] = v
		elif _is_carried(man):
			_leaving.erase(id)
		elif note["landed"] < 0.0:
			note["landed"] = _clock
			_remember(v, man)
			if not note["hold"]:
				_leaving.erase(id)
		elif _has_newer_word(man, note["his"]):
			_leaving.erase(id)
		elif _clock >= note["landed"] + SETTLE and _clock >= note["told"]:
			if not landed.has(v.get_instance_id()):
				landed[v.get_instance_id()] = []
			landed[v.get_instance_id()].append(note)
	for id in landed:
		_tell_to_stay(landed[id])
	for id in _coming.keys():
		var note: Dictionary = _coming[id]
		var v = note["vehicle"]
		var man = note["man"]
		if _wrong_man(man) != "" or _wrong_vehicle(v) != "" or _is_carried(man):
			_coming.erase(id)
		elif not _is_shown(v) and not v.bay.claimed.has(man):
			_coming.erase(id) # He got another order, or gave up.
		elif _clock > note["until"]:
			_coming.erase(id)
			news.emit(v, "news.not_in")
	for id in still:
		news.emit(still[id], "news.still_aboard")


func _tell_to_stay(notes: Array) -> void:
	var v = notes[0]["vehicle"]
	var command = _command(v)
	if _is_shown(v):
		# Nobody answers. So once, and once more only for those who still walk with the vehicle.
		var men := []
		for note in notes:
			var man = note["man"]
			if note["told"] < 0.0:
				note["told"] = _clock + LOOK_AGAIN
				men.append(man)
			else:
				_leaving.erase(man.get_instance_id())
				if man.hull_body != null:
					men.append(man)
		if not men.is_empty():
			_as_if_chosen(command, _brains(men), func(): return command.stop_held())
		return
	for note in notes:
		var man = note["man"]
		if _as_if_chosen(command, _brains([man]), func(): return command.stop_held()) \
				or _clock > note["landed"] + TRY_FOR:
			_leaving.erase(man.get_instance_id())


# ---- Small things

# Does something with exactly these men chosen, like a player would, and gives the player's own choice back at once.
func _as_if_chosen(command, brains: Array, what: Callable) -> bool:
	if command == null or brains.is_empty():
		return false
	var men = command.selected_men
	var vehicles = command.selected_vehicles
	var held_with = command._held_with
	var squad_held = command.squad_held
	var net_held = command.net_held
	command.selected_men = brains.duplicate()
	command.selected_vehicles = []
	command._held_with = {}
	command.squad_held = false
	command.net_held = null
	var answer := [false]
	command._with_hand(func(): answer[0] = what.call() == true, [])
	command.selected_men = men
	command.selected_vehicles = vehicles
	command._held_with = held_with
	command.squad_held = squad_held
	command.net_held = net_held
	return answer[0]


func _note_leaving(v, men: Array, hold: bool) -> void:
	var limit := 15.0 + 0.8 * men.size()
	if v.heli != null and v.heli.airborne():
		limit = 120.0 # He flies there first.
	for man in men:
		_coming.erase(man.get_instance_id())
		_leaving[man.get_instance_id()] = {"man": man, "vehicle": v, "until": _clock + limit, "hold": hold,
				"his": man.brain.get_meta(HIS, 0) if is_instance_valid(man.brain) else 0, "landed": -1.0, "told": -1.0}


func _remember(v, man) -> void:
	for id in _outside.keys():
		if not is_instance_id_valid(id):
			_outside.erase(id)
		else:
			_outside[id] = _outside[id].filter(func(other): return is_instance_valid(other) and not is_same(other, man))
	var id: int = v.get_instance_id()
	if not _outside.has(id):
		_outside[id] = []
	_outside[id].append(man)


func _wrong_vehicle(v) -> String:
	if not is_instance_valid(v) or v.dead or v.bay == null:
		return "why.vehicle_gone"
	var command = _command(v)
	if command == null:
		return "why.vehicle_gone"
	if command.spectating or int(v.team) != int(command.team) or not command._mine(v):
		return "why.not_yours"
	return ""


func _wrong_man(man) -> String:
	if not is_instance_valid(man) or man.dead:
		return "why.man_gone"
	if man.downed:
		return "why.wounded"
	if man.surrendered:
		return "why.prisoner"
	return ""


func _is_carried(man) -> bool:
	return is_instance_valid(man.carrier)


func _is_aboard(v, man) -> bool:
	return is_instance_valid(man.carrier) and is_same(man.carrier, v)


func _is_crew(v, man) -> bool:
	return v.crew != null and v.crew.men.has(man)


func _is_shown(v) -> bool:
	return v.net_puppet


func _has_newer_word(man, his) -> bool:
	return is_instance_valid(man.brain) and man.brain.get_meta(HIS, 0) != his


func _riders(v) -> Array:
	var men := []
	for man in v.game.soldiers:
		if _wrong_man(man) == "" and _is_aboard(v, man) and int(man.team) == int(v.team) and not _is_crew(v, man):
			men.append(man)
	return men


func _brains(men: Array) -> Array:
	var brains := []
	for man in men:
		if is_instance_valid(man.brain):
			brains.append(man.brain)
	return brains


func _command(v):
	var game = v.game
	if not is_instance_valid(game) or not is_instance_valid(game.command):
		return null
	return game.command


# "here", "battle" or "asked", see `way.gd`.
func _way() -> String:
	var way = _parts.get("way")
	return way.now() if way != null else "asked"
