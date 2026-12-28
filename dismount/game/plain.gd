extends RefCounted
# Draws a plain picture of any vehicle in code: for those without a painted one, for vehicles of other mods, and after an update.
# Same view as the painted pictures: nose to the right, from the vehicle's right side, 50 degrees above the horizon, no perspective.
#
#   setup(api, parts)
#   make(look, told) -> {picture, picture_top, size, scale, origin, seats: {id: Vector2 0..1}, lifts}
#     told: {shape: from looks.json or {}, box: Vector3(long, wide, high) in metres, crew, inside: number of men,
#            top: [Vector3(forward, left, height)], air: bool}
#   plan(crew, inside, top) -> the same, for a vehicle that nobody drew: a seat plan from straight above with as many
#     places as it has, all of them ours, those on top too (`own_tops`). It doesn't pretend to know what the vehicle looks like.
#
# A shape in looks.json counts in parts of the box: along 0 (tail) to 1 (nose), across -1 (right) to 1 (left), up 0 to 1.
#   wide     how much of the box's width the body has
#   reach    [from, to] along: only this much is drawn and seen, the rest is cut off
#   body     side view of the hull: [[along, up], ...]
#   tracks   [from, to, up], or wheels: [radius, along, along, ...]
#   cab      [from, to, floor, sill, roof]: opened, with chairs for the crew
#   room     the same for the men inside, with two benches
#   hut      the same for somebody of the crew who sits behind
#   bed      the same, but open in reality, too
#   roof     side view of what covers the cab in the picture with the lid on
#   extra    [{side: [[along, up], ...], across: [from, to], paint}]: drawn after the body
#   turret   [along, across, radius along, from up, to up], gun: [to along, up]
#   driver, gunner   [along, across, up] of their seats
#   paint    "sand" for civilian ones

const SIZE := Vector2i(960, 480)
const FINE := 2                # drawn this many times larger, then made smaller for smooth edges
const FREE := 0.04
const SIN := 0.766044443
const COS := 0.642787610
const LIFT := 0.3              # metres, from a place on top to the middle of the man's sign
const LEAST_APART := 0.056     # of the picture's width, so that the signs of two men don't overlap

const PAINT := {
	"hull": [Color("7c8462"), Color("5b6244"), Color("454b35")],       # from above, sloping, from the side
	"sand": [Color("cbbb9b"), Color("b7a684"), Color("94866a")],
	"load": [Color("6d725f"), Color("585d4e"), Color("44483d")],
	"metal": [Color("717a7c"), Color("596163"), Color("444b4d")],
	"glass": [Color("59707a"), Color("48606a"), Color("384c55")],
	"seat": [Color("a3a27c"), Color("8a8a66"), Color("6b6b50")],
	"track": [Color("5a5145"), Color("3b3833"), Color("2b2c2c")],
}
const WALL := Color("a9b3a2")
const FLOOR := Color("4a5052")
const CUT := Color("6fb0ff")
const CUT_WIDE := 0.05         # metres

# For vehicles that nobody described.
const ANY := {"body": [[0.0, 0.3], [0.0, 0.8], [0.8, 0.8], [1.0, 0.5], [0.97, 0.25], [0.03, 0.2]], "tracks": [0.02, 0.98, 0.42],
		"room": [0.04, 0.6, 0.3, 0.5, 0.8], "driver": [0.76, 0.4, 0.45], "gunner": [0.68, -0.3, 0.5]}
const ANY_AIR := {"wide": 0.4, "reach": [0.3, 1.0], "body": [[0.0, 0.5], [0.0, 0.62], [0.35, 0.72], [0.8, 0.72], [0.95, 0.42], [1.0, 0.25], [0.9, 0.12], [0.4, 0.12]],
		"room": [0.4, 0.76, 0.16, 0.34, 0.72], "driver": [0.88, 0.0, 0.3], "gunner": [0.81, 0.0, 0.4], "wheels": [0.07, 0.45, 0.8]}

# The seat plan, in pixels.
const PLAN_EDGE := 14
const PLAN_WALL := 16
const PLAN_NOSE := 74
const PLAN_SEAT := 62          # from one seat to the next
const PLAN_ROWS := 6

var _made := {}
var _image: Image
var _scale := 1.0
var _origin := Vector2.ZERO
var _box := Vector3.ONE        # long, wide, high; wide is that of the body
var _paint := "hull"


func setup(_api, _parts: Dictionary) -> void:
	pass


func let_go() -> void:
	_made.clear()
	_image = null


func make(look: String, told: Dictionary) -> Dictionary:
	var key := hash([look, told["box"], told["crew"], told["inside"], told["top"]])
	if not _made.has(key):
		_made[key] = _make(told)
	return _made[key]


func plan(crew: int, inside: int, top: int) -> Dictionary:
	var key := hash(["plan", crew, inside, top])
	if not _made.has(key):
		_made[key] = _plan(crew, inside, top)
	return _made[key]


# The hull grows with the seats: rows across, as few as will do, and as many columns as that takes.
func _plan(crew: int, inside: int, top: int) -> Dictionary:
	var cabin := _grid(crew, 3 if crew > 4 else 2, 3)
	var hold := _grid(maxi(inside, top), 2, PLAN_ROWS)
	var most: float = SIZE.x - 2 * PLAN_EDGE - PLAN_NOSE - 3 * PLAN_WALL - PLAN_SEAT * maxi(cabin.x, 1)
	while hold.y < PLAN_ROWS and hold.x * PLAN_SEAT > most:
		hold = _grid(maxi(inside, top), hold.y + 1, PLAN_ROWS)
	var step := minf(PLAN_SEAT * 1.25, most / maxi(hold.x, 1))
	var long := hold.x * step
	var tall := clampf(maxi(maxi(hold.y, cabin.y), 3) * 66.0, 200.0, SIZE.y - 2.0 * PLAN_EDGE - 2.0 * PLAN_WALL)
	var whole := long + PLAN_SEAT * maxi(cabin.x, 1) + PLAN_NOSE + 3 * PLAN_WALL
	var left := (SIZE.x - whole) * 0.5
	var above := (SIZE.y - tall) * 0.5
	var room := Rect2(left + PLAN_WALL, above, long, tall)
	var front := Rect2(room.end.x + PLAN_WALL, above, PLAN_SEAT * maxi(cabin.x, 1), tall)

	var seats := {}
	var chairs := _in_rows(front, crew, cabin)
	for i in crew:
		seats[["driver", "gunner"][i] if i < 2 else "crew_%d" % (i + 1)] = chairs[i] / Vector2(SIZE)
	var benches := _in_rows(room, inside, _grid(inside, hold.y, PLAN_ROWS))
	for i in inside:
		seats["inside_%d" % (i + 1)] = benches[i] / Vector2(SIZE)
	var mats := _in_rows(room, top, _grid(top, hold.y, PLAN_ROWS))
	for i in top:
		seats["top_%d" % (i + 1)] = mats[i] / Vector2(SIZE)
	return {"picture": _draw_plan(room, front, benches if inside > 0 else [], chairs, mats if inside == 0 else [], true),
			"picture_top": _draw_plan(room, front, [], [], mats, false) if inside > 0 and top > 0 else null,
			"size": Vector2(SIZE), "scale": 1.0, "origin": Vector2.ZERO, "seats": seats, "lifts": {}, "own_tops": true}


# [columns, rows] for so many seats.
static func _grid(count: int, rows: int, most: int) -> Vector2i:
	rows = clampi(rows, 1, most)
	return Vector2i(ceili(float(count) / rows), mini(rows, maxi(count, 1)))


# From the front to the back, in each column from the left side of the vehicle to the right one.
func _in_rows(room: Rect2, count: int, grid: Vector2i) -> Array:
	var out := []
	for i in count:
		var across := (float(i % grid.y) + 0.5) / grid.y
		if grid.y == 2:              # along the walls, with room to walk between
			across = 0.24 if i % 2 == 0 else 0.76
		out.append(Vector2(room.end.x - room.size.x / maxi(grid.x, 1) * (floori(float(i) / grid.y) + 0.5), room.position.y + room.size.y * across))
	return out


func _draw_plan(room: Rect2, front: Rect2, benches: Array, chairs: Array, mats: Array, open: bool) -> Texture2D:
	_image = Image.create_empty(SIZE.x * FINE, SIZE.y * FINE, false, Image.FORMAT_RGBA8)
	var hull := Rect2(room.position - Vector2(PLAN_WALL, PLAN_WALL), Vector2(front.end.x + PLAN_WALL + PLAN_NOSE - room.position.x + PLAN_WALL, room.size.y + 2 * PLAN_WALL))
	var paint: Array = PAINT["hull"]
	# Wheels or tracks, or neither: only a dark edge below the hull.
	for y in [hull.position.y - 9, hull.end.y - 13]:
		_soft(Rect2(hull.position.x + 26, y, hull.size.x - PLAN_NOSE - 40, 22), 9, PAINT["track"][1])
	_nosed(hull, paint[2])
	_nosed(hull.grow(-3), paint[1])
	_nosed(hull.grow(-9), paint[0])
	var glass := front.end.x + PLAN_WALL
	_fill_plan([Vector2(glass, front.position.y + 14), Vector2(glass + 18, front.position.y + 30), Vector2(glass + 18, front.end.y - 30), Vector2(glass, front.end.y - 14)], PAINT["glass"][1])
	var opened := [front] if chairs.size() > 0 and open else []
	if benches.size() > 0:
		opened.append(room)
	for part: Rect2 in opened:
		_soft(part.grow(4), 14, CUT)
		_soft(part, 11, WALL.darkened(0.3))
		_soft(part.grow(-6), 8, FLOOR)
		for x in range(int(part.position.x) + 26, int(part.end.x) - 10, 22):
			_fill_plan([Vector2(x, part.position.y + 8), Vector2(x + 2, part.position.y + 8), Vector2(x + 2, part.end.y - 8), Vector2(x, part.end.y - 8)], FLOOR.lightened(0.06))
	if not benches.size() > 0 and room.size.x > 0:      # the closed roof, with two hatches
		_soft(room.grow(-2), 10, paint[1])
		_soft(room.grow(-5), 8, paint[0].lightened(0.04))
	if not open:
		_soft(front.grow(-2), 10, paint[1])
		_soft(front.grow(-5), 8, paint[0].lightened(0.04))
	for list in [[benches + chairs, false], [mats, true]]:
		if not list[0].is_empty():
			var one := _one_seat(list[1])
			for at: Vector2 in list[0]:
				_image.blend_rect(one, Rect2i(Vector2i.ZERO, one.get_size()), Vector2i(at * FINE) - one.get_size() / 2)
	_image.shrink_x2()
	var made := ImageTexture.create_from_image(_image)
	_image = null
	return made


# A chair that looks to the right, or a mat on the roof. Drawn once and then copied, because that is much quicker.
func _one_seat(mat: bool) -> Image:
	var whole := _image
	_image = Image.create_empty(56 * FINE, 56 * FINE, false, Image.FORMAT_RGBA8)
	var colours: Array = PAINT["seat"]
	if mat:
		_soft(Rect2(6, 6, 44, 44), 6, colours[2])
		_soft(Rect2(8, 8, 40, 40), 5, colours[0])
	else:
		_soft(Rect2(3, 7, 46, 46), 8, FLOOR.darkened(0.35))
		_soft(Rect2(6, 5, 45, 46), 8, colours[1])
		_soft(Rect2(15, 8, 34, 40), 6, colours[0])
		_soft(Rect2(2, 5, 11, 46), 5, colours[2])
	var out := _image
	_image = whole
	return out


func _fill_plan(points: Array, colour: Color) -> void:
	_fill(points.map(func(at): return at * FINE), colour)


# A rectangle with round corners.
func _soft(box: Rect2, round_by: float, colour: Color) -> void:
	if box.size.x <= 2 * round_by or box.size.y <= 2 * round_by:
		return
	var inner := box.grow(-round_by)
	var points := []
	var corners := [inner.end, Vector2(inner.position.x, inner.end.y), inner.position, Vector2(inner.end.x, inner.position.y)]
	for i in 4:
		for k in 7:
			points.append(corners[i] + Vector2.from_angle(PI * 0.5 * (i + k / 6.0)) * round_by)
	_fill_plan(points, colour)


# The hull from above, narrower towards the front.
func _nosed(box: Rect2, colour: Color) -> void:
	var back := 16.0
	var slope := minf(box.size.y * 0.22, 60.0)
	_fill_plan([box.position + Vector2(back, 0), Vector2(box.end.x - PLAN_NOSE, box.position.y), Vector2(box.end.x - 10, box.position.y + slope),
			Vector2(box.end.x, box.position.y + slope + 16), Vector2(box.end.x, box.end.y - slope - 16), Vector2(box.end.x - 10, box.end.y - slope),
			Vector2(box.end.x - PLAN_NOSE, box.end.y), Vector2(box.position.x + back, box.end.y), Vector2(box.position.x, box.end.y - back), box.position + Vector2(0, back)], colour)


func _make(told: Dictionary) -> Dictionary:
	var shape: Dictionary = told["shape"]
	if shape.is_empty():
		shape = ANY_AIR if told["air"] else ANY
	_paint = str(shape.get("paint", "hull"))
	var whole: Vector3 = told["box"]
	_box = Vector3(whole.x, whole.y * float(shape.get("wide", 1.0)), whole.z)
	var reach := _reach(shape)
	var high := _highest(shape)
	for at in told["top"]:
		high = maxf(high, at.z / _box.z)
		reach[0] = minf(reach[0], (at.x - 0.4) / _box.x + 0.5)
		reach[1] = maxf(reach[1], (at.x + 0.4) / _box.x + 0.5)
	# As large as fits, with the same free edge all around.
	var long := _box.x * (float(reach[1]) - float(reach[0]))
	var tall := _box.y * SIN + _box.z * high * COS
	var free := 1.0 - 2.0 * FREE
	_scale = minf(SIZE.x * free / long, SIZE.y * free / tall)
	_origin = Vector2(SIZE.x * 0.5 - _scale * _box.x * ((float(reach[0]) + float(reach[1])) * 0.5 - 0.5),
			SIZE.y * 0.5 + _scale * (tall * 0.5 - _box.y * 0.5 * SIN))

	var seats := {}
	var lifts := {}
	var taken := []                # signs that are already there, as parts of the picture
	var room: Array = shape.get("room", ANY["room"])
	var benches := _benches(room, told["inside"])
	for i in benches.size():
		var id := "inside_%d" % (i + 1)
		seats[id] = _part(benches[i] + Vector3(0, 0, 0.25))
		taken.append(seats[id])
	for i in told["top"].size():
		lifts["top_%d" % (i + 1)] = LIFT
		if told["inside"] == 0:    # otherwise they have a picture of their own
			taken.append(_part(told["top"][i] + Vector3(0, 0, LIFT)))
	var chairs := []
	for i in told["crew"]:
		var id: String = ["driver", "gunner"][i] if i < 2 else "crew_%d" % (i + 1)
		var at := _free_spot(_metres(shape.get(id, [0.85 - 0.12 * i, 0.4 - 0.8 * (i % 2), 0.4])), taken)
		chairs.append(at)
		seats[id] = _part(at + Vector3(0, 0, 0.3))
		taken.append(seats[id])

	var out := {"picture": _draw(shape, chairs, benches, told, true), "picture_top": null, "size": Vector2(SIZE), "scale": _scale,
			"origin": _origin, "seats": seats, "lifts": lifts}
	if told["inside"] > 0 and not told["top"].is_empty():
		out["picture_top"] = _draw(shape, [], [], told, false)
	return out


# From where to where it goes along: as given, or as far as its parts go.
func _reach(shape: Dictionary) -> Array:
	if shape.has("reach"):
		return shape["reach"].duplicate()
	var sides: Array = [shape.get("body", ANY["body"])] + shape.get("extra", []).map(func(it): return it["side"])
	var out := [0.0, 1.0]
	if shape.has("gun"):
		out[1] = maxf(out[1], shape["gun"][0])
	for side in sides:
		for point in side:
			out[0] = minf(out[0], point[0])
			out[1] = maxf(out[1], point[0])
	return out


func _highest(shape: Dictionary) -> float:
	var high := 0.3
	for point in shape.get("body", ANY["body"]):
		high = maxf(high, point[1])
	for it in shape.get("extra", []):
		for point in it["side"]:
			high = maxf(high, point[1])
	for name in ["cab", "room", "bed", "hut"]:
		if shape.has(name):
			high = maxf(high, shape[name][4])
	return maxf(high, shape["turret"][4]) if shape.has("turret") else high


# Two rows along the walls, the left one first. With too many men for that, more rows.
func _benches(room: Array, count: int) -> Array:
	var out := []
	if count <= 0:
		return out
	var from := (float(room[0]) - 0.5) * _box.x
	var to := (float(room[1]) - 0.5) * _box.x
	var apart := LEAST_APART * SIZE.x / _scale
	var rows := 2
	while rows < 6 and (to - from) / ceilf(float(count) / rows) < apart:
		rows += 1
	var each := ceili(float(count) / rows)
	var step := (to - from) / each
	var side := _box.y * 0.5 - 0.35
	for i in count:
		var row := i % rows
		var place := floori(float(i) / rows)
		out.append(Vector3(to - step * (place + 0.5), lerpf(side, -side, float(row) / (rows - 1)), float(room[2]) * _box.z + 0.42))
	return out


# The seat, or the nearest spot in the hull where its sign lies on nobody else's.
func _free_spot(at: Vector3, taken: Array) -> Vector3:
	for ring in 12:
		for i in maxi(ring * 6, 1):
			var turn := TAU * i / maxi(ring * 6, 1)
			var spot := at + Vector3(cos(turn), sin(turn), 0) * 0.15 * ring
			if ring > 0 and (absf(spot.x) > _box.x * 0.5 - 0.3 or absf(spot.y) > _box.y * 0.5 - 0.3):
				continue
			var sign_at := _part(spot + Vector3(0, 0, 0.3))
			if taken.all(func(other): return _apart(other, sign_at) >= LEAST_APART * SIZE.x):
				return spot
	return at


# The signs are square, so one direction is enough.
static func _apart(a: Vector2, b: Vector2) -> float:
	var between := ((a - b) * Vector2(SIZE)).abs()
	return maxf(between.x, between.y)


# An opened part with its real extent: a bed reaches as far as men sit in it, and the near wall never hides them.
func _opened(room: Array, riders: Array) -> Array:
	var out := room.duplicate()
	for at in riders:
		out[0] = minf(out[0], (at.x - 0.35) / _box.x + 0.5)
		out[1] = maxf(out[1], (at.x + 0.35) / _box.x + 0.5)
	out[3] = minf(out[3], float(out[2]) + 0.3 / _box.z)
	return out


# ---- drawing ----

func _draw(shape: Dictionary, chairs: Array, benches: Array, told: Dictionary, open: bool) -> Texture2D:
	_image = Image.create_empty(SIZE.x * FINE, SIZE.y * FINE, false, Image.FORMAT_RGBA8)
	var body := _points(shape.get("body", ANY["body"]))
	var rooms := []
	var in_it := []                # who sits there: benches, men on top
	for name in ["bed", "hut", "cab", "room"]:
		if shape.has(name) and (name == "bed" or open) and (name != "room" or told["inside"] > 0):
			rooms.append(_opened(shape[name], told["top"] if name == "bed" else []))
			in_it.append([benches if name == "room" else [], told["top"] if name == "bed" else []])
	for room in rooms:
		body = _without(body, room)
	var half := _box.y * 0.5
	if shape.has("wheels"):
		_wheels(shape["wheels"], half - 0.05, true)
	_block(body, half, -half, _paint)
	if not open and shape.has("roof"):
		_block(_points(shape["roof"]), half - 0.05, 0.05 - half, _paint)
	for i in rooms.size():
		_room(rooms[i], in_it[i][0], in_it[i][1])
	for it in shape.get("extra", []):
		_block(_points(it["side"]), half * float(it["across"][1]), half * float(it["across"][0]), str(it.get("paint", _paint)))
	if shape.has("turret"):
		_turret(shape["turret"], shape.get("gun", []))
	for at in chairs:
		if not rooms.any(func(room): return _is_in(at, room)):
			_well(at)
	for i in chairs.size():
		_chair(chairs[i])
	if shape.has("tracks"):
		_tracks(shape["tracks"], -half)
	if shape.has("wheels"):
		_wheels(shape["wheels"], -half, false)
	if (not open or told["inside"] == 0) and not shape.has("bed"):
		for at in told["top"]:
			_ellipse(at, 0.24, Color("8a8a66"))
			_ellipse(at, 0.17, Color("4a5052"))
	_image.shrink_x2()
	if shape.has("reach"):
		_cut_off(shape["reach"])
	var made := ImageTexture.create_from_image(_image)
	_image = null
	return made


func _metres(part: Array) -> Vector3:
	return Vector3((float(part[0]) - 0.5) * _box.x, float(part[1]) * _box.y * 0.5, float(part[2]) * _box.z)


func _points(side: Array) -> PackedVector2Array:
	var out := PackedVector2Array()
	for point in side:
		out.append(Vector2((float(point[0]) - 0.5) * _box.x, float(point[1]) * _box.z))
	return out


func _spot(forward: float, left: float, height: float) -> Vector2:
	return Vector2(_origin.x + _scale * forward, _origin.y - _scale * (left * SIN + height * COS)) * FINE


func _part(at: Vector3) -> Vector2:
	return (_spot(at.x, at.y, at.z) / Vector2(SIZE * FINE)).clamp(Vector2.ZERO, Vector2.ONE)


func _is_in(at: Vector3, room: Array) -> bool:
	return absf(at.x - ((float(room[0]) + float(room[1])) * 0.5 - 0.5) * _box.x) <= (float(room[1]) - float(room[0])) * 0.5 * _box.x


# The hull with everything above the sill taken off along one room.
func _without(body: PackedVector2Array, room: Array) -> PackedVector2Array:
	var from := (float(room[0]) - 0.5) * _box.x
	var to := (float(room[1]) - 0.5) * _box.x
	var sill := float(room[3]) * _box.z
	var off := PackedVector2Array([Vector2(from, sill), Vector2(from, 99), Vector2(to, 99), Vector2(to, sill)])
	var left := Geometry2D.clip_polygons(body, off)
	var best := body
	var most := 0.0
	for part in left:
		var bounds := _bounds(part)
		if bounds.x * bounds.y > most:
			most = bounds.x * bounds.y
			best = part
	return best


func _bounds(polygon: PackedVector2Array) -> Vector2:
	var box := Rect2(polygon[0], Vector2.ZERO)
	for point in polygon:
		box = box.expand(point)
	return box.size


# A shape seen from the side, as wide as from `left` to `right`.
func _block(side: PackedVector2Array, left: float, right: float, paint: String) -> void:
	var colours: Array = PAINT.get(paint, PAINT["hull"])
	var turn := 1.0 if Geometry2D.is_polygon_clockwise(side) else -1.0
	for i in side.size():
		var a := side[i]
		var b := side[(i + 1) % side.size()]
		var along := (b.x - a.x) * turn         # above zero: this edge looks up
		if along <= 0.001:
			continue
		var steep := absf(b.y - a.y) / a.distance_to(b)
		var colour: Color = colours[0].lerp(colours[1], clampf(steep * 1.4, 0.0, 1.0))
		_fill([_spot(a.x, left, a.y), _spot(b.x, left, b.y), _spot(b.x, right, b.y), _spot(a.x, right, a.y)], colour)
		_line(_spot(a.x, right, a.y), _spot(b.x, right, b.y), 1.5, colours[0].lightened(0.18))
		_line(_spot(a.x, left, a.y), _spot(b.x, left, b.y), 1.0, colours[0].lightened(0.1))
	var near := []
	for point in side:
		near.append(_spot(point.x, right, point.y))
	_fill(near, colours[2])


func _box_at(at: Vector3, long: float, wide: float, high: float, paint: String) -> void:
	_block(PackedVector2Array([Vector2(at.x - long / 2, at.z - high), Vector2(at.x - long / 2, at.z), Vector2(at.x + long / 2, at.z), Vector2(at.x + long / 2, at.z - high)]),
			at.y + wide / 2, at.y - wide / 2, paint)


func _room(room: Array, benches: Array, riders: Array) -> void:
	var from := (float(room[0]) - 0.5) * _box.x
	var to := (float(room[1]) - 0.5) * _box.x
	var floor_at := float(room[2]) * _box.z
	var sill := float(room[3]) * _box.z
	var roof := float(room[4]) * _box.z
	var wall := _box.y * 0.5
	_fill([_spot(from, wall, floor_at), _spot(to, wall, floor_at), _spot(to, -wall, floor_at), _spot(from, -wall, floor_at)], FLOOR)
	_fill([_spot(from, wall, roof), _spot(to, wall, roof), _spot(to, wall, floor_at), _spot(from, wall, floor_at)], WALL)
	_fill([_spot(from, wall, floor_at + 0.1), _spot(to, wall, floor_at + 0.1), _spot(to, wall - 0.12, floor_at), _spot(from, wall - 0.12, floor_at)], WALL.darkened(0.35))
	for list in [benches, riders]:
		var far: Array = list.duplicate()
		far.sort_custom(func(a, b): return a.y > b.y)
		for at in far:
			_box_at(Vector3(at.x, at.y, at.z if list == benches else maxf(at.z, floor_at + 0.12)), 0.46, 0.5, 0.12, "seat")
	# The near wall, only as high as the sill. It hides what lies behind it.
	var side: Array = PAINT[_paint]
	if sill > floor_at:
		_fill([_spot(from, -wall, sill), _spot(to, -wall, sill), _spot(to, -wall, floor_at), _spot(from, -wall, floor_at)], side[2])
	var thick := CUT_WIDE * _scale * FINE
	_line(_spot(from, wall, roof), _spot(to, wall, roof), thick, CUT)
	_line(_spot(from, -wall, sill), _spot(to, -wall, sill), thick, CUT)
	for x in [from, to]:
		_line(_spot(x, wall, roof), _spot(x, -wall, sill), thick, CUT)


# An opening in roof or turret above somebody's seat.
func _well(at: Vector3) -> void:
	var around := PackedVector2Array()
	for i in 28:
		var turn := TAU * i / 28.0
		around.append(_spot(at.x + cos(turn) * 0.5, at.y + sin(turn) * 0.5, at.z + 0.35))
	_fill(around, Color("23282a"))
	for i in around.size():
		_line(around[i], around[(i + 1) % around.size()], CUT_WIDE * _scale * FINE, CUT)


func _chair(at: Vector3) -> void:
	_box_at(at + Vector3(-0.2, 0, 0.42), 0.1, 0.44, 0.5, "seat")
	_box_at(at, 0.44, 0.46, 0.12, "seat")


func _turret(turret: Array, gun: Array) -> void:
	var at := _metres([turret[0], turret[1], turret[3]])
	var radius := float(turret[2]) * _box.x
	var across := minf(radius, _box.y * 0.42)
	var top := float(turret[4]) * _box.z
	var low := []
	var high := []
	for i in 40:
		var turn := TAU * i / 40.0
		var edge := Vector2(cos(turn) * radius, sin(turn) * across)
		low.append(_spot(at.x + edge.x, at.y + edge.y, at.z))
		high.append(_spot(at.x + edge.x * 0.86, at.y + edge.y * 0.86, top))
	_fill(low, PAINT[_paint][2])
	for i in 40:
		_fill([low[i], low[(i + 1) % 40], high[(i + 1) % 40], high[i]], PAINT[_paint][2].lerp(PAINT[_paint][1], 0.5))
	if not gun.is_empty():
		var end := (float(gun[0]) - 0.5) * _box.x
		_box_at(Vector3((at.x + radius * 0.7 + end) * 0.5, at.y, float(gun[1]) * _box.z), absf(end - at.x - radius * 0.7), 0.16, 0.16, "metal")
	_fill(high, PAINT[_paint][0])
	for i in 40:
		_line(high[i], high[(i + 1) % 40], 1.5, PAINT[_paint][0].lightened(0.18))


func _tracks(tracks: Array, right: float) -> void:
	var up := float(tracks[2]) * _box.z
	var from := (float(tracks[0]) - 0.5) * _box.x
	var to := (float(tracks[1]) - 0.5) * _box.x
	var slope := (to - from) * 0.13       # it rises towards both ends
	var around := [Vector2(from + slope, 0), Vector2(from, up * 0.55), Vector2(from + up * 0.2, up), Vector2(to - up * 0.2, up), Vector2(to, up * 0.55), Vector2(to - slope, 0)]
	_fill(around.map(func(at): return _spot(at.x, right, at.y)), PAINT["track"][1])
	for i in around.size():
		var a: Vector2 = around[i]
		var b: Vector2 = around[(i + 1) % around.size()]
		_line(_spot(a.x, right, a.y), _spot(b.x, right, b.y), 5.0, PAINT["track"][0])
	from += slope
	to -= slope
	var count := clampi(roundi((to - from) / (up * 1.05)), 3, 6)
	for i in count + 1:
		var x := lerpf(from, to, float(i) / count)
		_wheel(x, right, up * 0.42, up * 0.36, PAINT["metal"][2])
		_wheel(x, right, up * 0.42, up * 0.16, PAINT["metal"][0])


func _wheels(wheels: Array, right: float, far: bool) -> void:
	var radius := float(wheels[0]) * _box.z
	for i in range(1, wheels.size()):
		var x := (float(wheels[i]) - 0.5) * _box.x
		_wheel(x, right, radius, radius, PAINT["track"][2])
		if not far:
			_wheel(x, right, radius, radius * 0.92, PAINT["track"][1])
			_wheel(x, right, radius, radius * 0.55, PAINT["metal"][2])
			_wheel(x, right, radius, radius * 0.2, PAINT["metal"][0])


func _wheel(x: float, right: float, height: float, radius: float, colour: Color) -> void:
	var points := []
	for i in 32:
		var turn := TAU * i / 32.0
		points.append(_spot(x + cos(turn) * radius, right, height + sin(turn) * radius))
	_fill(points, colour)


func _ellipse(at: Vector3, radius: float, colour: Color) -> void:
	var points := []
	for i in 24:
		var turn := TAU * i / 24.0
		points.append(_spot(at.x + cos(turn) * radius, at.y + sin(turn) * radius, at.z))
	_fill(points, colour)


# Where a part without men is left out, the picture ends with a straight blue edge.
func _cut_off(reach: Array) -> void:
	for i in 2:
		if float(reach[i]) == float(i):
			continue
		var x := roundi(_spot((float(reach[i]) - 0.5) * _box.x, 0, 0).x / FINE)
		_image.fill_rect(Rect2i(0, 0, x, SIZE.y) if i == 0 else Rect2i(x, 0, SIZE.x - x, SIZE.y), Color(0, 0, 0, 0))
		for y in SIZE.y:
			for step in 3:
				var at := clampi(x + (step if i == 0 else -1 - step), 0, SIZE.x - 1)
				if _image.get_pixel(at, y).a > 0.5:
					_image.set_pixel(at, y, CUT)


func _line(a: Vector2, b: Vector2, wide: float, colour: Color) -> void:
	if a.distance_squared_to(b) < 0.01:
		return
	var out := (b - a).orthogonal().normalized() * wide * 0.5
	_fill([a + out, b + out, b - out, a - out], colour)


# Fills a shape row by row. Rows are cheap, single pixels aren't.
func _fill(points, colour: Color) -> void:
	var top := INF
	var bottom := -INF
	for point in points:
		top = minf(top, point.y)
		bottom = maxf(bottom, point.y)
	var count: int = points.size()
	for y in range(maxi(floori(top), 0), mini(ceili(bottom), _image.get_height())):
		var at := y + 0.5
		var hits := PackedFloat32Array()
		for i in count:
			var a: Vector2 = points[i]
			var b: Vector2 = points[(i + 1) % count]
			if (a.y <= at) != (b.y <= at):
				hits.append(a.x + (at - a.y) * (b.x - a.x) / (b.y - a.y))
		hits.sort()
		for i in range(0, hits.size() - 1, 2):
			var from := roundi(hits[i])
			var wide := roundi(hits[i + 1]) - from
			if wide > 0:
				_image.fill_rect(Rect2i(from, y, wide, 1), colour)
