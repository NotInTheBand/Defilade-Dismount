extends RefCounted
# How another mod asks Dismount to rest for a while, or to leave some units alone. Described in docs/for-mods.md.
#
# It only ever makes less of what a player may do here, never more: see `_is_ours` in main.gd and `_wrong_vehicle` in
# game/orders.gd. An asker can be gone at any time, so whatever it handed over is looked at before each use.

signal closed                     # Dismount is switched off or reloaded. A new door says HERE when it is back

const CONNECT := "dismount_connect"
const HERE := "dismount_here"
const SPEAKS := 1                 # the number of this interface. Raise it only if something stops working as before

var _open := false
var _asks := {}                   # id of a mod -> {"rest": bool, "may": Callable}


func open(api) -> void:
	_open = true
	api.on(CONNECT, _asked)
	api.emit(HERE, {"door": self, "version": SPEAKS})


func close() -> void:
	_open = false
	_asks.clear()
	closed.emit()


func is_open() -> bool:
	return _open


func _asked(ask = null) -> void:
	if ask is Dictionary and _open:
		ask["door"] = self
		ask["version"] = SPEAKS


# ---- For other mods

# As long as one mod wants it, there is no window, and the key does nothing.
func rest(id: String, on: bool) -> void:
	if _open:
		_of(id)["rest"] = on


# `may(unit) -> bool` says for a vehicle or a man of the player's whether they may be sent about here. Without it, all may.
func only(id: String, may_ := Callable()) -> void:
	if _open:
		_of(id)["may"] = may_


func leave(id: String) -> void:
	_asks.erase(id)


# ---- For Dismount

func rests() -> bool:
	return _asks.values().any(func(ask): return ask["rest"])


func may(unit) -> bool:
	for ask in _asks.values():
		if ask["may"].is_valid() and not ask["may"].call(unit):
			return false
	return true


func _of(id: String) -> Dictionary:
	if not _asks.has(id):
		_asks[id] = {"rest": false, "may": Callable()}
	return _asks[id]
