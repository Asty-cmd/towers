extends Control
## How-to-play overlay.

const HudStyle = preload("res://scenes/ui/hud/hud_style.gd")

func _ready() -> void:
	HudStyle.add_overlay_shade(self)
	var panel := HudStyle.panel(self, Vector2(220, 125), Vector2(1000, 650), Color("414141"))
	HudStyle.label(panel, "HOW TO PLAY", Vector2(36, 24), Vector2(928, 48), 32)
	HudStyle.paragraph(panel, "Your base is on the left. The AI's base is on the right. Spend the same currency on both offense and defense. The first base to reach zero health loses.", Vector2(36, 90), Vector2(928, 70), 20)
	HudStyle.paragraph(panel, "BUILD & DEFEND\n\nChoose a tower, then Buy Tower [B].\nClick an empty tile in your left half.\nThe preview turns green when placement is valid.\nThe middle route must stay clear.\nRight click / Esc cancels building.\n\nClick a tower to inspect it, upgrade [U],\nsell [Delete], or change target priority.", Vector2(36, 191), Vector2(446, 281), 17)
	HudStyle.paragraph(panel, "SEND & ATTACK\n\nChoose a troop [5-9], then Send [T].\nEach press sends one troop, with no cooldown.\nTroops appear immediately during preparation.\nAfter 25 seconds, both armies enter battle.\nTroops fight enemies, towers and the base.\n\nHover any troop or tower to see its stats.\nF  Speed     P / Esc  Pause\nSpace  Skip preparation / pause battle", Vector2(518, 191), Vector2(446, 281), 17)
	HudStyle.paragraph(panel, "Income arrives continuously during combat. Research improves your economy, army and fortifications. Pause freezes battle while you inspect units. At 10:00, sudden death closes tower building for both sides. Existing towers can still be upgraded.", Vector2(36, 494), Vector2(928, 84), 17, HudStyle.MUTED)
	HudStyle.button(panel, "Back to menu", Vector2(674, 586), Vector2(290, 40), hide, 18)
