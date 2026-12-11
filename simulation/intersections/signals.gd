class_name CitySignals
extends RefCounted

var reserved_until := PackedInt32Array()

func _init(count: int) -> void:
	reserved_until.resize(count)

func green(node: int, horizontal: bool, tick: int, duration: float) -> bool:
	var half: int = maxi(10, roundi(duration / TrafficSimulation.STEP))
	var phase: int = (tick + node * 13) % (half * 2)
	if phase % half >= half - 3:
		return false
	return (phase < half) == horizontal

func available(node: int, tick: int) -> bool:
	return tick >= reserved_until[node]

func reserve(node: int, tick: int) -> void:
	reserved_until[node] = tick + 8
