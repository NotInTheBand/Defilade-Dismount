extends Control
## What is seen of the window: one vehicle, who sits where, and who gets out.
##
## It knows neither the game nor a file. `show_vehicle(view)` brings everything it shows, as often as somebody
## likes, and `said` tells what the player wants. What a view and a message hold is written in docs/window.md.

signal said(message: Dictionary)

const WIDTH := 500.0
const PADDING := 12.0
const STATES := ["fine", "wounded", "dead", "leaving", "entering"]
const PARTS := ["crew", "inside", "top"]
## How men get out: one by one, only all of them, nobody, or this version of the game can't be asked.
const EXITS := ["each", "together", "nobody", "unknown"]
## So many seats are shown at most. No vehicle has that many, but a mod may say so.
const MOST := 64
const MOST_VEHICLES := 200

var look: RefCounted
var signs: GDScript
var view := {}
var layer := "inside"
var picked := {}                  # id of a man -> true
## The window without its list, for small screens and for players who know their vehicles.
var short := false
## Whether the list of all vehicles is open, and whether it begins with the fullest one instead of with A.
var listed := false
var by_men := false
## The lower left corner of the window, as parts of the screen. INF as long as the player hasn't moved it.
var corner := Vector2.INF
## Room that the game's own card needs at the side, and its bar for squads at the foot, for a screen 900 high.
var keep := Vector2(326, 100)
## On the right side of the screen instead of the left.
var right := false
var has_keys := false

var _parts := {}
var _pane: PanelContainer
var _title: Label
var _number: Label
var _count: Label
var _tabs: HBoxContainer
var _drawing: Control
var _info: Label
var _note: PanelContainer
var _head: Control
var _foot: Control
var _outside: HBoxContainer
var _outside_text: Label
var _back_in: Button
var _land: Button
var _note_text: Label
var _scroll: ScrollContainer
var _grid: GridContainer
var _none: Label
var _bar: HFlowContainer
var _steps: HBoxContainer
var _index: Label
var _all_button: Button
var _fleet: PanelContainer
var _flag: PanelContainer         # "Everyone out only"
var _flag_sign: Control
var _flag_text: Label
var _tip: PanelContainer
var _tip_text: Label
var _tip_on := {}                 # what it is about: {seat, on_row}, {vehicle}, {button} or {flag}
var _is_over := false             # the list lies on the window
var _in_list := false             # the keys are in the list of vehicles
var _main: Button
var _clear: Button
var _less: Button
var _rows := {}                   # index of a seat -> its row
var _at := -1
var _held := Vector2.INF
## While the keys are ours a field for text has the focus. The game knows by that to leave the keys alone, as when somebody
## writes: its camera and its chat rest.
var _rest: LineEdit


## `parts`: the scripts `look`, `signs`, `drawing`, `seat_row` and `fleet`, compiled by whoever loads us.
func set_up(parts: Dictionary, words: Dictionary) -> void:
	_parts = parts
	look = parts.look.new()
	look.words = words
	signs = parts.signs
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	visible = false
	resized.connect(_fit)
	_rest = LineEdit.new()
	_rest.editable = false
	_rest.selecting_enabled = false
	_rest.context_menu_enabled = false
	_rest.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_rest.focus_mode = Control.FOCUS_NONE
	_rest.modulate.a = 0.0
	_rest.size = Vector2.ONE
	_rest.focus_exited.connect(give_keys_back)
	add_child(_rest)


## Text size, contrast, less motion. Builds the window anew.
func follow(wishes: Dictionary) -> void:
	look.follow(wishes)
	right = bool(wishes.get("right", false))
	if _pane != null:
		_pane.queue_free()
		remove_child(_pane)
		_pane = null
		_fleet.queue_free()
		remove_child(_fleet)
		_fleet = null
		_tip.queue_free()
		remove_child(_tip)
		_tip = null
		_tip_on = {}
	if not view.is_empty():
		_refresh()


func use_font(font: Font) -> void:
	look.use_font(font)


func close() -> void:
	give_keys_back()
	visible = false
	view = {}
	picked.clear()
	_at = -1
	_tip_on = {}


## Whether a point of the screen is on the window, for whoever has to keep a click or the wheel from the game.
func covers(point: Vector2) -> bool:
	return visible and _pane != null and [_pane, _fleet].any(func(p: Control) -> bool: return p.visible and p.get_global_rect().has_point(point))


func show_vehicle(new_view: Dictionary) -> void:
	var clean := _clean(new_view)
	if clean == view and visible:
		return
	var other: bool = not is_same(clean.id, view.get("id"))
	if other:
		picked.clear()
		_at = -1
	# The pictures of a painting come a moment later. Only with them it's known whether there are two layers.
	if other or view.get("picture") == null and clean.picture != null:
		layer = "inside"
		# Where all riders sit on top, or only could sit there, that is what the player wants to see. The crew doesn't count.
		for only_men: bool in [false, true]:
			var below := _riders("inside", only_men, clean)
			var above := _riders("top", only_men, clean)
			if below + above > 0:
				layer = "top" if below == 0 else "inside" if above == 0 or not only_men else layer
	view = clean
	if _of(layer).is_empty():
		layer = "top" if layer == "inside" else "inside"
	var can := {}
	for s in view.seats:
		if s.man != null and s.man.can_leave:
			can[s.man.id] = true
	for id in picked.keys():
		if not can.has(id):
			picked.erase(id)
	if _at >= view.seats.size():
		_at = -1
	var new := not visible
	_refresh()
	visible = true
	if new and not look.calm:
		_pane.modulate.a = 0.0
		_pane.create_tween().tween_property(_pane, "modulate:a", 1.0, 0.12)


## Whatever is missing or strange in a view gets a harmless value, so that nothing below has to ask.
func _clean(v: Dictionary) -> Dictionary:
	var made := {id = v.get("id"), name = look.plain(v.get("name", ""), 60), note = look.plain(look.say(str(v.get("note", ""))), 240), seats = [],
		picture = v.get("picture") if is_instance_valid(v.get("picture")) else null, picture_top = v.get("picture_top") if is_instance_valid(v.get("picture_top")) else null}
	made.everyone = look.plain(look.say(str(v.get("everyone", ""))), 160)
	made.everyone_says = str(v.get("everyone_says", ""))
	made.can_land = bool(v.get("can_land", false))
	var exits: Dictionary = v.exits if v.get("exits") is Dictionary else {}
	made.exits = {how = str(exits.get("how", "each")), why = look.plain(look.say(str(exits.get("why", ""))), 200)}
	if not made.exits.how in EXITS:
		made.exits.how = "each"
	if made.exits.why == "" and made.exits.how != "each":
		made.exits.why = look.say("exits.%s_why" % made.exits.how)
	var alone: bool = made.exits.how in ["each", "unknown"]
	made.fleet = []
	for f: Dictionary in v.get("fleet", []).slice(0, MOST_VEHICLES):
		made.fleet.append({id = f.get("id"), name = look.plain(f.get("name", ""), 60), men = maxi(int(f.get("men", 0)), 0), seats = maxi(int(f.get("seats", 0)), 0), chosen = bool(f.get("chosen", false)),
			together = bool(f.get("together", false))})
		# Only the list tells two of a kind apart.
		if is_same(f.get("id"), made.id):
			made.name = made.fleet.back().name
	made.more = maxi(int(v.get("more", 0)), 0)
	made.out = []
	for m: Dictionary in v.get("out", []).slice(0, MOST):
		made.out.append({id = m.get("id"), name = look.plain(m.get("name", ""), 40), state = str(m.get("state", "out"))})
	var seats: Array = v.get("seats", [])
	for s: Dictionary in seats.slice(0, MOST):
		var part := str(s.get("part", "inside"))
		var at: Variant = s.get("at")
		var number := int(s.get("n", 0))
		var one := {place = look.plain(look.say(str(s.get("place", ""))) + (" %d" % number if number > 0 else ""), 40), part = part if part in PARTS else "inside", man = null, why = look.plain(look.say(str(s.get("why", ""))), 160),
			at = at.clamp(Vector2.ZERO, Vector2.ONE) if at is Vector2 and at.is_finite() else Vector2(0.5, 0.5)}
		if s.get("man") is Dictionary:
			var m: Dictionary = s.man
			var state := str(m.get("state", "fine"))
			if not state in STATES:
				state = "fine"
			one.man = {id = m.get("id"), name = look.plain(m.get("name", ""), 40), job = str(m.get("job", "rifleman")), state = state,
				can_leave = alone and bool(m.get("can_leave", false)) and state in ["fine", "wounded"],
				can_stay = bool(m.get("can_stay", false)) and state == "leaving", why = look.plain(look.say(str(m.get("why", ""))), 160)}
			if one.man.why == "" and not one.man.can_leave:
				one.man.why = look.say("why.climbing" if state == "entering" else "why.dead" if state == "dead" else "why.leaving" if state == "leaving" else "why.not_now") if alone else made.exits.why
			if one.man.name == "":
				one.man.name = look.say("job." + one.man.job)
		made.seats.append(one)
	var given: Variant = v.get("riders")
	if given is Array and given.size() == 2:
		made.riders = [int(given[0]), int(given[1])]
	else:
		var riders: Array = made.seats.filter(func(s: Dictionary) -> bool: return s.part != "crew")
		made.riders = [riders.filter(func(s: Dictionary) -> bool: return s.man != null).size() + made.more, riders.size()]
	return made


# --- What is there -----------------------------------------------------------------------------------------

## The seats of a layer, as [index, seat]. The crew belongs to the inside. Without a second picture there is only one layer.
func _of(which: String, v := view) -> Array:
	var out := []
	var all: Array = v.get("seats", [])
	if v.get("picture_top") == null:
		return all.duplicate().map(func(s: Dictionary) -> Array: return [all.find(s), s]) if which == "inside" else []
	for i in all.size():
		if (all[i].part == "top") == (which == "top"):
			out.append([i, all[i]])
	return out


## Those with a man, in the order of the list: the crew comes last, because it stays aboard.
func _men(which: String, v := view) -> Array:
	var all := _of(which, v).filter(func(s: Array) -> bool: return s[1].man != null)
	return all.filter(func(s: Array) -> bool: return s[1].part != "crew") + all.filter(func(s: Array) -> bool: return s[1].part == "crew")


func _riders(which: String, only_men: bool, v := view) -> int:
	return _of(which, v).filter(func(s: Array) -> bool: return s[1].part != "crew" and (s[1].man != null or not only_men)).size()


## The vehicles that are selected in the game, in its order.
func _selected() -> Array:
	return view.fleet.filter(func(v: Dictionary) -> bool: return v.chosen)


## Nothing is selected, so there is only the list.
func _is_alone() -> bool:
	return is_same(view.get("id"), 0) and view.seats.is_empty()


# --- Building ----------------------------------------------------------------------------------------------

func _build() -> void:
	_rows.clear()
	_pane = look.Pane.new()
	_pane.look = look
	var empty := StyleBoxEmpty.new()
	empty.set_content_margin_all(PADDING)
	_pane.add_theme_stylebox_override("panel", empty)
	_pane.mouse_filter = Control.MOUSE_FILTER_STOP
	# A click beside a button and the wheel belong to the window, not to the battle behind it.
	_pane.gui_input.connect(func(e: InputEvent) -> void:
		if e is InputEventMouseButton:
			_pane.accept_event())
	add_child(_pane)
	var all: VBoxContainer = look.column(look.px(8))
	_pane.add_child(all)
	_head = _build_head()
	all.add_child(_head)
	_bar = _build_bar()
	all.add_child(_bar)
	_drawing = _parts.drawing.new()
	_drawing.look = look
	_drawing.signs = signs
	_drawing.pressed.connect(_pick)
	_drawing.pointed.connect(func(seat: int) -> void: _point(seat))
	all.add_child(_drawing)
	# With large text a sentence needs two lines. Both are kept free, so that nothing jumps while the mouse moves.
	var lines := 1 if look.big <= 1.0 else 2
	_info = look.paragraph("", lines, 13, look.SOFT, 480)
	_info.custom_minimum_size.y = ceilf(look.font(480).get_height(look.px(13))) * lines + (lines - 1) * 3.0
	_info.clip_text = true
	all.add_child(_info)
	_note = PanelContainer.new()
	var back: StyleBoxFlat = look.box(Color(look.WARN, 0.1), 12, 7)
	back.border_width_left = 3
	back.border_color = look.WARN
	_note.add_theme_stylebox_override("panel", back)
	_note.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_note_text = look.paragraph("", 3, 13, look.INK, 480)
	_note.add_child(_note_text)
	all.add_child(_note)
	# How high a text that wraps is, it only knows once it has its width.
	_note.minimum_size_changed.connect(func() -> void: _fit.call_deferred())
	_bar.minimum_size_changed.connect(func() -> void: _fit.call_deferred())
	_scroll = ScrollContainer.new()
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	all.add_child(_scroll)
	var list: VBoxContainer = look.column()
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_scroll.add_child(list)
	_grid = GridContainer.new()
	_grid.columns = 2 if look.big <= 1.2 else 1
	_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_grid.add_theme_constant_override("h_separation", 6)
	_grid.add_theme_constant_override("v_separation", 5)
	_grid.mouse_filter = Control.MOUSE_FILTER_IGNORE
	list.add_child(_grid)
	_none = look.label("", 13, look.FAINT, 480)
	list.add_child(_none)
	_outside = look.row(8)
	_outside_text = look.label("", 13, look.SOFT, 480)
	_outside_text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_outside.add_child(_outside_text)
	_back_in = look.button("", false, 13)
	_wide_as_its_words(_back_in)
	_back_in.pressed.connect(func() -> void:
		said.emit({do = "back_in", men = view.out.filter(func(m: Dictionary) -> bool: return m.state == "out").map(func(m: Dictionary) -> Variant: return m.id)}))
	_outside.add_child(_back_in)
	all.add_child(_outside)
	var foot: HBoxContainer = look.row(6)
	_foot = foot
	all.add_child(foot)
	_clear = look.button("")
	_clear.pressed.connect(func() -> void:
		picked.clear()
		_refresh())
	foot.add_child(_clear)
	_land = look.button("")
	_land.pressed.connect(func() -> void: said.emit({do = "land"}))
	foot.add_child(_land)
	_main = look.button("", true, 15)
	_main.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_main.pressed.connect(_send)
	foot.add_child(_main)
	for b: Button in [_land, _main]:
		b.mouse_entered.connect(func() -> void: _tell({button = b}))
		b.mouse_exited.connect(func() -> void: _tell({}))
	for b: Button in [_clear, _land, _main]:
		b.custom_minimum_size.y = look.px(38)
	_build_fleet()
	_build_tip()


func _build_head() -> Control:
	var head: HBoxContainer = look.row(look.px(6))
	head.mouse_filter = Control.MOUSE_FILTER_STOP
	head.mouse_default_cursor_shape = Control.CURSOR_MOVE
	head.gui_input.connect(_drag)
	_title = look.label("", 18, look.INK, 680)
	_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(_title)
	_number = look.label("", 18, look.INK, 680)
	_number.text_overrun_behavior = TextServer.OVERRUN_NO_TRIMMING
	_number.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(_number)
	_tabs = look.row(4)
	head.add_child(_tabs)
	_count = look.label("", 14, look.SOFT, 560)
	_count.text_overrun_behavior = TextServer.OVERRUN_NO_TRIMMING
	head.add_child(_count)
	_less = _small("less", func() -> void:
		short = not short
		said.emit(_shape())
		_refresh())
	head.add_child(_less)
	var end := _small("close", func() -> void: said.emit({do = "close"}))
	end.accessibility_name = look.say("head.close")
	head.add_child(end)
	return head


## With a number behind it, the name is as wide as its words, or as what the others leave.
func _fit_title() -> void:
	if _head == null or not _number.visible:
		_title.custom_minimum_size.x = 0.0
		return
	var others := 0.0
	for c: Control in _head.get_children():
		if c != _title and c.visible:
			others += c.get_combined_minimum_size().x + look.px(6)
	var wide: float = _title.get_theme_font("font").get_string_size(_title.text, HORIZONTAL_ALIGNMENT_LEFT, -1, look.px(18)).x + 1.0
	_title.custom_minimum_size.x = clampf(ceilf(wide), 0.0, maxf(_pane.custom_minimum_size.x - PADDING * 2.0 - others, 0.0))


func _wide_as_its_words(b: Button) -> void:
	b.clip_text = false
	b.text_overrun_behavior = TextServer.OVERRUN_NO_TRIMMING


func _small(kind: String, press: Callable) -> Button:
	var made: Button = look.sign_button(signs, kind)
	made.pressed.connect(press)
	return made


## Which of the selected vehicles this is, with the way to the others, and the way to all of them.
func _build_bar() -> HFlowContainer:
	var bar := HFlowContainer.new()
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bar.add_theme_constant_override("h_separation", look.px(8))
	bar.add_theme_constant_override("v_separation", look.px(6))
	_steps = look.row(look.px(6))
	bar.add_child(_steps)
	for by: int in [-1, 1]:
		var b := _small("back" if by < 0 else "next", _next_vehicle.bind(by))
		b.accessibility_name = look.say("fleet.back" if by < 0 else "fleet.next")
		_steps.add_child(b)
	_index = look.label("", 14, look.INK, 560)
	_index.text_overrun_behavior = TextServer.OVERRUN_NO_TRIMMING
	_index.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_steps.add_child(_index)
	_steps.move_child(_index, 1)
	bar.add_child(_build_flag())
	_all_button = look.button("", false, 13)
	_wide_as_its_words(_all_button)
	_all_button.custom_minimum_size.y = look.px(28)
	_all_button.size_flags_horizontal = Control.SIZE_EXPAND | Control.SIZE_SHRINK_END
	_all_button.pressed.connect(func() -> void: _open_list(not listed))
	bar.add_child(_all_button)
	return bar


## Says that nobody gets out alone here. It can't be pressed, so it has no fill, and the mouse on it brings the reason.
func _build_flag() -> Control:
	_flag = PanelContainer.new()
	_flag.mouse_filter = Control.MOUSE_FILTER_STOP
	_flag.custom_minimum_size.y = look.px(28)
	var back: StyleBoxFlat = look.box(Color.TRANSPARENT, 8, 3)
	back.set_border_width_all(1)
	back.border_color = look.SOFT
	_flag.add_theme_stylebox_override("panel", back)
	var line: HBoxContainer = look.row(look.px(6))
	_flag_sign = signs.Sign.new()
	_flag_sign.signs = signs
	_flag_sign.colour = look.INK
	_flag_sign.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_flag_sign.custom_minimum_size = Vector2.ONE * look.px(16)
	line.add_child(_flag_sign)
	_flag_text = look.label("", 13, look.INK, 560)
	_flag_text.text_overrun_behavior = TextServer.OVERRUN_NO_TRIMMING
	line.add_child(_flag_text)
	_flag.add_child(line)
	_flag.mouse_entered.connect(func() -> void: _tell({flag = true}))
	_flag.mouse_exited.connect(func() -> void: _tell({}))
	return _flag


func _build_tip() -> void:
	_tip = PanelContainer.new()
	_tip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_tip.visible = false
	var back: StyleBoxFlat = look.box(Color(look.GLASS, 1.0).lightened(0.07), 10, 6)
	back.set_border_width_all(1)
	back.border_color = look.SOFT
	_tip.add_theme_stylebox_override("panel", back)
	_tip_text = look.label("", 13, look.INK, 480)
	_tip_text.text_overrun_behavior = TextServer.OVERRUN_NO_TRIMMING
	_tip.add_child(_tip_text)
	add_child(_tip)


func _build_fleet() -> void:
	_fleet = _parts.fleet.new()
	_fleet.set_up(look, signs)
	_fleet.by_men = by_men
	_fleet.chosen.connect(_go_to)
	_fleet.pointed.connect(func(id: Variant) -> void: _tell({vehicle = id} if id != null else {}))
	_fleet.dragged.connect(func(e: InputEvent) -> void:
		if _is_alone():
			_drag(e))
	_fleet.closed.connect(func() -> void:
		if _is_alone(): said.emit({do = "close"})
		else: _open_list(false))
	_fleet.sorted.connect(func(men: bool) -> void:
		by_men = men
		said.emit(_shape()))
	add_child(_fleet)


# --- Showing -----------------------------------------------------------------------------------------------

func _refresh() -> void:
	if view.is_empty():
		return
	if _pane == null:
		_build()
	_show_fleet()
	_pane.visible = not _is_alone()
	if _is_alone():
		_fit()
		_show_tip()
		return
	var here := _of(layer)
	var men := _men(layer)
	var split: PackedStringArray = look.name_and_number(view.name)
	_title.text = split[0]
	_number.text = split[1]
	_number.visible = split[1] != ""
	_title.size_flags_horizontal = Control.SIZE_FILL if _number.visible else Control.SIZE_EXPAND_FILL
	_fill_tabs()
	_fit_title()
	_drawing.picked = picked
	_drawing.by_keys = has_keys and not _in_list
	_drawing.at = _at
	_drawing.fill(view.picture_top if layer == "top" and view.picture_top != null else view.picture, here)
	# A vehicle without seats says so at its head, and once is enough.
	_note.visible = view.note != "" and not (view.seats.is_empty() and view.note == look.say("note.unmanned"))
	_note_text.text = view.note
	_less.get_meta("sign").kind = "more" if short else "less"
	_less.accessibility_name = look.say("head.more" if short else "head.less")
	_fill_rows(men)
	_none.visible = men.is_empty() or view.more > 0
	_none.text = look.say("list.more", {count = view.more}) if view.more > 0 else look.say("list.nobody")
	_scroll.visible = not short and not view.seats.is_empty()
	var some := not picked.is_empty()
	_clear.visible = some
	_clear.text = look.say("foot.clear")
	_clear.custom_minimum_size.x = look.px(110)
	_land.visible = view.can_land and not some
	_land.text = look.say("foot.land")
	_land.custom_minimum_size.x = look.px(110)
	var aboard: int = view.riders[0]
	_main.disabled = not some and (aboard == 0 or view.everyone != "")
	_main.text = look.say(view.everyone_says if view.everyone_says != "" else "foot.everyone") if not some \
			else look.say("foot.one", {name = _name_of(picked.keys()[0])}) if picked.size() == 1 else look.say("foot.some", {count = picked.size()})
	_outside.visible = not view.out.is_empty()
	if _outside.visible:
		var names := ", ".join(view.out.map(func(m: Dictionary) -> String: return m.name))
		var waiting: bool = view.out.any(func(m: Dictionary) -> bool: return m.state == "out")
		_outside_text.text = look.say("outside.out" if waiting else "outside.coming", {names = names})
		_back_in.visible = waiting
		_back_in.text = look.say("outside.back_in")
	_say_info()
	_main.visible = view.riders[1] > 0 or some
	_foot.visible = _main.visible
	_fit()
	_show_tip()


func _shape() -> Dictionary:
	return {do = "shape", short = short, list = listed, by_men = by_men}


func _show_fleet() -> void:
	var selected := _selected()
	var how: String = view.exits.how
	_flag.visible = how != "each" and view.riders[1] > 0
	if _flag.visible:
		_flag_sign.kind = {together = "together", nobody = "stays", unknown = "unsure"}[how]
		_flag_text.text = look.say("exits." + how)
	_bar.visible = view.fleet.size() > 1 or _flag.visible
	_all_button.visible = view.fleet.size() > 1
	_steps.visible = selected.size() > 1
	var n := _place_among(selected)
	_index.text = look.say("fleet.index", {at = n + 1, count = selected.size()}) if n >= 0 else look.say("fleet.selected", {count = selected.size()})
	_all_button.text = look.say("fleet.hide" if listed else "fleet.all", {count = view.fleet.size()})
	if has_keys:
		_index.text += "  [V]"
		_all_button.text += "  [L]"
	_fleet.visible = _is_alone() or (listed and view.fleet.size() > 1)
	if not _fleet.visible:
		_in_list = false
	_fleet.at = _fleet.at if _in_list else null
	_fleet.fill(view.fleet, view.id)


func _place_among(vehicles: Array) -> int:
	for i in vehicles.size():
		if is_same(vehicles[i].id, view.id):
			return i
	return -1


func _next_vehicle(by: int) -> void:
	var selected := _selected()
	if selected.size() > 1 or (selected.size() == 1 and _place_among(selected) < 0):
		var n := _place_among(selected)
		_go_to(selected[posmod(n + by, selected.size()) if n >= 0 else 0].id)


func _open_list(open: bool) -> void:
	listed = open
	said.emit(_shape())
	_refresh()
	if open:
		_fleet.show_it()


## Another vehicle. One that is selected is only shown, any other is selected in the game first. The next view brings it.
func _go_to(id: Variant) -> void:
	var over := _is_over
	for v in view.fleet:
		if is_same(v.id, id) and not is_same(id, view.id):
			said.emit({do = "show" if v.chosen else "choose", id = id})
	if over:
		_open_list(false)


func _name_of(id: Variant) -> String:
	for s in view.seats:
		if s.man != null and is_same(s.man.id, id):
			return s.man.name
	return ""


func _fill_tabs() -> void:
	var both := not _of("inside").is_empty() and not _of("top").is_empty()
	_count.visible = not both
	_count.text = look.say("head.count" if view.riders[1] > 0 else "head.unmanned" if view.seats.is_empty() else "head.crew", {men = view.riders[0], seats = view.riders[1]})
	_tabs.visible = both
	if not both:
		return
	if _tabs.get_child_count() == 0:
		for which: String in ["inside", "top"]:
			var b: Button = look.button("", false, 13)
			_wide_as_its_words(b)
			b.custom_minimum_size.y = look.px(28)
			b.set_meta("which", which)
			b.pressed.connect(turn_to.bind(which))
			_tabs.add_child(b)
	for b: Button in _tabs.get_children():
		var which: String = b.get_meta("which")
		var on := which == layer
		b.text = look.say("layer." + (which if _riders(which, false) > 0 else "crew"), {men = _riders(which, true), seats = _riders(which, false)})
		look.tab(b, on)


func turn_to(which: String) -> void:
	if which == layer or _of(which).is_empty():
		return
	layer = which
	_at = -1
	_refresh()


func _fill_rows(men: Array) -> void:
	var there := {}
	for s in men:
		there[s[0]] = true
	for i in _rows.keys():
		if not there.has(i):
			_rows[i].queue_free()
			_grid.remove_child(_rows[i])
			_rows.erase(i)
	for n in men.size():
		var i: int = men[n][0]
		if not _rows.has(i):
			var made: Button = _parts.seat_row.new()
			made.set_up(look, signs)
			made.picked.connect(_pick.bind(i))
			made.out.connect(func() -> void:
				if i < view.seats.size() and view.seats[i].man != null:
					said.emit({do = "out", men = [view.seats[i].man.id]}))
			made.stay.connect(func() -> void:
				if i < view.seats.size() and view.seats[i].man != null:
					said.emit({do = "stay", men = [view.seats[i].man.id]}))
			made.pointed.connect(func(yes: bool) -> void: _point(i if yes else -1, true))
			_grid.add_child(made)
			_rows[i] = made
		if _rows[i].get_index() != n:
			_grid.move_child(_rows[i], n)
		_rows[i].fill(men[n][1], picked.has(men[n][1].man.id), i == _at, has_keys and not _in_list)


## The line below the picture: about the man at whom the mouse or the keys are, or else what can be done.
func _say_info() -> void:
	var tone: Color = look.SOFT
	if view.seats.is_empty():
		_info.text = ""
	elif _at >= 0:
		var s: Dictionary = view.seats[_at]
		if s.man == null:
			_info.text = s.place + "  ·  " + s.why if s.why != "" else look.say("info.free", {place = s.place})
		else:
			var text: String = look.say("info.man", {name = s.man.name, job = look.say("job." + s.man.job), place = s.place})
			if s.man.state != "fine":
				text += "  ·  " + look.say("state." + s.man.state)
			if has_keys and s.man.why != "" and not s.man.can_leave:
				text = s.man.name + "  ·  " + s.man.why
			_info.text = text
			tone = look.INK
	elif has_keys:
		_info.text = look.say("info.keys")
	else:
		_info.text = look.say("info.how") if _of(layer).any(func(s: Array) -> bool: return s[1].man != null and s[1].man.can_leave) else view.everyone if view.everyone != "" and view.riders[0] > 0 else look.say("info.nobody")
	_info.add_theme_color_override("font_color", tone)


# --- Size and place ----------------------------------------------------------------------------------------

func _fit() -> void:
	if _pane == null or view.is_empty():
		return
	var room := size - Vector2(16, 16)
	var wide := minf(WIDTH * clampf(look.big, 1.0, 1.2), room.x)
	_pane.custom_minimum_size.x = wide
	_fit_title()
	var inner := wide - PADDING * 2.0
	var picture := inner * 0.5
	var rows := ceili(maxi(_rows.size(), 1) / float(_grid.columns))
	var list: float = rows * (look.px(32) + 5.0) - 5.0
	# What has to be there in any case: head, line, note and foot.
	_info.visible = not view.seats.is_empty()
	var rest: float = PADDING * 2.0 + look.px(8) * 3.0
	for w: Control in [_head, _bar, _info, _note, _outside, _foot]:
		if w.visible:
			rest += w.get_combined_minimum_size().y + look.px(8)
	var left: float = room.y - rest
	if not _scroll.visible:
		list = 0.0
	elif _none.visible:
		list = (0.0 if _rows.is_empty() else list + 4.0) + _none.get_combined_minimum_size().y
	if picture + list > left:
		# First the list scrolls, down to three rows, then the picture gets smaller.
		var row_high: float = look.px(32) + 5.0
		var least := minf(list, 3.0 * row_high - 5.0)
		# On a small screen with large text the line about a man goes, because the reason stands beside the mouse as well.
		if left - least < 90.0 and _info.visible:
			_info.visible = false
			left += _info.get_combined_minimum_size().y + look.px(8)
			least = minf(list, clampf(left - 90.0, 2.0 * row_high - 5.0, least))
		list = maxf(least, left - picture)
		picture = clampf(left - list, 90.0, picture)
	_drawing.custom_minimum_size = Vector2(inner, picture)
	_note_text.custom_minimum_size.x = inner - 27.0
	_scroll.custom_minimum_size.y = maxf(list, 0.0)
	_pane.reset_size()
	_put()


func _put() -> void:
	if _pane == null or view.is_empty():
		return
	var narrow := minf(316.0 * clampf(look.big, 1.0, 1.4), size.x - 16.0)
	var alone := _is_alone()
	var high := _pane.get_combined_minimum_size() if not alone else Vector2(narrow, clampf(_fleet.wish(), 0.0, size.y - 16.0))
	var foot := Vector2(size.x - keep.x - high.x if right else keep.x, size.y - keep.y) if not corner.is_finite() else corner * size
	var lead := _lead()
	lead.size = high
	lead.position = (foot - Vector2(0, high.y)).clamp(Vector2(8, 8), (size - high - Vector2(8, 8)).max(Vector2(8, 8))).round()
	_is_over = false
	if alone or not _fleet.visible:
		return
	# The list stands beside the window, with its foot on the same line: away from the edge the window belongs to if there is
	# room, otherwise on the other side. On a small screen it lies on the window, and goes once a vehicle was pressed.
	var after := _pane.position.x + high.x + 6.0
	var before := _pane.position.x - narrow - 6.0
	var fits := [after + narrow <= size.x - 8.0, before >= 8.0]
	_is_over = not fits[0] and not fits[1]
	var tall := clampf(_fleet.wish(), minf(high.y, 200.0), high.y if _is_over else maxf(high.y, minf(420.0 * look.big, size.y - 16.0)))
	if _is_over:
		narrow = high.x
		tall = high.y
	_fleet.size = Vector2(narrow, tall)
	var x: float = _pane.position.x if _is_over else after if fits[0] and not (right and fits[1]) else before
	_fleet.position = Vector2(x, maxf(_pane.position.y + high.y - tall, 8.0)).round()


## What the player drags: the window, or the list while that is alone.
func _lead() -> Control:
	return _fleet if _is_alone() else _pane


func _drag(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.double_click:
			corner = Vector2.INF
			_put()
		_held = get_global_mouse_position() - _lead().position if event.pressed and not event.double_click else Vector2.INF
		if not event.pressed:
			said.emit({do = "moved", corner = corner})
	elif event is InputEventMouseMotion and _held.is_finite():
		var to := get_global_mouse_position() - _held
		to = to.clamp(Vector2(8, 8), (size - _lead().size - Vector2(8, 8)).max(Vector2(8, 8)))
		corner = (to + Vector2(0, _lead().size.y)) / size
		_put()


# --- What the player does ----------------------------------------------------------------------------------

func _point(seat: int, on_row := false) -> void:
	_tell({seat = seat, on_row = on_row} if seat >= 0 else {})
	if seat == _at or (seat < 0 and has_keys):
		return
	_at = seat
	_mark()


## The reason beside the mouse. It comes at once and goes with the mouse.
func _tell(what: Dictionary) -> void:
	_tip_on = what
	_show_tip()


## What the big button does while nobody is picked: it never takes the crew along.
func _who_goes() -> String:
	if not picked.is_empty():
		return ""
	if _main.disabled:
		return view.everyone
	var count: int = view.more + view.seats.filter(func(s: Dictionary) -> bool: return s.part != "crew" and s.man != null and s.man.state in ["fine", "wounded"]).size()
	return look.say("foot.goes_one" if count == 1 else "foot.goes", {count = count})


## Rows find their places after a change, and lists scroll under the mouse. So the reason follows what it is about.
func _process(_delta: float) -> void:
	if _tip != null and _tip.visible:
		_show_tip()


func _show_tip() -> void:
	if _tip == null:
		return
	var text := ""
	var on := Rect2()
	if view.is_empty():
		_tip_on = {}
	if _tip_on.has("flag") and _flag.is_visible_in_tree():
		text = view.exits.why
		on = _flag.get_global_rect()
	elif _tip_on.has("button") and _tip_on.button.is_visible_in_tree():
		text = look.say("foot.land_says") if _tip_on.button == _land else _who_goes()
		on = _tip_on.button.get_global_rect()
	elif _tip_on.has("vehicle") and _fleet.visible:
		for v in view.fleet:
			if is_same(v.id, _tip_on.vehicle):
				var lines: Array = ([look.say("exits.together")] if v.together else []) + ([look.say("fleet.is_selected")] if v.chosen else [])
				text = "\n".join(lines)
		on = _fleet.rect_of(_tip_on.vehicle)
	elif _tip_on.has("seat") and _pane.visible and _tip_on.seat < view.seats.size():
		var seat: Dictionary = view.seats[_tip_on.seat]
		text = seat.why if seat.man == null else "" if seat.man.can_leave or seat.man.can_stay else seat.man.why
		if _tip_on.on_row and _rows.has(_tip_on.seat) and _scroll.get_global_rect().intersects(_rows[_tip_on.seat].get_global_rect()):
			on = _rows[_tip_on.seat].get_global_rect()
		else:
			on = Rect2(_drawing.global_position + _drawing.spot_of(_tip_on.seat), Vector2.ZERO).grow(_drawing._side * 0.5)
	_tip.visible = text != ""
	if text == "":
		return
	_tip_text.text = text
	# One line, unless that is too long for the screen or for the eye.
	_tip_text.autowrap_mode = TextServer.AUTOWRAP_OFF
	_tip_text.custom_minimum_size = Vector2.ZERO
	var widest := minf(look.px(360), size.x - 40.0)
	if _tip_text.get_minimum_size().x > widest:
		_tip_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_tip_text.custom_minimum_size.x = widest
		_tip_text.size.x = widest
		_tip_text.custom_minimum_size.y = _tip_text.get_line_count() * (_tip_text.get_line_height() + 3.0)
	var high := _tip.get_combined_minimum_size()
	_tip.size = high
	# Above what it is about, at the end where the exits are. Below, where there is no room.
	var to := Vector2(on.end.x - high.x if _tip_on.has("seat") and _tip_on.on_row else on.get_center().x - high.x * 0.5, on.position.y - high.y - 5.0)
	if to.y < 4.0:
		to.y = on.end.y + 5.0
	_tip.position = to.clamp(Vector2(4, 4), (size - high - Vector2(4, 4)).max(Vector2(4, 4))).round()


## Only what depends on where the mouse or the keys are, so that moving the mouse builds nothing.
func _mark() -> void:
	if view.is_empty() or _is_alone(): # No seats, and the rows are still those of the vehicle before.
		return
	_drawing.by_keys = has_keys and not _in_list
	_drawing.at = _at
	_drawing.queue_redraw()
	for i in _rows:
		var man: Dictionary = view.seats[i].man
		_rows[i].fill(view.seats[i], picked.has(man.id), i == _at, has_keys and not _in_list)
	_say_info()
	if has_keys and not _in_list:
		_tell({seat = _at, on_row = true} if _at >= 0 and not _info.visible else {})
	if has_keys and _rows.has(_at):
		_scroll.ensure_control_visible(_rows[_at])


func _pick(seat: int) -> void:
	if seat < 0 or seat >= view.seats.size() or view.seats[seat].man == null or not view.seats[seat].man.can_leave:
		return
	var id: Variant = view.seats[seat].man.id
	if picked.has(id):
		picked.erase(id)
	else:
		picked[id] = true
	_refresh()


func _send() -> void:
	if not picked.is_empty():
		said.emit({do = "out", men = picked.keys()})
		picked.clear()
		_refresh()
	elif not _main.disabled:
		said.emit({do = "everyone_out"})


# --- Without a mouse ---------------------------------------------------------------------------------------

## From now on Tab, the arrows, Space and Enter belong to the window, until Escape or a click elsewhere.
func take_keys() -> void:
	if not visible or has_keys:
		return
	has_keys = true
	_rest.focus_mode = Control.FOCUS_ALL
	_rest.grab_focus()
	said.emit({do = "keys", on = true})
	if _is_alone():
		_enter_list()
	else:
		_step(1 if _at < 0 else 0)
		_show_fleet()


func give_keys_back() -> void:
	if not has_keys:
		return
	has_keys = false
	_in_list = false
	_at = -1
	_rest.release_focus()
	_rest.focus_mode = Control.FOCUS_NONE
	said.emit({do = "keys", on = false})
	if _pane != null and not view.is_empty():
		_show_fleet()
		_mark()


func _enter_list() -> void:
	_in_list = true
	if not listed and not _is_alone():
		_open_list(true)
	_fleet.step(0)
	if not _is_alone():
		_mark()


func _step(by: int) -> void:
	var men := _men(layer).map(func(s: Array) -> int: return s[0])
	if men.is_empty():
		_at = -1
	else:
		var now := men.find(_at)
		_at = men[0 if now < 0 else posmod(now + by, men.size())]
	_mark()


## Up and down in the list, where that has two columns.
func _line(by: int) -> void:
	var men := _men(layer).map(func(s: Array) -> int: return s[0])
	var to: int = men.find(_at) + by * _grid.columns
	if to >= 0 and to < men.size():
		_at = men[to]
		_mark()


func _input(event: InputEvent) -> void:
	if not has_keys or not visible:
		return
	if event is InputEventMouseButton and event.pressed and not covers(event.position):
		give_keys_back()
		return
	if not event is InputEventKey or event.ctrl_pressed or event.alt_pressed or event.meta_pressed:
		return
	var ours := true
	var down: bool = event.pressed
	if _in_list or _is_alone():
		_input_list(event)
		get_viewport().set_input_as_handled()
		return
	match event.keycode:
		KEY_TAB:
			if down: _step(-1 if event.shift_pressed else 1)
		KEY_RIGHT:
			if down: _step(1)
		KEY_LEFT:
			if down: _step(-1)
		KEY_DOWN:
			if down: _line(1)
		KEY_UP:
			if down: _line(-1)
		KEY_SPACE:
			if down and not event.echo: _pick(_at)
		KEY_ENTER, KEY_KP_ENTER:
			if down and not event.echo:
				if event.shift_pressed:
					picked.clear()
				elif picked.is_empty() and _at >= 0 and view.seats[_at].man != null and view.seats[_at].man.can_leave:
					picked[view.seats[_at].man.id] = true
				_send()
		KEY_PAGEUP, KEY_PAGEDOWN:
			if down and not event.echo:
				turn_to("top" if layer == "inside" else "inside")
				_step(1)
		KEY_V:
			if down and not event.echo: _next_vehicle(-1 if event.shift_pressed else 1)
		KEY_L:
			if down and not event.echo and view.fleet.size() > 1: _enter_list()
		KEY_ESCAPE:
			if down and not event.echo: give_keys_back()
		_:
			ours = false
	if ours:
		get_viewport().set_input_as_handled()


## The keys while they are in the list of vehicles.
func _input_list(event: InputEventKey) -> void:
	if not event.pressed:
		return
	match event.keycode:
		KEY_DOWN, KEY_RIGHT:
			_fleet.step(1)
		KEY_UP, KEY_LEFT:
			_fleet.step(-1)
		KEY_TAB:
			_fleet.step(-1 if event.shift_pressed else 1)
		KEY_ENTER, KEY_KP_ENTER, KEY_SPACE:
			if not event.echo and _fleet.at != null:
				_go_to(_fleet.at)
		KEY_ESCAPE, KEY_L:
			if event.echo:
				return
			if _is_alone():
				give_keys_back()
			else:
				_in_list = false
				_open_list(false)
