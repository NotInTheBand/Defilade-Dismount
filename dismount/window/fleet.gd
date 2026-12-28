extends PanelContainer
## All of the player's vehicles that can carry people, each with how full it is, and a press shows it.
##
## It draws and says what was pressed; `sheet.gd` decides where it lies and what a press means.

signal chosen(id: Variant)
signal closed
signal sorted(by_men: bool)
## The mouse is on a vehicle, or on none any more (null).
signal pointed(id: Variant)
signal dragged(event: InputEvent)

const PADDING := 12.0

var look: RefCounted
var signs: GDScript
var by_men := false
## Clean ones: {id, name, men, seats, chosen}
var fleet: Array = []
## The vehicle whose seats the window shows, and the one the keys are at.
var shown: Variant = null
var at: Variant = null
var _order: Array = []            # ids, from top to bottom
var _rows := {}                   # id -> its row
var _head: Control
var _sorts: HBoxContainer
var _scroll: ScrollContainer
var _list: VBoxContainer
var _none: Label
var _column: VBoxContainer


func set_up(new_look: RefCounted, new_signs: GDScript) -> void:
	look = new_look
	signs = new_signs
	mouse_filter = Control.MOUSE_FILTER_STOP
	var empty := StyleBoxEmpty.new()
	empty.set_content_margin_all(PADDING)
	add_theme_stylebox_override("panel", empty)
	gui_input.connect(func(e: InputEvent) -> void:
		if e is InputEventMouseButton:
			accept_event())
	# Nothing changes its place under the mouse, or a press would hit another vehicle. Afterwards it does.
	mouse_exited.connect(func() -> void: _sort.call_deferred())
	_column = look.column(look.px(8))
	add_child(_column)
	_head = look.row(look.px(6))
	_head.mouse_filter = Control.MOUSE_FILTER_STOP
	_head.gui_input.connect(func(e: InputEvent) -> void: dragged.emit(e))
	var title: Label = look.label(look.say("fleet.title"), 16, look.INK, 680)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_head.add_child(title)
	var end: Button = look.sign_button(signs, "close")
	end.accessibility_name = look.say("fleet.close")
	end.pressed.connect(func() -> void: closed.emit())
	_head.add_child(end)
	_column.add_child(_head)
	_sorts = look.row(4)
	for men: bool in [false, true]:
		var b: Button = look.button(look.say("fleet.by_men" if men else "fleet.by_name"), false, 13)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.custom_minimum_size.y = look.px(28)
		b.pressed.connect(func() -> void:
			by_men = men
			sorted.emit(men)
			_sort(true))
		_sorts.add_child(b)
	_column.add_child(_sorts)
	_scroll = ScrollContainer.new()
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_column.add_child(_scroll)
	_list = look.column(5)
	_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_scroll.add_child(_list)
	_none = look.paragraph(look.say("fleet.none"), 3, 13, look.SOFT, 480)
	_column.add_child(_none)


func _draw() -> void:
	look.draw_pane(self)


func fill(new_fleet: Array, new_shown: Variant) -> void:
	var look_for := not is_same(shown, new_shown) or _rows.is_empty()
	fleet = new_fleet
	shown = new_shown
	_none.visible = fleet.is_empty()
	_scroll.visible = not fleet.is_empty()
	_sorts.visible = fleet.size() > 1
	var there := {}
	for v in fleet:
		there[v.id] = true
		if not _rows.has(v.id):
			var made := Row.new()
			made.set_up(look, signs)
			made.pressed.connect(func() -> void: chosen.emit(made.vehicle.id))
			made.mouse_entered.connect(func() -> void: pointed.emit(made.vehicle.id))
			made.mouse_exited.connect(func() -> void: pointed.emit(null))
			_list.add_child(made)
			_rows[v.id] = made
	for id in _rows.keys():
		if not there.has(id):
			_list.remove_child(_rows[id])
			_rows[id].queue_free()
			_rows.erase(id)
	_sort()
	if look_for:
		show_it()


func _sort(at_once := false) -> void:
	var held: bool = not at_once and is_visible_in_tree() and get_global_rect().has_point(get_global_mouse_position())
	var all := fleet.duplicate()
	all.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		if held:
			var was_a := _order.find(a.id)
			var was_b := _order.find(b.id)
			if was_a != was_b:
				return was_a >= 0 and (was_b < 0 or was_a < was_b)
		if by_men and a.men != b.men:
			return a.men > b.men
		if a.name != b.name:
			return a.name.naturalnocasecmp_to(b.name) < 0
		return hash(a.id) < hash(b.id))
	_order = all.map(func(v: Dictionary) -> Variant: return v.id)
	for n in all.size():
		var row: Button = _rows[all[n].id]
		if row.get_index() != n:
			_list.move_child(row, n)
	for i in 2:
		look.tab(_sorts.get_child(i), by_men == (i == 1))
	mark()


func mark() -> void:
	var any := fleet.any(func(v: Dictionary) -> bool: return v.chosen)
	for v in fleet:
		_rows[v.id].show_signs(any)
		_rows[v.id].fill(v, is_same(v.id, shown), at != null and is_same(v.id, at))


## Scrolls to the vehicle whose seats are shown, once the list has its size.
func show_it() -> void:
	for i in 2:
		if not is_inside_tree(): # Another text size, and the list is built anew.
			return
		await get_tree().process_frame
	if is_inside_tree() and _rows.has(shown) and is_visible_in_tree():
		_scroll.ensure_control_visible(_rows[shown])


## For the keys: from the vehicle one is at to the next one.
func step(by: int) -> void:
	if _order.is_empty():
		return
	var now := _order.find(at if at != null else shown)
	at = _order[clampi(now + by, 0, _order.size() - 1)]
	mark()
	_scroll.ensure_control_visible(_rows[at])


func rect_of(id: Variant) -> Rect2:
	return _rows[id].get_global_rect() if _rows.has(id) else Rect2()


## How high it would like to be, with every vehicle in sight.
func wish() -> float:
	var rows: float = _rows.size() * (look.px(32) + 5.0) - 5.0
	return PADDING * 2.0 + _head.get_combined_minimum_size().y + look.px(8) \
			+ (_none.get_combined_minimum_size().y if fleet.is_empty() else rows) + (_sorts.get_combined_minimum_size().y + look.px(8) if _sorts.visible else 0.0)


## One vehicle. The bar says at a glance what the numbers say.
class Row extends Button:
	var look: RefCounted
	var vehicle := {}
	var _name: Label
	var _number: Label
	var _count: Label
	var _bar: Bar
	var _sign: Control
	var _flag: Control
	var _was := []

	func set_up(new_look: RefCounted, signs: GDScript) -> void:
		look = new_look
		auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
		focus_mode = Control.FOCUS_NONE
		clip_contents = true
		size_flags_horizontal = Control.SIZE_EXPAND_FILL
		custom_minimum_size.y = look.px(32)
		add_theme_stylebox_override("focus", StyleBoxEmpty.new())
		var all: HBoxContainer = look.row(look.px(8))
		all.set_anchors_preset(Control.PRESET_FULL_RECT)
		all.offset_left = look.px(9)
		all.offset_right = -look.px(9)
		add_child(all)
		_sign = signs.Sign.new()
		_sign.signs = signs
		_sign.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_sign.custom_minimum_size = Vector2.ONE * look.px(13)
		_sign.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		all.add_child(_sign)
		_name = look.label("", 14, look.INK, 560)
		var words := Control.new()     # laid out by hand, so that a long name never pushes the numbers away
		words.mouse_filter = Control.MOUSE_FILTER_IGNORE
		words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		all.add_child(words)
		words.add_child(_name)
		_number = look.label("", 14, look.INK, 560)
		_number.text_overrun_behavior = TextServer.OVERRUN_NO_TRIMMING
		words.add_child(_number)
		words.resized.connect(_fit_name)
		_flag = signs.Sign.new()
		_flag.signs = signs
		_flag.kind = "together"
		_flag.colour = look.SOFT
		_flag.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_flag.custom_minimum_size = Vector2.ONE * look.px(17)
		_flag.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		all.add_child(_flag)
		_bar = Bar.new()
		_bar.look = look
		_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_bar.custom_minimum_size = Vector2(look.px(40), look.px(5))
		_bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		all.add_child(_bar)
		_count = look.label("", 14, look.INK, 560)
		_count.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		_count.text_overrun_behavior = TextServer.OVERRUN_NO_TRIMMING
		_count.custom_minimum_size.x = look.px(40)
		all.add_child(_count)

	## Without a selected vehicle nobody has a sign, and the names begin at the edge.
	func show_signs(yes: bool) -> void:
		_sign.visible = yes

	## The name is as wide as its words, or as what the number leaves.
	func _fit_name() -> void:
		var room: Vector2 = _name.get_parent().size
		var number := _number.get_combined_minimum_size().x if _number.visible else 0.0
		var gap: float = look.px(4) if _number.visible else 0.0
		var wide := ceilf(_name.get_theme_font("font").get_string_size(_name.text, HORIZONTAL_ALIGNMENT_LEFT, -1, look.px(14)).x) + 1.0
		wide = clampf(wide, 0.0, maxf(room.x - number - gap, 0.0))
		for one: Array in [[_name, 0.0, wide], [_number, wide + gap, number]]:
			var high: float = one[0].get_combined_minimum_size().y
			one[0].position = Vector2(one[1], roundf((room.y - high) * 0.5))
			one[0].size = Vector2(one[2], high)

	func fill(v: Dictionary, is_shown: bool, here: bool) -> void:
		vehicle = v
		var now := [v, is_shown, here]
		if now == _was:
			return
		_was = now.duplicate(true)
		var split: PackedStringArray = look.name_and_number(v.name)
		_name.text = split[0]
		_number.text = split[1]
		_number.visible = split[1] != ""
		_fit_name()
		_count.text = look.say("fleet.count", {men = v.men, seats = v.seats})
		_count.add_theme_color_override("font_color", look.INK if v.men > 0 else look.FAINT)
		_bar.part = clampf(v.men / float(maxi(v.seats, 1)), 0.0, 1.0)
		_bar.queue_redraw()
		_sign.kind = "selected" if v.chosen else "nothing"
		_sign.colour = look.ACCENT
		accessibility_name = "%s, %s" % [v.name, look.say("head.count", {men = v.men, seats = v.seats})]
		_flag.visible = v.together
		if v.together:
			accessibility_name += ", " + look.say("exits.together")
		for x in [["normal", 0.045], ["hover", 0.1], ["pressed", 0.14]]:
			var b: StyleBoxFlat = look.box(Color(look.ACCENT, 0.16 + x[1] * 0.6) if is_shown else Color(1, 1, 1, x[1]), 0, 0)
			if is_shown:
				b.border_width_left = 3
				b.border_color = look.ACCENT
			if here:
				b.set_border_width_all(2)
				b.border_color = look.INK
			elif look.strong and not is_shown:
				b.set_border_width_all(1)
				b.border_color = look.LINE
			add_theme_stylebox_override(x[0], b)


class Bar extends Control:
	var look: RefCounted
	var part := 0.0

	func _draw() -> void:
		draw_rect(Rect2(Vector2.ZERO, size), Color(1, 1, 1, 0.3 if look.strong else 0.14))
		draw_rect(Rect2(Vector2.ZERO, Vector2(size.x * part, size.y)), look.SOFT)
