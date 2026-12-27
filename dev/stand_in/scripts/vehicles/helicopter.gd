extends RefCounted
# Made up.
enum State { GROUNDED, HOVER, LANDING, CRASHING, ROPING }
var state := State.GROUNDED
func airborne() -> bool: return state != State.GROUNDED
