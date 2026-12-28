extends Node
# How long the mod takes with 40 chosen vehicles full of men, in thousandths of a second: in a picture without a look at
# them, in one with a look, and when two men get out. Also what is left behind when the mod is switched off and on again.

const Batter := preload("res://batter.gd")
var game
var mod
var made

func _ready() -> void:
	made = Batter.new()
	made.seeds = []
	made.mod_dir = OS.get_environment("DISMOUNT")
	add_child(made)
	await get_tree().process_frame
	for guest: bool in [false, true]:
		made.Net.guest = guest
		game = made.Game.new()
		made.add_child(game)
		made.game = game
		for i in 40:
			game.vehicle(["APC", "TRUCK", "TANK", "HIND"][i % 4], 0, 0 if i % 4 == 2 else 8, 6 if i % 4 == 2 else 0)
		for i in 400:           # and as many on foot
			game.soldier(i % 2)
		made._mod_on()
		mod = made.mod
		mod.set_process(false)
		game.command.selected_vehicles = game.vehicles.duplicate()
		for listed: bool in [false, true]:
			mod.window.sheet.listed = listed
			for i in 30:
				await _picture(true)
			var quiet := []
			var look := []
			for i in 200:
				quiet.append(await _picture(false))
				look.append(await _picture(true))
			_tell("%s, list %s: a picture without a look" % ["a window that only shows" if guest else "here", "open" if listed else "closed"], quiet)
			_tell("  with a look (five a second)", look)
		var change := []
		for i in 30:
			var man = game.vehicles[0].riders()[0]
			man.hp = 10.0 if man.hp > 50.0 else 100.0
			change.append(await _picture(true))
		_tell("  with a look at something new", change)
		made._do_mod()
		game.free()
	await get_tree().process_frame
	await get_tree().process_frame
	var before := 0
	for i in 12:
		made.game = null
		made._mod_on()
		await get_tree().process_frame
		made._do_mod()
		made._late.clear()
		made.api = null
		await get_tree().process_frame
		if i == 1:
			before = int(Performance.get_monitor(Performance.OBJECT_COUNT))
	print("left behind by one off and on: %.1f objects" % ((Performance.get_monitor(Performance.OBJECT_COUNT) - before) / 10.0))
	get_tree().quit()

func _picture(with_look: bool) -> float:
	mod._wait = 0.0 if with_look else 1.0
	mod._beat = mod._wait
	var began := Time.get_ticks_usec()
	mod._process(0.001)
	var took := (Time.get_ticks_usec() - began) / 1000.0
	if with_look:
		await get_tree().process_frame
	return took

func _tell(what: String, times: Array) -> void:
	times.sort()
	print("%s: %.3f ms usually, %.3f in one of twenty" % [what, times[times.size() / 2], times[times.size() * 95 / 100]])
