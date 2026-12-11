class_name ExperimentRun
extends RefCounted

var sim: TrafficSimulation
var initial: Dictionary
var events: Array[Dictionary] = []
var cursor := 0
var warmup: int
var is_replay := false

func _init(city: int, seed_value: int, settings: Dictionary = {}, starting_ticks: int = 0) -> void:
	initial = settings.duplicate(true)
	sim = TrafficSimulation.new(city, seed_value, settings)
	warmup = starting_ticks
	for i: int in range(warmup):
		sim.step()

func change(key: String, value: Variant) -> void:
	if is_replay:
		return
	if not events.is_empty() and events.back().tick == sim.tick and events.back().key == key:
		events.back().value = value
	else:
		events.append({"tick": sim.tick, "key": key, "value": value})
	sim.regulate(key, value)

func advance() -> void:
	sim.step()
	_apply_events()

func _apply_events() -> void:
	if not is_replay:
		return
	while cursor < events.size() and int(events[cursor].tick) <= sim.tick:
		sim.regulate(events[cursor].key, events[cursor].value)
		cursor += 1

func serialize(title: String) -> Dictionary:
	return {
		"title": title, "city": sim.city, "seed": sim.seed_value,
		"initial": initial.duplicate(true), "events": events.duplicate(true),
		"ticks": sim.tick, "warmup": warmup, "version": 1,
	}

static func deserialize(data: Dictionary, replay_only: bool) -> ExperimentRun:
	var run := ExperimentRun.new(int(data.city), int(data.seed), data.initial, int(data.warmup))
	run.events.assign(data.events)
	run.is_replay = true
	run._apply_events()
	if not replay_only:
		while run.sim.tick < int(data.ticks):
			run.advance()
		run.is_replay = false
	return run
