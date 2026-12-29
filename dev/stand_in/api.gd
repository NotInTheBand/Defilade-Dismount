extends RefCounted
# A made-up DefiladeSE: what a mod gets as `api`. It remembers what was said, so that tests can look.

const MOD := "../../dismount/"

var mod_dir := ""
var manifest := {"id": "dismount", "try_without_screen": true}
var root: Node
var game: Node
var settings := {}
var specs := {}
var hotkeys := {}
var said: Array = []              # messages on the screen
var logged: Array = []
var battle_actions := {}
var heard: Array = []             # [event, what to call]
var blocked := false              # true: like in a match with others, nothing goes to the battle's process
var place := "window"
var _se := RefCounted.new()


func _init(the_root: Node = null) -> void:
	root = the_root
	mod_dir = ProjectSettings.globalize_path("res://").path_join(MOD).simplify_path()


func resolve_path(path: String) -> String:
	return path if path.is_absolute_path() else mod_dir.path_join(path)

# From text, as DefiladeSE does it. So a `class_name` or `preload` in the mod shows here.
func load_script(path: String) -> GDScript:
	if not FileAccess.file_exists(resolve_path(path)):
		return null
	var script := GDScript.new()
	script.source_code = FileAccess.get_file_as_string(resolve_path(path))
	return script if script.reload() == OK else null

func load_json(path: String, fallback: Variant = {}) -> Variant:
	var data = JSON.parse_string(FileAccess.get_file_as_string(resolve_path(path))) if FileAccess.file_exists(resolve_path(path)) else null
	return fallback if data == null else data

func load_texture(path: String) -> Texture2D:
	if not FileAccess.file_exists(resolve_path(path)):
		return null
	var image := Image.load_from_file(resolve_path(path))
	return ImageTexture.create_from_image(image) if image != null else null

func get_se() -> Object: return _se
func get_game() -> Node: return game
func get_root() -> Window: return root
func get_tree() -> SceneTree: return root.get_tree()
func get_camera() -> Camera3D: return root.get_viewport().get_camera_3d()
func is_in_match() -> bool: return is_instance_valid(game) and game.fighting
func is_online_mp() -> bool: return blocked
func where() -> String: return "both" if blocked else place
func add_overlay(node: Node) -> void: root.add_child(node)

func register_setting(key: String, spec: Dictionary) -> Variant:
	specs[key] = spec
	return get_setting(key)

func get_setting(key: String, fallback: Variant = null) -> Variant:
	return settings.get(key, specs[key].get("default", fallback) if specs.has(key) else fallback)

func set_setting(key: String, value: Variant) -> void:
	settings[key] = value
	if specs.has(key) and specs[key].get("on_change") is Callable:
		specs[key]["on_change"].call(value)

func register_hotkey(id: String, keycode: int, _what: String, what_then: Callable) -> void:
	hotkeys[id] = [keycode, what_then]

func register_quick_button(_id: String, _label: String, _key: String, _then: Callable, _order := 100) -> void: pass
func unregister_quick_button(_id: String) -> void: pass
func on(event: String, then: Callable) -> void: heard.append([event, then])

func emit(event: String, payload: Variant = null) -> void:
	for one in heard.duplicate():
		if one[0] == event and one[1].is_valid():
			one[1].call(payload)

func notify(text: String, kind := "info", _seconds := 3.0) -> void: said.append([kind, text])
func log_info(text: String) -> void: logged.append("info: " + text)
func log_warn(text: String) -> void: logged.append("warn: " + text)
func log_error(text: String) -> void: logged.append("error: " + text)
func register_battle_action(action: String, then: Callable) -> void: battle_actions[action] = then

func in_battle(action: String, values: Dictionary = {}) -> bool:
	if blocked or not battle_actions.has(action):
		return false
	battle_actions[action].call(values)
	return true
