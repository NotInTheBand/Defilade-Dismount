extends Node
## The mod's own window with its real drawings and made-up men, twice as large and on nothing, for the pictures of the page:
##   godot --path nexus/shots --fixed-fps 60 -- --to=<folder> [--mod=<the mod's folder>] [--only=<look>,<look>]
## shots.json says what each picture shows.

const NAMES := ["Peeters", "Walsh", "Vargas", "Kovac", "Martin", "Nolan", "Visser", "De Vries", "Okafor", "Lindqvist", "Ito", "Bauer", "Novak", "Silva", "Rossi", "Dunn", "Weber", "Haas"]

const CREW := ["Brandt", "Keller", "Marsh", "Doyle"]

var mod := ProjectSettings.globalize_path("res://").path_join("../../dismount")
var to := ""
var only := ""
var window: Control
var words := {}


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--to="): to = a.trim_prefix("--to=")
		elif a.begins_with("--mod="): mod = a.trim_prefix("--mod=")
		elif a.begins_with("--only="): only = a.trim_prefix("--only=")
	get_window().content_scale_factor = 2.0
	DirAccess.make_dir_recursive_absolute(to)
	words = JSON.parse_string(FileAccess.get_file_as_string(mod.path_join("text/en.json")))
	var parts := {}
	for file in ["look", "signs", "drawing", "seat_row", "fleet", "sheet"]:
		var script := GDScript.new()
		script.source_code = FileAccess.get_file_as_string(mod.path_join("window/%s.gd" % file))
		if script.source_code == "" or script.reload() != OK:
			push_error("window/%s.gd doesn't load" % file)
			get_tree().quit(1)
			return
		parts[file] = script
	window = parts.sheet.new()
	window.set_up(parts, words)
	add_child(window)
	var shots: Array = JSON.parse_string(FileAccess.get_file_as_string("res://shots.json"))
	for shot: Dictionary in shots:
		if only == "" or shot.name in only.split(","):
			await take(shot)
	get_tree().quit()


func drawing(look: String) -> Texture2D:
	var path := mod.path_join("vehicles/%s.png" % look)
	return ImageTexture.create_from_image(Image.load_from_file(path)) if FileAccess.file_exists(path) else null


func take(shot: Dictionary) -> void:
	var path := mod.path_join("vehicles/%s.json" % shot.look)
	if not FileAccess.file_exists(path):
		print("no drawing yet: ", shot.look)
		return
	var about: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(path))
	var look: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(mod.path_join("looks.json")))[shot.look]
	var flies: bool = shot.look in ["blackhawk", "hind", "apache", "ka52"]
	about.seats.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.id.naturalnocasecmp_to(b.id) < 0)
	var seats := []
	var jobs: Array = shot.get("jobs", [])
	var next := 0
	var aboard := 0
	var riders := 0
	for seat: Dictionary in about.seats:
		var id := str(seat.id)
		var part := "crew" if id in ["driver", "gunner"] else id.get_slice("_", 0)
		var made := {part = part, at = Vector2(seat.uv[0], seat.uv[1]), man = null, n = 0}
		if part == "crew":
			var job := "pilot" if flies and id == "driver" else id
			made.place = "place." + job
			made.man = {id = 100 + seats.size(), name = CREW[(int(shot.get("first", 0)) + int(id == "gunner")) % CREW.size()], job = job, state = "fine", can_leave = false, why = "why.crew"}
		else:
			riders += 1
			made.n = int(id.get_slice("_", 1))
			var word = look.get(part, part)
			made.place = "place." + (str(word) if word is String else part)
			var job := str(jobs[next]) if next < jobs.size() else ""
			next += 1
			if job != "":
				var state := "fine"
				if ":" in job:
					state = job.get_slice(":", 1)
					job = job.get_slice(":", 0)
				made.man = {id = next, name = NAMES[(next + int(shot.get("first", 0))) % NAMES.size()], job = job, state = state, can_leave = not shot.get("flying", false), can_stay = state == "leaving", why = ""}
				aboard += 1
		seats.append(made)
	var fleet := []
	for v: Array in shot.get("fleet", []):
		fleet.append({id = hash(shot.name) if v[0] == look.name else hash(v[0]), name = v[0], men = aboard if v[0] == look.name else int(v[1]), seats = riders if v[0] == look.name else int(v[2]), chosen = v[3], together = v.size() > 4})
	var view := {id = hash(shot.name), name = look.name, picture = drawing(shot.look), picture_top = drawing(shot.look + "_top"), fleet = fleet,
		exits = {how = "together", why = "why.air"} if shot.get("flying", false) else {how = "each", why = ""},
		riders = [aboard, riders], seats = seats, note = "", everyone_says = "foot.ropes" if shot.get("flying", false) else "", can_land = shot.get("flying", false)}
	window.close()
	window.follow({calm = true, text_size = shot.get("text", 100), contrast = shot.get("contrast", false)})
	window.listed = not fleet.is_empty()
	window.short = shot.get("short", false)
	window.show_vehicle(view)
	if shot.get("layer", "") != "":
		window.turn_to(shot.layer)
	for man in shot.get("picked", []):
		window._pick(_seat_of(seats, int(man)))
	if shot.has("point"):
		window._point(_seat_of(seats, int(shot.point)))
	RenderingServer.render_loop_enabled = false
	for i in 8:
		await get_tree().process_frame
	RenderingServer.render_loop_enabled = true
	for i in 2:
		await RenderingServer.frame_post_draw
	var picture := get_viewport().get_texture().get_image()
	picture = picture.get_region(picture.get_used_rect())
	picture.save_png(to.path_join(shot.name + ".png"))
	print(shot.name, " ", picture.get_size())


func _seat_of(seats: Array, man: int) -> int:
	for i in seats.size():
		if seats[i].man != null and seats[i].man.id == man:
			return i
	return 0
