extends Control

const D := preload("res://ui/design.gd")
const WARMUP := 420
const EXPERIMENT_TICKS := 1800
const LEAF := Color("#98bf9f")

var screen: Control
var city_view: CityView
var stats: Array[Label] = []
var timer_label: Label
var status_label: Label
var speed_buttons: Array[Button] = []
var play_button: Button
var store := LocalStore.new()
var run: ExperimentRun
var page := "sandbox"
var turkish := false
var playing := true
var speed := 1
var accumulator := 0.0
var stats_clock := 0.0
var toast: Label
var toast_until := 0
var challenge: Dictionary = {}
var replay_end := 0
var experiment_busy := false
var comparison_progress: Button
var comparison_custom := false
var suspended := false
var outcome := false
var watermark := true
var locale_settings: Dictionary
var audio: AudioStreamPlayer
var click_sound: AudioStreamWAV
var feature_panel: Panel
var capture_running := false
var capture_ready := false

func _ready() -> void:
	locale_settings = store.state.settings
	turkish = locale_settings.get("language", "en") == "tr"
	watermark = locale_settings.get("watermark", true)
	theme = Theme.new()
	theme.default_font = D.font(650)
	_make_audio()
	var saved: Dictionary = store.state.get("autosave", {})
	if not saved.is_empty() and _city_available(int(saved.city)):
		run = ExperimentRun.deserialize(saved, false)
	else:
		_new_run(0)
	_show("sandbox")
	get_tree().auto_accept_quit = false

func _make_audio() -> void:
	click_sound = AudioStreamWAV.new()
	click_sound.format = AudioStreamWAV.FORMAT_16_BITS
	click_sound.mix_rate = 22050
	var samples := PackedByteArray()
	samples.resize(1320)
	for i: int in range(660):
		var envelope: float = pow(1.0 - i / 660.0, 3.0)
		var sample: int = roundi(sin(TAU * i * 510.0 / 22050.0) * envelope * 3400.0)
		samples.encode_s16(i * 2, sample)
	click_sound.data = samples
	audio = AudioStreamPlayer.new()
	audio.stream = click_sound
	add_child(audio)

func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_PAUSED or what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		suspended = true
		_autosave()
	elif what == NOTIFICATION_APPLICATION_RESUMED or what == NOTIFICATION_APPLICATION_FOCUS_IN:
		suspended = false
		accumulator = 0.0
	elif what == NOTIFICATION_WM_CLOSE_REQUEST:
		_autosave()
		get_tree().quit()
	elif what == NOTIFICATION_WM_SIZE_CHANGED and is_instance_valid(screen):
		_place_screen()

func _process(delta: float) -> void:
	if run == null:
		return
	if is_instance_valid(toast) and Time.get_ticks_msec() > toast_until:
		toast.hide()
	if capture_running or suspended or page not in ["sandbox", "cinematic"] or not playing:
		return
	accumulator += minf(delta, 0.2) * speed
	var steps := 0
	while accumulator >= TrafficSimulation.STEP and steps < 40:
		accumulator -= TrafficSimulation.STEP
		run.advance()
		steps += 1
		if run.is_replay and run.sim.tick >= replay_end:
			playing = false
			_update_play()
			break
		if not challenge.is_empty() and run.sim.tick >= int(challenge.duration) * 20:
			_finish_challenge()
			return
		if run.sim.tick % 600 == 0 and challenge.is_empty() and not run.is_replay:
			_autosave()
	if is_instance_valid(city_view):
		city_view.refresh(accumulator / TrafficSimulation.STEP if speed == 1 else 1.0)
	stats_clock += delta
	if stats_clock > 0.19:
		stats_clock = 0.0
		_update_metrics()

func _new_run(city: int, task: Dictionary = {}) -> void:
	challenge = task
	var options: Dictionary = {} if task.is_empty() else {"density": task.density, "speed": task.speed}
	run = ExperimentRun.new(city, int(CityCatalog.CITIES[city].seed), options, WARMUP if task.is_empty() else 0)
	accumulator = 0.0
	playing = true
	speed = 1

func _city_available(city: int) -> bool:
	return CityCatalog.CITIES[city].free or PlatformBridge.premium()

func _tr(english: String, translated: String) -> String:
	return CityPhrases.pick(turkish, english, translated)

func _city_name(city: int) -> String:
	var data: Dictionary = CityCatalog.CITIES[city]
	return _tr(data.name, data.tr)

func _place_screen() -> void:
	if OS.get_name() not in ["Android", "iOS"]:
		return
	var safe: Rect2i = DisplayServer.get_display_safe_area()
	var window_size: Vector2i = DisplayServer.window_get_size()
	if window_size.x <= 0 or window_size.y <= 0 or safe.size.x <= 0:
		return
	var ratio := Vector2(450.0 / window_size.x, 880.0 / window_size.y)
	var inset: Vector2 = Vector2(safe.position - DisplayServer.window_get_position()) * ratio
	screen.position = Vector2(maxf(0.0, inset.x), maxf(0.0, inset.y))
	var safe_size: Vector2 = Vector2(safe.size) * ratio
	screen.scale = Vector2.ONE * minf(1.0, minf(safe_size.x / 450.0, safe_size.y / 880.0))

func _show(next_page: String) -> void:
	page = next_page
	if is_instance_valid(screen):
		remove_child(screen)
		screen.queue_free()
	stats.clear()
	speed_buttons.clear()
	timer_label = null
	status_label = null
	play_button = null
	city_view = null
	screen = Control.new()
	add_child(screen)
	screen.size = Vector2(450, 880)
	_place_screen()
	D.panel(screen, Rect2(0, 0, 450, 880), D.PAPER, 0, Color.TRANSPARENT)
	if page == "cinematic":
		_cinematic()
		return
	_header()
	match page:
		"sandbox": _sandbox()
		"cities": _cities()
		"challenges": _challenges()
		"experiment": _experiments()
		"rules": _rules()
		"saved": _library(false)
		"replays": _library(true)
		"settings": _settings()
		"store": _premium()
		"legal": _legal()
		"guide": _guide()
		"result": _result()
		"metrics": _details()
		_: _menu()
	_nav()

func _action(parent: Control, title: String, rect: Rect2, call: Callable, bg: Color = D.WHITE, fg: Color = D.INK, font_size: int = 14) -> Button:
	var button := D.button(parent, title, rect, bg, fg, 11, font_size)
	button.pressed.connect(func() -> void:
		if locale_settings.get("sound", true):
			audio.play()
		if locale_settings.get("vibration", false) and OS.get_name() in ["Android", "iOS"]:
			Input.vibrate_handheld(15)
		call.call())
	return button

func _header() -> void:
	var icon := TextureRect.new()
	icon.texture = preload("res://assets/icon.svg")
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	D.place(icon, screen, Rect2(20, 19, 42, 42))
	D.label(screen, "WhatIf City", Rect2(72, 16, 190, 28), 23, D.INK, 850)
	D.label(screen, _tr("Change the rules. Watch what happens.", "Kuralları değiştir. Sonucu izle."), Rect2(73, 44, 278, 16), 11, D.MUTED, 650)
	_action(screen, "···", Rect2(382, 20, 48, 41), func() -> void: _show("menu"), D.WHITE, D.INK, 24)
	D.panel(screen, Rect2(20, 73, 410, 1), D.BORDER, 0, Color.TRANSPARENT)

func _sandbox() -> void:
	var sim: TrafficSimulation = run.sim
	var city: Dictionary = CityCatalog.CITIES[sim.city]
	var mode: String = _tr("SANDBOX", "SERBEST OYUN")
	if run.is_replay:
		mode = _tr("REPLAY", "TEKRAR")
	elif not challenge.is_empty():
		mode = _tr("CHALLENGE", "GÖREV")
	D.label(screen, mode, Rect2(20, 84, 245, 19), 11, D.PRIMARY, 850)
	D.label(screen, _city_name(sim.city), Rect2(19, 103, 328, 42), 34, D.INK, 850)
	D.label(screen, _tr(city.note, city.note_tr), Rect2(21, 147, 275, 19), 13, D.MUTED, 650)
	_action(screen, _tr("Cities  ›", "Şehirler  ›"), Rect2(343, 111, 87, 39), func() -> void: _show("cities"))
	D.panel(screen, Rect2(20, 178, 410, 308), Color("#c3d0a5"), 13, Color("#b2c1a5"))
	_map(Rect2(22, 180, 406, 304))
	D.panel(screen, Rect2(31, 190, 106, 28), D.WHITE, 8, Color.TRANSPARENT)
	D.panel(screen, Rect2(39, 201, 6, 6), Color("#52a57a"), 3, Color.TRANSPARENT)
	status_label = D.label(screen, _tr("LIVE CITY", "CANLI ŞEHİR"), Rect2(51, 195, 80, 17), 10, D.PRIMARY, 850)
	var cinematic_button := _action(screen, "", Rect2(383, 190, 34, 31), func() -> void: _show("cinematic"))
	cinematic_button.tooltip_text = _tr("Cinematic mode", "Sinematik mod")
	_icon(cinematic_button, preload("res://assets/expand.svg"), Rect2(9, 7, 16, 16), D.PRIMARY)
	D.panel(screen, Rect2(32, 449, 92, 24), Color("#253c33df"), 7, Color.TRANSPARENT)
	D.label(screen, "SEED %d" % sim.seed_value, Rect2(41, 452, 80, 17), 10, Color("#f1f5e7"), 800)
	_play_controls(496)
	_metrics_cards(558)
	_action(screen, _tr("Details  ›", "Ayrıntılar  ›"), Rect2(338, 550, 92, 29), func() -> void: _show("metrics"), D.PAPER, D.PRIMARY, 11)
	D.label(screen, _tr("City rules", "Şehir kuralları"), Rect2(21, 662, 200, 28), 21, D.INK, 850)
	_action(screen, _tr("All controls  ›", "Tüm kontroller  ›"), Rect2(307, 658, 123, 36), func() -> void: _show("rules"), D.PAPER, D.PRIMARY, 12)
	_rule_shortcuts()
	if not challenge.is_empty():
		_action(screen, _challenge_objective(challenge), Rect2(20, 776, 410, 31), func() -> void: _notify(_challenge_objective(challenge)), D.AMBER, D.INK, 11)
	else:
		_action(screen, _tr("↺  Reset", "↺  Sıfırla"), Rect2(20, 776, 107, 31), _reset, D.PAPER, D.MUTED, 12)
		_action(screen, _tr("Save experiment", "Deneyi kaydet"), Rect2(289, 776, 141, 31), _save, D.GREEN, D.PRIMARY, 12)
		if not locale_settings.get("onboarded", false):
			_action(screen, _tr("Quick guide", "Kısa rehber"), Rect2(137, 776, 132, 31), func() -> void: _show("guide"), D.PAPER, D.PRIMARY, 12)
	_update_metrics()

func _map(rect: Rect2) -> void:
	city_view = CityView.new()
	city_view.accessible = locale_settings.get("accessibility", false)
	city_view.selection_enabled = page == "sandbox" and not run.is_replay
	D.place(city_view, screen, rect)
	city_view.display(run.sim)
	city_view.refresh(1.0)
	city_view.feature_selected.connect(_feature)

func _play_controls(y: float) -> void:
	D.panel(screen, Rect2(20, y, 410, 48))
	play_button = _action(screen, "Ⅱ", Rect2(26, y + 5, 40, 38), _toggle_play, D.PRIMARY, D.WHITE, 17)
	for i: int in range(4):
		var rate: int = [1, 2, 5, 10][i]
		var active := rate == speed
		speed_buttons.append(_action(screen, "%d×" % rate, Rect2(76 + i * 44, y + 6, 40, 36), func() -> void: _set_speed(rate), D.GREEN if active else D.PAPER, D.PRIMARY if active else D.MUTED, 13))
	timer_label = D.label(screen, "", Rect2(270, y + 8, 142, 30), 12, D.MUTED, 800)
	timer_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_update_play()

func _set_speed(rate: int) -> void:
	speed = rate
	for i: int in range(speed_buttons.size()):
		var active: bool = [1, 2, 5, 10][i] == rate
		speed_buttons[i].add_theme_stylebox_override("normal", D.box(D.GREEN if active else D.PAPER, 10))
		speed_buttons[i].add_theme_color_override("font_color", D.PRIMARY if active else D.MUTED)

func _toggle_play() -> void:
	if run.is_replay and run.sim.tick >= replay_end:
		run = ExperimentRun.deserialize(run.serialize("Replay"), true)
		if is_instance_valid(city_view):
			city_view.display(run.sim)
	playing = not playing
	_update_play()

func _update_play() -> void:
	if is_instance_valid(play_button):
		play_button.text = "Ⅱ" if playing else "▶"
		play_button.tooltip_text = _tr("Pause", "Duraklat") if playing else _tr("Play", "Oynat")
	if is_instance_valid(status_label):
		status_label.text = _tr("LIVE CITY", "CANLI ŞEHİR") if playing else _tr("PAUSED", "DURAKLATILDI")

func _metrics_cards(y: float) -> void:
	D.label(screen, _tr("LIVE STATS", "CANLI VERİLER"), Rect2(21, y - 1, 150, 18), 10, D.MUTED, 850)
	var names := [_tr("Active vehicles", "Aktif araç"), _tr("Avg. wait", "Ort. bekleme"), _tr("Trips completed", "Biten yolculuk")]
	var marks := ["≋", "◷", "✓"]
	for i: int in range(3):
		var x: float = 20 + i * 140
		D.panel(screen, Rect2(x, y + 23, 130, 66))
		D.label(screen, marks[i], Rect2(x + 103, y + 32, 22, 20), 15, D.PRIMARY, 800)
		stats.append(D.label(screen, "", Rect2(x + 12, y + 26, 90, 30), 23, D.INK, 850))
		D.label(screen, names[i], Rect2(x + 12, y + 59, 109, 18), 11, D.MUTED, 700)

func _update_metrics() -> void:
	var sim: TrafficSimulation = run.sim
	if stats.size() == 3:
		stats[0].text = str(sim.vehicles.size())
		stats[1].text = "%.1f s" % sim.metrics.average_wait() if sim.metrics.completed else "—"
		stats[2].text = str(sim.metrics.completed)
	if is_instance_valid(timer_label):
		var seconds: int = int(sim.tick * TrafficSimulation.STEP)
		timer_label.text = "%02d:%02d" % [seconds / 60, seconds % 60]
		if not challenge.is_empty():
			timer_label.text += " / %ds" % challenge.duration

func _rule_shortcuts() -> void:
	var sim: TrafficSimulation = run.sim
	var panel := D.panel(screen, Rect2(20, 701, 200, 64))
	D.label(panel, _tr("Traffic density", "Trafik yoğunluğu"), Rect2(12, 6, 135, 17), 11, D.MUTED, 750)
	var value := D.label(panel, "%d%%" % sim.rules.density, Rect2(138, 6, 51, 17), 11, D.PRIMARY, 850)
	value.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_slider(panel, Rect2(11, 30, 177, 28), "density", 15, 150, 5, value, "%d%%", challenge.is_empty())
	var light := _action(screen, "", Rect2(230, 701, 200, 64), func() -> void:
		_change("lights", not run.sim.rules.lights)
		_show("sandbox"), D.WHITE)
	light.disabled = run.is_replay
	D.label(light, _tr("Traffic lights", "Trafik ışıkları"), Rect2(12, 7, 145, 17), 11, D.MUTED, 750)
	D.label(light, _tr("Enabled", "Açık") if sim.rules.lights else _tr("Disabled", "Kapalı"), Rect2(12, 27, 118, 24), 15, D.INK, 850)
	var toggle := D.panel(light, Rect2(144, 23, 43, 22), D.PRIMARY if sim.rules.lights else D.BORDER, 11, Color.TRANSPARENT)
	D.panel(toggle, Rect2(23 if sim.rules.lights else 3, 3, 16, 16), D.WHITE, 8, Color.TRANSPARENT)

func _slider(parent: Control, rect: Rect2, key: String, low: float, high: float, step_size: float, value_label: Label, format: String, allowed: bool) -> void:
	var slider := HSlider.new()
	slider.min_value = low
	slider.max_value = high
	slider.step = step_size
	slider.value = run.sim.rules[key]
	slider.editable = allowed and not run.is_replay
	slider.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	var slider_colors := {"slider": D.BORDER, "grabber_area": LEAF, "grabber_area_highlight": D.PRIMARY}
	for style_name: String in slider_colors:
		var track := D.box(slider_colors[style_name], 3)
		track.content_margin_top = 2
		track.content_margin_bottom = 2
		slider.add_theme_stylebox_override(style_name, track)
	slider.add_theme_icon_override("grabber", preload("res://assets/slider.svg"))
	slider.add_theme_icon_override("grabber_highlight", preload("res://assets/slider.svg"))
	D.place(slider, parent, rect)
	slider.value_changed.connect(func(value: float) -> void:
		_change(key, value)
		value_label.text = format % value)

func _change(key: String, value: Variant) -> void:
	run.change(key, value)
	if is_instance_valid(city_view):
		city_view.refresh(1.0)

func _icon(parent: Control, texture: Texture2D, rect: Rect2, color: Color) -> void:
	var icon := TextureRect.new()
	icon.texture = texture
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	icon.modulate = color
	D.place(icon, parent, rect)

func _nav() -> void:
	D.panel(screen, Rect2(0, 816, 450, 64), D.WHITE, 0, D.BORDER)
	var pages := ["sandbox", "challenges", "experiment", "saved"]
	var names := [_tr("Sandbox", "Serbest"), _tr("Challenges", "Görevler"), _tr("Experiments", "Deneyler"), _tr("Library", "Arşiv")]
	var symbols := ["", "◇", "⇄", "▤"]
	for i: int in range(4):
		var target: String = pages[i]
		var active: bool = page == target or (target == "saved" and page == "replays") or (target == "sandbox" and page in ["cities", "rules"])
		var x: float = 15 + i * 106
		var button := _action(screen, "", Rect2(x, 823, 101, 47), _show.bind(target), D.GREEN if active else D.WHITE)
		if not active:
			button.add_theme_stylebox_override("normal", D.box(D.WHITE, 11))
		var symbol := D.label(button, symbols[i], Rect2(0, 1, 101, 22), 18, D.PRIMARY if active else D.MUTED, 800)
		symbol.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		if i == 0:
			_icon(button, preload("res://assets/grid.svg"), Rect2(42, 5, 17, 17), D.PRIMARY if active else D.MUTED)
		var name_label := D.label(button, names[i], Rect2(0, 26, 101, 15), 11, D.PRIMARY if active else D.MUTED, 800)
		name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER

func _page_title(title: String, subtitle: String) -> void:
	D.label(screen, title, Rect2(20, 96, 410, 49), 32, D.INK, 850)
	D.label(screen, subtitle, Rect2(22, 148, 407, 25), 13, D.MUTED, 650)

func _scroll(top: int = 188, height: int = 610) -> Control:
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.follow_focus = true
	D.place(scroll, screen, Rect2(20, top, 410, height))
	var content := Control.new()
	content.custom_minimum_size = Vector2(396, height)
	scroll.add_child(content)
	return content

func _row(parent: Control, y: int, title: String, detail: String, tail: String, call: Callable, width: int = 396) -> void:
	var button := _action(parent, "", Rect2(0, y, width, 64), call)
	D.label(button, title, Rect2(14, 7, width - 105, 24), 16, D.INK, 850)
	D.label(button, detail, Rect2(14, 33, width - 97, 21), 11, D.MUTED, 650)
	var end := D.label(button, tail, Rect2(width - 93, 20, 77, 22), 12, D.PRIMARY, 850)
	end.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT

func _cities() -> void:
	_page_title(_tr("Choose a city", "Şehir seç"), _tr("Each street network reacts differently.", "Her yol ağı değişikliklere farklı tepki verir."))
	var content := _scroll()
	for city: int in range(CityCatalog.CITIES.size()):
		var data: Dictionary = CityCatalog.CITIES[city]
		var available := _city_available(city)
		_row(content, city * 74, _city_name(city), _tr(data.note, data.note_tr), "›" if available else "Premium", func() -> void:
			if available:
				_new_run(city)
				_show("sandbox")
			else:
				_show("store"))

func _challenges() -> void:
	_page_title(_tr("Challenges", "Görevler"), _tr("Change the rules to hit a measurable target.", "Ölçülebilir hedefe ulaşmak için kuralları değiştir."))
	var content := _scroll()
	var wins: Array = store.state.wins
	var y := 0
	for city: int in range(CityCatalog.CITIES.size()):
		D.label(content, _city_name(city), Rect2(0, y, 380, 28), 16, D.PRIMARY, 850)
		y += 34
		for variant: int in range(4):
			var data: Dictionary = ChallengeCatalog.definition(city, variant)
			var available: bool = _city_available(city)
			var marker := "✓" if data.id in wins else "›"
			_row(content, y, _tr(data.name, data.tr), _challenge_objective(data), marker if available else "Premium", func() -> void:
				if available:
					_new_run(city, data)
					_show("sandbox")
				else:
					_show("store"))
			y += 72
		y += 9
	content.custom_minimum_size.y = y

func _challenge_objective(data: Dictionary) -> String:
	match data.metric:
		"wait": return _tr("Average wait ≤ %.0fs · 40+ trips", "Ort. bekleme ≤ %.0f sn · 40+ yolculuk") % data.target
		"travel": return _tr("Average trip ≤ %.0fs · 40+ trips", "Ort. yolculuk ≤ %.0f sn · 40+ yolculuk") % data.target
		"completed": return _tr("Complete %d trips in %ds", "%d yolculuğu %d sn içinde bitir") % [data.target, data.duration]
		_: return _tr("Disable 3+ lights · %d completed trips", "3+ ışık kapat · %d biten yolculuk") % data.target

func _finish_challenge() -> void:
	playing = false
	outcome = ChallengeCatalog.passes(challenge, run.sim)
	if outcome and challenge.id not in store.state.wins:
		store.state.wins.append(challenge.id)
		store.commit()
	_show("result")

func _result() -> void:
	_page_title(_tr("Challenge result", "Görev sonucu"), _tr(challenge.name, challenge.tr))
	D.panel(screen, Rect2(20, 200, 410, 125), D.GREEN if outcome else D.AMBER)
	D.label(screen, _tr("Target met", "Hedefe ulaşıldı") if outcome else _tr("Target missed", "Hedefe ulaşılamadı"), Rect2(38, 218, 365, 39), 27, D.INK, 850)
	D.label(screen, _challenge_objective(challenge), Rect2(39, 271, 365, 24), 13, D.MUTED, 700)
	_metrics_cards(351)
	_update_metrics()
	_action(screen, _tr("Try again", "Yeniden dene"), Rect2(20, 478, 410, 50), func() -> void:
		_new_run(run.sim.city, challenge)
		_show("sandbox"), D.PRIMARY, D.WHITE)
	_action(screen, _tr("Back to challenges", "Görevlere dön"), Rect2(20, 542, 410, 46), func() -> void: _show("challenges"))

func _experiments() -> void:
	_page_title(_tr("Experiments", "Deneyler"), _tr("Same city and seed. Compare two sets of rules.", "Aynı şehir ve seed. İki kural setini karşılaştır."))
	D.panel(screen, Rect2(20, 191, 410, 155), D.GREEN)
	D.label(screen, "%s  ·  SEED %d" % [_city_name(run.sim.city), run.sim.seed_value], Rect2(36, 203, 376, 22), 12, D.PRIMARY, 800)
	D.label(screen, _tr("What if we changed the rules?", "Kuralları değiştirirsek ne olur?"), Rect2(36, 237, 380, 32), 21, D.INK, 850)
	var conditions := _tr("A  Default rules     /     B  Current rules", "A  Varsayılan     /     B  Güncel kurallar") if comparison_custom else _tr("A  Lights on     /     B  Lights off", "A  Işıklar açık     /     B  Işıklar kapalı")
	D.label(screen, conditions, Rect2(36, 285, 380, 23), 13, D.MUTED, 700)
	comparison_progress = _action(screen, _tr("Run matched comparison", "Eşleştirilmiş karşılaştırmayı başlat"), Rect2(20, 365, 410, 49), _compare, D.PRIMARY, D.WHITE)
	comparison_progress.disabled = experiment_busy
	_action(screen, _tr("Compare default and current rules", "Varsayılan ve güncel kuralları karşılaştır"), Rect2(20, 426, 410, 45), func() -> void: _compare(true)).disabled = experiment_busy

func _compare(custom: bool = false) -> void:
	if experiment_busy:
		return
	experiment_busy = true
	comparison_custom = custom
	_show("experiment")
	var source: TrafficSimulation = run.sim
	var first_settings := source.rules.duplicate() if not custom else TrafficSimulation.DEFAULTS.duplicate()
	var other_settings := source.rules.duplicate()
	if not custom:
		first_settings.lights = true
		other_settings.lights = false
	var a := TrafficSimulation.new(source.city, source.seed_value, first_settings)
	var b := TrafficSimulation.new(source.city, source.seed_value, other_settings)
	for id: int in source.road_rules:
		if not custom:
			a.regulate("road:%d" % id, source.road_rules[id])
		b.regulate("road:%d" % id, source.road_rules[id])
	if custom:
		for id: int in source.light_rules:
			b.regulate("signal:%d" % id, source.light_rules[id])
	for i: int in range(EXPERIMENT_TICKS):
		a.step()
		b.step()
		if i % 90 == 0:
			if is_instance_valid(comparison_progress):
				comparison_progress.text = _tr("Simulating both cities… %d%%", "İki şehir simüle ediliyor… %d%%") % int(i * 100.0 / EXPERIMENT_TICKS)
			await get_tree().process_frame
	experiment_busy = false
	if page != "experiment":
		return
	_show("experiment")
	var items := [
		[_tr("Average wait", "Ortalama bekleme"), _seconds(a.metrics.average_wait(), a.metrics.completed), _seconds(b.metrics.average_wait(), b.metrics.completed)],
		[_tr("Average trip", "Ortalama yolculuk"), _seconds(a.metrics.average_travel(), a.metrics.completed), _seconds(b.metrics.average_travel(), b.metrics.completed)],
		[_tr("Trips completed", "Biten yolculuklar"), str(a.metrics.completed), str(b.metrics.completed)],
		[_tr("Active vehicles", "Aktif araçlar"), str(a.vehicles.size()), str(b.vehicles.size())],
	]
	D.panel(screen, Rect2(20, 490, 410, 240))
	D.label(screen, _tr("90-SECOND RESULTS", "90 SANİYELİK SONUÇLAR"), Rect2(35, 502, 247, 18), 11, D.PRIMARY, 850)
	D.label(screen, "A", Rect2(298, 502, 32, 18), 12, D.PRIMARY, 850)
	D.label(screen, "B", Rect2(375, 502, 32, 18), 12, D.PRIMARY, 850)
	var summary: String = _city_name(source.city) + " · SEED %d · 90s\n" % source.seed_value
	summary += _tr("A: Defaults / B: Current rules", "A: Varsayılan / B: Güncel kurallar") if custom else _tr("A: Lights on / B: Lights off", "A: Işıklar açık / B: Işıklar kapalı")
	for i: int in range(items.size()):
		var row: Array = items[i]
		var y: int = 539 + i * 42
		D.label(screen, row[0], Rect2(35, y, 232, 27), 14, D.INK, 700)
		D.label(screen, row[1], Rect2(275, y, 72, 27), 15, D.INK, 850)
		D.label(screen, row[2], Rect2(350, y, 72, 27), 15, D.PRIMARY, 850)
		summary += "\n%s: %s / %s" % row
	_action(screen, _tr("Share comparison", "Karşılaştırmayı paylaş"), Rect2(20, 742, 410, 44), _share.bind(summary), D.GREEN, D.PRIMARY)

func _seconds(value: float, trips: int) -> String:
	return "%.1f s" % value if trips else "—"

func _rules() -> void:
	_page_title(_tr("City rules", "Şehir kuralları"), _tr("Tap a street or junction on the map to edit it.", "Düzenlemek için haritada bir yola veya kavşağa dokun."))
	var mutable := not run.is_replay
	_rule_card(190, _tr("Traffic density", "Trafik yoğunluğu"), "density", 15, 150, 5, "%d%%", challenge.is_empty() and mutable)
	_rule_card(285, _tr("Speed limit", "Hız sınırı"), "speed", 25, 65, 5, "%d km/h", mutable)
	_rule_card(380, _tr("Signal phase", "Işık fazı"), "cycle", 3, 24, 1, "%d s", mutable and (PlatformBridge.premium() or not challenge.is_empty()))
	_rule_card(475, _tr("Arrival multiplier", "Araç geliş çarpanı"), "spawn", 0.5, 2.0, 0.1, "%.1f×", PlatformBridge.premium() and challenge.is_empty() and mutable)
	_action(screen, _tr("Traffic lights  ·  ", "Trafik ışıkları  ·  ") + (_tr("On", "Açık") if run.sim.rules.lights else _tr("Off", "Kapalı")), Rect2(20, 576, 410, 46), func() -> void:
		_change("lights", not run.sim.rules.lights)
		_show("rules")).disabled = not mutable
	_action(screen, _tr("Return to simulation", "Simülasyona dön"), Rect2(20, 636, 410, 46), func() -> void: _show("sandbox"), D.PRIMARY, D.WHITE)

func _rule_card(y: int, title: String, key: String, low: float, high: float, increment: float, format: String, allowed: bool) -> void:
	var card := D.panel(screen, Rect2(20, y, 410, 82))
	D.label(card, title, Rect2(14, 10, 270, 25), 15, D.INK, 850)
	if not allowed and key in ["cycle", "spawn"] and not PlatformBridge.premium():
		D.label(card, "Premium", Rect2(257, 13, 71, 22), 11, D.MUTED, 750)
	var value := D.label(card, format % run.sim.rules[key], Rect2(334, 11, 64, 24), 13, D.PRIMARY, 850)
	value.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_slider(card, Rect2(14, 42, 382, 29), key, low, high, increment, value, format, allowed)

func _feature(id: int, is_intersection: bool) -> void:
	if is_instance_valid(feature_panel):
		_close_feature()
	var panel := D.panel(screen, Rect2(31, 360, 388, 113), D.WHITE, 12, D.BORDER)
	feature_panel = panel
	panel.mouse_filter = Control.MOUSE_FILTER_STOP
	city_view.selected = id
	city_view.intersection = is_intersection
	city_view.refresh(1.0)
	var heading := _tr("Junction %d", "Kavşak %d") if is_intersection else _tr("Street %d", "Yol %d")
	D.label(panel, heading % (id + 1), Rect2(12, 6, 250, 25), 16, D.INK, 850)
	_action(panel, "×", Rect2(342, 5, 38, 34), _close_feature, D.PAPER, D.INK, 18)
	if is_intersection:
		var key := "signal:%d" % id
		_action(panel, _tr("Toggle junction signal", "Kavşak ışığını değiştir"), Rect2(12, 47, 364, 44), func() -> void:
			_change(key, not run.sim.signal_enabled(id))
			_close_feature())
		return
	var labels := [_tr("Open", "Açık"), _tr("Closed", "Kapalı"), _tr("One way →", "Tek yön →"), _tr("One way ←", "Tek yön ←")]
	for i: int in range(labels.size()):
		var policy: int = i
		_action(panel, labels[i], Rect2(10 + i * 93, 48, 88, 43), func() -> void:
			_change("road:%d" % id, policy)
			_close_feature(), D.GREEN if run.sim.road_rules.get(id, 0) == i else D.PAPER, D.INK, 11)

func _close_feature() -> void:
	if is_instance_valid(feature_panel):
		feature_panel.queue_free()
		feature_panel = null
	if is_instance_valid(city_view):
		city_view.selected = -1
		city_view.refresh(1.0)

func _reset() -> void:
	if run.is_replay:
		_toggle_play()
		return
	_new_run(run.sim.city, challenge)
	_show("sandbox")
	_autosave()

func _autosave() -> void:
	if run == null or run.is_replay or not challenge.is_empty():
		return
	store.state.autosave = run.serialize(_city_name(run.sim.city))
	store.commit()

func _save() -> void:
	if run.is_replay:
		_notify(_tr("This run is already in Replay Gallery.", "Bu tekrar zaten galeride."))
		return
	var limit: int = 24 if PlatformBridge.premium() else 3
	if store.state.saved.size() >= limit:
		_notify(_tr("Save slots are full. Clear one in Library.", "Kayıt alanı dolu. Arşivden bir kayıt sil."))
		return
	var title: String = "%s · %s" % [_city_name(run.sim.city), Time.get_datetime_string_from_system().replace("T", " ")]
	var record: Dictionary = run.serialize(title)
	store.state.saved.push_front(record)
	store.state.replays.push_front(record)
	if store.state.replays.size() > limit:
		store.state.replays.pop_back()
	if store.commit() == OK:
		_notify(_tr("Saved to Library and Replay Gallery.", "Arşive ve Tekrar Galerisine kaydedildi."))
	else:
		_notify(_tr("Unable to write the local save.", "Yerel kayıt yazılamadı."))

func _library(replays: bool) -> void:
	_page_title(_tr("Replay Gallery", "Tekrar Galerisi") if replays else _tr("Saved Cities", "Kayıtlı Şehirler"), _tr("Stored on this device.", "Bu cihazda saklanır."))
	_action(screen, _tr("Saved cities", "Kayıtlı şehirler"), Rect2(20, 187, 196, 45), func() -> void: _show("saved"), D.GREEN if not replays else D.WHITE)
	_action(screen, _tr("Replay gallery", "Tekrar galerisi"), Rect2(228, 187, 202, 45), func() -> void: _show("replays"), D.GREEN if replays else D.WHITE)
	var content := _scroll(249, 545)
	var entries: Array = store.state.replays if replays else store.state.saved
	if entries.is_empty():
		D.label(content, _tr("Save an experiment to see it here.", "Burada görmek için bir deneyi kaydet."), Rect2(0, 30, 395, 26), 15, D.MUTED, 700)
	for index: int in range(entries.size()):
		var item: Dictionary = entries[index]
		_row(content, index * 76, item.title, "SEED %d  ·  %ds" % [item.seed, int(float(item.ticks) * TrafficSimulation.STEP)], "›", func() -> void:
			if not _city_available(int(item.city)):
				_show("store")
				return
			challenge = {}
			run = ExperimentRun.deserialize(item, replays)
			replay_end = int(item.ticks)
			playing = not replays or run.sim.tick < replay_end
			accumulator = 0.0
			speed = 1
			_show("sandbox"), 343)
		_action(content, "×", Rect2(350, index * 76 + 11, 44, 42), func() -> void:
			entries.remove_at(index)
			store.commit()
			_show("replays" if replays else "saved"))
	content.custom_minimum_size.y = maxf(545, entries.size() * 76)

func _menu() -> void:
	_page_title(_tr("Main menu", "Ana menü"), _tr("Change the rules. Watch what happens.", "Kuralları değiştir. Sonucu izle."))
	var labels := [
		[_tr("Back to the city", "Şehre dön"), _tr("Continue your simulation", "Simülasyona devam et"), "sandbox"],
		[_tr("How to play", "Nasıl oynanır?"), _tr("Get started with WhatIf City", "WhatIf City’ye giriş"), "guide"],
		[_tr("Settings", "Ayarlar"), _tr("Language, sound and accessibility", "Dil, ses ve erişilebilirlik"), "settings"],
		["Premium", _tr("More cities, challenges and controls", "Daha fazla şehir, görev ve kontrol"), "store"],
		[_tr("Credits & legal", "Emeği geçenler ve yasal bilgiler"), _tr("Game information and licenses", "Oyun bilgileri ve lisansları"), "legal"],
	]
	for i: int in range(labels.size()):
		var item: Array = labels[i]
		var wrap := D.panel(screen, Rect2(20, 193 + i * 74, 410, 64), D.PAPER, 0, Color.TRANSPARENT)
		_row(wrap, 0, item[0], item[1], "›", _show.bind(item[2]), 410)

func _settings() -> void:
	_page_title(_tr("Settings", "Ayarlar"), _tr("Make the city easier to read and control.", "Şehri okumayı ve kontrol etmeyi kolaylaştır."))
	_action(screen, _tr("Language  ·  English", "Dil  ·  Türkçe"), Rect2(20, 194, 410, 49), func() -> void:
		turkish = not turkish
		locale_settings.language = "tr" if turkish else "en"
		store.commit()
		_show("settings"))
	_setting(256, _tr("Color-friendly signals", "Renk körlüğü dostu ışıklar"), "accessibility", false)
	_setting(318, _tr("Button sounds", "Düğme sesleri"), "sound", true)
	_setting(380, _tr("Vibration", "Titreşim"), "vibration", false)
	_setting(442, _tr("Cinematic watermark", "Sinematik filigran"), "watermark", true)

func _setting(y: int, title: String, key: String, fallback: bool) -> void:
	var enabled: bool = locale_settings.get(key, fallback)
	_action(screen, "%s  ·  %s" % [title, _tr("On", "Açık") if enabled else _tr("Off", "Kapalı")], Rect2(20, y, 410, 49), func() -> void:
		locale_settings[key] = not enabled
		watermark = locale_settings.get("watermark", true)
		store.commit()
		_show("settings"))

func _premium() -> void:
	_page_title("WhatIf City Premium", _tr("A one-time unlock.", "Tek seferlik satın alma."))
	_copy(195, _tr("Unlock all five cities, twenty challenges, advanced traffic controls and more save slots.", "Beş şehrin, yirmi görevin, gelişmiş trafik kontrollerinin ve daha fazla kayıt alanının kilidini aç."), 98)
	var purchase := _action(screen, _tr("Purchase Premium", "Premium satın al"), Rect2(20, 298, 410, 51), func() -> void: PlatformBridge.purchase(false), D.PRIMARY, D.WHITE)
	var restore := _action(screen, _tr("Restore purchases", "Satın almaları geri yükle"), Rect2(20, 362, 410, 48), func() -> void: PlatformBridge.purchase(true))
	purchase.disabled = not PlatformBridge.supports("purchase") or PlatformBridge.premium()
	restore.disabled = not PlatformBridge.supports("restore_purchases")
	if purchase.disabled and not PlatformBridge.premium():
		_copy(429, _tr("Store billing is unavailable in this build.", "Bu derlemede mağaza ödemesi kullanılamıyor."), 55)
	elif PlatformBridge.premium():
		_copy(429, _tr("Premium is active.", "Premium etkin."), 55)

func _guide() -> void:
	_page_title(_tr("How to play", "Nasıl oynanır?"), _tr("Your first experiment in Small Town.", "Küçük Kasaba’daki ilk deneyin."))
	_copy(194, _tr("Open Sandbox and turn off traffic lights. Watch the waiting time and completed trips change as vehicles respond.", "Serbest Oyunu aç ve trafik ışıklarını kapat. Araçlar tepki verirken bekleme süresinin ve biten yolculukların değişimini izle."), 86)
	_copy(298, _tr("Tap a street to close it or make it one-way. Tap a junction to switch its signal. Use Experiments to compare two runs with matching demand.", "Bir yolu kapatmak veya tek yönlü yapmak için dokun. Işığını değiştirmek için kavşağa dokun. Aynı taleple iki koşuyu karşılaştırmak için Deneyler’i kullan."), 105)
	_action(screen, _tr("Open the city", "Şehri aç"), Rect2(20, 436, 410, 48), func() -> void:
		locale_settings.onboarded = true
		store.commit()
		_show("sandbox"), D.PRIMARY, D.WHITE)

func _legal() -> void:
	_page_title(_tr("Credits & legal", "Emeği geçenler ve yasal bilgiler"), "WhatIf City  ·  Godot Engine")
	_copy(193, _tr("City art and simulation created for WhatIf City. Manrope is provided under the SIL Open Font License. Godot is provided under the MIT License.", "Şehir çizimleri ve simülasyon WhatIf City için üretildi. Manrope, SIL Open Font License ile sunulur. Godot, MIT lisansı ile sunulur."), 98)
	_copy(307, _tr("The game stores your settings, saves and replays on your device. Sharing uses your device or browser. Results describe a simplified game model.", "Oyun ayarları, kayıtları ve tekrarları cihazında tutar. Paylaşım cihazını veya tarayıcını kullanır. Sonuçlar basitleştirilmiş bir oyun modeline aittir."), 108)
	_copy(437, _tr("Terms: Simulation results are for entertainment. Store transactions are governed by the relevant platform terms.", "Koşullar: Simülasyon sonuçları eğlence amaçlıdır. Mağaza işlemleri ilgili platformun koşullarına tabidir."), 93)

func _copy(y: int, message: String, height: int) -> void:
	var label := D.label(screen, message, Rect2(22, y, 405, height), 15, D.MUTED, 700)
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.vertical_alignment = VERTICAL_ALIGNMENT_TOP

func _cinematic() -> void:
	D.panel(screen, Rect2(0, 0, 450, 880), Color("#18372e"), 0, Color.TRANSPARENT)
	D.label(screen, _city_name(run.sim.city), Rect2(23, 47, 382, 55), 34, D.WHITE, 850)
	D.label(screen, _tr("CITY EXPERIMENT", "ŞEHİR DENEYİ") + "  ·  SEED %d" % run.sim.seed_value, Rect2(24, 106, 380, 22), 12, LEAF, 850)
	_map(Rect2(0, 171, 450, 331))
	if watermark:
		D.label(screen, "WhatIf City", Rect2(24, 514, 220, 36), 19, D.WHITE, 850)
	var header := _tr("What happens when the rules change?", "Kurallar değişince ne olur?")
	for event: Dictionary in run.events:
		if event.key == "lights" and not event.value:
			header = _tr("What if every traffic light went out?", "Tüm trafik ışıkları sönerse ne olur?")
			break
	D.label(screen, header, Rect2(24, 570, 408, 34), 18, D.WHITE, 850)
	_metrics_cards(618)
	_play_controls(718)
	_action(screen, _tr("Share result", "Sonucu paylaş"), Rect2(20, 782, 124, 44), _share_current, D.GREEN, D.PRIMARY, 12)
	_action(screen, _tr("Exit cinematic", "Sinematikten çık"), Rect2(306, 782, 124, 44), func() -> void: _show("sandbox"), D.WHITE, D.INK, 12)
	if _capture_supported():
		var label := _tr("Save clip", "Klibi kaydet") if capture_ready else _tr("Record clip", "Klip kaydet")
		_action(screen, label, Rect2(154, 782, 142, 44), _save_clip if capture_ready else _record_clip, D.PRIMARY, D.WHITE, 12)
	_update_metrics()

func _share_current() -> void:
	var stats_text := _tr("%s / %d completed trips / average wait %s", "%s / %d biten yolculuk / ortalama bekleme %s")
	_share(stats_text % [_city_name(run.sim.city), run.sim.metrics.completed, _seconds(run.sim.metrics.average_wait(), run.sim.metrics.completed)])

func _share(message: String) -> void:
	var text := message + ("\nWhatIf City" if watermark else "")
	if PlatformBridge.supports("share_text"):
		PlatformBridge.native().call("share_text", text)
	elif OS.has_feature("web") and JavaScriptBridge.eval("Boolean(navigator.share)"):
		var navigator: JavaScriptObject = JavaScriptBridge.get_interface("navigator")
		var payload: JavaScriptObject = JavaScriptBridge.create_object("Object")
		payload.text = text
		navigator.share(payload)
	else:
		DisplayServer.clipboard_set(text)
		_notify(_tr("Result copied to clipboard.", "Sonuç panoya kopyalandı."))

func _notify(message: String) -> void:
	if is_instance_valid(toast):
		toast.queue_free()
	toast = D.label(screen, message, Rect2(21, 806, 408, 44), 12, D.WHITE, 800)
	toast.add_theme_stylebox_override("normal", D.box(D.PRIMARY, 11))
	toast.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	toast_until = Time.get_ticks_msec() + 2600

func _details() -> void:
	_page_title(_tr("Traffic metrics", "Trafik ölçümleri"), _tr("Measurements from the current run.", "Bu koşuda ölçülen değerler."))
	var sim: TrafficSimulation = run.sim
	var occupied: float = float(sim.vehicles.size()) * TrafficSimulation.GAP
	var lane_space := 0.0
	for edge: int in range(sim.network.length.size()):
		lane_space += sim.network.length[edge]
	var metrics := [
		[_tr("Average trip time", "Ortalama yolculuk süresi"), _seconds(sim.metrics.average_travel(), sim.metrics.completed)],
		[_tr("Average wait time", "Ortalama bekleme süresi"), _seconds(sim.metrics.average_wait(), sim.metrics.completed)],
		[_tr("Vehicle queue", "Araç kuyruğu"), str(sim.queue_count)],
		[_tr("Lane occupancy", "Şerit doluluğu"), "%.1f%%" % (occupied * 100.0 / lane_space)],
		[_tr("Unserved arrivals", "Karşılanamayan gelişler"), str(sim.metrics.lost_demand)],
	]
	for i: int in range(metrics.size()):
		var row: Array = metrics[i]
		var y: float = 195 + i * 65
		D.panel(screen, Rect2(20, y, 410, 52))
		D.label(screen, row[0], Rect2(34, y + 10, 278, 31), 15, D.INK, 750)
		var value := D.label(screen, row[1], Rect2(309, y + 10, 106, 31), 18, D.PRIMARY, 850)
		value.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT

func _capture_supported() -> bool:
	if OS.has_feature("web"):
		return bool(JavaScriptBridge.eval("Boolean(window.whatIfCapture?.supported())"))
	return PlatformBridge.supports("start_portrait_capture") and PlatformBridge.supports("stop_portrait_capture") and PlatformBridge.supports("share_last_video")

func _record_clip() -> void:
	if capture_running or not _capture_supported():
		return
	var original: ExperimentRun = run
	var original_replay_end := replay_end
	var original_playing := playing
	var data := original.serialize("Clip")
	if original.is_replay:
		data.ticks = original_replay_end
	if data.events.is_empty():
		data.events = [{"tick": data.warmup + 140, "key": "lights", "value": false}]
		data.ticks = data.warmup + 1100
	var first_tick: int = int(data.events.front().tick)
	var last_tick: int = mini(int(data.ticks) + 160, first_tick + 1800)
	data.warmup = maxi(int(data.warmup), first_tick - 140)
	run = ExperimentRun.deserialize(data, true)
	capture_running = true
	capture_ready = false
	_render_clip(data.events.front(), false)
	await get_tree().process_frame
	await get_tree().process_frame
	var recorder_started: bool
	if OS.has_feature("web"):
		recorder_started = bool(JavaScriptBridge.eval("window.whatIfCapture.start()"))
	else:
		recorder_started = bool(PlatformBridge.native().call("start_portrait_capture", 450, 800))
	if recorder_started:
		await get_tree().create_timer(1.4).timeout
		var pending := 0.0
		var last_frame := Time.get_ticks_usec()
		var has_changed := false
		while run.sim.tick < last_tick:
			await get_tree().process_frame
			var now: int = Time.get_ticks_usec()
			pending += minf(0.12, (now - last_frame) / 1000000.0) * 8.0
			last_frame = now
			while pending >= TrafficSimulation.STEP and run.sim.tick < last_tick:
				run.advance()
				pending -= TrafficSimulation.STEP
			if run.sim.tick >= first_tick and not has_changed:
				has_changed = true
				_render_clip(data.events.front(), true)
			city_view.refresh(1.0)
			_update_metrics()
		_render_clip(data.events.front(), true, true)
		await get_tree().create_timer(2.0).timeout
		if OS.has_feature("web"):
			JavaScriptBridge.eval("window.whatIfCapture.stop()")
			for attempt: int in range(30):
				await get_tree().create_timer(0.1).timeout
				var state: String = JavaScriptBridge.eval("window.whatIfCapture.state")
				if state in ["ready", "error"]:
					capture_ready = state == "ready"
					break
		else:
			capture_ready = bool(PlatformBridge.native().call("stop_portrait_capture"))
	run = original
	replay_end = original_replay_end
	playing = original_playing
	capture_running = false
	_show("cinematic")
	if not capture_ready:
		_notify(_tr("Video capture could not finish.", "Video kaydı tamamlanamadı."))

func _render_clip(event: Dictionary, after: bool, finished: bool = false) -> void:
	if is_instance_valid(screen):
		remove_child(screen)
		screen.queue_free()
	screen = Control.new()
	add_child(screen)
	screen.size = Vector2(450, 880)
	stats.clear()
	timer_label = null
	_place_screen()
	D.panel(screen, Rect2(0, 0, 450, 880), Color("#1c4137"), 0, Color.TRANSPARENT)
	var stage := _tr("AFTER", "SONRA") if after else _tr("BEFORE", "ÖNCE")
	if finished:
		stage = _tr("RESULTS", "SONUÇLAR")
	D.label(screen, stage + "   ·   " + _city_name(run.sim.city), Rect2(25, 74, 399, 24), 14, LEAF, 850)
	var title := _tr("What if city rules changed?", "Şehir kuralları değişirse?")
	match event.key:
		"lights":
			title = _tr("What if traffic lights turned on?", "Trafik ışıkları yanarsa?") if event.value else _tr("What if every traffic light went out?", "Tüm trafik ışıkları sönerse?")
		"density":
			title = _tr("What if traffic density hit %d%%?", "Trafik yoğunluğu %d%% olursa?") % event.value
		"speed":
			title = _tr("What if the speed limit was %d km/h?", "Hız sınırı %d km/sa olursa?") % event.value
		"cycle":
			title = _tr("What if signal phases lasted %d seconds?", "Işık fazları %d saniye sürerse?") % event.value
		"spawn":
			title = _tr("What if arrivals ran at %.1f×?", "Araç gelişleri %.1f× olursa?") % event.value
		_:
			if event.key.begins_with("road:"):
				title = _tr("What if the rules changed on Street %d?", "%d. yolun kuralları değişirse?") % (int(event.key.get_slice(":", 1)) + 1)
	var heading := D.label(screen, title, Rect2(24, 107, 405, 111), 30, D.WHITE, 850)
	heading.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_map(Rect2(0, 240, 450, 331))
	D.panel(screen, Rect2(20, 593, 410, 126), D.PAPER)
	_metrics_cards(609)
	_update_metrics()
	D.label(screen, "SEED %d   ·   8×" % run.sim.seed_value, Rect2(25, 748, 250, 31), 12, LEAF, 800)
	if watermark:
		var brand := D.label(screen, "WhatIf City", Rect2(240, 748, 185, 30), 17, D.WHITE, 850)
		brand.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT

func _save_clip() -> void:
	if OS.has_feature("web"):
		JavaScriptBridge.eval("window.whatIfCapture.save()")
	elif PlatformBridge.supports("share_last_video"):
		PlatformBridge.native().call("share_last_video")
