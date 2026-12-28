extends SceneTree
# Who sits where, as `game/aboard.gd` tells it, and the plain drawings. In the window that works the battle out and in one
# that only shows it. `--script ../tests/aboard.gd` with `--path dev/stand_in`.

const Net := preload("res://scripts/core/net.gd")
const Game := preload("res://scripts/core/game.gd")
const Api := preload("res://api.gd")
const Vehicle := preload("res://scripts/vehicles/vehicle.gd")

# Four places on top, left and right, front row first.
const TOPS := [{"at": Vector3(-0.3, 0.9, -0.1)}, {"at": Vector3(0.3, 0.9, -0.1)}, {"at": Vector3(-0.3, 0.9, 0.2)}, {"at": Vector3(0.3, 0.9, 0.2)}]

# In the place of the part that gives orders.
class Orders extends RefCounted:
	var told := []                 # men who were told to get out
	var outside := []
	var all_or_nobody := []        # vehicles
	func why_not(_v, s) -> String: return "why.air" if s.record.last == "Sato" else ""
	func why_not_all(_v) -> String: return ""
	func is_leaving(_v, s) -> bool: return told.has(s)
	func back_in_who(_v) -> Array: return outside
	func exits(v) -> Dictionary: return {"how": "together", "why": "why.air"} if all_or_nobody.has(v) else {"how": "each", "why": ""}

var bad := 0
var api
var game
var plain
var aboard
var orders


func ok(what: String, good: bool) -> void:
	print("  ok   " if good else "  BAD  ", what)
	bad += 0 if good else 1


func _initialize() -> void:
	await process_frame
	for guest in [false, true]:
		Net.guest = guest
		print("A window that only shows the battle" if guest else "A window that works the battle out")
		_start()
		_a_truck()
		_places_stay()
		_on_top()
		_not_riders()
		_crew()
		_too_many()
		_deleted()
		_fleet()
		_from_other_mods()
		_go()
	Net.guest = false
	print("Drawings")
	_drawings()
	_painted()
	quit(1 if bad else 0)


func _start() -> void:
	api = Api.new(root)
	game = Game.new()
	root.add_child(game)
	orders = Orders.new()
	plain = api.load_script("game/plain.gd").new()
	aboard = api.load_script("game/aboard.gd").new()
	var parts := {"plain": plain, "aboard": aboard, "orders": orders}
	plain.setup(api, parts)
	aboard.setup(api, parts)


func _go() -> void:
	aboard.let_go()
	game.free()


func _men(view: Dictionary, part: String) -> Dictionary:
	var out := {}
	for seat in view["seats"]:
		if seat["part"] == part and seat["man"] != null:
			out[seat["id"]] = seat["man"]
	return out


func _a_truck() -> void:
	var v = game.vehicle("TRUCK", 0, 7)
	v.riders()[2].cls.kind = 1
	v.riders()[3].hp = 20.0
	for man in v.riders():
		man.bay_hidden = true
	orders.told = [v.riders()[4]]
	v.count()
	var view: Dictionary = aboard.read(v)
	var men := _men(view, "inside")
	ok("7 of 12 riders, with name and job", view["riders"] == [7, 12] and view["more"] == 0 and men.size() == 7 and men["inside_1"]["name"] == "Pvt. Marsh"
			and men["inside_3"]["job"] == "medic" and men["inside_1"]["job"] == "rifleman")
	ok("wounded and leaving", men["inside_4"]["state"] == "wounded" and men["inside_5"]["state"] == "leaving" and men["inside_5"]["can_stay"]
			and not men["inside_5"]["can_leave"] and men["inside_1"]["can_leave"])
	ok("the reason why somebody can't", not men["inside_6"]["can_leave"] and men["inside_6"]["why"] == "why.air")
	ok("driver and gunner, who stay", _men(view, "crew").size() == 2 and _men(view, "crew")["driver"]["name"] == "Pvt. Dorn"
			and not _men(view, "crew")["driver"]["can_leave"])
	ok("the numbers lead back to the men", aboard.men(v, [men["inside_2"]["id"], 12345]) == [v.riders()[1]])
	var out = game.soldier(0)
	orders.outside = [out]
	ok("also to one who is out", aboard.men(v, [out.get_instance_id()]) == [out] and aboard.read(v)["out"][0]["state"] == "out")
	orders.outside = []
	ok("one by one, or only all at once", view["exits"]["how"] == "each" and not aboard.fleet([v], [])[0]["together"])
	orders.all_or_nobody = [v]
	ok("asked anew at every look", aboard.read(v)["exits"] == {"how": "together", "why": "why.air"} and aboard.fleet([v], [])[0]["together"])
	ok("whoever can't leave has a reason, also in the crew", aboard.read(v)["seats"].all(func(seat):
		return seat["man"] == null or seat["man"]["can_leave"] == (seat["man"]["why"] == "")))
	aboard.setup(api, {"plain": plain})
	ok("without orders nobody claims to know", aboard.read(v)["exits"]["how"] == "unknown" and not aboard.fleet([v], [])[0]["together"])
	ok("without orders all are shown and nobody can leave", _men(aboard.read(v), "inside").values().all(func(m): return not m["can_leave"] and m["why"] == "why.no_orders"))
	aboard.setup(api, {"plain": plain, "orders": orders})


func _places_stay() -> void:
	var v = game.vehicle("TRUCK", 0, 5)
	v.count()
	var before := _men(aboard.read(v), "inside")
	v.lets_out(v.riders()[1])
	v.count()
	var after := _men(aboard.read(v), "inside")
	before.erase("inside_2")
	ok("the others keep their places when one gets out", after.keys() == before.keys() and after["inside_3"]["id"] == before["inside_3"]["id"])
	var late = game.soldier(0)
	v.takes(late)
	v.count()
	ok("who comes later takes the free one", _men(aboard.read(v), "inside")["inside_2"]["id"] == late.get_instance_id())


func _on_top() -> void:
	var v = game.vehicle("APC", 0, 2, 3)
	v.position = Vector3(40, 1, -7)
	v.rotation.y = 1.1
	v.bay.places = TOPS.duplicate(true)
	var riders: Array = v.bay.above.duplicate()
	for i in 3:
		riders[i].global_position = v.ride_xf() * (TOPS[i]["at"] * Vehicle.HULL[v.kind]) + Vector3(0.1, 0, 0.1)
	v.count()
	var view: Dictionary = aboard.read(v)
	var men := _men(view, "top")
	ok("each man on top at his place", men.size() == 3 and range(3).all(func(i): return men["top_%d" % (i + 1)]["id"] == riders[i].get_instance_id()))
	ok("a picture with the lid on for them", view["picture"] != null and view["picture_top"] != null)
	var at := {}
	for seat in view["seats"]:
		at[seat["id"]] = seat["at"]
	ok("in front is right, left is above", at["top_1"].x > at["top_3"].x and at["top_1"].y < at["top_2"].y)


func _not_riders() -> void:
	var v = game.vehicle("APC", 0, 6)
	var men: Array = v.riders()
	men[0].team = 1
	men[0].surrendered = true
	men[1].evac_job = RefCounted.new()
	men[2].dead = true
	men[3].record.id = 9001            # has taken over the gunner's seat
	v.count()
	ok("prisoners, wounded, dead and crew are no riders", _men(aboard.read(v), "inside").size() == 2 and aboard.men(v, men.map(func(m): return m.get_instance_id())).size() == 2)


func _crew() -> void:
	var v = game.vehicle("TANK")
	v.bay.seats = 0
	v.bay.places = []
	v.crew.alive = [false, true]
	var view: Dictionary = aboard.read(v)
	ok("a lost driver leaves an empty seat", view["seats"][0]["man"] == null and view["seats"][0]["why"] == "why.seat_lost" and view["riders"] == [0, 0])
	v.crew.count = 0
	ok("a vehicle without anybody says so", aboard.read(v)["seats"].is_empty() and aboard.read(v)["note"] == "note.unmanned")
	v.crew.count = 2
	v.bay.queue_free()
	v.bay = null
	ok("a vehicle that carries nobody still shows its crew", aboard.read(v).get("seats", []).size() == 2)
	v.dead = true
	ok("nothing about a wreck", aboard.read(v).is_empty())


func _too_many() -> void:
	var v = game.vehicle("TRUCK", 0, 5)
	v.bay.seats = 3
	v.count()
	var view: Dictionary = aboard.read(v)
	ok("more men than seats are counted", _men(view, "inside").size() == 3 and view["riders"][0] == 5 and view["more"] == 2)
	if Net.guest:
		v.net_aboard = 9
		ok("also those this window doesn't know", aboard.read(v)["more"] == 6)


func _deleted() -> void:
	var v = game.vehicle("TRUCK", 0, 3)
	var gone = v.riders()[1]
	var id: int = gone.get_instance_id()
	gone.free()
	var view: Dictionary = aboard.read(v)
	ok("a deleted man isn't there", _men(view, "inside").size() == 2 and aboard.men(v, [id]).is_empty())
	v.free()
	ok("a deleted vehicle is nothing", aboard.read(v).is_empty() and aboard.men(v, [id]).is_empty())


# A kind that the game doesn't know, one of the game's with another model, and very many seats.
func _from_other_mods() -> void:
	var v = game.vehicle("APC", 0, 5)
	v.kind = 99
	v.bay.seats = 40
	v.crew.names = [v.crew.names[0], v.crew.names[1], game.soldier(0).record]
	v.crew.count = 0                # the game has no number for this kind
	var view: Dictionary = aboard.read(v)
	var crew := _men(view, "crew")
	ok("a kind of another mod: every seat, and its men by name", view["look"] == "" and view["riders"] == [5, 40] and _men(view, "inside").size() == 5
			and view["picture"] != null and view["name"] == "Vehicle")
	ok("its crew of three, who stay", crew.size() == 3 and crew["crew_3"]["job"] == "crew" and crew.values().all(func(man): return man["why"] == "why.crew"))
	ok("nobody's sign lies on another's", _least(view["seats"]) >= 50)
	ok("names in capitals are calmed, types with a number aren't", ["TROOP HAULER", "M2A3 BRADLEY", "M2A3", "APC", "Ork Buggy", ""].map(aboard._calm)
			== ["Troop Hauler", "M2A3 Bradley", "M2A3", "APC", "Ork Buggy", ""])
	ok("and it is in the list", aboard.fleet([v], [])[0]["seats"] == 40 and aboard.fleet([v], [])[0]["name"] == "Vehicle")

	v = game.vehicle("APC", 0, 5)
	var own := _piece(v, "res://made_up/body.res", true)
	ok("one of the game's", aboard.read(v)["look"] == "apc")
	aboard.let_go()
	own.visible = false
	ok("a body that is hidden isn't a new model yet", aboard.read(v)["look"] == "apc" and aboard.read(v)["name"] == "Made-up Apc")
	aboard.let_go()
	_piece(v, "", true)
	ok("another mod's model on it: the seat plan", aboard.read(v)["look"] == "" and aboard.read(v)["seats"].size() == 14)
	own.visible = true
	aboard.let_go()
	ok("only something hung on it: still the game's", aboard.read(v)["look"] == "apc")
	for seats in [0, 1, 3, 13, 90]:
		for tops in [0, 1, 7, 30]:
			v = game.vehicle("APC", 0, 0)
			v.kind = 99
			v.bay.seats = seats
			v.bay.places = range(tops).map(func(_i): return {"at": Vector3(0, 0.9, 0)})
			view = aboard.read(v)
			var good: bool = view["seats"].size() == 2 + seats + tops and (seats > 70 or _least(view["seats"]) >= 50)
			if not good or (view["picture_top"] != null) != (seats > 0 and tops > 0):
				ok("%d seats inside, %d on top: apart %d" % [seats, tops, _least(view["seats"])], false)
	ok("any number of seats", true)


func _piece(v, path: String, shown: bool) -> MeshInstance3D:
	var piece := MeshInstance3D.new()
	piece.mesh = BoxMesh.new()
	piece.mesh.size = Vector3(2, 2, 5)
	if path != "":
		piece.mesh.take_over_path(path)
	piece.visible = shown
	v.add_child(piece)
	return piece


# Pixels between the two signs that are closest, of those seen together.
func _least(seats: Array) -> float:
	var out := 9999.0
	for a in seats:
		for b in seats:
			if a["id"] < b["id"] and (a["part"] == "top") == (b["part"] == "top"):
				out = minf(out, plain._apart(a["at"], b["at"]))
	return out


func _fleet() -> void:
	aboard.let_go()
	var trucks := [game.vehicle("TRUCK", 0, 5), game.vehicle("TRUCK", 0, 12), game.vehicle("TRUCK")]
	var tank = game.vehicle("TANK")
	tank.bay.places = []
	var apc = game.vehicle("APC", 0, 2, 3)
	apc.bay.places = TOPS.duplicate(true)
	var list: Array = aboard.fleet(trucks + [tank, apc], [trucks[1]])
	ok("the list: men and seats, without the tank that carries nobody", list.map(func(it): return [it["men"], it["seats"]]) == [[5, 12], [12, 12], [0, 12], [5, 16]])
	ok("which one is chosen", list.map(func(it): return it["chosen"]) == [false, true, false, false])
	var names: Array = list.map(func(it): return it["name"])
	ok("names that differ: %s" % [names], names[1] == names[0] + " 2" and names[2] == names[0] + " 3")
	ok("the same name in the window", aboard.read(trucks[1])["name"] == names[1])
	trucks[0].free()
	trucks[1].dead = true
	list = aboard.fleet(trucks, [])
	ok("lost ones are off the list, and the others keep their name", list.size() == 1 and list[0]["name"] == names[2])
	ok("a new one takes the free name", aboard.fleet([game.vehicle("TRUCK")], [])[0]["name"] == names[0])
	var many := range(30).map(func(_i): return game.vehicle("TRUCK", 0, 3))
	aboard.fleet(many, [])
	var since := Time.get_ticks_usec()
	aboard.fleet(many, many)
	since = Time.get_ticks_usec() - since
	ok("30 vehicles in %.2f ms" % (since / 1000.0), since < 5000)


# Every vehicle in looks.json, and any other. Counts and places here are made up, larger than any real ones.
func _drawings() -> void:
	api = Api.new(root)
	plain = api.load_script("game/plain.gd").new()
	var looks: Dictionary = api.load_json("looks.json")
	looks["(unknown)"] = {"name": "?", "shape": {}}
	var wrong := []
	for look in looks:
		var shape: Dictionary = looks[look]["shape"]
		var tops := [Vector3(-1.5, 0.7, 2.0), Vector3(-1.5, -0.7, 2.0), Vector3(-2.3, 0.7, 2.0)] if looks[look].has("top") else []
		var made: Dictionary = plain.make(look, {"shape": shape, "box": Vector3(6.4, 2.7 / shape.get("wide", 1.0), 2.6), "crew": 2, "inside": 12 if shape.has("room") or shape.is_empty() else 0, "top": tops, "air": false})
		var image: Image = made["picture"].get_image()
		if image.get_size() != Vector2i(960, 480) or image.get_used_rect().size.x < 300 or image.get_pixel(1, 1).a > 0:
			wrong.append(look)
		for id in made["seats"]:
			var at: Vector2 = made["seats"][id]
			if image.get_pixelv(Vector2i(at * Vector2(959, 479))).a < 0.5:
				wrong.append("%s: %s sits in the air" % [look, id])
			for other in made["seats"]:
				if other < id and plain._apart(made["seats"][other], at) < 36:
					wrong.append("%s: %s on %s" % [look, id, other])
	ok("%d vehicles have a drawing, with everybody in it and apart: %s" % [looks.size(), wrong], wrong.is_empty())
	var one: Dictionary = plain.make("", {"shape": {}, "box": Vector3(16, 9, 4), "crew": 2, "inside": 30, "top": [], "air": true})
	ok("30 men in a helicopter nobody knows", one["seats"].size() == 32)


# A painted picture goes first, unless a mod gave the vehicle more seats than it shows.
func _painted() -> void:
	var folder := OS.get_user_data_dir().path_join("painted")
	DirAccess.make_dir_recursive_absolute(folder.path_join("vehicles"))
	var image := Image.create_empty(960, 480, false, Image.FORMAT_RGBA8)
	image.save_png(folder.path_join("vehicles/truck.png"))
	var seats := [{"id": "driver", "uv": [0.8, 0.3]}, {"id": "gunner", "uv": [0.8, 0.5]}]
	for i in 12:
		seats.append({"id": "inside_%d" % (i + 1), "uv": [0.1 + 0.05 * i, 0.4]})
	var file := FileAccess.open(folder.path_join("vehicles/truck.json"), FileAccess.WRITE)
	file.store_string(JSON.stringify({"size": [960, 480], "scale": 100, "origin": [480, 300], "seats": seats}))
	file.close()
	_start()
	api.mod_dir = folder
	aboard.setup(api, {"plain": plain, "orders": orders})
	var v = game.vehicle("TRUCK", 0, 3)
	var view: Dictionary = aboard.read(v)
	var tries := 0
	while view["soon"] and tries < 500:
		OS.delay_msec(2)
		tries += 1
		view = aboard.read(v)
	ok("the painted picture", view["picture"].get_size() == Vector2(960, 480) and view["seats"][0]["at"].is_equal_approx(Vector2(0.8, 0.3)) and view["picture_top"] == null)
	v.bay.seats = 14
	ok("the plain one for more seats", aboard.read(v)["seats"].size() == 16 and not aboard.read(v)["seats"][0]["at"].is_equal_approx(Vector2(0.8, 0.3)))
	FileAccess.open(folder.path_join("vehicles/truck.png"), FileAccess.WRITE).store_string("no picture")
	v.bay.seats = 12
	aboard.let_go()
	view = aboard.read(v)
	aboard.let_go()                    # while it is being read
	view = aboard.read(v)
	while view["soon"]:
		OS.delay_msec(2)
		view = aboard.read(v)
	ok("the plain one if the painted one is damaged", view["picture"] != null and not view["seats"][0]["at"].is_equal_approx(Vector2(0.8, 0.3)))
	_go()
