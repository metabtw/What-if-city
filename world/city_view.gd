class_name CityView
extends Control

signal feature_selected(id: int, intersection: bool)

const ROAD := Color("#63756d")
const CURB := Color("#e5e5d1")
const WATER := Color("#8bb9b5")
const ROOFS := [Color("#dbab8f"), Color("#dec3a0"), Color("#f3dbb9"), Color("#bc916f"), Color("#e9b5a2"), Color("#c5c9a2")]
const TREES := [Color("#789d70"), Color("#9cba82"), Color("#648962"), Color("#b3c784")]
const CARS := [Color("#ffd87a"), Color("#fb8f77"), Color("#8eddcf"), Color("#fff6df"), Color("#f5ac5d"), Color("#9fc2f5"), Color("#ead0ee")]

var simulation: TrafficSimulation
var scenery: Node2D
var ground: TileMapLayer
var traffic: Node2D
var static_art: Node2D
var art_rng := RandomNumberGenerator.new()
var selected := -1
var intersection := false
var selection_enabled := true
var accessible := false
var alpha := 1.0
var grid: Dictionary[Vector2i, Array] = {}
var dirty := true

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	clip_contents = true
	scenery = Node2D.new()
	add_child(scenery)
	ground = TileMapLayer.new()
	scenery.add_child(ground)
	static_art = Node2D.new()
	scenery.add_child(static_art)
	static_art.draw.connect(_draw_city)
	traffic = Node2D.new()
	scenery.add_child(traffic)
	traffic.draw.connect(_draw_traffic)
	resized.connect(_layout)
	_layout()

func display(sim: TrafficSimulation) -> void:
	simulation = sim
	selected = -1
	grid.clear()
	for id: int in range(sim.network.streets.size()):
		var street: Vector2i = sim.network.streets[id]
		var a: Vector2 = sim.network.points[street.x]
		var b: Vector2 = sim.network.points[street.y]
		var key_start := Vector2i((Vector2(minf(a.x, b.x), minf(a.y, b.y)) - Vector2.ONE * 8.0) / 32.0)
		var key_end := Vector2i((Vector2(maxf(a.x, b.x), maxf(a.y, b.y)) + Vector2.ONE * 8.0) / 32.0)
		for x: int in range(key_start.x, key_end.x + 1):
			for y: int in range(key_start.y, key_end.y + 1):
				var key := Vector2i(x, y)
				if not grid.has(key):
					grid[key] = []
				grid[key].append(id)
	_prepare_ground()
	static_art.queue_redraw()

func refresh(fraction: float) -> void:
	alpha = clampf(fraction, 0.0, 1.0)
	traffic.queue_redraw()

func _layout() -> void:
	if scenery == null:
		return
	var factor: float = maxf(size.x / CityCatalog.MAP_SIZE.x, size.y / CityCatalog.MAP_SIZE.y)
	scenery.scale = Vector2.ONE * factor
	scenery.position = (size - CityCatalog.MAP_SIZE * factor) * 0.5

func _prepare_ground() -> void:
	if ground.tile_set == null:
		var image := Image.create_empty(128, 32, false, Image.FORMAT_RGBA8)
		var colors := [Color("#c8d4ac"), Color("#ced8b0"), Color("#c3d0a5"), Color("#cad5ac")]
		for i: int in range(4):
			image.fill_rect(Rect2i(i * 32, 0, 32, 32), colors[i])
		var atlas := TileSetAtlasSource.new()
		atlas.texture = ImageTexture.create_from_image(image)
		atlas.texture_region_size = Vector2i(32, 32)
		for i: int in range(4):
			atlas.create_tile(Vector2i(i, 0))
		var tiles := TileSet.new()
		tiles.tile_size = Vector2i(32, 32)
		tiles.add_source(atlas, 0)
		ground.tile_set = tiles
	for x: int in range(14):
		for y: int in range(10):
			ground.set_cell(Vector2i(x, y), 0, Vector2i((x * 11 + y * 7 + simulation.city) % 4, 0))

func _draw_city() -> void:
	if simulation == null:
		return
	var art: Node2D = static_art
	var map: RoadNetwork = simulation.network
	art_rng.seed = simulation.seed_value + 5381
	if simulation.city in [0, 2]:
		var river_x: float = 292.0 if simulation.city == 0 else 351.0
		var river := PackedVector2Array([Vector2(river_x - 10, -24), Vector2(river_x + 4, 65), Vector2(river_x - 3, 123), Vector2(river_x + 14, 198), Vector2(river_x - 2, 269), Vector2(river_x + 9, 329)])
		art.draw_polyline(river, Color("#9ab99d"), 35.0, true)
		art.draw_polyline(river, WATER, 25.0, true)
		for i: int in range(39):
			var y: float = art_rng.randf_range(0.0, 306.0)
			var x: float = river_x + art_rng.randf_range(-6.0, 8.0)
			art.draw_line(Vector2(x - 3, y), Vector2(x + 3, y), Color("#afd1c9"), 0.85, true)
	for row: int in range(5):
		for col: int in range(6):
			var id: int = row * 7 + col
			var a: Vector2 = map.points[id] + Vector2(11, 10)
			var b: Vector2 = map.points[id + 8] - Vector2(11, 10)
			_draw_block(Rect2(a, b - a), row, col)
	for street: Vector2i in map.streets:
		art.draw_line(map.points[street.x], map.points[street.y], CURB, 17.5, true)
	for point: Vector2 in map.points:
		art.draw_circle(point, 8.0, CURB, true, -1.0, true)
	for street: Vector2i in map.streets:
		art.draw_line(map.points[street.x], map.points[street.y], ROAD, 13.0, true)
	for point: Vector2 in map.points:
		art.draw_circle(point, 6.55, ROAD, true, -1.0, true)
	for street: Vector2i in map.streets:
		var a: Vector2 = map.points[street.x]
		var b: Vector2 = map.points[street.y]
		var direction: Vector2 = a.direction_to(b)
		var distance: float = a.distance_to(b)
		for offset: int in range(14, int(distance) - 10, 8):
			art.draw_line(a + direction * offset, a + direction * (offset + 3), Color("#cbd0b6"), 0.75, true)
	for node: int in range(map.points.size()):
		if map.degree[node] < 3:
			continue
		var point: Vector2 = map.points[node]
		for stripe: int in range(-2, 3):
			var x: float = point.x + stripe * 1.65
			art.draw_line(Vector2(x, point.y + 7), Vector2(x, point.y + 9.5), Color("#dbdfcb"), 0.65, true)
	for i: int in range(24):
		var x: float = art_rng.randf_range(1.0, 414.0)
		_tree(Vector2(x, 16 + (i % 2) * 276), art_rng.randf_range(2.0, 4.2))

func _draw_block(block: Rect2, row: int, col: int) -> void:
	var art: Node2D = static_art
	if (simulation.city == 0 and col == 4) or (simulation.city == 2 and col == 5):
		for i: int in range(3):
			var side: float = 1.0 if i % 2 == 0 else block.size.x - 3.0
			_tree(block.position + Vector2(side, 5 + i * 9), 3.1)
		return
	if (row * 7 + col * 11 + simulation.city) % 7 < 2:
		art.draw_rect(block, Color("#afc38e"))
		var start: Vector2 = block.position + Vector2(4, block.size.y - 5)
		var finish: Vector2 = block.end - Vector2(4, block.size.y - 5)
		art.draw_line(start, finish, Color("#dfd9ae"), 2.4, true)
		if (row + col) % 3 == 0:
			art.draw_circle(block.get_center(), 6.0, Color("#e2dbbc"), true, -1.0, true)
			art.draw_circle(block.get_center(), 4.0, WATER, true, -1.0, true)
		for i: int in range(5):
			_tree(block.position + Vector2(art_rng.randf_range(4, block.size.x - 4), art_rng.randf_range(4, block.size.y - 4)), art_rng.randf_range(2.0, 4.5))
		return
	for j: int in range(2):
		var width: float = minf(block.size.x * 0.41, art_rng.randf_range(10, 21))
		var height: float = art_rng.randf_range(9, maxf(10, block.size.y * 0.75))
		var origin: Vector2 = block.position + Vector2(j * block.size.x * 0.49 + 1, art_rng.randf_range(2, maxf(3, block.size.y - height - 2)))
		var roof: Color = ROOFS[art_rng.randi_range(0, ROOFS.size() - 1)]
		art.draw_rect(Rect2(origin + Vector2(2.6, 3.8), Vector2(width + 1, height + 2)), Color("#74836c70"))
		art.draw_rect(Rect2(origin + Vector2(0, 2), Vector2(width, height + 2)), roof.darkened(0.26))
		art.draw_rect(Rect2(origin, Vector2(width, height)), roof)
		art.draw_rect(Rect2(origin + Vector2(1, 1), Vector2(width - 2, height * 0.42)), roof.lightened(0.26))
		art.draw_line(origin + Vector2(1, height * 0.5), origin + Vector2(width - 1, height * 0.5), roof.darkened(0.12), 0.65)
		for window: int in range(2):
			art.draw_rect(Rect2(origin + Vector2(2 + window * 4, height + 1), Vector2(2, 1)), Color("#f6ecce"))
		if j == 0:
			_tree(block.position + Vector2(block.size.x * 0.47, block.size.y - 2), 2.7)

func _tree(pos: Vector2, radius: float) -> void:
	var color: Color = TREES[art_rng.randi_range(0, TREES.size() - 1)]
	static_art.draw_circle(pos + Vector2(1.3, 1.4), radius + 0.35, Color("#65776050"), true, -1.0, true)
	static_art.draw_circle(pos, radius, color, true, -1.0, true)
	static_art.draw_circle(pos - Vector2(0.8, 0.8), radius * 0.58, color.lightened(0.2), true, -1.0, true)

func _draw_traffic() -> void:
	if simulation == null:
		return
	var map: RoadNetwork = simulation.network
	for street_id: int in simulation.road_rules:
		var rule: int = simulation.road_rules[street_id]
		if rule == 0 or street_id < 0 or street_id >= map.streets.size():
			continue
		var street: Vector2i = map.streets[street_id]
		var center: Vector2 = (map.points[street.x] + map.points[street.y]) * 0.5
		traffic.draw_circle(center, 5.2, Color("#df805e") if rule == 1 else Color("#8bcdd1"), true, -1.0, true)
		var arrow: String = "×" if rule == 1 else (">" if rule == 2 else "<")
		traffic.draw_string(ThemeDB.fallback_font, center + Vector2(-3, 3), arrow, HORIZONTAL_ALIGNMENT_LEFT, -1, 9, Color("#263f38"))
	for node: int in range(map.points.size()):
		if not simulation.signal_enabled(node):
			continue
		var center: Vector2 = map.points[node] + Vector2(7, -7)
		var green: bool = simulation.signals.green(node, true, simulation.tick, simulation.rules.cycle)
		var active_color := Color("#c4e493") if green else Color("#ee9279")
		if accessible:
			active_color = Color("#a9e5f0") if green else Color("#ffcb73")
		traffic.draw_circle(center, 2.8, Color("#3f5148"), true, -1.0, true)
		if green or not accessible:
			traffic.draw_circle(center, 1.7, active_color, true, -1.0, true)
		else:
			traffic.draw_rect(Rect2(center - Vector2.ONE * 1.25, Vector2.ONE * 2.5), active_color)
	for vehicle: CityVehicle in simulation.vehicles:
		var edge: int = vehicle.path[vehicle.leg]
		var start: Vector2 = map.points[map.origin[edge]]
		var finish: Vector2 = map.points[map.target[edge]]
		var direction: Vector2 = start.direction_to(finish)
		var point: Vector2 = start + direction * lerpf(vehicle.previous, vehicle.progress, alpha) + direction.orthogonal() * 3.1
		var color: Color = CARS[vehicle.paint] if not accessible else (Color("#fff0a6") if vehicle.paint % 2 == 0 else Color("#b4eafd"))
		traffic.draw_set_transform(point, direction.angle())
		traffic.draw_rect(Rect2(-3.8, -1.8, 8.6, 4.3), Color("#35453f"))
		traffic.draw_rect(Rect2(-3.9, -2.0, 7.8, 3.7), color)
		traffic.draw_rect(Rect2(0.25, -1.6, 1.6, 2.9), color.darkened(0.38))
	traffic.draw_set_transform(Vector2.ZERO)
	if selected >= 0:
		if intersection:
			traffic.draw_arc(map.points[selected], 12.0, 0.0, TAU, 28, Color("#fff5cf"), 2.3, true)
		else:
			var street: Vector2i = map.streets[selected]
			traffic.draw_line(map.points[street.x], map.points[street.y], Color("#ffe0a1"), 2.4, true)

func _gui_input(event: InputEvent) -> void:
	if simulation == null or not selection_enabled:
		return
	var mouse_event := event as InputEventMouseButton
	if mouse_event == null or not mouse_event.pressed or mouse_event.button_index != MOUSE_BUTTON_LEFT:
		return
	var point: Vector2 = (mouse_event.position - scenery.position) / scenery.scale
	var key := Vector2i(point / 32.0)
	var best := 10.0
	var chosen := -1
	var is_node := false
	for node: int in range(simulation.network.points.size()):
		var distance: float = point.distance_to(simulation.network.points[node])
		if distance < best and simulation.network.degree[node] >= 3:
			best = distance
			chosen = node
			is_node = true
	if not is_node:
		for id: int in grid.get(key, []):
			var street: Vector2i = simulation.network.streets[id]
			var nearest: Vector2 = Geometry2D.get_closest_point_to_segment(point, simulation.network.points[street.x], simulation.network.points[street.y])
			var distance: float = point.distance_to(nearest)
			if distance < best:
				best = distance
				chosen = id
	if chosen >= 0:
		selected = chosen
		intersection = is_node
		feature_selected.emit(chosen, is_node)
		accept_event()
