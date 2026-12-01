extends SceneTree
## Unit tests for the SQLite repository (game/duel_repository.gd). Each group's
## cases come from one test-design technique (CS180 Lec 9-12):
##   Black box: boundary values, a decision table, state transitions.
##   White box: edge coverage of the branches inside the repository.
##   Fake: most groups inject an in-memory database (":memory:") through the
##   constructor, so every case starts empty and leaves no file behind.
##   godot --headless --path . --script res://tests/duel_repository_unit_test.gd

const Repository = preload("res://game/duel_repository.gd")
const Rules = preload("res://game/duel_rules.gd")
const FILE_PATH := "user://duel_repository_unit_test.sqlite"
const DEFAULT_PROFILE := {"elo": 200, "wins": 0, "losses": 0, "draws": 0, "matches": 0}

var checks := 0
var failures := 0


func _initialize() -> void:
	call_deferred("run_checks")


## Assert-equal: a failure shows what was expected and what came back.
func expect(actual: Variant, expected: Variant, message: String) -> void:
	checks += 1
	if actual == expected:
		print("  PASS: %s" % message)
	else:
		failures += 1
		print("  FAIL: %s | expected: %s | actual: %s" % [message, expected, actual])


func run_checks() -> void:
	_record_match_boundaries()
	_record_match_decision_table()
	_lifecycle_states()
	_history_limit_boundaries()
	_rollback_edge()
	_schema_version_edges()
	_missing_profile_edges()
	_remove_file(FILE_PATH)
	print("REPOSITORY UNIT TEST TOTAL: %d/%d passed | %d failed" % [checks - failures, checks, failures])
	quit(0 if failures == 0 else 1)


## A fresh, open repository on an in-memory database: the real SQL, no file.
func _fresh():
	var repository = Repository.new(":memory:")
	repository.open()
	return repository


# --- Black box: boundary values ------------------------------------------------

## Spec (the matches table): difficulty 0..4, duration >= 0, ELO before and
## after >= 100. One input moves at a time, the rest stay valid, and both sides
## of every boundary are tested. Only the 4 accepted matches may be saved.
func _record_match_boundaries() -> void:
	var repository = _fresh()
	var highest: int = Rules.DIFFICULTIES.size() - 1
	expect(repository.record_match("win", -1, 10.0, 200, 216), false, "difficulty -1 is rejected")
	expect(repository.record_match("win", 0, 10.0, 200, 216), true, "difficulty 0 is accepted")
	expect(repository.record_match("win", highest, 10.0, 200, 216), true, "the highest difficulty is accepted")
	expect(repository.record_match("win", highest + 1, 10.0, 200, 216), false, "one past the highest difficulty is rejected")
	expect(repository.record_match("win", 0, -0.01, 200, 216), false, "a duration just below 0 is rejected")
	expect(repository.record_match("win", 0, 0.0, 200, 216), true, "a duration of 0 is accepted")
	expect(repository.record_match("loss", 0, 10.0, 99, 100), false, "ELO before of 99 is rejected")
	expect(repository.record_match("loss", 0, 10.0, 200, 99), false, "ELO after of 99 is rejected")
	expect(repository.record_match("loss", 0, 10.0, 100, 100), true, "ELO of 100 before and after is accepted")
	expect([repository.load_match_history().size(), repository.load_profile().matches], [4, 4], "only the accepted matches were saved")
	repository.close()


# --- Black box: decision table -------------------------------------------------

## record_match(result):   | win | loss | draw | other
##   -> saved              | Y   | Y    | Y    | N
##   -> wins/losses/draws  | +1  | +1   | +1   | -
##                         | win | loss | draw |
##   -> matches            | +1  | +1   | +1   | -
##   -> elo                | elo_after         | unchanged
func _record_match_decision_table() -> void:
	expect(_profile_after("win", 216), {"elo": 216, "wins": 1, "losses": 0, "draws": 0, "matches": 1}, "win: one win, one match, new ELO")
	expect(_profile_after("loss", 184), {"elo": 184, "wins": 0, "losses": 1, "draws": 0, "matches": 1}, "loss: one loss, one match, new ELO")
	expect(_profile_after("draw", 205), {"elo": 205, "wins": 0, "losses": 0, "draws": 1, "matches": 1}, "draw: one draw, one match, new ELO")
	expect(_profile_after("Win", 216), DEFAULT_PROFILE, "other result (\"Win\"): nothing changes")


func _profile_after(result: String, elo_after: int) -> Dictionary:
	var repository = _fresh()
	repository.record_match(result, 0, 10.0, 200, elo_after)
	var profile: Dictionary = repository.load_profile()
	repository.close()
	return profile


# --- Black box: state transitions ----------------------------------------------

## States: Closed, Open. Every transition, valid and invalid:
##   Closed --load/record--> Closed  (refused)
##   Closed --open---------> Open
##   Open   --open---------> Open    (allowed, data kept)
##   Open   --close--------> Closed
##   Closed --close--------> Closed  (allowed)
##   Closed --open---------> Open    (data from before is still there)
func _lifecycle_states() -> void:
	_remove_file(FILE_PATH)
	var repository = Repository.new(FILE_PATH)
	expect(repository.load_profile(), {}, "Closed: load_profile is refused")
	expect(repository.load_match_history().size(), 0, "Closed: load_match_history is refused")
	expect(repository.record_match("win", 0, 10.0, 200, 216), false, "Closed: record_match is refused")
	expect(repository.open(), true, "Closed -> Open")
	repository.record_match("win", 0, 10.0, 200, 216)
	expect([repository.open(), repository.load_profile().matches], [true, 1], "Open -> Open: opening again keeps the data")
	expect(repository.close(), true, "Open -> Closed")
	expect(repository.close(), true, "Closed -> Closed: closing again is allowed")
	expect([repository.open(), repository.load_profile().matches], [true, 1], "Closed -> Open: the saved match is still there")
	repository.close()


# --- Black box: boundary values ------------------------------------------------

## load_match_history(limit) with 3 stored matches. limit <= 0 is invalid;
## 0|1 is the invalid/valid boundary, and 3 is the boundary between asking
## for fewer and asking for more than are stored.
func _history_limit_boundaries() -> void:
	var repository = _fresh()
	for result in ["win", "loss", "draw"]:
		repository.record_match(result, 0, 10.0, 200, 200)
	expect(_results(repository.load_match_history(0)), [], "limit 0 is refused")
	expect(_results(repository.load_match_history(1)), ["draw"], "limit 1: only the newest match")
	expect(_results(repository.load_match_history(3)), ["draw", "loss", "win"], "limit 3 (all stored): newest first")
	expect(_results(repository.load_match_history(4)), ["draw", "loss", "win"], "limit 4 (more than stored): still all 3")
	repository.close()


func _results(history: Array) -> Array:
	return history.map(func(row): return row.result)


# --- White box: edge coverage --------------------------------------------------

## record_match() opens a transaction before it inserts. A rejected insert
## takes the rollback edge; if that edge left the transaction open, the next
## BEGIN would fail and so would the next save.
func _rollback_edge() -> void:
	var repository = _fresh()
	repository.record_match("invalid", 0, 10.0, 200, 200)
	expect(repository.record_match("win", 0, 10.0, 200, 216), true, "after a rejected match the next one still saves")
	repository.close()


## _initialize_schema() branches on PRAGMA user_version: 0 (new file) creates
## the tables, 1 (current) keeps them, 2 (newer than the code) refuses to open.
func _schema_version_edges() -> void:
	_remove_file(FILE_PATH)
	var repository = Repository.new(FILE_PATH)
	repository.open()
	repository.record_match("win", 0, 10.0, 200, 216)
	repository.close()
	var raw := _raw()
	raw.query("PRAGMA user_version;")
	expect(raw.query_result[0].user_version, 1, "version 0 (new file): tables created, version set to 1")
	raw.close_db()
	expect([repository.open(), repository.load_profile().matches], [true, 1], "version 1 (current): tables and data kept")
	repository.close()
	raw = _raw()
	raw.query("PRAGMA user_version = 2;")
	raw.close_db()
	expect(repository.open(), false, "version 2 (newer than the code): refuses to open")


## The "no profile row" edges: load_profile() returns {} when the row is gone,
## and open() (_ensure_profile) puts the default profile back.
func _missing_profile_edges() -> void:
	_remove_file(FILE_PATH)
	var repository = Repository.new(FILE_PATH)
	repository.open()
	var raw := _raw()
	raw.query("DELETE FROM profiles;")
	raw.close_db()
	expect(repository.load_profile(), {}, "no profile row: load_profile returns nothing")
	repository.close()
	repository.open()
	expect(repository.load_profile(), DEFAULT_PROFILE, "reopening recreates the default profile")
	repository.close()


## Opens the test file directly, bypassing the repository, to set up or read state.
func _raw() -> SQLite:
	var database := SQLite.new()
	database.path = FILE_PATH
	database.open_db()
	return database


func _remove_file(path: String) -> void:
	if FileAccess.file_exists(path):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
