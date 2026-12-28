extends RefCounted
# Made up. Which vehicles men can take cover behind.
static func can_cover(v) -> bool:
	return v.heli == null and v.HULL.get(v.kind, Vector3(3, 3, 6)).x > 2.0
