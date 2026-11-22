extends GutHookScript
## Instruments game scripts for line coverage (addons/coverage, jamie-pate/godot-code-coverage).

const Coverage = preload("res://addons/coverage/Coverage.gd")
const EXCLUDE_PATHS := ["res://addons/*", "res://tests/*", "res://tools/*"]

func run() -> void:
	if OS.get_environment("COVERAGE") != "1":
		return
	Coverage.new(gut.get_tree(), EXCLUDE_PATHS).instrument_scripts("res://")
