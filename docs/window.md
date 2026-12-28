# The window

`dismount/window/` draws one vehicle and says what the player wants. It knows neither the game nor a file, so it can be tried without the game:

```
godot --path dev/window                           try it by hand: 1 to 7 another vehicle, F2 the keys
godot --path dev/window -- --text=150 --contrast --calm
godot --path dev/window --fixed-fps 60 -- --pictures=<folder>
... --plain                                         every vehicle in its plain drawing, sizes and seats made up
... --art=<folder>                                  with the drawings there, or without it those of the mod
godot --headless --path dev/window -- --try
```

`window.gd` is the door, and the only one that knows DefiladeSE: `setup(api, words)`, `show(view)`, `close()` and `said(message)`. It has the settings for the window under F9 and keeps where the player has put it. `sheet.gd` is what is seen, with `look`, `signs`, `drawing`, `seat_row` and `fleet` (the list of vehicles):

| Call | What it does |
|---|---|
| `show_vehicle(view)` | Shows it. As often as you like: only what changed is built, and the same view again costs nearly nothing. Another `id` forgets who was picked. |
| `close()` | Away with it. |
| `follow(wishes)` | `text_size` (100 to 150), `contrast`, `calm` (nothing moves), `right` (the right side of the screen). |
| `use_font(font)` | The font of one of the game's own controls. |
| `take_keys()`, `give_keys_back()` | Until `take_keys` (Shift+End) the window takes no key at all. Then a hidden field has the focus, by which the game leaves the keys alone, as when somebody writes. |
| `covers(point)` | Whether a point of the screen is on it. |
| `listed`, `by_men` | Whether the list of vehicles is open, and whether the fullest comes first instead of A. |
| `short`, `corner` | Without the list of men, and where the player has moved it (`INF`: not at all). Both can be kept and set again. |

## A view

```
{ id, name, note: "" or one advising sentence, picture, picture_top: Texture2D or null, riders: [aboard, seats], more: 0,
  everyone: "" or why not everybody can get out, everyone_says: "" or the key of the button's words,
  can_land: false, out: [ { id, name, state: "out" or "coming_back" } ],
  exits: { how: "each", "together", "nobody" or "unknown", why },
  fleet: [ { id, name, men, seats, chosen, together } ],
  seats: [ { place, n: 0 or its number, part: "crew", "inside" or "top", at: Vector2(0 to 1 on the picture),
    man: null or { id, name, job, state: "fine", "wounded", "dead", "leaving" or "entering", can_leave, can_stay, why }, why: "" or why nobody sits there } ] }
```

- Whatever is missing or strange gets a harmless value. All text goes into plain labels, one line, without invisible characters.
- `place`, `note`, `everyone` and `why` can be keys of `text/en.json`. What isn't a key is shown as it is.
- With `picture_top` there are two layers, and two buttons above the drawing change between them. Without it all seats are on the one picture.
- `job` is a word under `job.` in `text/en.json`, and mostly a sign of its own in `signs.gd`. An unknown one gets the plain man.
- `fleet` has all of the player's vehicles that can carry people, those that are selected first and in the game's order. From them come "2 of 3 selected" with its arrows, and the list with "3/4", from A to Z or with most men first. While the mouse is on the list nothing changes its place.
- `exits` says how men get out. "together" and "nobody" put a flag at the head and cross out every single exit. "unknown" leaves the single exits and says that they aren't certain. The same sign stands in the list of vehicles at those with `together`.
- `id: 0` without seats means that nothing is selected. Then only the list is there.
- The count and the two buttons count riders, never the crew.

## What it says

`said(message)`: `{do: "out", men}`, `{do: "everyone_out"}`, `{do: "stay", men}`, `{do: "back_in", men}`, `{do: "land"}`, `{do: "show", id}` for another selected vehicle, `{do: "choose", id}` for one that isn't selected yet, and `{do: "close"}`. The sheet also tells the door `{do: "keys", on}`, `{do: "shape", short, list, by_men}` and `{do: "moved", corner}`. The window changes nothing by itself: it waits for the next view.

## Rules

- Light blue is what can be pressed or is picked, orange is what is wrong. Neither is ever the only sign: picked has a tick, wounded an exclamation mark, dead an X, and the exit of whoever can't leave is crossed out.
- Whoever can't get out alone has a reason, the crew too. It stands beside the mouse as soon as that is on the man, in the list or on the drawing, and with the keys in the line below the drawing.
- The list of vehicles stands beside the window, on the side with room. On a small screen it lies on the window and goes once a vehicle was pressed.
- With the keys: V and Shift+V for the next and the last selected vehicle, L for the list, there the arrows and Enter.
- What has to be pressed never scrolls away. When it gets tight the list scrolls first, then the picture shrinks.
- It has to fit at 1067 x 600 with text at 150 %. `try.gd` measures every made-up vehicle there.
- No control takes the focus with the mouse, because the keys belong to the game.
