extends SceneTree
# Tries dismount/game/orders.gd: men out, everybody out, back in, down with a helicopter, and whatever can come between.
# Once where the battle is worked out in this window, and once where the window only shows it. Every line has to say `ok`.

const Net := preload("res://scripts/core/net.gd")
const Game := preload("res://scripts/core/game.gd")
const Api := preload("res://api.gd")

class Way:
	var now_is := "here"
	var answers := {}
	var works := true
	func now() -> String: return now_is
	func answer(action: String, what: Callable) -> void: answers[action] = what
	func forget(_men) -> void: pass
	func send(action: String, v, men: Array, more := {}, otherwise := Callable()) -> bool:
		if not works:
			otherwise.call()
			return true
		Net.guest = false # over there
		answers[action].call(v, men, more)
		Net.guest = true
		return true

var bad := 0
var game
var orders
var way
var heard := []


func ok(what: String, good: bool) -> void:
	print("  ok   " if good else "  BAD  ", what)
	bad += 0 if good else 1


func pass_time(seconds: float) -> void:
	for i in roundi(seconds / 0.2):
		for v in game.vehicles:
			if is_instance_valid(v):
				v.bay.step(0.2)
		orders.step(0.2)


func begin(kind := "APC", inside := 4, top := 0):
	if game != null:
		game.free()
	game = Game.new()
	root.add_child(game)
	heard.clear()
	orders = Api.new(root).load_script("game/orders.gd").new()
	way = Way.new()
	way.now_is = "asked" if Net.guest else "here"
	orders.setup(null, {"way": way, "orders": orders})
	orders.news.connect(func(_v, key): heard.append(key))
	var v = game.vehicle(kind, 0, inside, top)
	v.bay.door = 0.6
	return v


func _initialize() -> void:
	await process_frame
	for guest in [false, true]:
		Net.guest = guest
		print("A window that only shows the battle" if guest else "A window that works the battle out")
		names()
		one_man()
		players_choice()
		newer_order()
		slow_to_listen()
		everybody()
		crew_stays()
		who_may_not()
		refused()
		back_in()
		think_again()
		helicopter()
		things_vanish()
		another_vehicle()
		how_they_get_out()
		learns()
		pause()
	game.free()
	quit(1 if bad else 0)


func names() -> void:
	begin()
	ok("the game has all that is needed: %s" % orders.lacks(orders.NEEDS), orders.lacks(orders.NEEDS) == "")
	for order in orders.FOR:
		ok("and for %s: %s" % [order, orders.lacks(orders.FOR[order])], orders.lacks(orders.FOR[order]) == "")
	ok("a name that is gone is noticed", orders.lacks({"res://scripts/ui/command.gd": ["_mine/3"]}) != ""
			and orders.lacks({"res://gone.gd": []}) != "")


func one_man() -> void:
	var v = begin()
	var men: Array = v.riders()
	ok("one man goes", orders.out(v, [men[1]]) == "")
	ok("he counts as leaving, the others don't", orders.is_leaving(v, men[1]) and not orders.is_leaving(v, men[0]))
	ok("he can't be sent twice", orders.why_not(v, men[1]) == "why.leaving")
	pass_time(1.0)
	ok("only he is out", men[1].carrier == null and v.riders().size() == 3 and not orders.is_leaving(v, men[1]))
	pass_time(3.0)
	ok("and then he stays there", men[1].doing == "stay" and men[1].hull_body == null)
	var stops: int = game.command.told.filter(func(t): return t[0] == "stop").size()
	pass_time(5.0)
	ok("told once (%d)" % stops, stops == 1 and game.command.told.filter(func(t): return t[0] == "stop").size() == 1)
	ok("nothing to complain about: %s" % [heard], heard.is_empty())


func players_choice() -> void:
	var v = begin()
	var other = game.soldier()
	var truck = game.vehicle("TRUCK")
	var men := [other.brain]
	var held := {"squad": 1}
	game.command.selected_men = men
	game.command.selected_vehicles = [v, truck]
	game.command._held_with = held
	game.command.squad_held = true
	orders.out(v, [v.riders()[0]])
	pass_time(4.0)
	ok("the player's choice is as before", is_same(game.command.selected_men, men) and men == [other.brain]
			and game.command.selected_vehicles == [v, truck] and is_same(game.command._held_with, held) and game.command.squad_held)
	ok("nobody else was told anything", other.doing == ""
			and game.command.told.all(func(t): return t[0] != "stop" or t[2].is_empty()))


func newer_order() -> void:
	var v = begin()
	var man = v.riders()[0]
	orders.out(v, [man])
	pass_time(0.8)
	game.command.selected_men = [man.brain]
	game.command._order_men_to(Vector3(50, 0, 0))
	pass_time(5.0)
	ok("a newer order of the player counts", man.carrier == null and man.doing == "go")


func slow_to_listen() -> void:
	var v = begin()
	var man = v.riders()[0]
	man.brain.suspended = true
	orders.out(v, [man])
	pass_time(2.0)
	ok("still climbing out, he hears nothing", man.doing == "cover")
	man.brain.suspended = false
	pass_time(3.0)
	ok("so he is told again", man.doing == "stay")


func everybody() -> void:
	var v = begin("APC", 5, 2)
	ok("everybody goes", orders.everyone(v) == "" and v.riders().all(func(man): return orders.is_leaving(v, man)))
	pass_time(6.0)
	ok("all seven are out, by the game's own order", v.riders().is_empty() and game.command.told.size() == 1
			and game.command.told[0][0] == "everyone")
	ok("nobody is left to send", orders.everyone(v) == "why.nobody")
	v = begin()
	orders.out(v, v.riders())
	ok("all of them one by one is the same as everybody", game.command.told[0][0] == "everyone")
	v = begin("APC", 1)
	orders.out(v, v.riders())
	ok("one man alone is still one man", game.command.told[0][0] == "cover")


# "Everyone out" is for the riders. Whoever drives, flies or mans the gun never gets out.
func crew_stays() -> void:
	for kind in ["APC", "TANK", "TRUCK", "HIND"]:
		for wounded in [false, true]:
			var v = begin(kind, 0 if kind == "TANK" else 4, 4 if kind == "TANK" else 0)
			var crew := [game.soldier(), game.soldier()]
			for role in 2:
				v.mans(role, crew[role])
			crew[1].downed = wounded
			var men: Array = v.bay.seated + v.bay.above
			var at_work := func(): return v.crew.known == crew and crew.all(func(man): return is_same(man.carrier, v)) \
					and v.crew.alive == [true, true]
			var name: String = "%s%s: " % [kind, ", gunner wounded" if wounded else ""]
			ok(name + "nobody can click the crew out", crew.all(func(man): return orders.out(v, [man]) != "") and at_work.call())
			ok(name + "everyone out", orders.everyone(v) == "" and not crew.any(func(man): return orders.is_leaving(v, man)))
			pass_time(65.0)
			ok(name + "all riders are out, the crew is at its place", men.size() == 4 and at_work.call()
					and men.all(func(man): return man.carrier == null))
			ok(name + "no word that somebody is still aboard: %s" % [heard], heard.is_empty())
			ok(name + "with only the crew aboard nobody goes", orders.everyone(v) == "why.nobody" and at_work.call())


func who_may_not() -> void:
	var v = begin("APC", 7)
	var men: Array = v.riders()
	men[0].downed = true
	men[1].surrendered = true
	men[2].team = 1
	men[3].dead = true
	v.mans(0, men[4])
	var why := men.map(func(man): return orders.why_not(v, man))
	ok("%s" % [why], why == ["why.wounded", "why.prisoner", "why.prisoner", "why.man_gone",
			"why.crew", "", ""])
	ok("somebody who isn't aboard", orders.why_not(v, game.soldier()) == "why.not_aboard")
	ok("those who can go do, the others don't", orders.out(v, [men[0], men[5]]) == "" and orders.is_leaving(v, men[5])
			and not orders.is_leaving(v, men[0]))
	ok("nobody at all", orders.out(v, []) != "" and orders.out(v, [men[0]]) == "why.wounded")
	var theirs = game.vehicle("APC", 1, 2)
	var ally = game.vehicle("APC", 0, 2)
	game.command.not_mine = [ally]
	ok("an enemy's and an ally's vehicle", orders.everyone(theirs) == "why.not_yours" and orders.everyone(ally) == "why.not_yours"
			and orders.out(ally, ally.riders()) == "why.not_yours")
	game.command.spectating = true
	ok("a spectator orders nothing", orders.everyone(v) == "why.not_yours")
	game.command.spectating = false
	v.dead = true
	ok("a wreck", orders.everyone(v) == "why.vehicle_gone" and orders.out(v, [men[5]]) == "why.vehicle_gone")


func refused() -> void:
	var v = begin()
	game.command.refuses = true
	var man = v.riders()[0]
	var said: String = orders.out(v, [man])
	if Net.guest:
		ok("refused, and said so", said == "why.refused" and not orders.is_leaving(v, man))
	else:
		pass_time(2.0)
		ok("without the usual order he gets out all the same", said == "" and man.carrier == null)
	ok("everybody refused", orders.everyone(v) == "why.refused")
	v = begin()
	v.bay.door = 1000.0
	orders.out(v, [v.riders()[0]])
	pass_time(60.0) # Longer than the time a man gets where the battle runs elsewhere.
	if Net.guest:
		ok("he didn't get out, and the player hears of it once", heard == ["news.still_aboard"] and orders.why_not(v, v.riders()[0]) == "")
	else:
		ok("he still waits at the door", heard.is_empty() and orders.is_leaving(v, v.riders()[0]))


func back_in() -> void:
	var v = begin()
	var men: Array = v.riders()
	ok("nobody to call back yet", orders.back_in_who(v).is_empty())
	orders.out(v, [men[0], men[1]])
	pass_time(5.0)
	ok("two could come back", orders.back_in_who(v) == [men[0], men[1]])
	v.bay.walk = 3.0
	ok("one is called", orders.back_in(v, [men[0]]) == "" and orders.is_coming(v, men[0]) and not orders.is_coming(v, men[1]))
	pass_time(4.0)
	ok("he is aboard again", men[0].carrier == v and not orders.is_coming(v, men[0]) and orders.back_in_who(v) == [men[1]])
	orders.back_in(v, [men[1]])
	ok("the other changes his mind", orders.stay(v, [men[1]]) == "" and not orders.is_coming(v, men[1]))
	pass_time(5.0)
	ok("and stays out, where he is", men[1].carrier == null and men[1].doing == "go")
	v.bay.seats = 3
	ok("no seat free", orders.back_in(v, [men[1]]) == "why.full")
	v.bay.seats = 12
	men[1].position = Vector3(300, 0, 0)
	ok("too far", orders.back_in_who(v).is_empty() and orders.back_in(v, [men[1]]) == "why.too_far")
	men[1].position = Vector3.ZERO
	v.bay.walk = 1000.0
	orders.back_in(v, [men[1]])
	pass_time(45.0)
	ok("he never arrives, and the player hears of it: %s" % [heard], heard == ["news.not_in"] and not orders.is_coming(v, men[1]))
	v = begin("APC", 4)
	orders.everyone(v)
	pass_time(5.0)
	v.bay.seats = 2
	ok("only as many as fit", orders.back_in(v, orders.back_in_who(v)) == "" and v.riders().size() == 2 and heard == ["news.only_some"])


func think_again() -> void:
	var v = begin()
	v.bay.door = 2.0
	var men: Array = v.riders()
	orders.out(v, [men[0], men[1]])
	var said: String = orders.stay(v, [men[1]])
	if Net.guest:
		ok("too late to call him back here, and said so", said == "why.too_late")
		way.now_is = "battle"
		ok("in a battle with its own program it works", orders.stay(v, [men[1]]) == "")
	else:
		ok("called back from the door", said == "")
	pass_time(8.0)
	ok("one is out, the other stayed", men[0].carrier == null and men[1].carrier == v and not orders.is_leaving(v, men[1]))
	ok("without a word about it", heard.is_empty())


func helicopter() -> void:
	var v = begin("HIND", 4)
	var men: Array = v.riders()
	var State: Dictionary = v.heli.get_script().get_script_constant_map()["State"]
	if Net.guest:
		ok("on the ground somebody else's match knows only everybody", orders.out(v, [men[0]]) == "why.helicopter_everyone")
		way.now_is = "battle"
	ok("on the ground one man can go", orders.why_not(v, men[0]) == "" and orders.out(v, [men[0]]) == "")
	pass_time(3.0)
	ok("he does, and only he", men[0].carrier == null and v.riders().size() == 3)
	ok("nothing to land", not orders.can_land(v) and orders.land(v) == "why.no_landing")
	v.heli.state = State["HOVER"]
	ok("in the air nobody goes alone", orders.out(v, [men[1]]) == "why.air" and orders.why_not_all(v) == "")
	ok("nor comes in", orders.back_in(v, [men[0]]) == "why.air_in")
	ok("it can be told to land", orders.can_land(v) and orders.land(v) == "" and game.command.told[-1] == ["land", v])
	v.heli.state = State["LANDING"]
	ok("once", not orders.can_land(v))
	v.heli.state = State["HOVER"]
	v.bay.door = 20.0
	ok("everybody goes by rope", orders.everyone(v) == "")
	pass_time(70.0)
	ok("that may take long: %s" % [heard], heard.is_empty() and v.riders().is_empty())
	if Net.guest:
		v = begin("HIND", 4)
		way.now_is = "battle"
		way.works = false
		orders.out(v, [v.riders()[0]])
		ok("nobody over there: the player hears why", heard == ["why.helicopter_everyone"])


func things_vanish() -> void:
	var v = begin()
	var men: Array = v.riders()
	orders.out(v, [men[0], men[1], men[2]])
	men[0].free()
	pass_time(1.4)
	men[1].dead = true
	pass_time(0.4)
	ok("a deleted man and a dead one", orders.why_not(v, men[0]) == "why.man_gone" and not orders.is_leaving(v, men[0]))
	pass_time(1.0)
	game.vehicles.clear()
	v.free()
	pass_time(1.0)
	ok("a deleted vehicle", orders.everyone(v) == "why.vehicle_gone" and orders.out(v, [men[2]]) == "why.vehicle_gone"
			and orders.back_in_who(v).is_empty() and not orders.can_land(v) and not orders.is_leaving(v, men[2])
			and orders.stay(v, men) == "why.vehicle_gone")
	v = game.vehicle("APC", 0, 3)
	orders.out(v, [v.riders()[0]])
	v.bay.step(1.0)
	pass_time(3.0)
	ok("and the next one works", v.riders().size() == 2 or not game.vehicles.has(v))
	orders.let_go()
	ok("nothing is kept", orders._leaving.is_empty() and orders._coming.is_empty() and orders._outside.is_empty())


func another_vehicle() -> void:
	var v = begin()
	var other = game.vehicle("TRUCK", 0, 2)
	var command = game.command
	command.selected_men = [v.riders()[0].brain]
	ok("another vehicle is chosen in place of all before", orders.choose(other) == "" and command.selected_vehicles == [other]
			and command.selected_men.is_empty() and command.told.back() == ["choose", [other], -1])
	ok("and the camera goes there only when asked", orders.look_at(v) == "" and command.told.back() == ["choose", [v], 0])
	# The window can show one of several.
	command.selected_vehicles = [v, other]
	var man = other.riders()[0]
	ok("one man out of the second of two chosen", orders.out(other, [man]) == "")
	pass_time(3.0)
	ok("only he, and both are still chosen", man.carrier == null and other.riders().size() == 1 and v.riders().size() == 4
			and command.selected_vehicles == [v, other])
	command.not_mine = [other]
	ok("not somebody else's", orders.choose(other) == "why.not_yours")
	command.not_mine = []
	command.selected_vehicles = [other]
	command.refuses = true
	ok("the game says no", orders.choose(v) == "why.refused")
	command.refuses = false
	other.dead = true
	ok("not a lost one", orders.choose(other) == "why.vehicle_gone" and orders.look_at(null) == "why.vehicle_gone")


func how_they_get_out() -> void:
	var v = begin()
	ok("one at a time", orders.exits(v) == {"how": "each", "why": ""})
	var cart = game.vehicle("CART", 0, 3)
	var how: Dictionary = orders.exits(cart)
	var men: Array = cart.riders()
	if Net.guest:
		ok("a small one all at once, with the reason", how == {"how": "together", "why": "why.small"}
				and orders.why_not(cart, men[0]) == "why.small" and orders.out(cart, [men[0]]) == "why.small")
		ok("everybody can", orders.why_not_all(cart) == "")
		way.now_is = "battle"
	ok("or one at a time where we reach the battle", orders.exits(cart)["how"] == "each")
	way.now_is = "asked" if Net.guest else "here"
	var heli = game.vehicle("HIND", 0, 3)
	ok("a helicopter: %s" % orders.exits(heli)["how"], orders.exits(heli)["how"] == ("together" if Net.guest else "each"))
	heli.heli.state = 1
	ok("in the air together", orders.exits(heli) == {"how": "together", "why": "why.air"})
	cart.bay.seats = 0
	ok("one without seats", orders.exits(cart) == {"how": "nobody", "why": "why.no_riders"})
	orders._cover_rule = false
	ok("the game's rule is gone", orders.exits(v) == ({"how": "unknown", "why": "why.not_sure"} if Net.guest else {"how": "each", "why": ""}))
	ok("one is still offered", orders.why_not(v, v.riders()[0]) == "")
	orders._off["out"] = true
	ok("the order is gone", orders.exits(v) == {"how": "together", "why": "why.update"} and orders.why_not(v, v.riders()[0]) == "why.update")


# Others get out though we sent one, or he doesn't.
func learns() -> void:
	for wrong in ["others", "nobody"]:
		var v = begin("APC", 9)
		var tank = game.vehicle("TANK", 0, 0, 3)
		var others := func():
			for man in v.riders():
				v.lets_out(man)
		for turn in 2:
			ok("%s, order %d is offered" % [wrong, turn + 1], orders.exits(v)["how"] == "each")
			var inside: Array = v.riders()
			if wrong == "others":
				orders.out(v, [inside[0]])
				others.call()
				pass_time(12.0)
				for man in inside.slice(4):      # some climb in again by themselves
					v.takes(man)
			else:
				game.command.refuses = true
				v.bay.door = 1000.0
				orders.out(v, [inside[0]])
				game.command.refuses = false
				if orders.is_leaving(v, inside[0]):
					pass_time(40.0)
				v.bay.queue.clear()
				orders._leaving.clear()
				pass_time(4.0)
		ok("%s: then all at once: %s" % [wrong, orders.exits(v)], orders.exits(v) == {"how": "together", "why": "why.learned"})
		ok("said once: %s" % [heard], heard.count("news.learned") == 1)
		ok("another kind isn't touched", orders.exits(tank)["how"] == "each")
	# What isn't a fault
	var v = begin("APC", 8)
	for turn in 3:
		var men: Array = v.riders()
		orders.out(v, [men[0]])
		pass_time(0.2)
		if turn == 0:
			orders.everyone(v)
			pass_time(12.0)
			for man in men:
				v.takes(man)
		elif turn == 1:
			for man in men.slice(1):
				man.brain.set_meta(&"his_ms", 99)
				v.lets_out(man)
			pass_time(12.0)
			for man in men:
				v.takes(man)
		else:
			for man in men.slice(1):
				man.dead = true
			pass_time(12.0)
	ok("other orders and losses don't count: %s" % [orders._strikes], orders._strikes.is_empty())
	v = begin("APC", 8)
	for turn in 2:
		orders._strikes[orders._sort(v)] = 1
		orders.out(v, [v.riders()[0]])
		pass_time(8.0)
	ok("one that works wipes the slate", orders._strikes.is_empty())


func pause() -> void:
	var v = begin()
	orders.out(v, [v.riders()[0]])
	paused = true
	orders.tick()
	OS.delay_msec(300)
	orders.tick()
	ok("time stands still in a pause", orders._clock == 0.0)
	paused = false
	orders.tick()
	OS.delay_msec(300)
	orders.tick()
	ok("and goes on after it (%.2f)" % orders._clock, orders._clock > 0.2 and orders._clock < 1.1)
