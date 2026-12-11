extends SceneTree

var failures := 0

func check(condition: bool, message: String) -> void:
	if not condition:
		failures += 1
		printerr(message)

func _initialize() -> void:
	for city: int in range(5):
		var original := ExperimentRun.new(city, 4317, {}, 210)
		for i: int in range(1400):
			if i == 151:
				original.change("lights", false)
			if i == 435:
				original.change("road:3", 1)
			if i == 535:
				original.change("road:3", 2)
			original.advance()
			if i % 25 == 0:
				verify_gaps(original.sim)
		var stored: Dictionary = JSON.parse_string(JSON.stringify(original.serialize("Test")))
		var restored := ExperimentRun.deserialize(stored, false)
		var a: TrafficSimulation = original.sim
		var b: TrafficSimulation = restored.sim
		check(a.metrics.completed > 60, "City %d completed enough trips" % city)
		check(a.metrics.completed == b.metrics.completed and a.metrics.total_wait == b.metrics.total_wait and a.rng.state == b.rng.state, "Replay determinism for city %d" % city)
		check(a.network.open[6] == 1 and a.network.open[7] == 0, "Directed road policy")
		for variant: int in range(4):
			verify_challenge(city, variant)
	verify_save()
	benchmark()
	print("Simulation checks finished with %d failures" % failures)
	quit(int(failures > 0))

func verify_gaps(simulation: TrafficSimulation) -> void:
	var positions: Dictionary[int, Array] = {}
	for vehicle: CityVehicle in simulation.vehicles:
		var edge: int = vehicle.path[vehicle.leg]
		if not positions.has(edge):
			positions[edge] = []
		positions[edge].append(vehicle.progress)
	for lane: Array in positions.values():
		lane.sort()
		for i: int in range(1, lane.size()):
			check(lane[i] - lane[i - 1] >= TrafficSimulation.GAP - 0.002, "Overlapping vehicles in lane")

func verify_challenge(city: int, variant: int) -> void:
	var data := ChallengeCatalog.definition(city, variant)
	var options := {"density": data.density, "speed": data.speed}
	var baseline := TrafficSimulation.new(city, CityCatalog.CITIES[city].seed, options)
	var sim := TrafficSimulation.new(city, CityCatalog.CITIES[city].seed, options)
	sim.regulate("speed", 65)
	sim.regulate("lights", false)
	for i: int in range(data.duration * 20):
		baseline.step()
		sim.step()
	check(not ChallengeCatalog.passes(data, baseline), "Challenge %d must require a rule change" % data.id)
	check(ChallengeCatalog.passes(data, sim), "Challenge %d not achievable in the reference run: %d trips / %.1f wait / %.1f travel" % [data.id, sim.metrics.completed, sim.metrics.average_wait(), sim.metrics.average_travel()])

func verify_save() -> void:
	var path := "user://integration-test.json"
	var store := LocalStore.new(path)
	store.state.saved = [ExperimentRun.new(0, 17).serialize("Recovery")]
	check(store.commit() == OK and store.commit() == OK, "Store and rotate backup")
	var file := FileAccess.open(path, FileAccess.WRITE)
	file.store_string("{")
	file.close()
	check(LocalStore.new(path).state.saved.size() == 1, "Recover corrupt save from backup")
	for suffix: String in ["", ".bak", ".tmp"]:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(path + suffix))

func benchmark() -> void:
	var sim := TrafficSimulation.new(4, 7310, {"density": 150, "spawn": 2.0, "cycle": 24, "speed": 25})
	var peak := 0
	for i: int in range(3000):
		sim.step()
		peak = maxi(peak, sim.vehicles.size())
	var begin: int = Time.get_ticks_usec()
	for i: int in range(400):
		sim.step()
	print("Cloud headless stress: peak %d active, %.2f ms/step, %.1f MiB static memory" % [peak, float(Time.get_ticks_usec() - begin) / 400000.0, float(OS.get_static_memory_usage()) / 1048576.0])
	check(peak >= 500, "Stress run reached 500 vehicles")
