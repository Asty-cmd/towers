extends SceneTree

const Repository = preload("res://game/duel_repository.gd")
const DATABASE_PATH := "user://duel_repository_test.sqlite"

var failures := 0
var checks := 0

func _initialize() -> void:
	call_deferred("run_checks")

func check(condition: bool, message: String) -> void:
	checks += 1
	if condition:
		print("  PASS: %s" % message)
	else:
		failures += 1
		print("  FAIL: %s" % message)

func run_checks() -> void:
	_remove_file(DATABASE_PATH)
	_test_profile_and_match_history()
	_remove_file(DATABASE_PATH)
	print("REPOSITORY TEST TOTAL: %d/%d passed | %d failed" % [checks - failures, checks, failures])
	quit(0 if failures == 0 else 1)

func _test_profile_and_match_history() -> void:
	var repository = Repository.new(DATABASE_PATH)
	if not repository.open():
		check(false, "Repository opens a fresh database")
		return
	check(true, "Repository opens a fresh database")

	var profile: Dictionary = repository.load_profile()
	check(
		profile == {"elo": 200, "wins": 0, "losses": 0, "draws": 0, "matches": 0},
		"Fresh database creates a default profile"
	)
	check(repository.load_match_history().is_empty(), "Fresh profile has no match history")

	check(repository.record_match("win", 0, 35.5, 200, 216), "Records a win")
	check(repository.record_match("loss", 1, 62.0, 216, 200), "Records a loss")
	check(repository.record_match("draw", 2, 90.0, 200, 200), "Records a draw")
	check(not repository.record_match("invalid", 0, 10.0, 200, 200), "Rejects an invalid result")
	check(not repository.record_match("win", 99, 10.0, 200, 216), "Rejects an unknown difficulty")
	check(not repository.record_match("win", 0, -1.0, 200, 216), "Rejects a negative duration")
	check(not repository.record_match("loss", 0, 10.0, 200, 50), "Rejects ELO below the minimum")

	profile = repository.load_profile()
	check(
		profile == {"elo": 200, "wins": 1, "losses": 1, "draws": 1, "matches": 3},
		"Match results update profile totals and ELO"
	)
	var history: Array[Dictionary] = repository.load_match_history()
	check(history.size() == 3, "Stores one history row per completed match")
	if history.size() == 3:
		check(
			history[0].result == "draw"
			and history[0].difficulty == 2
			and is_equal_approx(history[0].duration_seconds, 90.0)
			and history[0].elo_before == 200
			and history[0].elo_after == 200,
			"History includes result, difficulty, duration, and ELO snapshots"
		)
		check(history[2].result == "win", "History is ordered newest first")
	var profile_after_invalid_result: Dictionary = repository.load_profile()
	check(
		profile_after_invalid_result.matches == 3,
		"Rejected results do not update profile totals"
	)
	check(repository.close(), "Closes the database")
	if not repository.open():
		check(false, "Reopens an existing database")
		return
	profile = repository.load_profile()
	check(
		profile == {"elo": 200, "wins": 1, "losses": 1, "draws": 1, "matches": 3},
		"Profile persists after reopening the database"
	)
	check(repository.load_match_history().size() == 3, "Match history persists after reopening the database")
	repository.close()

func _remove_file(path: String) -> void:
	if FileAccess.file_exists(path):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
