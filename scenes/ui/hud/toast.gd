extends Label
## A timed match notification. A new message restarts the timer.

const HudStyle = preload("res://scenes/ui/hud/hud_style.gd")

@onready var _timer: Timer = $DismissTimer

func _ready() -> void:
	add_theme_stylebox_override("normal", HudStyle.style(Color("303030"), Color("626262")))
	_timer.timeout.connect(hide)


func present(value: String, color: Color) -> void:
	text = value
	add_theme_color_override("font_color", color)
	show()
	_timer.start()
