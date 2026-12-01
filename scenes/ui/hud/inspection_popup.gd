extends Panel
## Pointer-transparent hover details, including while the battle is paused.

const HudStyle = preload("res://scenes/ui/hud/hud_style.gd")
const Rules = preload("res://game/duel_rules.gd")

var _details: Label

func _ready() -> void:
	add_theme_stylebox_override("panel", HudStyle.style(Color("292929"), Color("555555")))
	_details = HudStyle.paragraph(self, "", Vector2(12, 9), Vector2(258, 90), 15, HudStyle.WHITE)


func present(info: Dictionary, screen_position: Vector2) -> void:
	var is_tower: bool = info.get("entity_type", "troop") == "tower"
	var kind: String = info.get("kind", "soldier")
	var spec: Dictionary = Rules.TOWERS.get(kind, {}) if is_tower else Rules.TROOPS.get(kind, {})
	var owner: String = "Enemy" if int(info.get("side", 0)) == 1 else "Friendly"
	var title: String = "%s %s" % [owner, spec.get("name", kind)]
	if is_tower: title += " · L%d" % int(info.get("level", 1))
	_details.text = "%s\nHP %.0f / %.0f\nDamage %.1f  ·  Range %.1f" % [title, maxf(0, info.get("hp", 0)), info.get("max_hp", 0), info.get("damage", 0), info.get("range", spec.get("range", 0))]
	var bounds: Vector2 = get_viewport_rect().size
	position = Vector2(clampf(screen_position.x + 20, 12, bounds.x - 294), clampf(screen_position.y + 18, 145, minf(560, bounds.y - 120)))
	show()
