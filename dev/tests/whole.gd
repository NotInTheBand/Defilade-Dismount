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
		await _not_ours()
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


func _go() -> void:
	mod._mod_unload()
	mod.free()
	await wait(0.1)
	ok("nothing is left behind", root.get_children().filter(func(n): return n != game).is_empty())
	game.free()
