class_name LocalStore
extends RefCounted

const SAVE := "user://whatif.json"
var path: String
var state: Dictionary

func _init(save_path: String = SAVE) -> void:
	path = save_path
	state = _read(path)
	if state.is_empty():
		state = _read(path + ".bak")
	if state.is_empty():
		state = {"version": 1, "settings": {}, "saved": [], "replays": [], "wins": []}

func commit() -> Error:
	var file := FileAccess.open(path + ".tmp", FileAccess.WRITE)
	if file == null:
		return FileAccess.get_open_error()
	file.store_string(JSON.stringify(state))
	file.flush()
	var write_error := file.get_error()
	file.close()
	if write_error != OK:
		return write_error
	var destination: String = ProjectSettings.globalize_path(path)
	if not _read(path).is_empty():
		var backup_error := DirAccess.copy_absolute(destination, destination + ".bak")
		if backup_error != OK:
			return backup_error
	return DirAccess.rename_absolute(destination + ".tmp", destination)

func _read(source: String) -> Dictionary:
	if not FileAccess.file_exists(source):
		return {}
	var json := JSON.new()
	if json.parse(FileAccess.get_file_as_string(source)) != OK:
		return {}
	var parsed: Variant = json.data
	if not parsed is Dictionary or parsed.get("version") != 1:
		return {}
	if not parsed.get("settings") is Dictionary or not parsed.get("saved") is Array or not parsed.get("wins") is Array or not parsed.get("replays") is Array:
		return {}
	for key: String in ["saved", "replays"]:
		for item: Variant in parsed[key]:
			if not valid_run(item):
				return {}
	if parsed.has("autosave") and not valid_run(parsed.autosave):
		return {}
	return parsed

static func valid_run(data: Variant) -> bool:
	if not data is Dictionary or data.get("version") != 1 or not data.get("initial") is Dictionary or not data.get("events") is Array or not data.get("title") is String:
		return false
	for key: String in ["city", "seed", "ticks", "warmup"]:
		if typeof(data.get(key)) not in [TYPE_FLOAT, TYPE_INT]:
			return false
	if int(data.city) < 0 or int(data.city) >= CityCatalog.CITIES.size() or int(data.warmup) < 0:
		return false
	if int(data.ticks) < int(data.warmup) or int(data.ticks) > 360000:
		return false
	for event: Variant in data.events:
		if not event is Dictionary or not event.get("key") is String or not event.has("tick") or not event.has("value"):
			return false
	return true
