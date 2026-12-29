# Dismount

A mod for the Steam game Defilade: a window with the seats of the vehicle you have chosen, drawn with its lid off, with everybody's name, and with orders to send out one man or everybody. The user named it and asked for it on 27 December 2026.

**State (28 December 2026): everything planned for 0.1.0 is built, not published. It ran in the real game for the first time that day,** unattended, in four solo skirmishes (battle in one program and in two), and no order went wrong. Before that it was tried in a made-up game (`dev/stand_in`), also in a released build and with the real DefiladeSE 1.3.0, and its orders outside this repository. What comes next is a quarter of an hour played by hand, which also decides about `battle_process`. After it, the "not tried" lines in `README.md`, `README-players.txt` and on the Nexus page change together.

**This repository is public.** Never commit any of these, or put them in an issue or pull request:

- Anything from inside the game's files: code, data, models, pictures, or descriptions of how it works inside. The only names from the game allowed here are those the mod itself has to use.
- Pictures or parts from other mods or games, real logos, signs of real units.
- Names of players, logs from matches, or anybody's private email address. Commit with a noreply address, and don't merge with GitHub's button, because it writes the account's address into the commit.

A release, a tag, a download, or a page anywhere else needs the user's yes each time.

## Layout

`docs/building.md` says which file does what, how the parts talk to each other, and how the drawings are made. Keep it true.

- `dismount/`: the mod, exactly as players copy it into `mods`. The folder's name has to match the `id` in `mod.json`, and DefiladeSE keeps the player's settings under it, so don't change it.
- `dev/check.py`: every check. Run it before pushing.
- `dev/rough/`: plays random, rough battles in a released build, where a mistake with something deleted can crash the game (it did once, 28 December 2026). Run it after changes to the mod's code; `docs/building.md` says how.
- `dev/stand_in/`: the made-up game. When a part starts to use something new of the game, add the name there, with our own simple behaviour.
- `pack.py`: makes the zip in `build/`, which isn't committed. `README-players.txt` becomes `README.txt` in it.

## Rules

- **Only the player's own vehicles** (`chosen` in `main.gd`): never an enemy's or an ally's, also not as a spectator. What the game doesn't show a player, we don't.
- **Only orders that the game lets a player give,** and in the same way. Never move, free or change a man ourselves.
- **Other mods rely on `door.gd`** (The Scenario Box requires Dismount, the user's wish of 29 December 2026). Nothing in it may change its meaning, and it may only take away, never give. `docs/for-mods.md` describes it. `dev/tests/door.gd` tries it.
- **Advise, never forbid.** The game's own online checks stay as they are.
- Most battles are worked out in another program than the one with the window, and there much is unknown to it. So try everything both ways (`Net.guest` in the stand-in).
- Every game name a part uses goes into its `NEEDS`, because the released game skips a missing call and says nothing.
- A value read from the game may have been deleted: `is_instance_valid(v)` comes before `is`, `as`, any call, and any variable with a type.
- No `class_name` and no `preload`: DefiladeSE loads the scripts from text.
- Places inside a vehicle are ours, because the game has none. No text may say that a man really sits there.
- `"battle_process": "works"` in `mod.json` is a promise. It goes in only after tries in the real game with the battle in one and in two programs, and they are repeated after changes to the code.
- Texts say only what was tried, and where. `README.md`, `README-players.txt`, the texts under F9 and the page on Nexus Mods have to agree. No long dashes in them.
- Version: the smallest step each time after 0.1.0. The middle and first number go up only when the user says so.
- Licence: GPL 3.0 only. `dismount/LICENSE` is a copy of `LICENSE`.
