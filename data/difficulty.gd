@tool
class_name Difficulty
extends Resource
## An AI difficulty, stored inside data/rules.tres. The AI is stronger only
## through income; its decision rules stay the same.

@export var display_name := "Recruit"
## Opponent rating used for the ELO change.
@export var elo := 200
@export var ai_income_multiplier := 1.0


func label() -> String:
	return "%s (%d ELO)" % [display_name, elo]
