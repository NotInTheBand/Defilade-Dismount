extends RefCounted
# Made up. Which vehicles men can take cover behind.
static func can_cover(v) -> bool:
	return v.heli == null and v.HULL[v.kind].x > 2.0
