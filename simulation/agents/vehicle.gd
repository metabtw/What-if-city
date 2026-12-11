class_name CityVehicle
extends RefCounted

var path: PackedInt32Array
var leg: int
var progress: float
var previous: float
var velocity: float
var elapsed: float
var waiting: float
var destination: int
var paint: int

func configure(route: PackedInt32Array, target: int, color_index: int) -> void:
	path = route
	leg = 0
	progress = 0.0
	previous = 0.0
	velocity = 0.0
	elapsed = 0.0
	waiting = 0.0
	destination = target
	paint = color_index
