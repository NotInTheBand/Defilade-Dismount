extends RefCounted
# Who sits where in one vehicle, as plain data for the window. Only reads, never changes anything of the game.
#
#   setup(api, parts)           parts: {plain, orders, ...}. Without orders the view still comes, and nobody may get out
#   read(v) -> Dictionary       the whole view (docs/building.md), or {} if there is nothing to show
#   fleet(vehicles, chosen)     [{id, name, look, men, seats, chosen, together}] for those that carry riders, in the order given
#   men(v, ids) -> Array        the soldiers behind the numbers in a view, only riders, and those we let out
#   let_go()                    a battle is over, or the mod goes
#
# Words in a view are keys of the text file (`place.inside` with `n`, `why.crew`). Names of men and vehicles are plain text.
#
# In many windows (guests, and battles with a process of their own) the vehicle's own lists are empty. What arrives there is
# each soldier's `carrier`. So we always go through the soldiers, and take the lists only for the order where they exist.
# Prisoners and wounded are carried, too, and are no riders: see `_is_rider`.

const NEEDS := {
	"res://scripts/vehicles/vehicle.gd": ["HULL", "Kind", "kind", "team", "variant", "dead", "bay", "crew", "heli", "game", "visual_of/3", "ride_xf/0"],
	"res://scripts/vehicles/troop_bay.gd": ["inside", "on_top", "plan/0", "inside_capacity/0", "top_capacity/0", "aboard/0", "putting_out/1"],
	"res://scripts/vehicles/vehicle_crew.gd": ["alive", "men", "seats/0"],
	"res://scripts/ui/hull_readout.gd": ["crew_of/1", "hull_name/1"],
	"res://scripts/units/soldier.gd": ["carrier", "on_hull", "record", "cls", "hp", "dead", "downed", "surrendered", "team", "bay_hidden"],
	"res://scripts/units/soldier_class.gd": ["Kind", "kind"],
	"res://scripts/units/service_record.gd": ["id", "call_name/0", "title/1"],
	"res://scripts/core/game.gd": ["soldiers"],
}
const VEHICLE := "res://scripts/vehicles/vehicle.gd"
const READOUT := "res://scripts/ui/hull_readout.gd"
const CLASSES := "res://scripts/units/soldier_class.gd"
const OPEN_LORRY := "res://scripts/vehicles/open_lorry.gd"
const DECK := "res://scripts/vehicles/deck_mount.gd"

const HURT := 0.5             # below this part of his strength a man counts as wounded
const FULL_HP := 100.0
const SIN := 0.766044443      # the drawings look down at 50 degrees
const COS := 0.642787610
const SOME_BOX := Vector3(2.8, 2.6, 6.4)    # wide, high, long: for a vehicle whose size nobody knows
const REBUILT_EVERY := 3000                 # milliseconds between two looks at a vehicle's model
const LARGE := 0.5            # part of the vehicle's length from which a piece of the model counts as its body
const MOVED := 1.0            # metres that a place on top may differ from the drawing

var _dir := ""
var _plain = null
var _orders = null
var _looks := {}
var _jobs := {}                  # number of the game's kind of soldier -> "rifleman"
var _drawings := {}              # look -> {picture, picture_top, size, scale, origin, seats}, or {} if there is no picture
var _known := {}                 # number of a vehicle -> {look, word: its kind's name, n: which of that name}
var _reading := {}               # look -> [task, what it has read]
var _models := {}                # number of a vehicle -> [milliseconds of the last look, whether another mod gave it another model]
var _kept := {}                  # number of a vehicle -> {number of a man: his place inside, from 0}


func setup(api, parts: Dictionary) -> void:
	_dir = str(api.mod_dir)
	_plain = parts.get("plain")
	_orders = parts.get("orders")
	_looks = api.load_json("looks.json", {})
	_drawings.clear()


func let_go() -> void:
	_known.clear()
	_models.clear()
	for look in _reading:
		WorkerThreadPool.wait_for_task_completion(_reading[look][0])
	_reading.clear()
	_drawings.clear()
	_kept.clear()


func men(v, ids: Array) -> Array:
	var out := []
	for s in _riders(v):
		if ids.has(s.get_instance_id()):
			out.append(s)
	for man in _ask("back_in_who", [v], []):       # those we let out, who can be called back
		if ids.has(man.get_instance_id()):
			out.append(man)
	return out


func read(v) -> Dictionary:
	if not is_instance_valid(v) or v.dead:
		return {}
	var look := look_of(v)
	var known: Dictionary = _looks.get(look, {})
	var bay = v.bay if is_instance_valid(v.bay) else null
	var plan: Array = bay.plan() if bay != null else []
	var room := int(bay.inside_capacity()) if bay != null else 0
	var crew := _crew(v)
	var tops := _top_places(v, plan)
	var drawing := _drawing(v, look, crew.size(), room, tops)

	var riders := _riders(v)
	var inside := []
	var on_top := []
	for s in riders:
		(on_top if s.on_hull else inside).append(s)

	var seats := []
	for i in crew.size():
		seats.append(_crew_seat(v, i, crew[i], drawing))
	var placed := _keep_places(v, inside, room)
	for i in room:
		seats.append(_seat(v, "inside_%d" % (i + 1), _place("inside", i, known), "inside", drawing, placed.get(i)))
	var above := _match_tops(v, bay, plan, on_top)
	var for_launchers := _launchers_only(v)
	for i in plan.size():
		var seat := _seat(v, "top_%d" % (i + 1), _place("top", i, known), "top", drawing, above.get(i))
		if not drawing.has("own_tops") and not _is_elsewhere(drawing, i, tops[i]):
			seat["at"] = _on_drawing(tops[i], drawing, _lift(drawing, i))
		if for_launchers:
			seat["why"] = "why.launchers"
		seats.append(seat)

	var shown := placed.size() + above.size()
	var count := maxi(int(bay.aboard()) if bay != null else 0, shown)
	var ropes: bool = is_instance_valid(v.heli) and v.heli.has_method("airborne") and v.heli.airborne()
	return {
		"id": v.get_instance_id(), "look": look,
		"name": _name_of(v),
		"note": "note.unmanned" if seats.is_empty() else "",
		"picture": drawing.get("picture"), "picture_top": drawing.get("picture_top"), "size": drawing.get("size", Vector2(960, 480)),
		"riders": [count, room + plan.size()], "more": count - shown,
		"everyone": _ask("why_not_all", [v], "why.no_orders"),
		"everyone_says": "foot.ropes" if ropes else "foot.everyone",
		"can_land": _ask("can_land", [v], false), "out": _outside(v),
		"seats": seats, "exits": _exits(v), "soon": _reading.has(look),    # look again in the next frame: the picture is on its way
	}


# For the list of all vehicles. Goes by the counts, which are right in every window, and asks no soldier, so it is quick.
func fleet(vehicles: Array, chosen: Array) -> Array:
	var out := []
	for v in vehicles:
		if not is_instance_valid(v) or v.dead or not is_instance_valid(v.bay):
			continue
		var seats := int(v.bay.inside_capacity()) + int(v.bay.top_capacity())
		if seats > 0:
			out.append({"id": v.get_instance_id(), "name": _name_of(v), "look": _known[v.get_instance_id()]["look"],
					"men": int(v.bay.aboard()), "seats": seats, "chosen": chosen.has(v),
					"together": _exits(v)["how"] == "together"})
	return out


# "M113" for the first and "M113 2" for the second. A vehicle keeps its number, and a new one gets the lowest that is free.
func _name_of(v) -> String:
	var id: int = v.get_instance_id()
	if _known.has(id) and _known[id]["look"] != look_of(v):    # another mod has just given it another model
		_known.erase(id)
	if not _known.has(id):
		for other in _known.keys():
			if not is_instance_id_valid(other) or instance_from_id(other).dead:
				_known.erase(other)
		var look := look_of(v)
		var word := _word_for(v, look)
		var taken := _known.values().filter(func(it): return it["word"] == word).map(func(it): return it["n"])
		var n := 1
		while taken.has(n):
			n += 1
		_known[id] = {"look": look, "word": word, "n": n}
	var it: Dictionary = _known[id]
	return it["word"] if it["n"] == 1 else "%s %d" % [it["word"], it["n"]]


# Our own name for one of the game's vehicles. For what other mods add, rename or rebuild, the one that the game shows.
func _word_for(v, look: String) -> String:
	var all := load(VEHICLE).get_script_constant_map() as Dictionary
	var names = load(VEHICLE).get("KIND_NAME")
	var before = all.get("KIND_NAME_BASE")
	var kind := int(v.kind)
	var word := ""
	if names is Array and kind >= 0 and kind < names.size():
		word = str(names[kind])
		# The game itself renames one of its own.
		if before is Array and _kind_name(kind) != "ARTILLERY" and kind < before.size() and str(before[kind]) != word:
			return _calm(word)
	if _looks.has(look):
		return str(_looks[look].get("name", look))
	if _kind_name(kind) != "":
		var said = load(READOUT).hull_name(v)
		if said is String and said != "":
			word = said
	if word == "":
		word = str(v.get("display_name")) if v.get("display_name") is String else ""
	if word == "":
		word = "Vehicle"
	return _calm(word)


# "TROOP HAULER" becomes "Troop Hauler". Whatever has a number in it or is as short as "APC" stays: "M2A3 BRADLEY" becomes "M2A3 Bradley".
static func _calm(word: String) -> String:
	if word != word.to_upper():
		return word
	var out := []
	for part in word.split(" ", false):
		var is_word: bool = part.length() > 3
		for i in part.length():
			is_word = is_word and not part[i].is_valid_int()
		out.append(part.left(1) + part.substr(1).to_lower() if is_word else part)
	return " ".join(out)


# The name under which the drawings of this vehicle lie: that of the game's model, with three exceptions.
# "" for what we have no drawing of: a kind that another mod added, or a vehicle that got another mod's model.
func look_of(v) -> String:
	if _kind_name(int(v.kind)) == "" or _is_rebuilt(v):
		return ""
	var script: Script = load(VEHICLE)
	var name := str(script.visual_of(int(v.kind), int(v.team), int(v.variant))[0]).get_file().get_basename().to_lower()
	match _kind_name(int(v.kind)):
		"AMMO":
			return "ammo_" + name
		"ARTILLERY":
			return name + "_howitzer"
		"TRUCK":
			if ResourceLoader.exists(OPEN_LORRY) and load(OPEN_LORRY).has_method("is_open") and load(OPEN_LORRY).is_open(v):
				return "m35_open"
	return name


func _kind_name(kind: int) -> String:
	var found = load(VEHICLE).get_script_constant_map().get("Kind", {}).find_key(kind)
	return str(found) if found != null else ""


# Mods that change how a vehicle looks hide its body and hang their own model on it.
# The game's own vehicles hide small parts, never the body, and their pieces come from the game's files.
func _is_rebuilt(v) -> bool:
	var id: int = v.get_instance_id()
	var now := Time.get_ticks_msec()
	if _models.has(id) and now - int(_models[id][0]) < REBUILT_EVERY:
		return _models[id][1]
	for other in _models.keys():
		if not is_instance_id_valid(other):
			_models.erase(other)
	var least := _hull(v).z * LARGE
	var hidden := false
	var strange := false
	var own := false
	var open: Array = v.get_children().map(func(node): return [node, true])
	while not open.is_empty():
		var next: Array = open.pop_back()
		var node: Node = next[0]
		var seen: bool = next[1] and (not node is Node3D or node.visible)
		if node is MeshInstance3D and node.mesh != null and _length(node) >= least:
			var path: String = node.mesh.resource_path
			if path.begins_with("res://") and not path.begins_with("res://mods/"):
				own = own or seen
				hidden = hidden or not seen
			else:
				strange = strange or seen
		for child in node.get_children():
			open.append([child, seen])
	_models[id] = [now, hidden and strange and not own]
	return _models[id][1]


static func _length(piece: MeshInstance3D) -> float:
	var size := piece.mesh.get_aabb().size
	if piece.is_inside_tree():
		size *= piece.global_transform.basis.get_scale().abs()
	return size[size.max_axis_index()]


# Wide, high and long, in metres. Another mod's kind may be missing in the game's list.
func _hull(v) -> Vector3:
	var all = load(VEHICLE).HULL
	var kind := int(v.kind)
	var box = null
	if all is Dictionary:
		box = all.get(kind)
	elif kind >= 0 and kind < all.size():
		box = all[kind]
	if box is Vector3 and box.x > 0.5 and box.y > 0.5 and box.z > 0.5:
		return box
	return SOME_BOX


# ---- men ----

func _riders(v) -> Array:
	var out := []
	if not is_instance_valid(v) or not is_instance_valid(v.bay):
		return out
	var game = v.get("game")
	if not is_instance_valid(game):
		return out
	var of_crew := _crew_numbers(v)
	var list = game.soldiers
	for i in list.size():
		var s = list[i]
		if is_instance_valid(s) and is_same(s.carrier, v) and _is_rider(v, s, of_crew):
			out.append(s)
	return out


# Carried, but no riders: enemies taken prisoner, wounded on their way to the tent, and whoever took over a seat of the crew.
func _is_rider(v, s, of_crew: Dictionary) -> bool:
	if s.dead or s.downed or s.surrendered or int(s.team) != int(v.team):
		return false
	if is_instance_valid(s.get("evac_job")):
		return false
	if is_instance_valid(v.crew) and v.crew.men.has(s):
		return false
	return s.on_hull or s.record == null or not of_crew.has(int(s.record.id))


func _crew_numbers(v) -> Dictionary:
	var out := {}
	for record in load(READOUT).crew_of(v):
		if record != null and int(record.id) != 0:
			out[int(record.id)] = true
	return out


# One entry for each seat of the crew: {record or null, lost}.
func _crew(v) -> Array:
	var records: Array = load(READOUT).crew_of(v)
	var out := []
	var count := 0
	if is_instance_valid(v.heli):
		count = maxi(records.size(), 2)
	elif is_instance_valid(v.crew):
		count = int(v.crew.seats())
		if _kind_name(int(v.kind)) == "":       # the game has no number for another mod's kind, so whoever is there counts
			for i in maxi(records.size(), v.crew.men.size()):
				if (i < records.size() and records[i] != null) or (i < v.crew.men.size() and is_instance_valid(v.crew.men[i])):
					count = maxi(count, i + 1)
	for i in count:
		var lost: bool = not is_instance_valid(v.heli) and i < v.crew.alive.size() and not v.crew.alive[i]
		out.append({"record": records[i] if i < records.size() and not lost else null, "lost": lost})
	return out


func _crew_seat(v, i: int, who: Dictionary, drawing: Dictionary) -> Dictionary:
	var id: String = ["driver", "gunner"][i] if i < 2 else "crew_%d" % (i + 1)
	var word: String = "place." + ["driver", "gunner", "crew"][mini(i, 2)]
	if is_instance_valid(v.heli) and i == 0:
		word = "place.pilot"
	elif i == 1 and _kind_name(int(v.kind)) == "RADAR":
		word = "place.operator"
	var seat := {"id": id, "place": word, "n": maxi(i - 1, 0), "part": "crew", "at": drawing.get("seats", {}).get(id, Vector2(0.5, 0.5)), "man": null, "why": ""}
	if who["lost"]:
		seat["why"] = "why.seat_lost"
		return seat
	seat["man"] = {"id": 0, "name": _name_in(who["record"]), "job": word.get_slice(".", 1), "state": "fine", "can_leave": false, "why": "why.crew"}
	return seat


func _seat(v, id: String, place: Array, part: String, drawing: Dictionary, s) -> Dictionary:
	return {"id": id, "place": place[0], "n": place[1], "part": part, "at": drawing.get("seats", {}).get(id, Vector2(0.5, 0.5)),
			"man": _man(v, s) if s != null else null, "why": ""}


func _man(v, s) -> Dictionary:
	var id: int = s.get_instance_id()
	var state := "fine"
	if v.bay.putting_out(s) or _ask("is_leaving", [v, s], false):
		state = "leaving"
	elif (not s.on_hull and not s.bay_hidden) or _ask("is_coming", [v, s], false):
		state = "entering"
	elif float(s.hp) < FULL_HP * HURT:
		state = "wounded"
	var why := str(_ask("why_not", [v, s], "why.no_orders"))
	if why == "" and state == "leaving":       # by the game's own button, so the orders may not know of it
		why = "why.leaving"
	return {"id": id, "name": _name_in(s.record), "job": _job(s), "state": state, "can_leave": why == "",
			"can_stay": state == "leaving" and _orders != null, "why": why}


# Those we let out, who can still be called back.
func _outside(v) -> Array:
	return _ask("back_in_who", [v], []).map(func(s):
		return {"id": s.get_instance_id(), "name": _name_in(s.record), "job": _job(s), "state": "coming_back" if _ask("is_coming", [v, s], false) else "out"})


# Whether they get out one by one here or only all at once: {how: "each", "together", "nobody" or "unknown", why}.
func _exits(v) -> Dictionary:
	return _ask("exits", [v], {"how": "unknown", "why": ""})


# The part with the orders knows who may get out and who was already told to.
func _ask(what: String, about: Array, otherwise):
	return _orders.callv(what, about) if _orders != null and _orders.has_method(what) else otherwise


func _name_in(record) -> String:
	if record == null:
		return ""
	return (str(record.title(true)) + " " + str(record.call_name())).strip_edges()


func _job(s) -> String:
	if _jobs.is_empty():
		var kinds: Dictionary = load(CLASSES).get_script_constant_map().get("Kind", {})
		for name in kinds:
			_jobs[int(kinds[name])] = str(name).to_lower()
	return _jobs.get(int(s.cls.kind), "rifleman") if s.cls != null else "rifleman"


# ---- places ----

# The game has no places inside, only a list. So the place is ours, and a man keeps it until he is out, also when others go first.
# Gives {place from 0: soldier}. Who doesn't fit any more isn't in it, and the view counts him as one "more".
func _keep_places(v, inside: Array, room: int) -> Dictionary:
	if not _kept.has(v.get_instance_id()):
		for id in _kept.keys():       # battles go by, and vehicles with them
			if not is_instance_id_valid(id):
				_kept.erase(id)
	var kept: Dictionary = _kept.get_or_add(v.get_instance_id(), {})
	var here := {}
	for s in inside:
		here[s.get_instance_id()] = s
	for id in kept.keys():
		if not here.has(id) or kept[id] >= room:
			kept.erase(id)
	var fresh := inside.filter(func(s): return not kept.has(s.get_instance_id()))
	var order: Array = v.bay.inside if is_instance_valid(v.bay) else []      # diggers and the like carry nobody
	fresh.sort_custom(func(a, b):
		var at_a := order.find(a)
		var at_b := order.find(b)
		return at_a < at_b if at_a != at_b else a.get_instance_id() < b.get_instance_id())
	var taken := kept.values()
	var next := 0
	for s in fresh:
		while taken.has(next):
			next += 1
		if next >= room:
			break
		kept[s.get_instance_id()] = next
		next += 1
	var out := {}
	for id in kept:
		out[kept[id]] = here[id]
	return out


# On top the places are the game's own. Where its list is known, the place is that in the list. Elsewhere it is the nearest one.
func _match_tops(v, bay, plan: Array, on_top: Array) -> Dictionary:
	var out := {}
	if plan.is_empty():
		return out
	var list: Array = bay.on_top
	var others := []
	for s in on_top:
		var i := list.find(s)
		if i >= 0 and i < plan.size():
			out[i] = s
		else:
			others.append(s)
	if others.is_empty():
		return out
	var pairs := []
	var into: Transform3D = v.ride_xf().affine_inverse()
	for s in others:
		var at: Vector3 = into * s.global_position
		for i in plan.size():
			if not out.has(i):
				pairs.append([at.distance_squared_to(_turned(v, plan[i])), i, s])
	pairs.sort_custom(func(a, b): return a[0] < b[0])
	var done := []
	for pair in pairs:
		if not out.has(pair[1]) and not done.has(pair[2]):
			out[pair[1]] = pair[2]
			done.append(pair[2])
	return out


func _in_metres(v, seat: Dictionary) -> Vector3:
	return seat["at"] * _hull(v)


# The digger's places turn with its upper part. The drawing doesn't.
func _turned(v, seat: Dictionary) -> Vector3:
	var at := _in_metres(v, seat)
	var rig = v.get("digger_rig")
	if seat.has("slew") and rig != null and is_instance_valid(rig):
		at = Basis(Vector3.UP, float(rig.get("slew"))) * at
	return at


# As the drawings count: forward, left, height.
func _top_places(v, plan: Array) -> Array:
	return plan.map(func(seat):
		var at := _in_metres(v, seat)
		return Vector3(-at.z, -at.x, at.y))


func _launchers_only(v) -> bool:
	if not ResourceLoader.exists(DECK) or not load(DECK).has_method("only"):
		return false
	return load(DECK).only(v) == true


# [key of the word, its number or 0]
func _place(part: String, i: int, known: Dictionary) -> Array:
	var words = known.get(part, part)
	if words is Array:       # a word of its own for each place: ["front", "standing 1", "standing 2"]
		return ["place." + str(words[i]).get_slice(" ", 0), int(str(words[i]).get_slice(" ", 1))] if i < words.size() else ["place." + part, i + 1]
	return ["place." + str(words), i + 1]


# ---- drawings ----

# A painted picture if it shows exactly the seats that this vehicle has. Otherwise a seat plan with as many as there are: for
# what other mods add or rebuild, for the game's own with other seats, and after an update. The plain drawing is only for
# those of the game's vehicles that have a shape in looks.json and no painted picture.
func _drawing(v, look: String, crew: int, room: int, tops: Array) -> Dictionary:
	if not _drawings.has(look):
		_drawings[look] = _painted(look)
	_is_reading(look)
	var painted: Dictionary = _drawings[look]
	if not painted.is_empty() and _fits(painted, crew, room, tops):
		return painted
	if _plain == null:
		return {}
	if look == "" or not painted.is_empty() or not _looks.has(look):
		return _plain.plan(crew, room, tops.size())
	var hull := _hull(v)
	return _plain.make(look, {"shape": _looks[look].get("shape", {}), "box": Vector3(hull.z, hull.x, hull.y), "crew": crew, "inside": room,
			"top": tops, "air": is_instance_valid(v.heli)})


# On top there may be fewer than drawn, because some places aren't there on every side.
func _fits(painted: Dictionary, crew: int, room: int, tops: Array) -> bool:
	var seats: Dictionary = painted["seats"]
	for i in crew:
		if not seats.has(["driver", "gunner"][i] if i < 2 else "crew_%d" % (i + 1)):
			return false
	if seats.keys().filter(func(id): return id.begins_with("inside_")).size() != room:
		return false
	return range(tops.size()).all(func(i): return seats.has("top_%d" % (i + 1)))


# Somebody moved this place far from where it was when the vehicle was painted. Then its sign stays on the painting's own mat.
func _is_elsewhere(drawing: Dictionary, i: int, at: Vector3) -> bool:
	var drawn = drawing.get("tops", {}).get("top_%d" % (i + 1))
	return drawn != null and drawn.distance_to(at) > MOVED


func _painted(look: String) -> Dictionary:
	var base := _dir.path_join("vehicles").path_join(look)
	if not look.is_valid_filename() or not FileAccess.file_exists(base + ".json"):
		return {}
	var told = JSON.parse_string(FileAccess.get_file_as_string(base + ".json"))
	if not FileAccess.file_exists(base + ".png") or not told is Dictionary or not told.has_all(["size", "scale", "origin", "seats"]):
		return {}
	var out := {"picture": null, "picture_top": null, "size": Vector2(told["size"][0], told["size"][1]),
			"scale": float(told["scale"]), "origin": Vector2(told["origin"][0], told["origin"][1]), "seats": {}, "lifts": {}, "tops": {}}
	for seat in told["seats"]:
		out["seats"][str(seat["id"])] = Vector2(seat["uv"][0], seat["uv"][1])
		if seat.has("at"):
			out["tops"][str(seat["id"])] = Vector3(seat["at"][0], seat["at"][1], seat["at"][2])
		out["lifts"][str(seat["id"])] = float(seat.get("lift", 0.0))
	var into := {}
	var files := {"picture": base + ".png", "picture_top": base + "_top.png"}
	_reading[look] = [WorkerThreadPool.add_task(_read_pictures.bind(files, into)), into]
	return out


# Reading a picture takes longer than a frame, so it happens beside the game. The next looks at the vehicle fetch it.
static func _read_pictures(files: Dictionary, into: Dictionary) -> void:
	for name in files:
		if FileAccess.file_exists(files[name]):
			var image := Image.new()
			if image.load_png_from_buffer(FileAccess.get_file_as_bytes(files[name])) == OK:
				into[name] = image


# True while its pictures are still being read.
func _is_reading(look: String) -> bool:
	if not _reading.has(look):
		return false
	if not WorkerThreadPool.is_task_completed(_reading[look][0]):
		return true
	WorkerThreadPool.wait_for_task_completion(_reading[look][0])
	var images: Dictionary = _reading[look][1]
	_reading.erase(look)
	if not images.has("picture"):       # damaged: the plain drawing takes its place
		_drawings[look] = {}
		return false
	for name in images:
		_drawings[look][name] = ImageTexture.create_from_image(images[name])
	return false


# How far above the game's place, which is at the man's feet or seat, his sign belongs.
func _lift(drawing: Dictionary, i: int) -> float:
	return drawing.get("lifts", {}).get("top_%d" % (i + 1), 0.0)


# at: forward, left, height in metres. Gives 0 to 1 on the drawing.
static func _on_drawing(at: Vector3, drawing: Dictionary, lift := 0.0) -> Vector2:
	if not drawing.has("scale"):
		return Vector2(0.5, 0.5)
	var origin: Vector2 = drawing["origin"]
	var scale: float = drawing["scale"]
	var spot := Vector2(origin.x + scale * at.x, origin.y - scale * (at.y * SIN + (at.z + lift) * COS))
	return (spot / drawing["size"]).clamp(Vector2.ZERO, Vector2.ONE)
