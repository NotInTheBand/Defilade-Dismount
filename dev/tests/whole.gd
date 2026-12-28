extends SceneTree
# The whole mod in the made-up game: choosing, looking, sending out, closing. Once in the window that works the battle
# out, and once in one that only shows it. `--script ../tests/whole.gd` with `--path dev/stand_in`.

const Net := preload("res://scripts/core/net.gd")
const Game := preload("res://scripts/core/game.gd")
const Api := preload("res://api.gd")

var bad := 0
var api
var game
var mod


func ok(what: String, good: bool) -> void:
	print("  ok   " if good else "  BAD  ", what)
	bad += 0 if good else 1


func wait(seconds: float) -> void:
	await create_timer(seconds).timeout


func _initialize() -> void:
	for guest in [false, true]:
		Net.guest = guest
		print("A window that only shows the battle" if guest else "A window that works the battle out")
		await _start()
		if not mod.off.is_empty():
			break
		await _choose_and_look()
		await _send_out()
		await _from_a_modpack()
		await _several()
		await _not_ours()
		await _what_goes()
		await _go()
	quit(1 if bad else 0)


func _start() -> void:
	api = Api.new(root)
	api.blocked = Net.guest
	game = Game.new()
	root.add_child(game)
	api.game = game
	mod = Node.new()
	mod.set_script(api.load_script("main.gd"))
	root.add_child(mod)
	mod._mod_init(api)
	await wait(0.3)
	ok("every part is there: %s" % [mod.off], mod.off.is_empty())


func _choose_and_look() -> void:
	var truck = game.vehicle("TRUCK", 0, 5)
	var tank = game.vehicle("TANK", 0)
	game.command.choose(truck)
	await wait(0.3)
	ok("it opens for a truck with men", mod._shown == truck)
	game.command.choose(tank)
	await wait(0.3)
	ok("it stays closed for an empty tank", mod._shown == null)
	mod.toggle()
	ok("the key opens it all the same", mod._shown == tank)
	mod.toggle()
	await wait(0.3)
	ok("and closes it again", mod._shown == null)
	game.command.choose(truck)
	await wait(0.3)
	mod._said({"do": "close"})
	await wait(0.5)
	ok("closed stays closed", mod._shown == null)
	game.command.choose(null)
	await wait(0.1)
	game.command.selected_men = [truck.riders()[0].brain]
	await wait(0.3)
	ok("a chosen man aboard opens it, too", mod._shown == truck)


func _send_out() -> void:
	var truck = game.vehicle("TRUCK", 0, 4)
	game.command.choose(truck)
	await wait(0.3)
	var view: Dictionary = mod.parts["aboard"].read(truck)
	var ids: Array = view["seats"].filter(func(seat): return seat["man"] != null and seat["man"]["can_leave"]).map(func(seat): return seat["man"]["id"])
	ok("four men can leave (%d)" % ids.size(), ids.size() == 4)
	if ids.size() != 4:
		return
	ok("and they sit there quietly", view["seats"].all(func(seat): return seat["man"] == null or seat["man"]["state"] == "fine"))
	var one: Array = mod.parts["aboard"].men(truck, [ids[1]])
	mod._said({"do": "out", "men": [ids[1]]})
	await wait(0.6)
	ok("one man is out, the right one", truck.riders().size() == 3 and one[0].carrier == null)
	ok("the truck is still chosen", game.command.selected_vehicles == [truck] and game.command.selected_men.is_empty())
	mod._said({"do": "everyone_out"})
	await wait(0.6)
	ok("everybody is out", truck.riders().is_empty())


# A kind of vehicle that the game doesn't know, with 24 seats and a crew of three.
func _from_a_modpack() -> void:
	var v = game.vehicle("APC", 0, 20)
	v.kind = 99
	v.bay.seats = 24
	var third = game.soldier(0)
	v.crew.names.append(third.record)
	v.crew.known.append(third)
	game.command.choose(v)
	await wait(0.3)
	var view: Dictionary = mod.parts["aboard"].read(v)
	var riders: Array = view["seats"].filter(func(seat): return seat["man"] != null and seat["part"] != "crew")
	ok("a modpack's vehicle opens it, with its 24 seats", mod._shown == v and view["riders"] == [20, 24] and riders.size() == 20)
	var one = mod.parts["aboard"].men(v, [riders[6]["man"]["id"]])[0]
	mod._said({"do": "out", "men": [riders[6]["man"]["id"]]})
	await wait(0.6)
	ok("one man gets out there, too", one.carrier == null and v.riders().size() == 19)
	mod._said({"do": "everyone_out"})
	await wait(0.6)
	view = mod.parts["aboard"].read(v)
	ok("and everybody, but not the crew", v.riders().is_empty() and view["seats"].filter(func(seat): return seat["part"] == "crew" and seat["man"] != null).size() == 3)


func _several() -> void:
	var command = game.command
	var empty = game.vehicle("APC", 0)
	var full = game.vehicle("TRUCK", 0, 12)
	var some = game.vehicle("APC", 0, 3)
	var other = game.vehicle("APC", 0, 0)
	command.choose(null)
	await wait(0.3)
	mod.toggle()
	ok("with nothing chosen the key opens the list", mod._open and mod._shown == null)
	mod.toggle()
	command.selected_vehicles = [empty, full, some]
	await wait(0.3)
	ok("of several, the first with men is shown", mod._shown == full)
	var fleet: Array = mod._fleet(game, mod.chosen(game))
	ok("the chosen ones come first in the list", fleet.slice(0, 3).map(func(one): return one["id"]) == [empty, full, some].map(func(v): return v.get_instance_id()))
	ok("with 0 of 12 and 12 of 12", [fleet[0]["men"], fleet[0]["seats"], fleet[1]["men"], fleet[1]["seats"]] == [0, 12, 12, 12])
	mod._said({"do": "show", "id": some.get_instance_id()})
	await wait(0.3)
	ok("the next one is shown, and all stay chosen", mod._shown == some and command.selected_vehicles.size() == 3)
	mod._said({"do": "everyone_out"})
	await wait(0.6)
	ok("only its men get out", some.riders().is_empty() and full.riders().size() == 12 and command.selected_vehicles.size() == 3)
	some.free()
	await wait(0.3)
	ok("when it is lost another one is shown", mod._shown == full)
	mod._said({"do": "choose", "id": other.get_instance_id()})
	await wait(0.4)
	ok("one from the list is chosen in the game and shown, also empty", command.selected_vehicles == [other] and mod._shown == other)
	var enemy = game.vehicle("TRUCK", 1, 3)
	mod._said({"do": "choose", "id": enemy.get_instance_id()})
	ok("an enemy's isn't in the list and can't be chosen", command.selected_vehicles == [other] and mod._fleet(game, []).all(func(one): return one["id"] != enemy.get_instance_id()))
	command.choose(null)
	await wait(0.3)
	ok("nothing chosen closes it", not mod._open)


func _not_ours() -> void:
	var enemy = game.vehicle("TRUCK", 1, 3)
	game.command.choose(enemy)
	await wait(0.3)
	ok("nothing about an enemy's truck", mod._shown == null)
	var ally = game.vehicle("TRUCK", 0, 3)
	game.command.not_mine = [ally]
	game.command.choose(ally)
	await wait(0.3)
	ok("nor about an ally's", mod._shown == null)
	var tank = game.vehicle("TANK", 0, 0, 4)
	game.command.choose(tank)
	await wait(0.3)
	var on_it: Dictionary = mod.parts["aboard"].read(tank)
	ok("four men ride on a tank, all known by name", on_it["riders"] == [4, 6] and on_it["more"] == 0)
	var lost = game.vehicle("TRUCK", 0, 3)
	game.command.choose(lost)
	await wait(0.3)
	lost.free()
	await wait(0.3)
	ok("a deleted truck closes it", mod._shown == null)


# What can go in the middle of a battle.
func _what_goes() -> void:
	var truck = game.vehicle("TRUCK", 0, 3)
	var command = game.command
	command.selected_vehicles = [truck, truck]
	await wait(0.3)
	ok("chosen twice, it is still one vehicle", mod.chosen(game) == [truck] and mod.window.sheet.view.fleet.filter(func(one): return one.id == truck.get_instance_id()).size() == 1)
	var sheet = mod.window.sheet
	sheet.take_keys()
	sheet._step(1)
	command.choose(null)
	mod._asked = true
	mod._look(game, [])
	sheet._mark()
	ok("only the list is left, and the keys find no old seat", sheet._is_alone())
	command.spectating = true
	ok("a spectator gets no list", mod._fleet(game, []).is_empty())
	command.spectating = false
	command.choose(truck)
	await wait(0.3)
	game.fighting = false
	mod._said({"do": "everyone_out"})
	ok("once the battle is over no order goes out", game.command.told.all(func(it): return it != ["everyone", truck]))
	game.fighting = true
	await wait(0.3)
	command.free()
	mod._asked = true
	mod._look(game, mod.chosen(game))
	mod._said({"do": "choose", "id": truck.get_instance_id()})
	mod._said({"do": "everyone_out"})
	await wait(0.3)
	ok("without the game's part for orders nothing happens", truck.riders().size() == 3 and mod.chosen(game).is_empty())


func _go() -> void:
	var way = mod.parts["way"]
	var letters: Array = api.battle_actions.values()
	mod._mod_unload()
	mod.free()
	for letter in letters:
		letter.call({"v": 1, "men": [1]})
	ok("a letter that comes too late finds nobody", way._answers.is_empty())
	await wait(0.1)
	ok("nothing is left behind", root.get_children().filter(func(n): return n != game).is_empty())
	game.free()
