class_name TrafficMetrics
extends RefCounted

var completed := 0
var total_wait := 0.0
var total_travel := 0.0
var lost_demand := 0

func record(vehicle: CityVehicle) -> void:
	completed += 1
	total_wait += vehicle.waiting
	total_travel += vehicle.elapsed

func average_wait() -> float:
	return total_wait / float(completed) if completed > 0 else 0.0

func average_travel() -> float:
	return total_travel / float(completed) if completed > 0 else 0.0
