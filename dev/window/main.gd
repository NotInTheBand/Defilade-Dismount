extends Node
## The window with made-up vehicles, without the game.
##   godot --path dev/window                            to try it by hand (1 to 9: another vehicle, F2: the keys)
##   godot --path dev/window -- --pictures=<folder>      one picture of every vehicle and state
##   godot --path dev/window -- --plain ...              every vehicle in its plain drawing, with made-up sizes and seats
##   --other                                            the other layer of each: on top instead of inside, or the crew
##   more: --text=150 --contrast --calm --only=<name>

const MOD := "../../dismount/"
const NAMES := ["Peeters", "Walsh", "Vargas", "Kovac", "Martin", "Nolan", "Visser", "De Vries", "Okafor", "Lindqvist", "Hargreaves-Montgomery", "Ito", "Sato", "Bauer", "Novak", "Silva", "Rossi", "Dunn", "Weber", "Haas"]
const JOBS := ["rifleman", "machinegun", "medic", "rocket", "marksman", "engineer", "support", "drone", "atgm", "manpads", "mortar", "mortar_ammo", "sniper", "spotter", "porter", "crew"]

var window: Control
var wishes := {}
var pictures := ""
var only := ""
var art := MOD + "vehicles"
var in_plain := false
var other := false
var _all := {}


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--text="): wishes.text_size = int(a.trim_prefix("--text="))
		elif a == "--contrast": wishes.contrast = true
		elif a == "--calm": wishes.calm = true
		elif a == "--plain": in_plain = true
		elif a == "--other": other = true
		elif a.begins_with("--pictures="): pictures = a.trim_prefix("--pictures=")
		elif a == "--try":
			add_child(load("res://try.gd").new())
			return
		elif a.begins_with("--art="): art = a.trim_prefix("--art=")
		elif a.begins_with("--only="): only = a.trim_prefix("--only=")
	var ground := load_picture("ground.jpg")
	if ground != null:
		var back := TextureRect.new()
		back.texture = ground
		back.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		back.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		back.set_anchors_preset(Control.PRESET_FULL_RECT)
		add_child(back)
	window = make()
	add_child(window)
	window.follow(wishes)
	window.said.connect(func(m: Dictionary) -> void:
		print(m)
		if m.do == "close": window.close())
	_all = vehicles()
	_all.merge(plain() if in_plain else drawn(art), true)
	if pictures != "":
		await _take_all()
		get_tree().quit()
	else:
		window.show_vehicle(_all.values()[0])


## Compiled from text, as DefiladeSE does it.
static func make() -> Control:
	var here := ProjectSettings.globalize_path("res://").path_join(MOD)
	var parts := {}
	for file in ["look", "signs", "drawing", "seat_row", "fleet", "sheet"]:
		var script := GDScript.new()
		script.source_code = FileAccess.get_file_as_string(here.path_join("window/%s.gd" % file))
		assert(script.source_code != "" and script.reload() == OK, file)
		parts[file] = script
	var made: Control = parts.sheet.new()
	made.set_up(parts, JSON.parse_string(FileAccess.get_file_as_string(here.path_join("text/en.json"))))
	return made


static func load_picture(path: String) -> Texture2D:
	path = ProjectSettings.globalize_path("res://").path_join(path)
	return ImageTexture.create_from_image(Image.load_from_file(path)) if FileAccess.file_exists(path) else null


static func grey() -> Texture2D:
	var i := Image.create(960, 480, false, Image.FORMAT_RGBA8)
	i.fill_rect(Rect2i(60, 120, 840, 260), Color(0.45, 0.46, 0.44))
	i.fill_rect(Rect2i(80, 140, 800, 220), Color(0.26, 0.27, 0.27))
	for x in [150, 430, 720]:
		i.fill_rect(Rect2i(x, 370, 100, 60), Color(0.12, 0.12, 0.12))
	return ImageTexture.create_from_image(i)


static func man(n: int, more := {}) -> Dictionary:
	var made := {id = n, name = NAMES[n % NAMES.size()], job = JOBS[n % JOBS.size()], state = "fine", can_leave = true, why = ""}
	made.merge(more, true)
	return made


static func benches(count: int, from: float, to: float, part := "inside", word := "Back") -> Array:
	var made := []
	var line := ceili(count / 2.0)
	for i in count:
		made.append({place = "%s %d" % [word, i + 1], part = part, at = Vector2(lerpf(from, to, (i % line) / float(maxi(line - 1, 1))), 0.4 if i < line else 0.64), man = null})
	return made


static func seat_them(seats: Array, men: int, first := 0) -> Array:
	for i in mini(men, seats.size()):
		seats[i].man = man(first + i)
	return seats


static func vehicles() -> Dictionary:
	var g := grey()
	var all := {}
	var crew := func(jobs: Array, x := 0.8) -> Array:
		var made := []
		for i in jobs.size():
			made.append({place = str(jobs[i]).capitalize(), part = "crew", at = Vector2(x - (i / 2) * 0.12, 0.4 if i % 2 else 0.62),
				man = {id = 100 + i, name = str(jobs[i]).capitalize(), job = jobs[i], state = "fine", can_leave = false, why = "The crew stays with the vehicle"}})
		return made
	all.pickup = {id = 1, name = "Pickup", picture = g, seats = seat_them([{place = "Driver", at = Vector2(0.62, 0.62), man = null}, {place = "Front seat", at = Vector2(0.62, 0.38), man = null}] + benches(6, 0.12, 0.4), 8)}
	all.truck = {id = 2, name = "Truck", picture = g, note = "The truck stops first, then they climb down.", seats = seat_them(benches(12, 0.1, 0.55), 12) + crew.call(["driver"])}
	all.truck.seats[2].man.state = "wounded"
	all.truck.seats[4].man.merge({state = "leaving", can_stay = true}, true)
	all.truck.seats[5].man.state = "dead"
	var carrier: Array = seat_them(benches(8, 0.15, 0.5), 6) + crew.call(["driver", "commander"]) + seat_them(benches(8, 0.2, 0.7, "top", "Roof"), 5, 8)
	all.carrier = {id = 3, name = "M113 armoured carrier", picture = g, picture_top = g, seats = carrier}
	all.tank = {id = 4, name = "Main battle tank", picture = g, seats = crew.call(["driver", "gunner", "commander", "loader"], 0.6)}
	all.helicopter = {id = 5, can_land = true, everyone_says = "foot.ropes", name = "Transport helicopter", picture = g, note = "In the air. They go down on ropes where it hovers low enough.", seats = seat_them(benches(12, 0.12, 0.6), 9) + crew.call(["pilot", "pilot"], 0.85)}
	for s in all.helicopter.seats:
		if s.man != null and s.get("part") != "crew":
			s.man.merge({can_leave = false, why = "In the air everybody goes down together"}, true)
	all.pickup.out = [man(9, {state = "out"}), man(11, {state = "out"})]
	all.empty = {id = 6, name = "Armoured car", picture = null, seats = benches(4, 0.2, 0.5)}
	all.crowd = {id = 7, name = "A lorry from another mod with a very long name", picture = null, seats = seat_them(benches(40, 0.3, 0.6), 40)}
	all.drone = {id = 9, name = "Land drone", picture = g, note = "note.unmanned", seats = []}
	# Riders only on top, as on a tank.
	all.deck = {id = 8, name = "Tank with men on it", picture = g, picture_top = g, seats = crew.call(["driver", "gunner"], 0.6) + seat_them(benches(6, 0.1, 0.3, "top", "Deck"), 4)}
	# Seven vehicles, three of them selected. The window shows the second of those.
	var fleet := []
	for v in [[11, "M113", 8, 11, true], [2, "Truck", 12, 12, true], [12, "M113 2", 0, 11, true], [13, "Pickup", 6, 6, false], [14, "UH-60 Black Hawk", 12, 12, false], [15, "BTR-80", 0, 14, false], [16, "BTR-80 2", 3, 14, false]]:
		fleet.append({id = v[0], name = v[1], men = v[2], seats = v[3], chosen = v[4]})
	all.fleet = all.truck.duplicate(true)
	all.fleet.fleet = fleet
	for i in [4, 5]:
		fleet[i].together = true
	# Only everybody at once, and not sure about that.
	all.together = all.helicopter.duplicate(true)
	all.together.merge({id = 14, fleet = fleet.map(func(v: Dictionary) -> Dictionary: return v.merged({chosen = v.id in [14, 11]}, true)), exits = {how = "together", why = "why.helicopter_everyone"}}, true)
	all.unsure = all.pickup.duplicate(true)
	all.unsure.merge({id = 13, exits = {how = "unknown"}}, true)
	all.nothing = {id = 0, name = "", seats = [], fleet = fleet.map(func(v: Dictionary) -> Dictionary: return v.merged({chosen = false}, true))}
	all.many = all.truck.duplicate(true)
	all.many.name = "Armoured carrier 21"
	all.many.fleet = range(30).map(func(i: int) -> Dictionary: return {id = 2 if i == 20 else 200 + i, name = "Armoured carrier %d" % (i + 1), men = i * 7 % 13, seats = 12, chosen = i > 18 and i < 24})
	return all


## Every vehicle that has a drawing, with men on three of four seats.
static func drawn(folder: String) -> Dictionary:
	var all := {}
	if not folder.is_absolute_path():
		folder = ProjectSettings.globalize_path("res://").path_join(folder)
	for file in DirAccess.get_files_at(folder) if DirAccess.dir_exists_absolute(folder) else PackedStringArray():
		if file.get_extension() != "json" or not FileAccess.file_exists(folder.path_join(file.get_basename() + ".png")):
			continue
		var look := file.get_basename()
		var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(folder.path_join(file)))
		var on_top := folder.path_join(look + "_top.png")
		var view := {id = look, name = look, seats = [], picture = ImageTexture.create_from_image(Image.load_from_file(folder.path_join(look + ".png"))),
			picture_top = ImageTexture.create_from_image(Image.load_from_file(on_top)) if FileAccess.file_exists(on_top) else null}
		for s: Dictionary in data.seats:
			var id: String = s.id
			var n: int = view.seats.size()
			var crew := id in ["driver", "gunner"]
			var one := {place = id.capitalize(), part = "crew" if crew else "top" if id.begins_with("top") else "inside", at = Vector2(s.uv[0], s.uv[1]), man = null}
			if crew:
				one.man = {id = 100 + n, name = id.capitalize(), job = id, state = "fine", can_leave = false, why = "The crew stays with the vehicle"}
			elif n % 4 != 3:
				one.man = man(n)
			view.seats.append(one)
		all[look] = view
	return all


## Every vehicle as `game/plain.gd` draws it. Sizes and numbers of seats are guesses of ours.
static func plain() -> Dictionary:
	var here := ProjectSettings.globalize_path("res://").path_join(MOD)
	var script := GDScript.new()
	script.source_code = FileAccess.get_file_as_string(here.path_join("game/plain.gd"))
	assert(script.reload() == OK)
	var draws: RefCounted = script.new()
	var looks: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(here.path_join("looks.json")))
	looks["unknown"] = {name = "Something from another mod", shape = {}}
	var all := {}
	for look: String in looks:
		var shape: Dictionary = looks[look].shape
		var air := shape.has("reach")
		var tank := shape.has("turret") and not shape.has("room")
		var box := Vector3(12, 3.0 / shape.get("wide", 1.0), 3.6) if air else Vector3(7.2, 3.5, 2.5) if tank else Vector3(6.6, 2.7, 2.6) if shape.has("tracks") or shape.has("room") or shape.has("bed") else Vector3(9, 2.8, 3.0)
		if shape.get("paint") == "sand": box = Vector3(5.2, 2.0, 1.9)
		var inside := 0 if not shape.has("room") and not shape.is_empty() else 12 if look == "m35" else 8
		var tops := []
		var words: Variant = looks[look].get("top")
		if words != null or (shape.has("tracks") and shape.has("room")):
			var up: float = shape.bed[2] + 0.18 if shape.has("bed") else 0.9 if shape.has("room") else 0.6
			for i in 12 if look == "m35_open" else words.size() if words is Array else 6:
				tops.append(Vector3(box.x * (-0.08 - 0.13 * (i / 2) if inside == 0 and look != "m35_open" else -0.09 - 0.072 * (i / 2)), box.y * (0.3 if i % 2 == 0 else -0.3), box.z * up))
		var started := Time.get_ticks_usec()
		var made: Dictionary = draws.make(look, {shape = shape, box = box, crew = 2, inside = inside, top = tops, air = air})
		var view := {id = look, name = str(looks[look].name), picture = made.picture, picture_top = made.picture_top, seats = []}
		print("%s: %.0f ms" % [look, (Time.get_ticks_usec() - started) / 1000.0])
		for id: String in made.seats:
			var n: int = view.seats.size()
			var crew := not id.begins_with("inside")
			view.seats.append({place = "place.driver" if id == "driver" else "place.gunner" if crew else "place.inside", n = 0 if crew else n + 1, part = "crew" if crew else "inside", at = made.seats[id],
				man = {id = 100 + n, name = NAMES[19 - n % 20], job = id if crew else "crew", state = "fine", can_leave = false, why = "why.crew"} if crew else man(n) if n % 4 != 3 else null})
		for i in tops.size():
			var at: Vector3 = tops[i] + Vector3(0, 0, made.lifts.get("top_%d" % (i + 1), 0.0))
			var spot: Vector2 = Vector2(made.origin.x + made.scale * at.x, made.origin.y - made.scale * (at.y * 0.766 + at.z * 0.643)) / made.size
			view.seats.append({place = "place.top", n = i + 1, part = "top", at = spot, man = man(i + 8) if i % 3 != 2 else null})
		all[look] = view
	return all


func _unhandled_key_input(event: InputEvent) -> void:
	if event.pressed and event.keycode == KEY_F2:
		window.take_keys()
	elif event.pressed and event.keycode >= KEY_1 and event.keycode < KEY_1 + _all.size():
		window.show_vehicle(_all.values()[event.keycode - KEY_1])


func _take_all() -> void:
	DirAccess.make_dir_recursive_absolute(pictures)
	for name: String in _all:
		if only != "" and not name in only.split(","):
			continue
		window.close()
		window.show_vehicle(_all[name])
		if other:
			window.turn_to("top" if window.layer == "inside" else "inside")
		await _take(name)
	window.show_vehicle(_all.truck)
	for i in [0, 1, 7]:
		window._pick(i)
	window._point(3)
	await _take("picked")
	window.take_keys()
	window._step(3)
	await _take("keys")
	window.give_keys_back()
	window.show_vehicle(_all.carrier)
	window.turn_to("top")
	await _take("top")
	window.short = true
	window._refresh()
	await _take("short")
	window.short = false
	window.listed = true
	window.show_vehicle(_all.fleet)
	await _take("list")
	window.show_vehicle(_all.together)
	window._point(2)
	await _take("why_drawing")
	window._point(1, true)
	await _take("why_row")
	window._point(-1)
	window._tell({flag = true})
	await _take("why_flag")
	window._tell({vehicle = 14})
	await _take("why_vehicle")
	window._tell({})
	window.show_vehicle(_all.many)
	window._fleet.show_it()
	await _take("list_many")
	window.show_vehicle(_all.fleet)
	window.by_men = true
	window._fleet.by_men = true
	window.take_keys()
	window._enter_list()
	window._fleet.step(1)
	await _take("list_keys")


func _take(name: String) -> void:
	if only != "" and not name in only.split(","):
		return
	# Drawing is slow without a graphics card, so only the last pictures are drawn. Needs --fixed-fps 60.
	RenderingServer.render_loop_enabled = false
	for i in 8:
		await get_tree().process_frame
	RenderingServer.render_loop_enabled = true
	for i in 2:
		await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(pictures.path_join(name + ".png"))
