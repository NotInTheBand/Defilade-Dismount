# For other mods

A mod can ask Dismount to rest for a while, or to leave some units alone. The Scenario Box does that in missions. Tried outside the real game only (29 December 2026).

The two find each other by DefiladeSE's events, whichever is loaded first:

```gdscript
var dismount                                      # the door, or null

func _mod_init(api):
	api.on("dismount_here", func(found): _join(found.door))
	var ask := {}
	api.emit("dismount_connect", ask)             # answered at once
	if ask.has("door"):
		_join(ask.door)

func _join(door):
	dismount = door
	dismount.closed.connect(func(): dismount = null)

func _mod_unload():
	if dismount != null:
		dismount.leave("my_mod")
```

| Function | What it does |
|---|---|
| `rest(id, on)` | While one mod wants it, the window stays closed and its key does nothing. `id` is that of your mod |
| `only(id, may)` | `may(unit) -> bool` is asked for each vehicle and man of the player's. A vehicle that may not isn't in the window. A man who may not stays aboard, also when everybody else gets out, and the window says why. It is asked often, so it has to be quick. `only(id)` takes it back |
| `leave(id)` | Takes back both |
| `is_open()` | `false` once Dismount is switched off or reloaded. It also sends `closed`, and a new door comes with `dismount_here` |

- This only ever takes something away. Nobody can give a player more vehicles than the game does.
- The game's own keys and buttons aren't touched. With them, players do what they always could.
- `version` beside `door` is the number of this interface, 1 for now.
- In a program that only works out a battle there is no window, and so no door.
