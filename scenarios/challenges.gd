class_name ChallengeCatalog
extends RefCounted

const TYPES := [
	{"name": "Unclog the streets", "tr": "Trafiği aç", "metric": "wait", "duration": 60, "density": 85, "speed": 42},
	{"name": "Beat the clock", "tr": "Zamana karşı", "metric": "travel", "duration": 60, "density": 64, "speed": 35},
	{"name": "Survive rush hour", "tr": "Yoğun saati atlat", "metric": "completed", "duration": 75, "density": 105, "speed": 45},
	{"name": "Lights out", "tr": "Işıkları söndür", "metric": "lights", "duration": 60, "density": 78, "speed": 50},
]
const TARGETS := [[6.0, 16.0, 245, 120], [7.0, 15.0, 360, 125], [6.0, 15.0, 275, 115], [6.0, 15.0, 300, 125], [6.0, 15.0, 400, 130]]

static func definition(city: int, variant: int) -> Dictionary:
	var data: Dictionary = TYPES[variant].duplicate()
	data.target = TARGETS[city][variant]
	data.city = city
	data.id = city * TYPES.size() + variant
	return data

static func passes(data: Dictionary, simulation: TrafficSimulation) -> bool:
	var target: float = data.target
	match data.metric:
		"wait":
			return simulation.metrics.completed >= 40 and simulation.metrics.average_wait() <= target
		"travel":
			return simulation.metrics.completed >= 40 and simulation.metrics.average_travel() <= target
		"completed":
			return simulation.metrics.completed >= target
		"lights":
			var disabled := 0
			for node: int in range(simulation.network.points.size()):
				if simulation.network.degree[node] >= 3 and not simulation.signal_enabled(node):
					disabled += 1
			return disabled >= 3 and simulation.metrics.completed >= target
	return false
