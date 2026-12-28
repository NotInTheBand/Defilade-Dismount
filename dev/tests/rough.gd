extends SceneTree
# `dev/rough/batter.gd` in the editor's Godot, where every mistake with something deleted is named. The released engine keeps
# quiet about them: see dev/rough/run.sh.

func _initialize() -> void:
	await process_frame
	var batter = load(ProjectSettings.globalize_path("res://").path_join("../rough/batter.gd")).new()
	var wish := OS.get_environment("SEEDS")
	batter.seeds = Array(wish.split(",")).map(func(it): return int(it)) if wish != "" else range(1, 7)
	batter.talk = OS.get_environment("TALK") != ""
	batter.over.connect(func(bad: int) -> void: quit(1 if bad else 0))
	root.add_child(batter)
