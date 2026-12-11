class_name TrafficSimulation
extends RefCounted

const STEP := 0.05
const LIMIT := 600
const GAP := 10.0
const STOP_LINE := 6.0
const DEFAULTS := {"density": 70, "speed": 50, "lights": true, "cycle": 10, "spawn": 1.0}

var city: int
var seed_value: int
var network: RoadNetwork
var signals: CitySignals
var metrics := TrafficMetrics.new()
var vehicles: Array[CityVehicle] = []
var pool: Array[CityVehicle] = []
var lanes: Array[Array] = []
var entrants: PackedFloat32Array
var lane_counts: PackedInt32Array
var rules: Dictionary
var road_rules: Dictionary[int, int] = {}
var light_rules: Dictionary[int, bool] = {}
var rng := RandomNumberGenerator.new()
var tick := 0
var spawn_budget := 0.0
var gateways: PackedInt32Array
var demand: float
var queue_count := 0

func _init(city_id: int, city_seed: int, initial: Dictionary = {}) -> void:
	city = city_id
	seed_value = city_seed
	network = RoadNetwork.new(city)
	signals = CitySignals.new(network.points.size())
	gateways = CityCatalog.gateways(city)
	demand = CityCatalog.CITIES[city].demand
	rng.seed = seed_value
	rules = DEFAULTS.duplicate()
	rules.merge(initial, true)
	lanes.resize(network.origin.size())
	entrants.resize(lanes.size())
	lane_counts.resize(lanes.size())
	for i: int in range(lanes.size()):
		lanes[i] = []

func regulate(key: String, value: Variant) -> void:
	if key.begins_with("road:"):
		var street: int = int(key.get_slice(":", 1))
		road_rules[street] = int(value)
		network.regulate(street, int(value))
	elif key.begins_with("signal:"):
		light_rules[int(key.get_slice(":", 1))] = bool(value)
	elif DEFAULTS.has(key):
		rules[key] = value
		if key == "lights":
			light_rules.clear()

func signal_enabled(node: int) -> bool:
	return network.degree[node] >= 3 and light_rules.get(node, bool(rules.lights))

func step() -> void:
	tick += 1
	_index_lanes()
	if tick % 20 == 0:
		network.update_costs(lane_counts)
	queue_count = 0
	for i: int in range(lanes.size()):
		_move_lane(i)
	spawn_budget += float(rules.density) * float(rules.spawn) * demand * STEP / 14.0
	while spawn_budget >= 1.0:
		spawn_budget -= 1.0
		_spawn()

func _index_lanes() -> void:
	for lane: Array in lanes:
		lane.clear()
	for vehicle: CityVehicle in vehicles:
		lanes[vehicle.path[vehicle.leg]].append(vehicle)
	for edge: int in range(lanes.size()):
		var lane: Array = lanes[edge]
		lane.sort_custom(_front_first)
		lane_counts[edge] = lane.size()
		entrants[edge] = INF if lane.is_empty() else lane.back().progress

func _front_first(a: CityVehicle, b: CityVehicle) -> bool:
	return a.progress > b.progress

func _move_lane(edge: int) -> void:
	var front := INF
	var end: float = network.length[edge]
	var node: int = network.target[edge]
	var desired: float = float(rules.speed) * 0.68
	for vehicle: CityVehicle in lanes[edge]:
		vehicle.elapsed += STEP
		vehicle.previous = vehicle.progress
		var start_speed: float = vehicle.velocity
		var limit: float = front - GAP
		if vehicle.leg + 1 < vehicle.path.size():
			limit = minf(limit, end - STOP_LINE)
		else:
			limit = minf(limit, end)
		var remaining: float = maxf(0.0, limit - vehicle.progress)
		var allowed: float = minf(desired, sqrt(2.0 * 63.0 * remaining))
		vehicle.velocity = move_toward(start_speed, allowed, (44.0 if allowed > start_speed else 83.0) * STEP)
		vehicle.progress += minf(remaining, vehicle.velocity * STEP)
		if vehicle.leg + 1 == vehicle.path.size() and vehicle.progress >= end - 0.1:
			metrics.record(vehicle)
			vehicles.erase(vehicle)
			pool.append(vehicle)
			continue
		if vehicle.leg + 1 < vehicle.path.size() and vehicle.progress >= end - STOP_LINE - 0.15 and front == INF:
			if _try_cross(vehicle, edge, node):
				continue
		if vehicle.progress - vehicle.previous < 0.15:
			vehicle.waiting += STEP
			queue_count += 1
		front = vehicle.progress

func _try_cross(vehicle: CityVehicle, edge: int, node: int) -> bool:
	var next: int = vehicle.path[vehicle.leg + 1]
	if network.open[next] == 0:
		var replacement: PackedInt32Array = network.path(node, vehicle.destination)
		if replacement.is_empty():
			return false
		vehicle.path = replacement
		vehicle.path.insert(0, edge)
		vehicle.leg = 0
		next = vehicle.path[1]
	var direction: Vector2 = network.points[node] - network.points[network.origin[edge]]
	var horizontal: bool = absf(direction.x) > absf(direction.y)
	if not signals.available(node, tick) or entrants[next] < GAP + STOP_LINE:
		return false
	if signal_enabled(node) and not signals.green(node, horizontal, tick, float(rules.cycle)):
		return false
	vehicle.leg += 1
	vehicle.progress = STOP_LINE
	vehicle.previous = STOP_LINE
	entrants[next] = STOP_LINE
	signals.reserve(node, tick)
	return true

func _spawn() -> void:
	var from_index: int = rng.randi_range(0, gateways.size() - 1)
	var offset: int = rng.randi_range(1, gateways.size() - 1)
	var paint: int = rng.randi_range(0, 6)
	var destination: int = gateways[(from_index + offset) % gateways.size()]
	if vehicles.size() >= LIMIT:
		metrics.lost_demand += 1
		return
	var route: PackedInt32Array = network.path(gateways[from_index], destination)
	if route.is_empty() or entrants[route[0]] < GAP:
		metrics.lost_demand += 1
		return
	var vehicle: CityVehicle = CityVehicle.new() if pool.is_empty() else pool.pop_back()
	vehicle.configure(route, destination, paint)
	vehicles.append(vehicle)
	entrants[route[0]] = 0.0
