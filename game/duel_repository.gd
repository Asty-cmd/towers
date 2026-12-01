class_name DuelRepository
extends RefCounted

const Rules = preload("res://game/duel_rules.gd")
const DEFAULT_DATABASE_PATH := "user://frontline_duel.sqlite"
const PROFILE_ID := 1
const SCHEMA_VERSION := 1

var _database_path: String
var _database: SQLite

func _init(database_path: String = DEFAULT_DATABASE_PATH) -> void:
	_database_path = database_path

func open() -> bool:
	if _database != null:
		return true

	_database = SQLite.new()
	_database.path = _database_path
	_database.foreign_keys = true
	if not _database.open_db():
		push_error("Could not open duel database '%s': %s" % [_database_path, _database.error_message])
		_database = null
		return false

	if not _initialize_schema() or not _ensure_profile():
		close()
		return false
	return true

func close() -> bool:
	if _database == null:
		return true
	if not _database.close_db():
		push_error("Could not close duel database: %s" % _database.error_message)
		return false
	_database = null
	return true

func load_profile() -> Dictionary:
	if not _require_open("load profile"):
		return {}
	if not _execute("SELECT elo, wins, losses, draws, matches FROM profiles WHERE id = ?;", [PROFILE_ID]):
		return {}
	var rows: Array = _database.query_result
	if rows.is_empty():
		push_error("Duel database has no local profile.")
		return {}
	return rows[0]

func load_match_history(limit: int = 50) -> Array[Dictionary]:
	if not _require_open("load match history"):
		return []
	if limit <= 0:
		push_error("Match-history limit must be greater than zero.")
		return []
	if not _execute(
		"SELECT id, result, difficulty, duration_seconds, elo_before, elo_after, played_at "
		+ "FROM matches WHERE profile_id = ? ORDER BY id DESC LIMIT ?;",
		[PROFILE_ID, limit]
	):
		return []

	var history: Array[Dictionary] = []
	for row: Dictionary in _database.query_result:
		history.append(row)
	return history

func record_match(
	result: String,
	difficulty: int,
	duration_seconds: float,
	elo_before: int,
	elo_after: int
) -> bool:
	if not _require_open("record match"):
		return false
	if result not in ["win", "loss", "draw"]:
		push_error("Invalid match result '%s'." % result)
		return false
	if difficulty < 0 or difficulty >= Rules.DIFFICULTIES.size():
		push_error("Invalid match difficulty: %d." % difficulty)
		return false
	if duration_seconds < 0.0:
		push_error("Match duration cannot be negative.")
		return false
	if elo_before < Rules.MIN_ELO or elo_after < Rules.MIN_ELO:
		push_error("Match ELO values cannot be below the minimum rating.")
		return false

	if not _execute("BEGIN IMMEDIATE;"):
		return false
	if not _execute(
		"INSERT INTO matches "
		+ "(profile_id, result, difficulty, duration_seconds, elo_before, elo_after) "
		+ "VALUES (?, ?, ?, ?, ?, ?);",
		[PROFILE_ID, result, difficulty, duration_seconds, elo_before, elo_after]
	):
		_rollback()
		return false

	if not _execute(
		"UPDATE profiles SET "
		+ "elo = ?, "
		+ "wins = wins + CASE WHEN ? = 'win' THEN 1 ELSE 0 END, "
		+ "losses = losses + CASE WHEN ? = 'loss' THEN 1 ELSE 0 END, "
		+ "draws = draws + CASE WHEN ? = 'draw' THEN 1 ELSE 0 END, "
		+ "matches = matches + 1 WHERE id = ?;",
		[elo_after, result, result, result, PROFILE_ID]
	):
		_rollback()
		return false
	if not _execute("SELECT changes() AS affected_rows;"):
		_rollback()
		return false
	var update_rows: Array = _database.query_result
	if update_rows.is_empty() or int(update_rows[0].get("affected_rows", 0)) != 1:
		push_error("Could not update the local profile after recording a match.")
		_rollback()
		return false
	if not _execute("COMMIT;"):
		_rollback()
		return false
	return true

func _initialize_schema() -> bool:
	if not _execute("PRAGMA user_version;"):
		return false
	var version_rows: Array = _database.query_result
	if version_rows.is_empty():
		push_error("Could not read the duel database schema version.")
		return false
	var version := int(version_rows[0].get("user_version", -1))
	if version > SCHEMA_VERSION:
		push_error(
			"Duel database schema version %d is newer than supported version %d."
			% [version, SCHEMA_VERSION]
		)
		return false
	if version == SCHEMA_VERSION:
		return true

	if not _execute("BEGIN IMMEDIATE;"):
		return false
	var profile_table_sql := """
		CREATE TABLE IF NOT EXISTS profiles (
			id INTEGER PRIMARY KEY CHECK (id = 1),
			elo INTEGER NOT NULL CHECK (elo >= {minimum_elo}),
			wins INTEGER NOT NULL DEFAULT 0 CHECK (wins >= 0),
			losses INTEGER NOT NULL DEFAULT 0 CHECK (losses >= 0),
			draws INTEGER NOT NULL DEFAULT 0 CHECK (draws >= 0),
			matches INTEGER NOT NULL DEFAULT 0 CHECK (matches >= 0)
		);
	""".format({"minimum_elo": Rules.MIN_ELO})
	if not _execute(profile_table_sql):
		_rollback()
		return false

	var matches_table_sql := """
		CREATE TABLE IF NOT EXISTS matches (
			id INTEGER PRIMARY KEY AUTOINCREMENT,
			profile_id INTEGER NOT NULL REFERENCES profiles(id),
			result TEXT NOT NULL CHECK (result IN ('win', 'loss', 'draw')),
			difficulty INTEGER NOT NULL CHECK (difficulty >= 0 AND difficulty < {difficulty_count}),
			duration_seconds REAL NOT NULL CHECK (duration_seconds >= 0),
			elo_before INTEGER NOT NULL CHECK (elo_before >= {minimum_elo}),
			elo_after INTEGER NOT NULL CHECK (elo_after >= {minimum_elo}),
			played_at TEXT NOT NULL DEFAULT CURRENT_TIMESTAMP
		);
	""".format({
		"difficulty_count": Rules.DIFFICULTIES.size(),
		"minimum_elo": Rules.MIN_ELO
	})
	if not _execute(matches_table_sql):
		_rollback()
		return false
	if not _execute(
		"CREATE INDEX IF NOT EXISTS idx_matches_profile_id "
		+ "ON matches(profile_id, id DESC);"
	):
		_rollback()
		return false
	if not _execute("PRAGMA user_version = %d;" % SCHEMA_VERSION):
		_rollback()
		return false
	if not _execute("COMMIT;"):
		_rollback()
		return false
	return true

func _ensure_profile() -> bool:
	if not _execute("SELECT id FROM profiles WHERE id = ?;", [PROFILE_ID]):
		return false
	if not _database.query_result.is_empty():
		return true

	var profile := _default_profile()
	return _execute(
		"INSERT INTO profiles (id, elo, wins, losses, draws, matches) VALUES (?, ?, ?, ?, ?, ?);",
		[
			PROFILE_ID,
			profile.elo,
			profile.wins,
			profile.losses,
			profile.draws,
			profile.matches
		]
	)

func _default_profile() -> Dictionary:
	return {
		"elo": Rules.STARTING_ELO,
		"wins": 0,
		"losses": 0,
		"draws": 0,
		"matches": 0
	}

func _require_open(operation: String) -> bool:
	if _database != null:
		return true
	push_error("Cannot %s: duel repository is not open." % operation)
	return false

func _execute(statement: String, bindings: Array = []) -> bool:
	var succeeded: bool
	if bindings.is_empty():
		succeeded = _database.query(statement)
	else:
		succeeded = _database.query_with_bindings(statement, bindings)
	if not succeeded:
		push_error("Duel database query failed: %s" % _database.error_message)
	return succeeded

func _rollback() -> void:
	if not _execute("ROLLBACK;"):
		push_error("Could not roll back the duel database transaction.")
