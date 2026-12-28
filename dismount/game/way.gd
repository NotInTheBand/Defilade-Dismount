extends RefCounted
# Which way an order goes to the battle, and the part of us that waits in the battle's own process.
#
# A battle can run in three places, and `now` says which it is:
#   "here"    in this window. An order is carried out right here.
#   "battle"  a solo battle in a process of its own. `send` hands the order to our half there.
#   "asked"   somebody else's match, or our own hosted one with its own process. DefiladeSE carries nothing across there, so
#             only orders that the game sends by itself work.
#
# main.gd loads this in every process:
#   way.setup(api)
#   way.answer("out", func(vehicle, men: Array, more: Dictionary): ...)    in _mod_init, or our half in the battle is deaf
#   way.send("out", vehicle, men, more, func(): <ask the game instead>)    in the window, if `now` is "battle"
#   way.tick(delta)                                                        in every frame of the window
#
# Men and vehicles can't be sent, so their numbers in the match go across. `answer` gets living men who are aboard that
# vehicle, and nothing else: what is wrong is left out, and if nobody is left, the answer isn't called.

const NEEDS := {
	"res://scripts/core/net.gd": ["puppet/0"],
	"res://scripts/core/net_game.gd": ["id_of/1", "obj/1"],
	"res://scripts/core/game.gd": ["net_game", "vehicles", "human_team/1"],
	"res://scripts/vehicles/vehicle.gd": ["dead", "team"],
	"res://scripts/units/soldier.gd": ["carrier", "dead", "team"],
}

const MOST := 64          # men in one order
const PATIENCE := 25.0    # seconds until the first man has to be out, or the game is asked instead. A pause doesn't count.
                          # Men need 7 seconds to get out of a helicopter, and big battles run slower than the clock.

var api
var _net                  # the game's script about the connection
var _answers := {}        # action -> Callable(vehicle, men, more)
var _waiting := []        # orders sent across, of which nothing was seen yet
var _deaf := 0            # the battle in which nobody answered, by the id of its connection


func setup(the_api, _parts := {}) -> void:
	api = the_api


## The mod goes. A letter that is still on its way finds nobody.
func let_go() -> void:
	_answers.clear()
	_waiting.clear()
	api = null


static func in_battle_process() -> bool:
	return DisplayServer.get_name() == "headless"


func now() -> String:
	if not _is_puppet():
		return "here"
	if _can_send() and _deaf != _battle():
		return "battle"
	return "asked"


## Before the first battle, in both processes: DefiladeSE only takes what is registered.
func answer(action: String, what: Callable) -> void:
	_answers[action] = what
	if api != null and api.has_method("register_battle_action"):
		api.register_battle_action(action, func(values): _came(action, values))


## False if it couldn't be sent. Then nothing has happened and the caller asks the game. `otherwise` is called once if it was
## sent and nobody has left the vehicle after PATIENCE, for example because the mod was switched on after the battle began.
func send(action: String, vehicle, men: Array, more := {}, otherwise := Callable()) -> bool:
	if now() != "battle" or not is_instance_valid(vehicle):
		return false
	var game = api.get_game()
	var ids := []
	var known := []
	for man in men:
		var id := _id(game, man)
		if id > 0 and ids.size() < MOST:
			ids.append(id)
			known.append(man)
	var hull := _id(game, vehicle)
	if hull <= 0 or ids.is_empty():
		return false
	if not api.in_battle(action, {"v": hull, "men": ids, "more": more}):
		return false
	if otherwise.is_valid():
		_waiting.append({"men": known, "vehicle": vehicle, "left": PATIENCE, "otherwise": otherwise, "battle": _battle()})
	return true


## The player has thought better of it, so nobody has to follow that order up.
func forget(men: Array) -> void:
	for order in _waiting:
		order["men"] = order["men"].filter(func(man): return is_instance_valid(man) and not men.has(man))


func tick(delta: float) -> void:
	if _waiting.is_empty() or api == null or api.get_tree().paused:
		return
	var battle := _battle()
	var on := []
	for order in _waiting:
		if order["battle"] != battle or not is_instance_valid(order["vehicle"]) or order["vehicle"].dead:
			continue
		var left := false
		var alive := 0
		for man in order["men"]:
			if not is_instance_valid(man) or man.dead:
				continue
			alive += 1
			left = left or man.carrier != order["vehicle"]
		if left or alive == 0:
			continue
		order["left"] -= minf(delta, 0.1)
		if order["left"] > 0.0:
			on.append(order)
			continue
		_deaf = battle
		if api.has_method("log_info"):
			api.log_info("The battle's own process didn't answer. For the rest of this battle the game is asked instead.")
		order["otherwise"].call()
	_waiting = on


# In the battle's process, or in the only one.
func _came(action: String, values) -> void:
	if not (values is Dictionary) or not _answers.has(action) or _is_puppet():
		return
	var game = api.get_game()
	var list = values.get("men")
	if game == null or not (list is Array) or list.size() > MOST:
		return
	var vehicle = _thing(game, values.get("v"))
	if vehicle == null or not game.vehicles.has(vehicle) or vehicle.dead or not game.human_team(int(vehicle.team)):
		return
	var men := []
	for id in list:
		var man = _thing(game, id)
		if man != null and man.get("carrier") == vehicle and not man.dead and int(man.team) == int(vehicle.team) and not men.has(man):
			men.append(man)
	var more = values.get("more")
	if not men.is_empty():
		_answers[action].call(vehicle, men, more if more is Dictionary else {})


# DefiladeSE says "window" only for a solo battle in a process of its own, never in a match with others.
func _can_send() -> bool:
	return api != null and api.has_method("in_battle") and api.has_method("where") and api.where() == "window"


# The game's window only shows what another process works out: a joined player's, and that of a battle with its own process.
func _is_puppet() -> bool:
	if _net == null and ResourceLoader.exists("res://scripts/core/net.gd"):
		_net = load("res://scripts/core/net.gd")
	return _net != null and bool(_net.puppet())


# One number for each battle, so that a deaf one is forgotten with the next.
func _battle() -> int:
	var game = api.get_game() if api != null else null
	var arena = game.get("arena") if is_instance_valid(game) else null
	return arena.get_instance_id() if typeof(arena) == TYPE_OBJECT and is_instance_valid(arena) else -1


func _id(game, what) -> int:
	if not is_instance_valid(what) or not is_instance_valid(game) or not is_instance_valid(game.net_game):
		return 0
	return int(game.net_game.id_of(what))


func _thing(game, id):
	if typeof(id) != TYPE_INT or id <= 0 or not is_instance_valid(game.net_game):
		return null
	var what = game.net_game.obj(id)
	return what if typeof(what) == TYPE_OBJECT and is_instance_valid(what) else null
