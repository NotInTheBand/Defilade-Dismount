extends RefCounted
## Colours, type and the few shapes of the window. They follow the windows of The Scenario Box.
##
## Light blue is what can be pressed or is chosen, orange is what is wrong. Neither is ever the only
## sign: a shape or a word says the same. Text from the game or other mods goes only into plain labels.

var INK := Color(0.94, 0.95, 0.96)
var SOFT := Color(0.76, 0.79, 0.82)
var FAINT := Color(0.62, 0.66, 0.7)
var ACCENT := Color(0.435, 0.69, 1.0)
var ON_ACCENT := Color(0.043, 0.102, 0.173)
var WARN := Color(0.95, 0.66, 0.36)
var LINE := Color(1, 1, 1, 0.12)
var EDGE := Color(1, 1, 1, 0.13)
var GLASS := Color(0.026, 0.04, 0.058, 0.93)

const STRONG := {
	"INK": Color.WHITE, "SOFT": Color(0.93, 0.95, 0.97), "FAINT": Color(0.84, 0.87, 0.9),
	"ACCENT": Color(0.6, 0.82, 1.0), "ON_ACCENT": Color.BLACK, "WARN": Color(1.0, 0.78, 0.45),
	"LINE": Color(1, 1, 1, 0.45), "EDGE": Color(1, 1, 1, 0.7), "GLASS": Color(0, 0, 0, 0.99),
}

var words := {}
## How large the player wants text, 1 for normal. Every size that holds text goes through `px`.
var big := 1.0
var calm := false
var strong := false
var _usual := {}
var _base: Font
var _fonts := {}
var _tag := {}


func _init() -> void:
	var ts := TextServerManager.get_primary_interface()
	_tag = {weight = ts.name_to_tag("wght"), size = ts.name_to_tag("opsz")}
	for colour in STRONG:
		_usual[colour] = get(colour)


## `wishes`: text_size (100 to 150), contrast, calm. What isn't there stays as usual.
func follow(wishes: Dictionary) -> void:
	big = clampf(float(wishes.get("text_size", 100)) / 100.0, 0.8, 1.6)
	calm = bool(wishes.get("calm", false))
	strong = bool(wishes.get("contrast", false))
	for colour in STRONG:
		set(colour, STRONG[colour] if strong else _usual[colour])


func px(size: float) -> int:
	return roundi(size * big)


## The font of one of the game's own controls. Without one, a font of the system is used.
func use_font(font: Font) -> void:
	while font is FontVariation and font.base_font != null:
		font = font.base_font
	_base = font
	_fonts.clear()


func font(weight := 450, spacing := 0) -> Font:
	var key := [weight, spacing]
	if not _fonts.has(key):
		var made := FontVariation.new()
		if _base != null and not _base is SystemFont:
			made.base_font = _base
			made.variation_opentype = {_tag.weight: weight, _tag.size: 20}
		else:
			var system := SystemFont.new()
			system.font_names = ["Inter", "Segoe UI", "Helvetica Neue", "Noto Sans"]
			system.font_weight = weight
			made.base_font = system
		made.spacing_glyph = spacing
		_fonts[key] = made
	return _fonts[key]


func say(key: String, values := {}) -> String:
	return str(words.get(key, key)).format(values)


## One line, without the invisible characters that could hide or reorder words, and never endless.
static func plain(text: Variant, most := 200) -> String:
	var out := ""
	for c in str(text).left(most):
		var u := c.unicode_at(0)
		if u == 9 or u == 10:
			out += " "
		elif u < 32 or (u >= 0x7f and u < 0xa0) or (u >= 0x200b and u <= 0x200f) \
				or (u >= 0x2028 and u <= 0x202e) or (u >= 0x2060 and u <= 0x206f) or u == 0xfeff:
			continue
		else:
			out += c
	return out.strip_edges()


## "M113 2" -> ["M113", "2"]. The number tells two of a kind apart, so it stays when a long name is cut short.
static func name_and_number(text: String) -> PackedStringArray:
	var at := text.rfind(" ")
	var number := text.substr(at + 1)
	return [text.left(at), number] if at > 0 and number.length() <= 3 and number.is_valid_int() else [text, ""]


func label(text: Variant, size := 14, colour := INK, weight := 450, spacing := 0) -> Label:
	var made := Label.new()
	made.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	made.text = plain(text)
	made.add_theme_font_override("font", font(weight, spacing))
	made.add_theme_font_size_override("font_size", px(size))
	made.add_theme_color_override("font_color", colour)
	made.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	made.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return made


func paragraph(text: Variant, lines: int, size := 14, colour := INK, weight := 450) -> Label:
	var made := label(text, size, colour, weight)
	made.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	made.max_lines_visible = lines
	made.text_overrun_behavior = TextServer.OVERRUN_TRIM_WORD_ELLIPSIS
	made.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return made


func column(space := 0) -> VBoxContainer:
	var made := VBoxContainer.new()
	made.add_theme_constant_override("separation", space)
	made.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return made


func row(space := 0) -> HBoxContainer:
	var made := HBoxContainer.new()
	made.add_theme_constant_override("separation", space)
	made.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return made


static func box(fill: Color, left := 12.0, top := 7.0) -> StyleBoxFlat:
	var made := StyleBoxFlat.new()
	made.bg_color = fill
	made.set_corner_radius_all(2)
	made.content_margin_left = left
	made.content_margin_right = left
	made.content_margin_top = top
	made.content_margin_bottom = top
	return made


## No button takes the focus: the keys belong to the game until the player asks for ours (window.gd, `take_keys`).
func button(text: String, main := false, size := 14) -> Button:
	var made := Button.new()
	made.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	made.focus_mode = Control.FOCUS_NONE
	made.text = text
	made.clip_text = true
	made.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	made.add_theme_font_override("font", font(650 if main else 560))
	made.add_theme_font_size_override("font_size", px(size))
	dress(made, main)
	return made


func dress(made: Button, main: bool) -> void:
	for state in ["font_color", "font_hover_color", "font_focus_color", "font_pressed_color", "font_hover_pressed_color"]:
		made.add_theme_color_override(state, ON_ACCENT if main else INK)
	made.add_theme_color_override("font_disabled_color", FAINT)
	var fill := ACCENT if main else Color(1, 1, 1, 0.07)
	for x in [["normal", fill], ["hover", fill.lightened(0.18) if main else Color(1, 1, 1, 0.15)],
			["pressed", fill.darkened(0.12) if main else Color(1, 1, 1, 0.22)], ["disabled", Color(1, 1, 1, 0.04)]]:
		var b := box(x[1])
		b.set_border_width_all(1)
		b.border_color = LINE if strong else Color(1, 1, 1, 0.14)
		made.add_theme_stylebox_override(x[0], b)
	made.add_theme_stylebox_override("focus", StyleBoxEmpty.new())


## A square button with one of our signs.
func sign_button(signs: GDScript, kind: String) -> Button:
	var made := button("")
	made.custom_minimum_size = Vector2.ONE * px(28)
	var sign: Control = signs.Sign.new()
	sign.signs = signs
	sign.kind = kind
	sign.colour = INK
	sign.mouse_filter = Control.MOUSE_FILTER_IGNORE
	sign.set_anchors_preset(Control.PRESET_FULL_RECT)
	for side in [SIDE_LEFT, SIDE_TOP]:
		sign.set_offset(side, px(8))
	for side in [SIDE_RIGHT, SIDE_BOTTOM]:
		sign.set_offset(side, -px(8))
	made.add_child(sign)
	made.set_meta("sign", sign)
	return made


## One of several buttons of which exactly one is on. That one has a thick lower edge, so nobody has to tell it by its colour.
func tab(made: Button, on: bool) -> void:
	for x in [["normal", 0.0], ["hover", 0.08], ["pressed", 0.12]]:
		var s := box(Color(ACCENT, 0.2 + x[1]) if on else Color(1, 1, 1, 0.05 + x[1]), 9, 3)
		s.set_border_width_all(1)
		s.border_color = LINE if not on else ACCENT
		if on:
			s.border_width_bottom = 3
		made.add_theme_stylebox_override(x[0], s)


## The dark sheet with one cut corner.
func draw_pane(on: Control) -> void:
	const CUT := 14.0
	var w := on.size.x
	var h := on.size.y
	var shape := PackedVector2Array([Vector2.ZERO, Vector2(w - CUT, 0), Vector2(w, CUT), Vector2(w, h), Vector2(0, h)])
	on.draw_colored_polygon(shape, GLASS)
	shape.append(Vector2.ZERO)
	on.draw_polyline(shape, EDGE, 1.0, true)
	on.draw_rect(Rect2(0, 0, 44, 2), ACCENT)


class Pane extends PanelContainer:
	var look: RefCounted

	func _draw() -> void:
		look.draw_pane(self)
