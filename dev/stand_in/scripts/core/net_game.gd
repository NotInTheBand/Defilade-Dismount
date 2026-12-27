extends Node
# Made up. What the parts look up by number, because men and vehicles themselves can't be sent to another program.
var known := {}
func id_of(what) -> int: return int(what.get_instance_id() & 0x7fffffff)
func obj(id: int): return known.get(id)
