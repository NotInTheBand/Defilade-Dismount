extends RefCounted
# Made up. What the game's own card says about a vehicle.


static func hull_name(v) -> String:
	return "Made-up " + str(v.Kind.find_key(v.kind)).capitalize()

static func crew_of(v) -> Array:
	return v.crew.names if v.crew != null else []
