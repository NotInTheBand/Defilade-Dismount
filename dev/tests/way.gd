extends SceneTree
# Tries dismount/game/way.gd with a made-up game and a made-up DefiladeSE. It needs nothing from Defilade:
#   godot --headless --script dev/tests/way.gd
# Every line has to say `ok`.

class Net:
	var is_puppet := false
	func puppet() -> bool: return is_puppet

class Man extends Node:
	var dead := false
	var team := 0
	var carrier = null

class Hull extends Node:
	var dead := false
	var team := 0

class Numbers extends Node:
	var all := {}
	func id_of(what) -> int:
		for id in all:
			if is_same(all[id], what): return id
		return 0
	func obj(id: int): return all.get(id)

class Game extends Node:
	var net_game := Numbers.new()
	var vehicles := []
	var arena := Node.new()
	func human_team(team: int) -> bool: return team == 0

# As DefiladeSE 1.3.0: `other` is the one in the battle's process.
class Api:
	var tree: SceneTree
	var game
	var place := "window"
	var online := false
	var other = null
	var actions := {}
	var sent := []
	func get_tree() -> SceneTree: return tree
	func get_game(): return game
	func where() -> String: return place
	func is_online_mp() -> bool: return online
	func log_info(_what) -> void: pass
	func register_battle_action(action: String, what: Callable) -> void: actions[action] = what
	func in_battle(action: String, values: Dictionary) -> bool:
		sent.append(values)
		if other != null and other.actions.has(action):
			other.actions[action].call(bytes_to_var(var_to_bytes(values)))
		return true

# As DefiladeSE before 1.3.0
class OldApi:
	var game
	func get_game(): return game

var wrong := 0
var ours: GDScript


func ok(what: String, yes: bool) -> void:
	print("ok     " if yes else "WRONG  ", what)
	wrong += 0 if yes else 1


# One process: a vehicle with three men aboard, one beside it and one enemy inside.
func side(puppet: bool, place: String) -> Dictionary:
	var api := Api.new()
	api.tree = self
	api.place = place
	api.game = Game.new()
	var hull := Hull.new()
	api.game.vehicles.append(hull)
	api.game.net_game.all[1] = hull
	var men := []
	for i in 5:
		var man := Man.new()
		man.carrier = hull if i != 3 else null
		man.team = 1 if i == 4 else 0
		api.game.net_game.all[10 + i] = man
		men.append(man)
	var way = ours.new()
	way._net = Net.new()
	way._net.is_puppet = puppet
	way.setup(api)
	var it := {"api": api, "way": way, "hull": hull, "men": men, "got": []}
	way.answer("out", func(vehicle, who, more): it["got"].append([vehicle, who, more]))
	return it


func _initialize() -> void:
	ours = load("res://dismount/game/way.gd") if ResourceLoader.exists("res://dismount/game/way.gd") else null
	if ours == null:
		ours = GDScript.new()
		ours.source_code = FileAccess.get_file_as_string("dismount/game/way.gd")
		ours.reload()
	_which()
	_across()
	_hostile()
	_no_answer()
	print("%d wrong" % wrong)
	quit(1 if wrong > 0 else 0)


func _which() -> void:
	var w := side(false, "both")
	ok("a battle in this window: here", w.way.now() == "here")
	ok("nothing is sent then", not w.way.send("out", w.hull, [w.men[0]]) and w.api.sent.is_empty())
	w = side(true, "window")
	ok("a solo battle in its own process: battle", w.way.now() == "battle")
	w.api.online = true
	ok("a match with others: asked", w.way.now() == "asked")
	ok("nothing is sent in a match", not w.way.send("out", w.hull, [w.men[0]]) and w.api.sent.is_empty())
	w = side(true, "both")
	ok("DefiladeSE knows of no battle elsewhere: asked", w.way.now() == "asked")
	var old := OldApi.new()
	old.game = w.api.game
	w.way.setup(old)
	w.way.answer("out", func(_v, _m, _x): pass)
	ok("a DefiladeSE without the way across: asked", w.way.now() == "asked")


func _across() -> void:
	var w := side(true, "window")
	var b := side(false, "battle")
	w.api.other = b.api
	ok("sent", w.way.send("out", w.hull, [w.men[0], w.men[2]], {"slow": true}))
	ok("the battle's own vehicle and men are meant", b.got.size() == 1 and b.got[0][0] == b.hull and b.got[0][1] == [b.men[0], b.men[2]])
	ok("the rest comes along", b.got[0][2] == {"slow": true})
	ok("nothing runs in the window", w.got.is_empty())
	ok("whoever isn't aboard there stays out of it", w.way.send("out", w.hull, [w.men[1], w.men[3]]) and b.got[1][1] == [b.men[1]])
	b.men[1].dead = true
	w.way.send("out", w.hull, [w.men[1]])
	ok("a dead man isn't ordered", b.got.size() == 2)
	b.hull.dead = true
	w.way.send("out", w.hull, [w.men[0]])
	ok("nothing happens to a wreck", b.got.size() == 2)
	ok("a man without a number isn't sent", not w.way.send("out", w.hull, [Man.new()]))
	var gone := Man.new()
	gone.free()
	ok("a deleted man isn't sent", not w.way.send("out", w.hull, [gone]))
	w.hull.free()
	ok("a deleted vehicle isn't sent", not w.way.send("out", w.hull, [w.men[0]]))


func _hostile() -> void:
	var b := side(false, "battle")
	var come: Callable = b.api.actions["out"]
	for bad in [null, 7, "x", [], {}, {"v": 1}, {"v": 1, "men": 5}, {"v": "1", "men": [10]}, {"v": 99, "men": [10]}, {"v": 10, "men": [11]},
			{"v": 1, "men": ["10", null, 1.5, -1, {}, [10]]}, {"v": 1, "men": [1, 13, 14, 99]}, {"v": -1, "men": [10]}]:
		come.call(bad)
	var many := []
	many.resize(5000)
	many.fill(10)
	come.call({"v": 1, "men": many})
	ok("nonsense changes nothing", b.got.is_empty())
	come.call({"v": 1, "men": [10, 10, 10], "more": 5})
	ok("a man named three times goes once", b.got.size() == 1 and b.got[0][1] == [b.men[0]] and b.got[0][2] == {})
	b.hull.team = 1
	b.men[4].carrier = b.hull
	come.call({"v": 1, "men": [14]})
	ok("no order to a side that no player leads", b.got.size() == 1)
	b.hull.team = 0
	b.men[2].free()
	come.call({"v": 1, "men": [12]})
	ok("no order to a deleted man", b.got.size() == 1)
	b.way._net.is_puppet = true
	come.call({"v": 1, "men": [10]})
	ok("no order where the battle doesn't run", b.got.size() == 1)


func _wait(w: Dictionary, seconds: float) -> void:
	for i in int(seconds * 20.0):
		w.way.tick(0.05)


func _no_answer() -> void:
	var w := side(true, "window")
	var asked := [0]
	var ask := func(): asked[0] += 1
	w.way.send("out", w.hull, [w.men[0]], {}, ask)
	_wait(w, 4.0)
	ok("it waits a while", asked[0] == 0)
	paused = true
	_wait(w, 60.0)
	paused = false
	ok("a pause doesn't count", asked[0] == 0)
	_wait(w, 2.0)
	ok("nobody answers: the game is asked, once", asked[0] == 1)
	_wait(w, 20.0)
	ok("and not again", asked[0] == 1)
	ok("for the rest of this battle it's asked at once", w.way.now() == "asked")
	w.api.game.arena = Node.new()
	ok("the next battle gets another chance", w.way.now() == "battle")
	w.way.send("out", w.hull, [w.men[0], w.men[1]], {}, ask)
	w.men[1].carrier = null
	_wait(w, 20.0)
	ok("one man out is answer enough", asked[0] == 1 and w.way.now() == "battle")
	w.way.send("out", w.hull, [w.men[0]], {}, ask)
	w.way.forget([w.men[0]])
	_wait(w, 20.0)
	ok("an order taken back isn't followed up", asked[0] == 1)
	w.way.send("out", w.hull, [w.men[0]], {}, ask)
	w.men[0].free()
	_wait(w, 20.0)
	ok("nor one to a man who is gone", asked[0] == 1)
	w.way.send("out", w.hull, [w.men[2]], {}, ask)
	w.hull.free()
	_wait(w, 20.0)
	ok("nor one to a vehicle that is gone", asked[0] == 1)
	w = side(true, "window")
	w.way.send("out", w.hull, [w.men[0]], {}, ask)
	w.api.game.arena = Node.new()
	_wait(w, 20.0)
	ok("nor one from the battle before", asked[0] == 1)
