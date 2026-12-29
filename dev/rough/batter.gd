extends Node
# Treats the mod as badly as a battle can: vehicles and men deleted at any moment, battles that end and begin, the mod off and
# on, a match that changes hands, presses on whatever is there. In between, the window has to open and work as usual.
#
# A mistake in a released build makes no error. It ends a function in silence, or the whole game. So `run.sh` in this
# folder plays this with Godot's release template, and `dev/tests/rough.gd` with the editor, which names every mistake.

const Net := preload("res://scripts/core/net.gd")
const Game := preload("res://scripts/core/game.gd")
const Api := preload("res://api.gd")
const KINDS := ["TANK", "APC", "TRUCK", "HIND", "CART"]

signal over(bad: int)

var mod_dir := ""
var seeds := [1]
var steps := 300
var talk := false                # says every deed before it is done, so that a crash can be found
var bad := 0
var api
var game
var mod
var dice := RandomNumberGenerator.new()
var _late: Array = []            # what DefiladeSE could still call after a mod is gone


func _ready() -> void:
	for number in seeds:
		dice.seed = number
		Net.guest = dice.randf() < 0.5
		await _begin()
		for i in steps:
			for n in dice.randi_range(1, 4):
				await _do(DEEDS[dice.randi_range(0, DEEDS.size() - 1)])
			if dice.randf() < 0.6:
				_hurry()
				await get_tree().process_frame
		await _still_works(number)
		_end()
		await get_tree().process_frame
	print("BATTERED %d times, %d steps each, %d bad" % [seeds.size(), steps, bad])
	over.emit(bad)


func ok(what: String, good: bool) -> void:
	print("  ok   " if good else "  BAD  ", what)
	bad += 0 if good else 1


func _begin() -> void:
	game = _new_game()
	_mod_on()
	for i in 4:
		_do_arrive()
	await get_tree().process_frame


func _end() -> void:
	if is_instance_valid(mod):
		_do_mod()
	if is_instance_valid(game):
		game.free()
	_late.clear()


func _new_game():
	var made = Game.new()
	add_child(made)
	return made


func _mod_on() -> void:
	api = Api.new(get_tree().root)
	api.mod_dir = mod_dir if mod_dir != "" else api.mod_dir
	api.blocked = Net.guest and dice.randf() < 0.5
	api.game = game if is_instance_valid(game) else null
	mod = Node.new()
	mod.set_script(api.load_script("main.gd"))
	add_child(mod)
	mod._mod_init(api)


# The mod waits between two looks. Here they come one after the other.
func _hurry() -> void:
	if is_instance_valid(mod):
		mod._wait = 0.0
		mod._beat = 0.0


# ---- Deeds ----

const DEEDS := ["arrive", "arrive", "choose", "choose", "choose", "choose_men", "press", "press", "press", "press", "say", "say", "say", "say",
	"time", "time", "time", "bay", "bay", "delete_vehicle", "delete_vehicle", "delete_man", "delete_man", "wreck", "kill", "hurt", "take_seat", "fly", "key", "mouse", "mouse", "mouse",
	"battle", "match", "hands", "mod", "spectate", "side", "refuse", "settings", "late", "command", "pause", "leave_later", "door", "door"]

func _do(deed: String) -> void:
	if talk:
		print("  ", deed)
	if not is_instance_valid(game) and not deed in ["battle", "mod", "key", "mouse", "press", "say", "late", "hands", "settings"]:
		return
	call("_do_" + deed)


# One of them, perhaps deleted by now.
func _one(list: Array):
	return list[dice.randi_range(0, list.size() - 1)] if not list.is_empty() else null

func _living(list: Array):
	return _one(list.filter(func(x): return is_instance_valid(x)))

func _do_arrive() -> void:
	if game.vehicles.filter(func(v): return is_instance_valid(v)).size() > 14:
		return
	var kind: String = _one(KINDS)
	var men := dice.randi_range(0, 5)
	var v = game.vehicle(kind, 0 if dice.randf() < 0.85 else 1, 0 if kind == "TANK" else men, men if kind == "TANK" else 0)
	if kind == "APC" and dice.randf() < 0.3:         # as from a modpack: a kind nobody knows, with seats of its own
		v.kind = 99
		v.bay.seats = dice.randi_range(1, 40)
	v.bay.door = _one([0.0, 0.3, 2.0, 500.0])
	v.bay.walk = _one([0.0, 1.0, 500.0])
	v.position = Vector3(dice.randf_range(-30, 30), 0, dice.randf_range(-30, 30))

func _do_choose() -> void:
	if not is_instance_valid(game.command):
		return
	game.command.selected_men = []
	var some := []
	for i in dice.randi_range(0, 5):
		some.append(_one(game.vehicles))
	game.command.selected_vehicles = some.filter(func(v): return typeof(v) == TYPE_OBJECT)

func _do_choose_men() -> void:
	if not is_instance_valid(game.command):
		return
	game.command.selected_vehicles = []
	var some := []
	for i in dice.randi_range(1, 4):
		var man = _living(game.soldiers)
		if man != null:
			some.append(man.brain)
	game.command.selected_men = some

func _sheet():
	return mod.window.sheet if is_instance_valid(mod) and is_instance_valid(mod.window) else null

func _do_press() -> void:
	var sheet = _sheet()
	if sheet == null or not sheet.visible:
		return
	for i in dice.randi_range(0, 3):
		sheet._pick(dice.randi_range(0, 16))
	match dice.randi_range(0, 5):
		0, 1, 2: sheet._send()
		3: sheet._next_vehicle(1)
		4: sheet._open_list(dice.randf() < 0.7)
		5: sheet.turn_to(_one(["top", "inside"]))

func _do_say() -> void:
	if not is_instance_valid(mod):
		return
	var ids := []
	for i in dice.randi_range(0, 4):
		var man = _living(game.soldiers) if is_instance_valid(game) else null
		ids.append(man.get_instance_id() if man != null and dice.randf() < 0.9 else dice.randi())
	if is_instance_valid(mod._shown) and dice.randf() < 0.7:
		for seat in mod.parts["aboard"].read(mod._shown).get("seats", []):
			if seat["man"] != null and dice.randf() < 0.5:
				ids.append(seat["man"]["id"])
	var v = _living(game.vehicles) if is_instance_valid(game) else null
	mod._said({"do": _one(["out", "out", "everyone_out", "stay", "back_in", "back_in", "land", "show", "choose", "close"]), "men": ids,
			"id": v.get_instance_id() if v != null else dice.randi()})

func _do_time() -> void:
	if is_instance_valid(mod) and mod.parts.has("orders") and not get_tree().paused:
		mod.parts["orders"].step(_one([0.1, 0.5, 1.0, 5.0, 50.0]))
		mod.parts["way"].tick(0.1)

func _do_bay() -> void:
	for v in game.vehicles:
		if is_instance_valid(v):
			v.bay.step(_one([0.2, 1.0, 5.0]))

func _do_delete_vehicle() -> void:
	var v = _living([mod._shown] if is_instance_valid(mod) and dice.randf() < 0.5 else game.vehicles)
	if v == null:
		return
	for man in game.soldiers:       # a game deletes those inside, too, or puts them beside it
		if is_instance_valid(man) and is_same(man.carrier, v):
			if dice.randf() < 0.4:
				man.free()
			elif dice.randf() < 0.5:
				man.carrier = null
	if dice.randf() < 0.5:
		game.vehicles.erase(v)
	v.free()

func _do_delete_man() -> void:
	var man = _living(game.soldiers)
	if man != null:
		if dice.randf() < 0.5:
			game.soldiers.erase(man)
		man.free()

func _do_leave_later() -> void:
	var what = _living(game.soldiers + game.vehicles)
	if what != null:
		what.queue_free()

func _do_wreck() -> void:
	var v = _living(game.vehicles)
	if v != null:
		v.dead = true

func _do_kill() -> void:
	var man = _living(game.soldiers)
	if man != null:
		man.dead = true

func _do_hurt() -> void:
	var man = _living(game.soldiers)
	if man != null:
		match dice.randi_range(0, 2):
			0: man.downed = true
			1: man.surrendered = true
			2: man.hp = 10.0

func _do_take_seat() -> void:
	var v = _living(game.vehicles)
	var man = _living(game.soldiers)
	if v != null and man != null and not is_instance_valid(man.carrier):
		v.mans(dice.randi_range(0, 1), man)

func _do_fly() -> void:
	var v = _living(game.vehicles.filter(func(it): return is_instance_valid(it) and it.heli != null))
	if v != null:
		v.heli.state = dice.randi_range(0, 4)

func _do_key() -> void:
	if is_instance_valid(mod):
		mod.toggle()
		if dice.randf() < 0.4 and mod.window != null:
			mod.window.take_keys()
	for i in dice.randi_range(0, 4):
		var press := InputEventKey.new()
		press.keycode = _one([KEY_TAB, KEY_SPACE, KEY_ENTER, KEY_ESCAPE, KEY_UP, KEY_DOWN, KEY_LEFT, KEY_RIGHT])
		press.pressed = true
		press.shift_pressed = dice.randf() < 0.2
		get_viewport().push_input(press)

func _do_mouse() -> void:
	var sheet = _sheet()
	if sheet == null or not sheet.visible or sheet._pane == null:
		return
	var over_what: Rect2 = _one([sheet._pane, sheet._fleet]).get_global_rect()
	var at := over_what.position + Vector2(dice.randf(), dice.randf()) * over_what.size
	var move := InputEventMouseMotion.new()
	move.position = at
	move.global_position = at
	get_viewport().push_input(move)
	for down in [true, false]:
		var click := InputEventMouseButton.new()
		click.button_index = MOUSE_BUTTON_LEFT if dice.randf() < 0.9 else MOUSE_BUTTON_WHEEL_DOWN
		click.position = at
		click.global_position = at
		click.pressed = down
		get_viewport().push_input(click)

func _do_battle() -> void:
	if is_instance_valid(game) and dice.randf() < 0.7:
		if dice.randf() < 0.3:
			game.queue_free()
		else:
			game.free()
	else:
		if is_instance_valid(game):
			game.free()
		Net.guest = dice.randf() < 0.5
		game = _new_game()
		for i in 3:
			_do_arrive()
	api.game = game if is_instance_valid(game) else null

func _do_match() -> void:
	game.fighting = dice.randf() < 0.7

func _do_hands() -> void:
	Net.guest = not Net.guest
	api.blocked = Net.guest and dice.randf() < 0.5

func _do_mod() -> void:
	if is_instance_valid(mod):
		_late.append_array(api.battle_actions.values())
		_late.append_array(api.hotkeys.values().map(func(it): return it[1]))
		mod._mod_unload()
		mod.free()
	else:
		_mod_on()

# Another mod asks for rest or keeps some units for itself, and may be gone the next moment.
func _do_door() -> void:
	if not is_instance_valid(mod) or mod.door == null:
		return
	var door = mod.door
	match dice.randi_range(0, 4):
		0:
			door.rest("other", dice.randf() < 0.4)
		1:
			var odd := dice.randi_range(0, 1)
			door.only("other", func(unit): return unit.get_instance_id() / 64 % 2 == odd)
		2:
			var asker := Node.new()
			door.only("gone", asker.has_method)
			asker.free()
		3:
			door.leave("other")
		4:
			door.only("other")

# DefiladeSE drops a mod's calls with the mod, but a letter can be on its way.
func _do_late() -> void:
	var then = _one(_late)
	if not then is Callable or not then.is_valid():
		return
	if then.get_argument_count() == 0:
		then.call()
	else:
		then.call({"v": 1, "men": [1, 2]})

func _do_spectate() -> void:
	if is_instance_valid(game.command):
		game.command.spectating = dice.randf() < 0.3

func _do_side() -> void:
	if is_instance_valid(game.command):
		game.command.team = 0 if dice.randf() < 0.8 else 1

func _do_refuse() -> void:
	if is_instance_valid(game.command):
		game.command.refuses = dice.randf() < 0.3

func _do_settings() -> void:
	api.settings["text_size"] = _one(["Usual", "Large", "Very large"])
	api.settings["side"] = _one(["Left", "Right"])
	api.settings["opens"] = _one(["When men are aboard", "For every vehicle", "Only with the key"])
	if is_instance_valid(mod) and mod.window != null and mod.window.sheet != null:
		mod.window._follow()

func _do_command() -> void:
	if dice.randf() < 0.2 and is_instance_valid(game.command):
		game.command.free()

func _do_pause() -> void:
	get_tree().paused = false if get_tree().paused else dice.randf() < 0.3


# ---- And then a usual battle

func _still_works(number: int) -> void:
	get_tree().paused = false
	if is_instance_valid(game):
		game.free()
	Net.guest = false
	game = _new_game()
	if not is_instance_valid(mod):
		_mod_on()
	api.game = game
	api.blocked = false
	api.settings["opens"] = "When men are aboard"
	mod.door.leave("other")
	await _looks()
	var v = game.vehicle("APC", 0, 4)
	game.command.choose(v)
	await _looks()
	var shown: bool = is_same(mod._shown, v) and mod.window.sheet.visible and mod.window.sheet.view.get("riders") == [4, 12]
	mod._said({"do": "everyone_out"})
	await _looks()
	ok("after beating %d a usual battle works: shown %s, out %s" % [number, shown, v.riders().is_empty()], shown and v.riders().is_empty())

func _looks() -> void:
	for i in 4:
		_hurry()
		await get_tree().process_frame
