extends RefCounted
## Shared styling and control builders for the duel HUD.

const WHITE := Color("ededed")
const MUTED := Color("c0c0c0")
const BLUE := Color("92b5d8")
const RED := Color("db9a95")
const PANEL := Color("3e3e3e")

static func style(fill: Color, border: Color = Color("5a5a5a"), radius: int = 3) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = fill
	style.border_color = border
	style.set_border_width_all(1)
	style.set_corner_radius_all(radius)
	style.content_margin_left = 10
	style.content_margin_right = 10
	style.content_margin_top = 4
	style.content_margin_bottom = 4
	return style

static func place(item: Control, at: Vector2, dimensions: Vector2) -> void:
	item.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)
	item.position = at
	item.size = dimensions

static func label(parent: Node, value: String, at: Vector2, dimensions: Vector2, font_size: int = 16, tint: Color = WHITE) -> Label:
	var label := Label.new()
	parent.add_child(label)
	place(label, at, dimensions)
	label.text = value
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", tint)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.clip_text = true
	return label

static func paragraph(parent: Node, value: String, at: Vector2, dimensions: Vector2, font_size: int = 16, tint: Color = MUTED) -> Label:
	var label := label(parent, value, at, dimensions, font_size, tint)
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	return label

static func skin_button(button: Button, font_size: int = 16) -> void:
	button.add_theme_font_size_override("font_size", font_size)
	button.add_theme_color_override("font_color", WHITE)
	button.add_theme_color_override("font_disabled_color", Color("929292"))
	button.add_theme_stylebox_override("normal", style(Color("2d2d2d")))
	button.add_theme_stylebox_override("hover", style(Color("414141"), Color("aaaaaa")))
	button.add_theme_stylebox_override("pressed", style(Color("202020"), Color("cccccc")))
	button.add_theme_stylebox_override("disabled", style(Color("333333"), Color("494949")))
	button.add_theme_stylebox_override("focus", style(Color(0,0,0,0), Color("c5c5c5")))
	button.focus_mode = Control.FOCUS_NONE
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND

static func button(parent: Node, value: String, at: Vector2, dimensions: Vector2, callback: Callable, font_size: int = 16) -> Button:
	var button := Button.new()
	parent.add_child(button)
	place(button, at, dimensions)
	button.text = value
	skin_button(button, font_size)
	button.pressed.connect(callback)
	return button

static func panel(parent: Node, at: Vector2, dimensions: Vector2, fill: Color = PANEL) -> Panel:
	var panel := Panel.new()
	parent.add_child(panel)
	place(panel, at, dimensions)
	panel.add_theme_stylebox_override("panel", style(fill, Color("555555")))
	panel.mouse_filter = Control.MOUSE_FILTER_STOP
	return panel


static func add_overlay_shade(layer: Control) -> void:
	var shade := ColorRect.new()
	layer.add_child(shade)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shade.color = Color(0.15, 0.15, 0.15, 0.88)
