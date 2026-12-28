extends RefCounted
# Made up. A man's name.

var id := 0
var first := ""
var last := ""


func call_name() -> String:
	return last

func title(short := true) -> String:
	return "Pvt." if short else "Private"
