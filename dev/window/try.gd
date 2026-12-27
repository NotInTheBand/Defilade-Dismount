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
	ok("stays" in window._info.text, "pointing at the driver says why he stays")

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

	# Every vehicle in every size: nothing sticks out, no two signs on each other
	for wish in [{}, {text_size = 150, contrast = true}]:
		window.follow(wish.merged({calm = true}))
		for room in [Vector2i(1600, 900), Vector2i(1280, 720), Vector2i(1067, 600)]:
			root.size = room
			for name: String in all:
				window.show_vehicle(all[name])
				await wait()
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
				window._point(0)
			else:
				window._info.text = window.look.say(word)
			await wait()
			if window._info.get_line_count() > window._info.max_lines_visible:
				ok(false, "cut off at %d: %s" % [size, window._info.text])

	# Whatever comes in, it stays standing.
	for strange in [{}, {seats = [{}]}, {id = 1, seats = [{at = Vector2(NAN, 0), man = {}}], riders = []}, {seats = [{part = "wing", man = {job = "cook", state = "asleep", name = "a\nb"}}]}]:
		window.show_vehicle(strange)
		await wait()
	ok(window._pane != null, "strange views")
	window.close()
	print("%d tries, %d bad" % [done, bad])
	get_tree().quit(1 if bad else 0)
