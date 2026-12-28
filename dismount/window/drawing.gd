extends Control
## The vehicle with everybody at his place. It draws and says what was pressed; `window.gd` decides what that means.

signal pressed(seat: int)
signal pointed(seat: int)

## Signs never get wider than this part of the picture, because seats can be that close.
const WIDEST := 0.053

var look: RefCounted
var signs: GDScript
var picture: Texture2D
## Those of the layer that is shown: [index in the view, seat]
var seats: Array = []
var picked := {}
## The seat under the mouse, or the one the keys are at. -1 for none.
var at := -1:
	set(value):
		if at != value:
			at = value
			queue_redraw()
var by_keys := false
var _spots: Array[Vector2] = []
var _side := 20.0


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	mouse_exited.connect(func() -> void: pointed.emit(-1))
	resized.connect(_place)


func fill(new_picture: Texture2D, new_seats: Array) -> void:
	picture = new_picture
	seats = new_seats
	_place()
	set_process(not look.calm and seats.any(func(s: Array) -> bool: return s[1].man != null and s[1].man.state in ["leaving", "entering"]))


func _process(_delta: float) -> void:
	if is_visible_in_tree():
		queue_redraw()


## Where the picture lies: as large as it fits, in the middle.
func _frame() -> Rect2:
	var shape := picture.get_size() if picture != null else Vector2(2, 1)
	var by := minf(size.x / shape.x, size.y / shape.y)
	return Rect2((size - shape * by) * 0.5, shape * by)


func _place() -> void:
	var frame := _frame()
	_side = clampf(minf(frame.size.x * WIDEST, look.px(24)), 14.0, 40.0)
	# Vehicles of other mods can have more seats, or closer together, than ours. Two signs never lie on each other:
	# they move apart, then get smaller, and at the worst stand in lines, from the back of the vehicle to its nose.
	while not _spread(frame):
		if _side <= 14.0:
			_in_lines(frame)
			break
		_side = maxf(_side - 2.0, 14.0)
	queue_redraw()


func _spread(frame: Rect2) -> bool:
	_spots.clear()
	var edge := Vector2.ONE * (_side * 0.5 + 2.0)
	var room := _side + 1.0
	for s in seats:
		_spots.append((frame.position + s[1].at * frame.size).clamp(edge, (size - edge).max(edge)))
	for turn in 24:
		var moved := false
		for i in _spots.size():
			for k in range(i + 1, _spots.size()):
				var d := _spots[k] - _spots[i]
				if absf(d.x) >= room - 0.1 or absf(d.y) >= room - 0.1:
					continue
				var push := Vector2((room - absf(d.x)) * (-1.0 if d.x < 0.0 else 1.0), 0) if absf(d.x) >= absf(d.y) \
						else Vector2(0, (room - absf(d.y)) * (-1.0 if d.y < 0.0 else 1.0))
				_spots[i] = (_spots[i] - push * 0.5).clamp(edge, (size - edge).max(edge))
				_spots[k] = (_spots[k] + push * 0.5).clamp(edge, (size - edge).max(edge))
				moved = true
		if not moved:
			return true
	return seats.is_empty()


func _in_lines(frame: Rect2) -> void:
	var order := range(seats.size())
	order.sort_custom(func(a: int, b: int) -> bool: return seats[a][1].at.x < seats[b][1].at.x or (seats[a][1].at.x == seats[b][1].at.x and a < b))
	var step := _side + 3.0
	var high := clampi(ceili(sqrt(seats.size() / 3.0)), 1, maxi(int(frame.size.y / step), 1))
	var wide := ceili(seats.size() / float(high))
	var from := frame.get_center() - Vector2(wide - 1, high - 1) * step * 0.5
	for n in order.size():
		_spots[order[n]] = from + Vector2(n / high, n % high) * step


## The seat at a point, with a little room around each sign, or -1.
func seat_at(point: Vector2) -> int:
	var best := -1
	var near := _side * 0.5 + 5.0
	for i in _spots.size():
		var d := (point - _spots[i]).abs()
		var far := maxf(d.x, d.y)
		if far < near:
			near = far
			best = seats[i][0]
	return best


func spot_of(seat: int) -> Vector2:
	for i in seats.size():
		if seats[i][0] == seat:
			return _spots[i]
	return size * 0.5


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		var here := seat_at(event.position)
		mouse_default_cursor_shape = CURSOR_POINTING_HAND if here >= 0 else CURSOR_ARROW
		pointed.emit(here)
	elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		var here := seat_at(event.position)
		if here >= 0:
			pressed.emit(here)
	if event is InputEventMouseButton:
		accept_event()


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color(1, 1, 1, 0.0 if look.strong else 0.028))
	draw_line(Vector2(0, size.y - 0.5), Vector2(size.x, size.y - 0.5), look.LINE)
	if picture != null:
		draw_texture_rect(picture, _frame(), false)
	else:
		var f := _frame().grow(-_frame().size.x * 0.05)
		draw_rect(Rect2(f.position + Vector2(0, f.size.y * 0.2), f.size * Vector2(1, 0.6)), Color(1, 1, 1, 0.07))
		draw_rect(Rect2(f.position + Vector2(0, f.size.y * 0.2), f.size * Vector2(1, 0.6)), look.LINE, false, 1.0)
	# Free ones first, so that no man lies under one.
	for i in seats.size():
		if seats[i][1].man == null:
			draw_circle(_spots[i], _side * 0.2, Color(0, 0, 0, 0.55), true, -1, true)
			# Nobody can sit there any more, or not everybody may.
			if seats[i][1].get("why", "") != "" and seats[i][1].part == "crew":
				signs.draw(self, "dead", Rect2(_spots[i] - Vector2.ONE * _side * 0.28, Vector2.ONE * _side * 0.56), look.WARN)
				continue
			draw_arc(_spots[i], _side * 0.2, 0, TAU, 20, look.INK if seats[i][0] == at else look.SOFT, 1.4, true)
	for i in seats.size():
		if seats[i][1].man != null and seats[i][0] != at:
			_man(i)
	for i in seats.size():
		if seats[i][1].man != null and seats[i][0] == at:
			_man(i)


func _tile(r: Rect2) -> PackedVector2Array:
	var cut := r.size.x * 0.26
	return PackedVector2Array([r.position, Vector2(r.end.x - cut, r.position.y), Vector2(r.end.x, r.position.y + cut), r.end, Vector2(r.position.x, r.end.y)])


func _man(i: int) -> void:
	var man: Dictionary = seats[i][1].man
	var here: bool = seats[i][0] == at
	var chosen: bool = picked.has(man.id)
	var r := Rect2(_spots[i] - Vector2(_side, _side) * 0.5, Vector2(_side, _side))
	if here:
		r = r.grow(2.0)
	var fill: Color = look.ACCENT if chosen else Color(0.03, 0.045, 0.065, 0.95)
	var ink: Color = look.ON_ACCENT if chosen else look.INK
	var rim: Color = look.ACCENT if here or chosen else Color(1, 1, 1, 0.5)
	var wide := 2.0 if here else 1.2
	var kind: String = man.job
	match man.state:
		"dead":
			kind = "dead"
			ink = look.FAINT
			rim = look.FAINT
		"wounded":
			rim = look.WARN
			wide = 2.0
		"leaving", "entering":
			kind = "out" if man.state == "leaving" else "in"
			if not look.calm:
				ink.a = 0.65 + 0.35 * sin(Time.get_ticks_msec() * 0.006)
	# A dark line around it, so that it stands out on any paint.
	var around := _tile(r.grow(1.5))
	draw_colored_polygon(around, Color(0, 0, 0, 0.6))
	var shape := _tile(r)
	draw_colored_polygon(shape, fill)
	shape.append(shape[0])
	draw_polyline(shape, rim, wide, true)
	signs.draw(self, kind, r.grow(-r.size.x * 0.19), ink)
	if here and by_keys:
		var ring := _tile(r.grow(4.0))
		ring.append(ring[0])
		draw_polyline(ring, look.INK, 1.6, true)
	# A corner of its own for the tick and for a wound: a shape, not only a colour.
	if chosen:
		_corner(r, "tick", look.INK, look.ON_ACCENT)
	elif man.state == "wounded":
		_corner(r, "wound", look.WARN, Color.BLACK)


func _corner(r: Rect2, kind: String, back: Color, ink: Color) -> void:
	var s := r.size.x * 0.46
	var box := Rect2(r.end - Vector2(s, s) * 0.72, Vector2(s, s))
	draw_rect(box.grow(1.0), Color(0, 0, 0, 0.8))
	draw_rect(box, back)
	signs.draw(self, kind, box.grow(-s * 0.16), ink)
