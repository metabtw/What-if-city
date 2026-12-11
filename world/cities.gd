class_name CityCatalog
extends RefCounted

const MAP_SIZE := Vector2(416, 306)
const CITIES := [
	{"name": "Small Town", "tr": "Küçük Kasaba", "seed": 4317, "note": "Riverside neighborhoods", "note_tr": "Nehir kıyısındaki mahalleler", "free": true, "demand": 0.72},
	{"name": "Downtown", "tr": "Şehir Merkezi", "seed": 1902, "note": "A compact city grid", "note_tr": "Sık dokulu bir merkez", "free": true, "demand": 0.95},
	{"name": "Coastal City", "tr": "Sahil Şehri", "seed": 9128, "note": "A narrow coastal corridor", "note_tr": "Dar bir kıyı koridoru", "free": false, "demand": 0.82},
	{"name": "Crossroads", "tr": "Kavşaklar", "seed": 5673, "note": "Four busy arteries", "note_tr": "Dört işlek ana yol", "free": false, "demand": 0.90},
	{"name": "Metropolitan District", "tr": "Metropol Bölgesi", "seed": 7310, "note": "A high-demand urban network", "note_tr": "Talebin yüksek olduğu bir ağ", "free": false, "demand": 1.27},
]

static func nodes(city: int) -> PackedVector2Array:
	var xs: Array = [23, 82, 140, 199, 259, 322, 391]
	var ys: Array = [30, 78, 127, 176, 226, 276]
	var result := PackedVector2Array()
	for row: int in range(ys.size()):
		for col: int in range(xs.size()):
			var offset := Vector2.ZERO
			if city == 2:
				offset.x = float(row) * 3.0 - 8.0
			elif city == 3:
				offset.y = sin(float(col) * 0.8) * 8.0
			elif city == 4:
				offset.x = sin(float(row) * 1.1) * 6.0
			result.append(Vector2(xs[col], ys[row]) + offset)
	return result

static func streets(city: int) -> Array[Vector2i]:
	var result: Array[Vector2i] = []
	for row: int in range(6):
		for col: int in range(7):
			var index: int = row * 7 + col
			if col < 6 and _connect(city, col, row, false):
				result.append(Vector2i(index, index + 1))
			if row < 5 and _connect(city, col, row, true):
				result.append(Vector2i(index, index + 7))
	return result

static func _connect(city: int, col: int, row: int, vertical: bool) -> bool:
	match city:
		0:
			if vertical:
				return not ((col == 1 and row in [1, 3]) or (col == 5 and row in [0, 2]))
			return not (col == 4 and row in [0, 1, 3, 5])
		2:
			return not ((not vertical and col in [4, 5] and row % 2 == 1) or (vertical and col == 6 and row in [0, 3]))
		3:
			return not ((vertical and col % 3 == 1 and row in [1, 3]) or (not vertical and row % 2 == 1 and col in [1, 4]))
		4:
			return not (vertical and col % 2 == 1 and row == 2)
	return true

static func gateways(city: int) -> PackedInt32Array:
	match city:
		0: return PackedInt32Array([0, 3, 7, 14, 21, 35, 38, 41, 6, 27])
		1: return PackedInt32Array([0, 2, 4, 6, 13, 20, 27, 34, 35, 37, 39, 41, 28, 21, 14, 7])
		2: return PackedInt32Array([0, 7, 14, 28, 35, 36, 39, 41, 13])
		3: return PackedInt32Array([3, 14, 20, 21, 27, 38])
		_: return PackedInt32Array([0, 1, 3, 5, 6, 7, 13, 14, 20, 21, 27, 28, 34, 35, 36, 38, 40, 41])
