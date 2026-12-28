extends Node
## Presses through the window without the game and without a picture:
##   godot --headless --path dev/window -- --try

var HERE: GDScript = load("res://main.gd")
var root: Window

var window: Control
var heard := []
var bad := 0
var done := 0


func _ready() -> void:
	root = get_window()
	_run.call_deferred()


func ok(yes: bool, what: String) -> void:
	done += 1
	bad += int(not yes)
	print("%s %s" % ["ok  " if yes else "BAD ", what])


func last() -> Dictionary:
	return heard.back() if not heard.is_empty() else {}


func click(at: Vector2) -> void:
	for down in [true, false]:
		var e := InputEventMouseButton.new()
		e.button_index = MOUSE_BUTTON_LEFT
		e.pressed = down
		e.position = at
		e.global_position = at
		root.push_input(e, true)


func key(code: Key, shift := false) -> void:
	var e := InputEventKey.new()
	e.keycode = code
	e.pressed = true
	e.shift_pressed = shift
	root.push_input(e, true)


func middle(c: Control) -> Vector2:
	return c.get_global_rect().get_center()


func wait() -> void:
	for i in 3:
		await get_tree().process_frame


func _run() -> void:
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	root.size = Vector2i(1600, 900)
	window = HERE.make()
	root.add_child(window)
	window.follow({calm = true})
	window.said.connect(func(m: Dictionary) -> void: heard.append(m))
	var all: Dictionary = HERE.vehicles()
	window.show_vehicle(all.pickup)
	await wait()

	click(middle(window._main))
	ok(last() == {do = "everyone_out"}, "the big button lets everybody out")
	click(middle(window._rows[3]._out))
	ok(last() == {do = "out", men = [3]}, "the arrow in a row lets one man out")
	click(window._drawing.global_position + window._drawing.spot_of(0))
	click(middle(window._rows[4]._name))
	await wait()
	ok(window.picked.keys() == [0, 4], "a click on the drawing and one on a row pick men")
	click(middle(window._main))
	ok(last() == {do = "out", men = [0, 4]}, "the big button lets out those who are picked")
	ok(window.picked.is_empty(), "afterwards nobody is picked")
	click(middle(window._back_in))
	ok(last() == {do = "back_in", men = [9, 11]}, "Back in calls those who got out")

	var rows: Dictionary = window._rows.duplicate()
	window.show_vehicle(all.pickup.duplicate(true))
	ok(rows == window._rows, "the same view again builds nothing")
	window._pick(2)
	var fewer: Dictionary = all.pickup.duplicate(true)
	fewer.seats[2].man = null
	window.show_vehicle(fewer)
	await wait()
	ok(window.picked.is_empty() and not window._rows.has(2) and window._rows[5] == rows[5], "who is gone isn't picked, and the others keep their rows")

	window.show_vehicle(all.truck)
	await wait()
	window._pick(12)
	window._pick(5)
	ok(window.picked.is_empty(), "the crew and the dead can't be picked")
	click(middle(window._rows[4]._out))
	ok(last() == {do = "stay", men = [4]}, "who is about to leave can be kept aboard")
	window._point(12)
	ok("stays" in window._tip_text.text and window._tip.visible and "Driver" in window._info.text, "pointing at the driver says why he stays")
	window._point(0)
	ok(not window._tip.visible, "whoever can get out needs no reason")
	window._point(-1)

	window.show_vehicle(all.carrier)
	await wait()
	ok(window._tabs.visible and window._rows.size() == 8, "inside: six men and two of the crew")
	window._pick(0)
	click(middle(window._tabs.get_child(1)))
	await wait()
	ok(window.layer == "top" and window._rows.size() == 5, "the second button shows the roof")
	window._pick(10)
	click(middle(window._main))
	ok(last() == {do = "out", men = [0, 8]}, "men picked inside and on top get out together")

	window.show_vehicle(all.helicopter)
	await wait()
	click(middle(window._rows[0]._out))
	ok(last().do == "out" and last().men == [0, 8], "no single man leaves a helicopter in the air")
	click(middle(window._land))
	ok(last() == {do = "land"}, "Land")
	window.show_vehicle(all.tank)
	await wait()
	ok(not window._main.visible, "a vehicle with only a crew has no big button")

	# Keys
	window.show_vehicle(all.pickup)
	key(KEY_SPACE)
	ok(window.picked.is_empty(), "without being asked the window takes no key")
	window.take_keys()
	ok(root.gui_get_focus_owner() is LineEdit, "while the keys are the window's, the game thinks that somebody writes")
	key(KEY_TAB)
	key(KEY_SPACE)
	key(KEY_DOWN)
	key(KEY_SPACE)
	key(KEY_ENTER)
	ok(last() == {do = "out", men = [1, 3]}, "Tab, Space, arrow and Enter")
	key(KEY_TAB, true)
	key(KEY_ENTER)
	ok(last() == {do = "out", men = [2]}, "Enter lets out the man one is at")
	key(KEY_ENTER, true)
	ok(last() == {do = "everyone_out"}, "Shift and Enter let everybody out")
	key(KEY_ESCAPE)
	ok(not window.has_keys and root.gui_get_focus_owner() == null and last() == {do = "keys", on = false}, "Escape gives the keys back")
	window.take_keys()
	click(Vector2(1500, 100))
	ok(not window.has_keys, "so does a click beside the window")

	window.show_vehicle(all.drone)
	await wait()
	ok(window._count.text == "Unmanned" and not window._info.visible and not window._note.visible and not window._none.is_visible_in_tree() and not window._main.visible, "a vehicle without seats says so once")
	window.show_vehicle(all.deck)
	await wait()
	ok(window.layer == "top" and window._rows.size() == 4 and window._tabs.get_child(0).text == "Crew", "riders only on top: the window begins there, below is only the crew")
	var empty_deck: Dictionary = all.deck.duplicate(true)
	empty_deck.id = 88
	for s in empty_deck.seats:
		if s.part == "top":
			s.man = null
	window.show_vehicle(all.pickup)
	window.show_vehicle(empty_deck)
	ok(window.layer == "top", "also when nobody sits there")
	var early: Dictionary = all.deck.duplicate(true)
	early.id = 89
	early.picture = null
	early.picture_top = null
	window.show_vehicle(early)
	early = early.duplicate(true)
	early.picture = all.deck.picture
	early.picture_top = all.deck.picture_top
	window.show_vehicle(early)
	ok(window.layer == "top", "and when the pictures come later than the men")

	# Everybody or nobody
	window.show_vehicle(all.together)
	await wait()
	ok(window._flag.visible and window._flag_text.text == "Everyone out only", "a flag says that nobody gets out alone")
	ok(window._rows.values().all(func(r: Button) -> bool: return r._out.disabled and r._out_sign.kind == "no_out"), "every exit is there and crossed out")
	var move := InputEventMouseMotion.new()
	for at: Vector2 in [middle(window._rows[1]._out), window._drawing.global_position + window._drawing.spot_of(1), middle(window._rows[12]), middle(window._flag)]:
		move.position = at
		move.global_position = at
		root.push_input(move, true)
		await wait()
		var tip: Rect2 = window._tip.get_global_rect()
		ok(window._tip.visible and not tip.has_point(at) and Rect2(Vector2.ZERO, root.size).encloses(tip) and tip.encloses(window._tip_text.get_global_rect()), "the reason beside the mouse: " + window._tip_text.text)
	move.position = Vector2(1500, 60)
	move.global_position = move.position
	root.push_input(move, true)
	await wait()
	ok(not window._tip.visible, "and it goes with the mouse")
	for b: Button in [window._main, window._land]:
		move.position = middle(b)
		move.global_position = move.position
		root.push_input(move, true)
		await wait()
		ok(window._tip.visible and "crew stays" in window._tip_text.text and (b == window._land or window._tip_text.text.begins_with("9 men")), "the button says who goes: " + window._tip_text.text)
	click(middle(window._main))
	ok(last() == {do = "everyone_out"}, "all together still get out")
	window.show_vehicle(all.unsure)
	await wait()
	ok(window._flag.visible and not window._rows[0]._out.disabled, "where it isn't certain, single exits stay")
	window.show_vehicle(all.pickup)
	await wait()
	ok(not window._flag.visible and not window._bar.visible, "no flag where each gets out alone")

	# Several vehicles
	window.show_vehicle(all.pickup)
	ok(not window._bar.visible, "one vehicle alone needs no way to others")
	window.show_vehicle(all.fleet)
	await wait()
	ok(window._index.text.begins_with("2 of 3") and "7" in window._all_button.text, "the second of three selected, and seven in all")
	click(middle(window._steps.get_child(2)))
	ok(last() == {do = "show", id = 12}, "the arrow leads to the next one")
	click(middle(window._steps.get_child(0)))
	ok(last() == {do = "show", id = 11}, "and back")
	click(middle(window._all_button))
	await wait()
	var list: Control = window._fleet
	var names := func() -> Array: return list._list.get_children().map(func(r: Button) -> String: return r.vehicle.name)
	ok(list.visible and names.call() == ["BTR-80", "BTR-80 2", "M113", "M113 2", "Pickup", "Truck", "UH-60 Black Hawk"], "the list, from A to Z")
	ok(list._rows[14]._count.text == "12/12" and list._rows[15]._count.text == "0/14", "how full they are")
	ok(not list.get_global_rect().intersects(window._pane.get_global_rect()) and window.covers(middle(list)), "beside the window, and the mouse belongs to it")
	click(middle(list._sorts.get_child(1)))
	ok(names.call() == ["Truck", "UH-60 Black Hawk", "M113", "Pickup", "BTR-80 2", "BTR-80", "M113 2"] and last().by_men, "the fullest first")
	click(middle(list._rows[13]))
	ok(last() == {do = "choose", id = 13} and list.visible, "one that isn't selected gets selected, and the list stays")
	click(middle(list._rows[12]))
	ok(last() == {do = "show", id = 12}, "one that is selected is only shown")
	var count := heard.size()
	click(middle(list._rows[2]))
	ok(heard.size() == count, "the one that is shown already does nothing")
	window._pick(0)
	var next: Dictionary = all.fleet.duplicate(true)
	next.merge({id = 12, seats = all.pickup.seats}, true)
	next.fleet = next.fleet.filter(func(v: Dictionary) -> bool: return v.id != 14)
	next.fleet[2].men = 13
	window.show_vehicle(next)
	await wait()
	ok(window._title.text == "M113" and window._number.text == "2" and window._index.text.begins_with("3 of 3") and window.picked.is_empty(), "the next vehicle, with its number, and nobody picked")
	ok(names.call()[0] == "M113 2" and not list._rows.has(14), "the order follows the men, and who is lost is gone")
	click(middle(window._steps.get_child(2)))
	ok(last() == {do = "show", id = 11}, "after the last comes the first")
	window.take_keys()
	key(KEY_V)
	ok(last() == {do = "show", id = 11}, "V: the next one")
	key(KEY_L)
	key(KEY_DOWN)
	key(KEY_DOWN)
	key(KEY_DOWN)
	key(KEY_ENTER)
	ok(last() == {do = "choose", id = 13}, "L, arrows and Enter: one from the list")
	key(KEY_ESCAPE)
	ok(window.has_keys and not list.visible, "Escape closes the list first")
	key(KEY_ESCAPE)
	window.listed = true
	window.show_vehicle(all.many)
	await wait()
	await wait()
	ok(list._scroll.get_global_rect().encloses(list._rows[2].get_global_rect()), "a long list begins where the shown vehicle is")
	ok(list._rows[228]._number.text == "29" and list._rows[228]._count.get_global_rect().position.x > list._rows[228]._number.get_global_rect().end.x, "a long name keeps its number")
	ok(list._rows[228]._count.get_global_rect().end.x <= list._rows[228].get_global_rect().end.x, "and pushes nothing out")
	window.show_vehicle(all.nothing)
	await wait()
	ok(list.visible and not window._pane.visible, "nothing selected: only the list")
	click(middle(list._rows[14]))
	ok(last() == {do = "choose", id = 14}, "from there straight to a vehicle")
	click(middle(list._head.get_child(1)))
	ok(last() == {do = "close"}, "and away")
	window.show_vehicle(all.nothing.merged({fleet = []}, true))
	await wait()
	ok(list._none.visible and list.get_global_rect().encloses(list._none.get_global_rect()), "nobody to carry anybody")
	window.listed = true
	root.size = Vector2i(700, 600)
	window.show_vehicle(all.fleet)
	await wait()
	ok(list.get_global_rect() == window._pane.get_global_rect(), "without room beside it the list lies on the window")
	click(middle(list._rows[13]))
	ok(last().do == "shape" and not window.listed and heard[-2] == {do = "choose", id = 13}, "and goes once one was pressed")

	# Every vehicle in every size: nothing sticks out, no two signs on each other
	for wish in [{}, {text_size = 150, contrast = true}]:
		window.follow(wish.merged({calm = true}))
		for room in [Vector2i(1600, 900), Vector2i(1280, 720), Vector2i(1067, 600)]:
			root.size = room
			for name: String in all:
				window.listed = true
				window.show_vehicle(all[name])
				await wait()
				if window._fleet.visible and not Rect2(Vector2.ZERO, room).encloses(window._fleet.get_global_rect()):
					ok(false, "the list sticks out: %s, %s, %s" % [name, room, wish])
				if not window._pane.visible:
					continue
				var where := "%s, %s, text %d" % [name, room, wish.get("text_size", 100)]
				var pane: Rect2 = window._pane.get_global_rect()
				if not Rect2(Vector2.ZERO, room).encloses(pane):
					ok(false, "sticks out: " + where + str(pane))
				for c: Control in [window._main, window._title, window._drawing, window._scroll]:
					if c.is_visible_in_tree() and not pane.grow(0.5).encloses(c.get_global_rect()):
						ok(false, "outside of the window: " + where)
				var spots: Array = window._drawing._spots
				for i in spots.size():
					for k in i:
						var d: Vector2 = (spots[i] - spots[k]).abs()
						if maxf(d.x, d.y) < window._drawing._side:
							ok(false, "signs on each other: " + where)
	ok(true, "all vehicles in all sizes")

	# It is told five times a second. That may not cost a picture. The limits are far above what was measured.
	window.follow({calm = true})
	window.show_vehicle(all.truck)
	var from := Time.get_ticks_usec()
	for i in 50:
		window.show_vehicle(all.truck.duplicate(true))
	var same := (Time.get_ticks_usec() - from) / 50000.0
	from = Time.get_ticks_usec()
	for i in 50:
		var other: Dictionary = all.truck.duplicate(true)
		other.seats[i % 12].man.state = "wounded" if i % 2 else "fine"
		window.show_vehicle(other)
	var changed := (Time.get_ticks_usec() - from) / 50000.0
	ok(same < 5.0 and changed < 20.0, "the same again costs %.2f ms, a change %.2f ms" % [same, changed])

	# Every reason can be read whole beside a long name, in every size of text.
	for size in [100, 125, 150]:
		window.follow({calm = true, text_size = size})
		for word: String in window.look.words:
			if not word.begins_with("why.") and word != "info.how" and word != "info.keys":
				continue
			var view: Dictionary = all.pickup.duplicate(true)
			view.seats[0].man.merge({name = "Hargreaves", can_leave = false, why = word}, true)
			window._at = -1
			window.show_vehicle(view)
			if word.begins_with("why."):
				window.has_keys = true
				window._point(0)
				window.has_keys = false
			else:
				window._info.text = window.look.say(word)
			await wait()
			window._tell({seat = 0, on_row = false})
			await get_tree().process_frame
			if word.begins_with("why.") and (not window._tip.visible or not window._tip.get_global_rect().encloses(window._tip_text.get_global_rect())):
				ok(false, "the reason at the mouse, %d: %s" % [size, word])
			if window._info.get_line_count() > window._info.max_lines_visible:
				ok(false, "cut off at %d: %s" % [size, window._info.text])

	# Whatever comes in, it stays standing.
	for strange in [{}, {seats = [{}]}, {id = 0, fleet = [{}, {id = null, men = -3}]}, {id = 5, fleet = [{id = 5, men = 9, seats = 2, chosen = true}, {id = 6}]}, {id = 1, seats = [{at = Vector2(NAN, 0), man = {}}], riders = []}, {seats = [{part = "wing", man = {job = "cook", state = "asleep", name = "a\nb"}}]}]:
		window.show_vehicle(strange)
		await wait()
	ok(window._pane != null, "strange views")
	window.close()
	print("%d tries, %d bad" % [done, bad])
	get_tree().quit(1 if bad else 0)
