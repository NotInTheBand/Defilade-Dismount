extends Button
## One man in the list. The whole row picks him, the button at its end lets him out at once.

signal picked
signal out
signal stay
signal pointed(yes: bool)

var look: RefCounted
var seat: Dictionary
var _sign: Control
var _name: Label
var _place: Label
var _out: Button
var _out_sign: Control
var _was := []


func set_up(new_look: RefCounted, signs: GDScript) -> void:
	look = new_look
	auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	focus_mode = Control.FOCUS_NONE
	clip_contents = true
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	custom_minimum_size.y = look.px(32)
	add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	mouse_entered.connect(func() -> void: pointed.emit(true))
	mouse_exited.connect(func() -> void: pointed.emit(false))
	pressed.connect(func() -> void: picked.emit())
	var all: HBoxContainer = look.row(look.px(8))
	all.set_anchors_preset(Control.PRESET_FULL_RECT)
	all.offset_left = look.px(9)
	add_child(all)
	_sign = signs.Sign.new()
	_sign.signs = signs
	_sign.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_sign.custom_minimum_size = Vector2.ONE * look.px(17)
	_sign.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	all.add_child(_sign)
	_name = look.label("", 14, look.INK, 560)
	_name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	all.add_child(_name)
	_place = look.label("", 12, look.FAINT, 480)
	_place.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	all.add_child(_place)
	_out = look.button("")
	_out.custom_minimum_size.x = look.px(34)
	for x in [["normal", 0.0], ["hover", 0.18], ["pressed", 0.28], ["disabled", 0.0]]:
		var b: StyleBoxFlat = look.box(Color(look.ACCENT, x[1]), 0, 0)
		b.border_width_left = 1
		b.border_color = look.LINE if x[0] != "disabled" else Color.TRANSPARENT
		_out.add_theme_stylebox_override(x[0], b)
	_out.pressed.connect(func() -> void:
		if seat.man.can_stay: stay.emit()
		else: out.emit())
	_out.mouse_entered.connect(func() -> void: pointed.emit(true))
	all.add_child(_out)
	_out_sign = signs.Sign.new()
	_out_sign.signs = signs
	_out_sign.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_out_sign.set_anchors_preset(Control.PRESET_CENTER)
	var half: float = look.px(15) * 0.5
	_out_sign.offset_left = -half
	_out_sign.offset_right = half
	_out_sign.offset_top = -half
	_out_sign.offset_bottom = half
	_out.add_child(_out_sign)


func fill(new_seat: Dictionary, chosen: bool, here: bool, by_keys: bool) -> void:
	seat = new_seat
	var man: Dictionary = seat.man
	var now := [man, seat.place, chosen, here, by_keys]
	if now == _was:
		return
	_was = now.duplicate(true)
	var state: String = man.state
	_name.text = man.name
	accessibility_name = "%s, %s, %s" % [man.name, look.say("job." + man.job), seat.place]
	_out.accessibility_name = look.say("row.stay" if man.can_stay else "row.out", {name = man.name})
	_sign.kind = "tick" if chosen else "dead" if state == "dead" else man.job
	_sign.colour = look.ACCENT if chosen else look.FAINT if state == "dead" else look.INK
	_name.add_theme_color_override("font_color", look.FAINT if state == "dead" else look.INK)
	_place.text = ("" if seat.place == man.name else seat.place) if state == "fine" else look.say("state." + state)
	_place.add_theme_color_override("font_color", look.WARN if state == "wounded" else look.ACCENT if state in ["leaving", "entering"] else look.FAINT)
	# As wide as its words, but the name comes first.
	_place.custom_minimum_size.x = minf(ceilf(_place.get_theme_font("font").get_string_size(_place.text, HORIZONTAL_ALIGNMENT_LEFT, -1, look.px(12)).x) + 1.0, look.px(84))
	_out.disabled = not (man.can_leave or man.can_stay)
	_out_sign.kind = "out" if man.can_leave else "in" if man.can_stay else "" if state in ["leaving", "entering", "dead"] else "stays"
	_out_sign.visible = _out_sign.kind != ""
	_out_sign.colour = look.ACCENT if not _out.disabled else look.FAINT
	for x in [["normal", 0.045], ["hover", 0.1], ["pressed", 0.14]]:
		var b: StyleBoxFlat = look.box(Color(look.ACCENT, 0.16 + x[1] * 0.6) if chosen else Color(1, 1, 1, x[1] + (0.055 if here else 0.0)), 0, 0)
		if chosen:
			b.border_width_left = 3
			b.border_color = look.ACCENT
		if here and by_keys:
			b.set_border_width_all(2)
			b.border_color = look.INK
		elif look.strong and not chosen:
			b.set_border_width_all(1)
			b.border_color = look.LINE
		add_theme_stylebox_override(x[0], b)
