extends Node
# The first scene of the released build. SEEDS, STEPS and TALK come from run.sh.

func _ready() -> void:
	if OS.get_environment("SEEDS") == "speed":
		add_child(load("res://speed.gd").new())
		return
	var batter = load("res://batter.gd").new()
	batter.mod_dir = OS.get_environment("DISMOUNT")
	batter.seeds = Array(OS.get_environment("SEEDS").split(",")).map(func(it): return int(it))
	batter.steps = int(OS.get_environment("STEPS"))
	batter.talk = OS.get_environment("TALK") != ""
	batter.over.connect(func(bad: int) -> void: get_tree().quit(1 if bad else 0))
	add_child(batter)
