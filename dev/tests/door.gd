extends SceneTree
# Another mod asks Dismount to rest, or to leave some units alone (docs/for-mods.md). `--script ../tests/door.gd` with
# `--path dev/stand_in`.

const Net := preload("res://scripts/core/net.gd")
const Game := preload("res://scripts/core/game.gd")
const Api := preload("res://api.gd")

var bad := 0
var api
var game
var mod
var door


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
		await _rest()
		await _not_these()
		await _not_all_aboard()
		_go()
		await wait(0.1)
	quit(1 if bad else 0)


func _start() -> void:
	api = Api.new(root)
	api.blocked = Net.guest
	game = Game.new()
	root.add_child(game)
	api.game = game
	var came := []
	api.on("dismount_here", func(found): came.append(found))
	mod = Node.new()
	mod.set_script(api.load_script("main.gd"))
	root.add_child(mod)
	mod._mod_init(api)
	var ask := {}
	api.emit("dismount_connect", ask)
	door = ask.get("door")
	ok("it says that it is there, and answers whoever asks", came.size() == 1 and door != null and is_same(came[0]["door"], door) and ask["version"] == 1 and door.is_open())
	await wait(0.3)


func _rest() -> void:
	var truck = game.vehicle("TRUCK", 0, 4)
	game.command.choose(truck)
	await wait(0.3)
	ok("without a word from anybody it opens", mod._shown == truck)
	door.rest("one", true)
	door.rest("two", true)
	await wait(0.3)
	ok("at rest it closes", not mod._open)
	mod.toggle()
	await wait(0.3)
	ok("and the key does nothing, not even a message", not mod._open and api.said.is_empty())
	mod._said({"do": "everyone_out"})
	await wait(0.6)
	ok("nor does a press that comes late", truck.riders().size() == 4)
	door.rest("one", false)
	await wait(0.3)
	ok("as long as one of two wants it", not mod._open)
	door.leave("two")
	await wait(0.3)
	ok("then it opens again by itself", mod._shown == truck)


func _not_these() -> void:
	var kept = game.vehicle("TRUCK", 0, 4)
	var free = game.vehicle("TRUCK", 0, 2)
	game.command.choose(kept)
	await wait(0.3)
	door.only("one", func(unit): return unit != kept)
	await wait(0.3)
	ok("a truck that isn't to be touched goes from the window", mod._shown == null)
	ok("and isn't in the list", mod._fleet(game, []).all(func(one): return one["id"] != kept.get_instance_id()) and mod._fleet(game, []).any(func(one): return one["id"] == free.get_instance_id()))
	ok("nor does an order reach it", mod.parts["orders"].everyone(kept) == "why.not_yours" and mod.parts["orders"].out(kept, kept.riders()) != "")
	await wait(0.6)
	ok("so all are still aboard", kept.riders().size() == 4)
	door.only("one")
	await wait(0.3)
	ok("without the wish it is back", mod._shown == kept)


func _not_all_aboard() -> void:
	var truck = game.vehicle("TRUCK", 0, 4)
	var stays: Array = [truck.riders()[1], truck.riders()[2]]
	var orders = mod.parts["orders"]
	door.only("one", func(unit): return not stays.has(unit))
	game.command.choose(truck)
	await wait(0.3)
	var seats: Array = mod.parts["aboard"].read(truck)["seats"].filter(func(seat): return seat["part"] != "crew" and seat["man"] != null)
	ok("two of four can't be sent out, and it says why", seats.filter(func(seat): return seat["man"]["can_leave"]).size() == 2 and seats.filter(func(seat): return seat["man"]["why"] == "why.not_his_turn").size() == 2)
	ok("the words for it are there", mod.say("why.not_his_turn") != "why.not_his_turn")
	ok("alone they don't go", orders.out(truck, stays) == "why.not_his_turn")
	mod._said({"do": "everyone_out"})
	await wait(0.8)
	ok("everybody out leaves the two aboard", truck.riders().size() == 2 and stays.all(func(man): return truck.riders().has(man)))
	ok("and then nobody is left to send", orders.why_not_all(truck) == "why.not_his_turn")
	var one = game.vehicle("HIND", 0, 3)
	one.heli.state = one.heli.State.values().filter(func(state): return state != one.heli.State.GROUNDED)[0]
	var tied = one.riders()[0]
	door.only("one", func(unit): return unit != tied)
	ok("where only all can go at once, nobody goes", orders.exits(one)["how"] == "together" and orders.everyone(one) == "why.not_his_turn" and one.riders().size() == 3)
	var asker := Node.new()
	door.only("one", asker.has_method)
	asker.free()
	ok("a mod that is gone keeps nobody", orders.why_not_all(truck) == "")


func _go() -> void:
	var gone := [false]
	door.closed.connect(func(): gone[0] = true)
	mod._mod_unload()
	mod.free()
	ok("switched off, it says so", gone[0] and not door.is_open())
	door.rest("one", true)
	var ask := {}
	api.emit("dismount_connect", ask)
	ok("and answers nobody any more", ask.is_empty() and not door.rests())
	game.free()
