class_name RoadNetwork
extends RefCounted

var points: PackedVector2Array
var streets: Array[Vector2i]
var origin := PackedInt32Array()
var target := PackedInt32Array()
var length := PackedFloat32Array()
var open := PackedByteArray()
var degree := PackedInt32Array()
var routes: Dictionary[Vector2i, int] = {}
var graph := AStar2D.new()

func _init(city: int) -> void:
	points = CityCatalog.nodes(city)
	streets = CityCatalog.streets(city)
	degree.resize(points.size())
	for i: int in range(points.size()):
		graph.add_point(i, points[i])
	for street: Vector2i in streets:
		_add_edge(street.x, street.y)
		_add_edge(street.y, street.x)
		degree[street.x] += 1
		degree[street.y] += 1

func _add_edge(from: int, to: int) -> void:
	routes[Vector2i(from, to)] = origin.size()
	origin.append(from)
	target.append(to)
	length.append(points[from].distance_to(points[to]))
	open.append(1)
	graph.connect_points(from, to, false)

func regulate(street: int, rule: int) -> void:
	if street < 0 or street >= streets.size():
		return
	var edge: int = street * 2
	_set_edge(edge, rule == 0 or rule == 2)
	_set_edge(edge + 1, rule == 0 or rule == 3)

func _set_edge(edge: int, enabled: bool) -> void:
	open[edge] = int(enabled)
	if enabled:
		graph.connect_points(origin[edge], target[edge], false)
	else:
		graph.disconnect_points(origin[edge], target[edge], false)

func path(from: int, to: int) -> PackedInt32Array:
	var nodes: PackedInt64Array = graph.get_id_path(from, to)
	var result := PackedInt32Array()
	for i: int in range(1, nodes.size()):
		result.append(routes[Vector2i(nodes[i - 1], nodes[i])])
	return result

func update_costs(lane_counts: PackedInt32Array) -> void:
	var counts := PackedInt32Array()
	counts.resize(points.size())
	for edge: int in range(lane_counts.size()):
		counts[target[edge]] += lane_counts[edge]
	for i: int in range(points.size()):
		graph.set_point_weight_scale(i, 1.0 + minf(float(counts[i]) * 0.085, 2.0))
