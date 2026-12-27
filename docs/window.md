# The window

`dismount/window/` draws one vehicle and says what the player wants. It knows neither the game nor a file, so it can be tried without the game:

```
godot --path dev/window                           try it by hand: 1 to 7 another vehicle, F2 the keys
godot --path dev/window -- --text=150 --contrast --calm
godot --path dev/window --fixed-fps 60 -- --pictures=<folder>
godot --headless --path dev/window --script try.gd
```

Whoever loads it compiles `look`, `signs`, `drawing`, `seat_row` and `window` from text, makes one `window` and calls `set_up(scripts, words)`.

| Call | What it does |
|---|---|
| `show_vehicle(view)` | Shows it. As often as you like: only what changed is built, and the same view again costs nearly nothing. Another `id` forgets who was picked. |
| `close()` | Away with it. |
| `follow(wishes)` | `text_size` (100 to 150), `contrast`, `calm` (nothing moves), `right` (the right side of the screen). |
| `use_font(font)` | The font of one of the game's own controls. |
| `take_keys()`, `give_keys_back()` | Until `take_keys` the window takes no key at all. |
| `covers(point)` | Whether a point of the screen is on it. |
| `short`, `corner` | Without the list, and where the player has moved it (`INF`: not at all). Both can be kept and set again. |

## A view

```
{ id, name, note: "" or one advising sentence, picture, picture_top: Texture2D or null, riders: [aboard, seats], more: 0,
  everyone: "" or why not everybody can get out, everyone_says: "" or the key of the button's words,
  can_land: false, out: [ { id, name, state: "out" or "coming_back" } ],
  seats: [ { place, part: "crew", "inside" or "top", at: Vector2(0 to 1 on the picture),
    man: null or { id, name, job, state: "fine", "wounded", "dead", "leaving" or "entering", can_leave, can_stay, why } } ] }
```

- Whatever is missing or strange gets a harmless value. All text goes into plain labels, one line, without invisible characters.
- With `picture_top` there are two layers, and two buttons above the drawing change between them. Without it all seats are on the one picture.
- `job` is a word under `job.` in `text/en.json`, and mostly a sign of its own in `signs.gd`. An unknown one gets the plain man.
- The count and the two buttons count riders, never the crew.

## What it says

`said(message)`: `{do: "out", men}`, `{do: "everyone_out"}`, `{do: "stay", men}`, `{do: "back_in", men}`, `{do: "land"}`, `{do: "close"}`, `{do: "keys", on}`, `{do: "shape", short}`, `{do: "moved", corner}`. The window changes nothing by itself: it waits for the next view.

## Rules

- Light blue is what can be pressed or is picked, orange is what is wrong. Neither is ever the only sign: picked has a tick, wounded a cross, dead an X, who can't leave a lock.
- What has to be pressed never scrolls away. When it gets tight the list scrolls first, then the picture shrinks.
- It has to fit at 1067 x 600 with text at 150 %. `try.gd` measures every made-up vehicle there.
- No control takes the focus with the mouse, because the keys belong to the game.
