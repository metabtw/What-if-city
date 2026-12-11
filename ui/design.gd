class_name CityDesign
extends RefCounted

const INK := Color("#19382f")
const MUTED := Color("#61766a")
const PRIMARY := Color("#246554")
const GREEN := Color("#deeee2")
const PAPER := Color("#f3f5ee")
const WHITE := Color("#fcfdf8")
const BORDER := Color("#dde5d9")
const AMBER := Color("#f7edcf")
const TEXT := preload("res://assets/fonts/Manrope-600.ttf")
const MEDIUM := preload("res://assets/fonts/Manrope-750.ttf")
const BOLD := preload("res://assets/fonts/Manrope-850.ttf")
const FALLBACK := preload("res://assets/fonts/DejaVuSans.ttf")

static func font(weight: int) -> FontFile:
	var selected: FontFile = BOLD if weight >= 800 else (MEDIUM if weight >= 700 else TEXT)
	if selected.fallbacks.is_empty():
		selected.fallbacks = [FALLBACK]
	return selected

static func box(color: Color, radius: int, border: Color = Color.TRANSPARENT) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = color
	style.set_corner_radius_all(radius)
	style.border_color = border
	style.set_border_width_all(1 if border.a > 0.0 else 0)
	style.corner_detail = 12
	return style

static func place(item: Control, parent: Control, rect: Rect2) -> void:
	parent.add_child(item)
	item.position = rect.position
	item.size = rect.size

static func label(parent: Control, text: String, rect: Rect2, size: int = 15, color: Color = INK, weight: int = 600) -> Label:
	var item := Label.new()
	item.text = text
	item.add_theme_font_override("font", font(weight))
	item.add_theme_font_size_override("font_size", size)
	item.add_theme_color_override("font_color", color)
	item.clip_text = true
	item.mouse_filter = Control.MOUSE_FILTER_IGNORE
	place(item, parent, rect)
	return item

static func button(parent: Control, text: String, rect: Rect2, bg: Color = WHITE, fg: Color = INK, radius: int = 11, size: int = 14) -> Button:
	var item := Button.new()
	item.text = text
	item.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	item.add_theme_font_override("font", font(750))
	item.add_theme_font_size_override("font_size", size)
	item.add_theme_color_override("font_color", fg)
	item.add_theme_color_override("font_hover_color", fg)
	item.add_theme_color_override("font_pressed_color", fg)
	item.add_theme_color_override("font_focus_color", fg)
	item.add_theme_color_override("font_disabled_color", MUTED)
	item.add_theme_stylebox_override("normal", box(bg, radius, BORDER if bg == WHITE else Color.TRANSPARENT))
	item.add_theme_stylebox_override("hover", box(bg.lerp(GREEN, 0.24), radius))
	item.add_theme_stylebox_override("pressed", box(bg.lerp(INK, 0.12), radius))
	item.add_theme_stylebox_override("focus", box(Color.TRANSPARENT, radius, PRIMARY))
	item.add_theme_stylebox_override("disabled", box(PAPER, radius, BORDER))
	place(item, parent, rect)
	return item

static func panel(parent: Control, rect: Rect2, bg: Color = WHITE, radius: int = 15, stroke: Color = BORDER) -> Panel:
	var item := Panel.new()
	item.add_theme_stylebox_override("panel", box(bg, radius, stroke))
	item.mouse_filter = Control.MOUSE_FILTER_IGNORE
	place(item, parent, rect)
	return item
