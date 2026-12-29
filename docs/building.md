# How Dismount is put together

For everybody who works on the mod. What players need is in the [README](../README.md).

## Parts

| File in `dismount/` | What it does |
|---|---|
| `main.gd` | Connects the parts. Finds the chosen vehicle, asks who is aboard about 5 times a second, hands that to the window, passes on what was pressed. |
| `door.gd` | Other mods can ask Dismount to rest, or to leave some units alone: [for-mods.md](for-mods.md). |
| `game/aboard.gd` | `fleet(vehicles, chosen)` lists all that carry people, for swapping and for the list. `read(v)` says who sits where, as plain data. `men(v, ids)` finds the men behind the numbers in it. |
| `game/plain.gd` | A drawing for a vehicle without a painting, and the seat plan for vehicles of other mods. |
| `game/orders.gd` | Gives the orders: `out`, `everyone`, `stay`, `back_in`, `land`, `choose`, `look_at`. `exits` says how men get out of a vehicle now, worked out anew each time, and stops offering single exits where they failed twice in a row. Each order returns `""` or the key of a sentence that says why not. |
| `game/way.gd` | Which way an order goes, depending on where the battle is worked out. |
| `window/window.gd` | The window. Knows neither the game nor files. `show(view)`, `close()`, and the signal `said(message)`. |
| `vehicles/` | The drawings: `<look>.png`, perhaps `<look>_top.png`, and `<look>.json` with the seats. |
| `text/en.json` | Every word a player reads. |

## Rules

- Only the player's own vehicles. Nothing about an enemy's or an ally's, not even that somebody is aboard.
- Only orders that a player can give in the game, in the same way. Never move or change a man ourselves.
- Each script in `game/` lists what it uses of the game in `NEEDS`. If something is missing, that part stays off and the player is told.
- Values from the game can be deleted objects: `is_instance_valid(v)` comes before everything else.
- A window may only show a battle that is worked out in another program. That is the usual case, so every test runs in both.
- No `class_name` and no `preload`: DefiladeSE loads the scripts from text.

## Drawings

960 x 480, transparent, the vehicle's nose to the right, seen from 50 degrees above its right side with the roof off.

```
{"size": [960, 480], "scale": 90, "origin": [480, 300],
 "seats": [{"id": "inside_1", "at": [0.4, 0.6, 1.1], "uv": [0.52, 0.41], "layer": "in"}]}
```

`at` is forward, left and height in metres. On the drawing that is `x = origin.x + scale * forward` and `y = origin.y - scale * (left * sin 50 + height * cos 50)`. Seats are called `driver`, `gunner`, `inside_1`, `inside_2` and so on, and `top_1`, `top_2`.

## Checks

`python3 dev/check.py` runs all of them, with Godot 4.7.1 as `godot` or in the variable `GODOT`. `--only whole` runs one. `dev/stand_in` is a made-up game with nothing of Defilade but the names the mod uses. A test in `dev/tests/` runs by itself with:

```
godot --headless --path dev/stand_in --script ../tests/whole.gd
```

A released game says nothing about a mistake with something deleted, and may crash. `dev/rough/batter.gd` deletes vehicles and men, ends battles and presses buttons at random. `dev/tests/rough.gd` plays a few such battles in the editor's Godot, which names each mistake. After a change to the mod's code, play more of them in a released build:

```
bash dev/rough/run.sh <Godot editor> <Linux release template> 40
bash dev/rough/run.sh <Godot editor> <Linux release template> speed
```

The second says how long the mod takes with 40 vehicles.

What passes there isn't yet tried in Defilade.

## Tags in mod.json

A tag says what was tried, never what is hoped.

- `battle_process` is for DefiladeSE 1.3.0 and newer. `"works"` goes in after a solo battle in the real game went well both in one program and in two. Until then the line is missing, DefiladeSE keeps solo battles in one program, and it tells the player that Dismount is why. Both ways worked outside the real game (28 December 2026).
- `lobby_mods` is for the mod manager. It has no word yet for a mod like this one, which nobody else needs, but which also gives orders. `"visual"` says that only the picture changes. So the line is missing.
- The mod doesn't ask whether a match is online, because it does the same there. `way.gd` only asks DefiladeSE where the battle is worked out.

## Vehicles without a painted drawing

`game/plain.gd` draws every vehicle in code, in the same view, from a few numbers in `looks.json`. Its top says what they mean. A painted one in `vehicles/` always goes first, if its seats are those of the vehicle.

What other mods add or change gets a seat plan instead (`plan` in `plain.gd`), drawn in code from above, with as many places as the vehicle has in that moment. It claims nothing about how the vehicle looks. `aboard.gd` takes it for:

- a kind of vehicle that isn't among the game's own (`look_of` gives `""`),
- a vehicle whose body was hidden and replaced by another mod's model (`_is_rebuilt`),
- one of ours whose number of seats or crew isn't the painted one (`_fits`).

Nobody can tell from outside when a pack replaces a model under the same name and leaves the seats as they are. Then the painting of the old one stays.

 `name` in `looks.json` is what the window calls the vehicle, and `inside` and `top` choose the word for the places there (`place.` in `text/en.json`).

A vehicle's look is the name of the game's model file in small letters. Three are named differently: `ammo_` goes before that of an ammunition carrier, `_howitzer` behind that of a lorry with a howitzer, and the lorry with an open bed is `m35_open`.
