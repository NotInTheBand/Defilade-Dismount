extends Node
## The door of the window: `main.gd` says `show(view)` and `close()`, and hears `said(message)`.
##
## It loads the other scripts, has the player's settings under F9 and keeps where the player has put the window.
## What is seen is in `sheet.gd`. docs/window.md tells more.

signal said(message: Dictionary)

const PARTS := ["look", "signs", "drawing", "seat_row", "fleet", "sheet"]
## Above everything the game shows in a battle, below its pages: shop, pause menu, end of the battle.
const LAYER := 30
const TEXT := ["Usual", "Large", "Very large"]
const SIZES := [100, 125, 150]
const SIDES := ["Left", "Right"]
## Messages that nobody but us needs.
const OURS := ["keys", "shape", "moved"]

var api
var sheet
var _layer: CanvasLayer
var _wishes := {}
var _looks_for_font := 3           # so often it is looked for


func setup(the_api, words: Dictionary) -> void:
	api = the_api
	var parts := {}
	for part: String in PARTS:
		var script: GDScript = api.load_script("window/%s.gd" % part)
		if script == null:
			api.log_error("The file window/%s.gd is missing or damaged, so there is no window." % part)
			return
		parts[part] = script
	_settings()
	_layer = CanvasLayer.new()
	_layer.layer = LAYER
	add_child(_layer)
	sheet = parts.sheet.new()
	sheet.set_up(parts, words)
	_layer.add_child(sheet)
	sheet.said.connect(_said)
	sheet.short = bool(api.get_setting("short", false))
	sheet.listed = bool(api.get_setting("list", false))
	sheet.by_men = bool(api.get_setting("by_men", false))
	var corner = api.get_setting("corner", null)
	if corner is Array and corner.size() == 2 and corner.all(func(x: Variant) -> bool: return x is float or x is int):
		sheet.corner = Vector2(corner[0], corner[1]).clamp(Vector2.ZERO, Vector2.ONE)


func _settings() -> void:
	api.register_setting("side", {"type": "choice", "label": "Side of the screen", "options": SIDES, "default": SIDES[0],
		"description": "Where the window opens. You can also drag it by its name. A double click there puts it back."})
	api.register_setting("text_size", {"type": "choice", "label": "Size of text", "options": TEXT, "default": TEXT[0],
		"description": "How large the text and the buttons in the window are."})
	api.register_setting("contrast", {"type": "bool", "label": "Strong contrast", "default": false,
		"description": "A black window with bright text and clear lines."})
	api.register_setting("calm", {"type": "bool", "label": "Less motion", "default": false,
		"description": "Nothing in the window fades or blinks."})


func show(view: Dictionary) -> void:
	if sheet == null:
		return
	if not sheet.visible:
		_follow()
		_find_font()
	sheet.show_vehicle(view)


func close() -> void:
	if sheet != null and sheet.visible:
		sheet.close()


func _process(_delta: float) -> void:
	# The player may change something under F9 while the window is open.
	if sheet != null and sheet.visible and Engine.get_process_frames() % 30 == 0:
		_follow()


func _follow() -> void:
	var now := {
		"text_size": SIZES[maxi(TEXT.find(str(api.get_setting("text_size", TEXT[0]))), 0)],
		"contrast": bool(api.get_setting("contrast", false)), "calm": bool(api.get_setting("calm", false)),
		"right": str(api.get_setting("side", SIDES[0])) == SIDES[1],
	}
	if now == _wishes:
		return
	# A new side counts, also for somebody who had moved the window.
	if not _wishes.is_empty() and now.right != _wishes.right:
		sheet.corner = Vector2.INF
		api.set_setting("corner", null)
	_wishes = now
	sheet.follow(now)


## The game's own font, from the first of its labels that has one, so that our window looks at home.
func _find_font() -> void:
	if _looks_for_font <= 0:
		return
	var game = api.get_game()
	if not is_instance_valid(game):
		return
	_looks_for_font -= 1
	var next: Array = [game]
	var usual := ThemeDB.fallback_font
	for i in 3000:
		if i >= next.size():
			break
		var n: Node = next[i]
		if (n is Label or n is Button) and n.has_theme_font_override("font"):
			var font: Font = n.get_theme_font("font")
			while font is FontVariation and font.base_font != null:
				font = font.base_font
			if font is FontFile and font != usual:
				_looks_for_font = 0
				sheet.use_font(font)
				return
		next.append_array(n.get_children())


## Shift and the key that opens the window. A key of its own would be taken from the game, also while we are closed.
func take_keys() -> void:
	if sheet == null or not sheet.visible:
		return
	if sheet.has_keys:
		sheet.give_keys_back()
	else:
		sheet.take_keys()


func _said(message: Dictionary) -> void:
	match message.do:
		"shape":
			for what in ["short", "list", "by_men"]:
				if api.get_setting(what, false) != message[what]:
					api.set_setting(what, message[what])
		"moved":
			api.set_setting("corner", [message.corner.x, message.corner.y] if message.corner.is_finite() else null)
	if not message.do in OURS:
		said.emit(message)
