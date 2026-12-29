# Dismount

![Dismount: a carrier with its lid off, men at their seats and getting out](docs/pictures/header.jpg)

**See who sits where in your vehicles, and get them out one by one or all at once.** A mod for the Steam game Defilade.

> **In the making.** There is no download yet. On 28 December 2026 it ran in the real game in four solo skirmishes that played by themselves, two with the battle in one program and two with it in two. Men got out one by one and all at once from a Stryker, a Bradley, an M35 truck, a Leopard and a Black Hawk, by twos from the driving ground vehicles, and the crews stayed. In a match between two copies of the game on one PC (29 December 2026), with the mod at the joining player only, men got out and back in, and both sides counted the same. A match between two players hasn't been tried. The truck got its seats from our test, because a truck you buy in a skirmish carries nobody. This page describes what version 0.1.0 is built to do.

Choose one of your vehicles, and Dismount opens a small window beside the battle: the vehicle drawn with its lid off, every man at a seat with the sign of his job, and a list with everybody's name. Press the arrow beside a man to get him out, pick several and get those out, or let everybody out with one button.

![The window for a Black Hawk: nine men in the cabin, two of them picked](docs/pictures/window.jpg)

*The mod's own window with made-up men, not a picture from the game.*

## What it does

- **A drawing of its own for each vehicle.** The roof is off, so you look at the seats, the engine and the hatches. There are 34.
- **Ready for modpacks.** A vehicle that another mod adds or rebuilds gets a seat plan with as many seats as it has in that moment. Names, exits and orders work the same there. Tried in the real game with a vehicle whose model was swapped for a plain box, not with a real modpack yet.
- **Everybody by name and job.** See at a glance whether the medic or the man with the launcher is aboard, who is wounded, and how many seats are free.
- **One man, some, or everybody.** Send out the engineer and keep the rest under armour.
- **You see beforehand who can get out.** The window asks the running game each time, also for whether a vehicle lets out single men or only everybody.
- **Changed your mind?** Men who got out through the window can be called back in.
- **Men on the roof, too.** Riders on top of a tank or carrier are shown at the places where they sit.
- **All your vehicles in one list.** It shows how full each one is, such as 3/4 or 12/12, from A to Z or with the most men first. Choose one there and it is selected in the game. With several vehicles selected, arrows go from one to the next.
- **Made to be read.** Large text, stronger contrast, less motion, and no information that only a colour tells.
- **Out of the way.** The key End opens and closes it. Under F9 you decide when it opens by itself (when men are aboard, for every vehicle, or never) and on which side of the screen. You can also drag it anywhere by its name.

![An M113 in the window, and beside it the list of vehicles with how full each one is](docs/pictures/list.jpg)

![34 vehicles, each drawn from the side with its roof off](docs/pictures/vehicles.jpg)

It shows only your own vehicles, never an enemy's or an ally's. It never changes the game's own files.

## Good to know

- **Whoever can't leave alone has a crossed-out exit.** Point at it to see why.
- **Driver and gunner stay.** They belong to the vehicle, and the game has no order that lets them out.
- **Helicopters in the air** rope everybody down together. The window can tell the helicopter to land, and there one man alone can get out while you play alone. In a match with others, a helicopter lets out everybody or nobody, on the ground too. The window then says "Everyone out only", and the list of vehicles marks it.
- **A single man gets out behind the vehicle** and stays there until you send him on.
- **Places inside are ours.** The game knows who is aboard, but not on which seat inside each man sits. So the drawing gives everybody a place and keeps it until they leave. Places on top are the game's own.
- It gives the orders that the game already has. Nobody gets out faster or in a way that isn't possible without the mod.

## Without a mouse

| Key | What it does |
|---|---|
| End | Opens and closes the window. With nothing selected, it opens the list of your vehicles |
| Shift+End | Gives the keys to the window |
| Tab, arrows | The next man |
| Space | Picks him |
| Enter | Gets out who is picked, or the man you are at |
| Shift+Enter | Everyone out |
| V, Shift+V | The next selected vehicle, or the one before |
| L | The list of your vehicles |
| Esc | Gives the keys back to the game |

## Online

Dismount is made for playing alone, hosting and joining. Only you need it, and it shows you nothing that the game keeps from you. Tried between two copies of the game on one PC, not yet between two players.

## What it needs

- Defilade on Steam.
- [Defilade Script Extender (DefiladeSE)](https://www.nexusmods.com/defilade/mods/3), which loads mods.

## Installing

Once there is a download:

- **With [Defilade Mod Management](https://www.nexusmods.com/defilade/mods/208):** choose **Add mods**, pick the zip as it is, turn the mod on, and choose **Play with mods**.
- **By hand:** unpack the zip and put the folder `dismount` into the folder `mods` in Defilade's folder.

To remove it, delete that folder. Your saves aren't touched.

## If something is wrong

Open an [issue](https://github.com/NotInTheBand/Defilade-Dismount/issues). Say which vehicle it was, what you pressed, and which versions of Defilade and DefiladeSE you have. A picture of the window helps most. Leave other players' names out.

If an update of Defilade changes something that Dismount needs, that part turns itself off and tells you.

## For people who want to build on it

- [`dismount/`](dismount) is the mod, exactly as it goes into the `mods` folder.
- `python3 dev/check.py` runs the checks, with Godot 4.7.1. `python3 pack.py` makes the zip in `build/`.
- What players notice is in the [changelog](CHANGELOG.md).

## Licence

Copyright (C) 2026 NotInTheBand. Free software under the [GNU General Public License, version 3 only](LICENSE), like our [mod manager](https://github.com/NotInTheBand/Defilade-Mod-Manager) and [The Scenario Box](https://github.com/NotInTheBand/The-Scenario-Box). It comes without any warranty.

An unofficial community project. The mod, its drawings and this page were made with the help of generative AI.
