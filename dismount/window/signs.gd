extends RefCounted
## The small signs for what a man does and how he is, drawn by us. Each has a shape of its own, so nobody
## has to tell them apart by colour.

## job -> which drawing. Whatever isn't here gets the plain man.
const SAME := {
	"mortar_ammo": "crate", "atgm_ammo": "crate", "support": "crate", "porter": "crate", "loader": "crate",
	"sniper": "marksman", "medevac": "medic",
}


## Draws one into `r`, which should be square.
static func draw(on: CanvasItem, kind: String, r: Rect2, colour: Color) -> void:
	kind = SAME.get(kind, kind)
	var s := r.size.x
	var o := r.position
	var w := maxf(s * 0.105, 1.3)
	var p := func(x: float, y: float) -> Vector2: return o + Vector2(x, y) * s
	var line := func(points: Array, wide := 1.0) -> void:
		var all := PackedVector2Array()
		for q: Vector2 in points:
			all.append(o + q * s)
		on.draw_polyline(all, colour, w * wide, true)
	var disc := func(x: float, y: float, size: float) -> void:
		on.draw_circle(p.call(x, y), size * s, colour, true, -1, true)
	var ring := func(x: float, y: float, size: float) -> void:
		on.draw_arc(p.call(x, y), size * s, 0, TAU, 28, colour, w, true)
	var fill := func(points: Array) -> void:
		var all := PackedVector2Array()
		for q: Vector2 in points:
			all.append(o + q * s)
		on.draw_colored_polygon(all, colour)
	match kind:
		"machinegun":
			fill.call([Vector2(0.02, 0.36), Vector2(0.2, 0.36), Vector2(0.2, 0.56), Vector2(0.02, 0.62)])
			fill.call([Vector2(0.2, 0.32), Vector2(0.62, 0.32), Vector2(0.62, 0.54), Vector2(0.2, 0.54)])
			line.call([Vector2(0.62, 0.42), Vector2(1.0, 0.42)])
			line.call([Vector2(0.66, 0.82), Vector2(0.76, 0.44), Vector2(0.9, 0.82)], 0.8)
			fill.call([Vector2(0.3, 0.54), Vector2(0.48, 0.54), Vector2(0.48, 0.78), Vector2(0.3, 0.78)])
		"marksman":
			ring.call(0.5, 0.5, 0.32)
			for a: Vector2 in [Vector2(1, 0), Vector2(-1, 0), Vector2(0, 1), Vector2(0, -1)]:
				line.call([Vector2(0.5, 0.5) + a * 0.18, Vector2(0.5, 0.5) + a * 0.49])
			disc.call(0.5, 0.5, 0.07)
		"gunner":
			# A turret from above.
			on.draw_circle(p.call(0.36, 0.5), 0.27 * s, colour, true, -1, true)
			line.call([Vector2(0.5, 0.5), Vector2(1.0, 0.5)], 1.7)
			line.call([Vector2(0.9, 0.38), Vector2(0.9, 0.62)], 1.2)
		"medic":
			fill.call([Vector2(0.37, 0.1), Vector2(0.63, 0.1), Vector2(0.63, 0.9), Vector2(0.37, 0.9)])
			fill.call([Vector2(0.1, 0.37), Vector2(0.9, 0.37), Vector2(0.9, 0.63), Vector2(0.1, 0.63)])
		"rocket":
			line.call([Vector2(0.06, 0.88), Vector2(0.66, 0.34)], 1.5)
			fill.call([Vector2(0.56, 0.28), Vector2(0.94, 0.06), Vector2(0.76, 0.48)])
			line.call([Vector2(0.38, 0.6), Vector2(0.5, 0.82)])
		"manpads":
			line.call([Vector2(0.06, 0.92), Vector2(0.7, 0.28)], 2.0)
			line.call([Vector2(0.52, 0.12), Vector2(0.88, 0.1), Vector2(0.88, 0.46)])
			line.call([Vector2(0.3, 0.68), Vector2(0.48, 0.88)])
		"atgm":
			line.call([Vector2(0.04, 0.32), Vector2(0.96, 0.32)], 2.4)
			line.call([Vector2(0.18, 0.92), Vector2(0.5, 0.42), Vector2(0.82, 0.92)])
			line.call([Vector2(0.5, 0.42), Vector2(0.5, 0.88)])
		"mortar":
			line.call([Vector2(0.26, 0.82), Vector2(0.72, 0.12)], 2.0)
			line.call([Vector2(0.56, 0.4), Vector2(0.84, 0.88)])
			line.call([Vector2(0.06, 0.88), Vector2(0.46, 0.88)], 1.3)
		"drone":
			line.call([Vector2(0.26, 0.26), Vector2(0.74, 0.74)])
			line.call([Vector2(0.74, 0.26), Vector2(0.26, 0.74)])
			for x: float in [0.21, 0.79]:
				for y: float in [0.21, 0.79]:
					ring.call(x, y, 0.15)
		"engineer":
			line.call([Vector2(0.16, 0.86), Vector2(0.6, 0.42)], 1.9)
			on.draw_arc(p.call(0.7, 0.32), 0.2 * s, -0.25, PI * 1.5 - 0.5 + 0.25, 20, colour, w * 1.7, true)
		"spotter":
			for x: float in [0.27, 0.73]:
				ring.call(x, 0.62, 0.2)
				line.call([Vector2(x, 0.42), Vector2(lerpf(x, 0.5, 0.3), 0.18)], 1.5)
			line.call([Vector2(0.42, 0.52), Vector2(0.58, 0.52)])
		"crate":
			on.draw_rect(Rect2(p.call(0.12, 0.26), Vector2(0.76, 0.56) * s), colour, false, w)
			line.call([Vector2(0.12, 0.46), Vector2(0.88, 0.46)])
			fill.call([Vector2(0.42, 0.4), Vector2(0.58, 0.4), Vector2(0.58, 0.6), Vector2(0.42, 0.6)])
		"driver":
			ring.call(0.5, 0.5, 0.4)
			disc.call(0.5, 0.5, 0.11)
			for a: Vector2 in [Vector2(-0.38, -0.04), Vector2(0.38, -0.04), Vector2(0, 0.39)]:
				line.call([Vector2(0.5, 0.5), Vector2(0.5, 0.5) + a])
		"commander":
			var star := PackedVector2Array()
			for i in 10:
				star.append(p.call(0.5, 0.53) + Vector2.UP.rotated(i * PI / 5.0) * s * (0.48 if i % 2 == 0 else 0.2))
			on.draw_colored_polygon(star, colour)
		"pilot":
			fill.call([Vector2(0.44, 0.36), Vector2(0.02, 0.28), Vector2(0.14, 0.52), Vector2(0.44, 0.62)])
			fill.call([Vector2(0.56, 0.36), Vector2(0.98, 0.28), Vector2(0.86, 0.52), Vector2(0.56, 0.62)])
			disc.call(0.5, 0.5, 0.17)
		"crew":
			on.draw_arc(p.call(0.5, 0.5), 0.36 * s, PI, TAU, 20, colour, w, true)
			for x: float in [0.14, 0.86]:
				line.call([Vector2(x, 0.46), Vector2(x, 0.74)], 2.2)
			line.call([Vector2(0.86, 0.74), Vector2(0.72, 0.9), Vector2(0.5, 0.9)])
		"wound":
			fill.call([Vector2(0.36, 0.02), Vector2(0.64, 0.02), Vector2(0.58, 0.64), Vector2(0.42, 0.64)])
			disc.call(0.5, 0.86, 0.13)
		"dead":
			line.call([Vector2(0.2, 0.2), Vector2(0.8, 0.8)], 1.5)
			line.call([Vector2(0.8, 0.2), Vector2(0.2, 0.8)], 1.5)
		"tick":
			line.call([Vector2(0.14, 0.54), Vector2(0.4, 0.8), Vector2(0.88, 0.22)], 1.6)
		"out":
			line.call([Vector2(0.44, 0.12), Vector2(0.1, 0.12), Vector2(0.1, 0.88), Vector2(0.44, 0.88)])
			line.call([Vector2(0.34, 0.5), Vector2(0.92, 0.5)])
			line.call([Vector2(0.7, 0.28), Vector2(0.93, 0.5), Vector2(0.7, 0.72)])
		"no_out":
			line.call([Vector2(0.36, 0.12), Vector2(0.1, 0.12), Vector2(0.1, 0.62)])
			line.call([Vector2(0.62, 0.5), Vector2(0.92, 0.5)])
			line.call([Vector2(0.72, 0.28), Vector2(0.93, 0.5), Vector2(0.72, 0.72)])
			line.call([Vector2(0.12, 0.94), Vector2(0.8, 0.06)], 1.3)
		"together":
			# Two men, one arrow.
			for x: float in [0.17, 0.45]:
				disc.call(x, 0.3, 0.12)
				fill.call([Vector2(x - 0.15, 0.82), Vector2(x - 0.11, 0.5), Vector2(x + 0.11, 0.5), Vector2(x + 0.15, 0.82)])
			line.call([Vector2(0.66, 0.5), Vector2(0.96, 0.5)])
			line.call([Vector2(0.8, 0.3), Vector2(0.97, 0.5), Vector2(0.8, 0.7)])
		"unsure":
			on.draw_arc(p.call(0.5, 0.32), 0.2 * s, -PI, PI * 0.5, 16, colour, w * 1.4, true)
			line.call([Vector2(0.5, 0.5), Vector2(0.5, 0.66)], 1.4)
			disc.call(0.5, 0.86, 0.09)
		"in":
			line.call([Vector2(0.56, 0.12), Vector2(0.9, 0.12), Vector2(0.9, 0.88), Vector2(0.56, 0.88)])
			line.call([Vector2(0.06, 0.5), Vector2(0.64, 0.5)])
			line.call([Vector2(0.42, 0.28), Vector2(0.65, 0.5), Vector2(0.42, 0.72)])
		"stays":
			on.draw_rect(Rect2(p.call(0.18, 0.46), Vector2(0.64, 0.44) * s), colour)
			on.draw_arc(p.call(0.5, 0.46), 0.21 * s, PI, TAU, 16, colour, w, true)
		"close":
			line.call([Vector2(0.18, 0.18), Vector2(0.82, 0.82)])
			line.call([Vector2(0.82, 0.18), Vector2(0.18, 0.82)])
		"back":
			line.call([Vector2(0.68, 0.16), Vector2(0.34, 0.5), Vector2(0.68, 0.84)], 1.3)
		"next":
			line.call([Vector2(0.32, 0.16), Vector2(0.66, 0.5), Vector2(0.32, 0.84)], 1.3)
		"selected":
			# The corners of a frame, as around something that is selected.
			for x: float in [0.08, 0.92]:
				for y: float in [0.08, 0.92]:
					line.call([Vector2(lerpf(x, 0.5, 0.62), y), Vector2(x, y), Vector2(x, lerpf(y, 0.5, 0.62))], 1.2)
			disc.call(0.5, 0.5, 0.13)
		"nothing":
			pass
		"less":
			line.call([Vector2(0.16, 0.36), Vector2(0.5, 0.68), Vector2(0.84, 0.36)])
		"more":
			line.call([Vector2(0.16, 0.66), Vector2(0.5, 0.34), Vector2(0.84, 0.66)])
		_:
			# A man with a helmet.
			disc.call(0.5, 0.36, 0.17)
			fill.call([Vector2(0.26, 0.34), Vector2(0.32, 0.14), Vector2(0.5, 0.06), Vector2(0.68, 0.14), Vector2(0.74, 0.34)])
			fill.call([Vector2(0.1, 0.94), Vector2(0.16, 0.7), Vector2(0.34, 0.58), Vector2(0.66, 0.58), Vector2(0.84, 0.7), Vector2(0.9, 0.94)])


## One as a control of its own.
class Sign extends Control:
	var signs: GDScript
	var kind := "":
		set(value):
			kind = value
			queue_redraw()
	var colour := Color.WHITE:
		set(value):
			colour = value
			queue_redraw()

	func _draw() -> void:
		var s := minf(size.x, size.y)
		signs.draw(self, kind, Rect2((size - Vector2(s, s)) * 0.5, Vector2(s, s)), colour)
