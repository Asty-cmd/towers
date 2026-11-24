class_name SaveStore
extends RefCounted
## Where the profile and match history are kept: a SQLite file through the
## godot-sqlite addon, or memory when `path` is empty or the file can't be
## opened (tests, and a fallback so the game still runs). Callers never know
## which. Profiles and records are plain Dictionaries shaped like the rows of
## SCHEMA below. Always use query_with_bindings for values, never formatting.
## In multiplayer (later) only the host writes; match_actions doubles as a
## replay and desync log.

## Run in order; schema_version stores how many have run. Never edit a step
## that has shipped; append a new one.
const SCHEMA := [
	"""CREATE TABLE IF NOT EXISTS profiles (
		id INTEGER PRIMARY KEY AUTOINCREMENT,
		name TEXT NOT NULL,
		elo INTEGER NOT NULL,
		wins INTEGER NOT NULL DEFAULT 0,
		losses INTEGER NOT NULL DEFAULT 0,
		draws INTEGER NOT NULL DEFAULT 0,
		created_at INTEGER NOT NULL
	)""",
	"""CREATE TABLE IF NOT EXISTS matches (
		id INTEGER PRIMARY KEY AUTOINCREMENT,
		profile_id INTEGER NOT NULL REFERENCES profiles(id),
		level TEXT NOT NULL,
		difficulty TEXT NOT NULL,
		opponent TEXT NOT NULL,
		result TEXT NOT NULL,
		elo_before INTEGER NOT NULL,
		elo_after INTEGER NOT NULL,
		duration REAL NOT NULL,
		seed INTEGER NOT NULL,
		stats TEXT NOT NULL,
		played_at INTEGER NOT NULL
	)""",
	"""CREATE TABLE IF NOT EXISTS match_actions (
		match_id INTEGER NOT NULL REFERENCES matches(id) ON DELETE CASCADE,
		tick INTEGER NOT NULL,
		action TEXT NOT NULL
	)""",
	"CREATE INDEX IF NOT EXISTS matches_by_profile ON matches(profile_id, played_at)",
]

## The old save file written by scenes/troop/duel_main.gd.
const LEGACY_JSON := "user://frontline_duel_profile.json"

var path := ""
var starting_elo := 200

var _db: SQLite
var _memory_profile := {}
var _memory_matches: Array[Dictionary] = []


func _init(database_path := "", elo := 200) -> void:
	path = database_path
	starting_elo = elo


## Opens or creates the database. Returns "" on success, else the error, and
## then keeps working in memory.
func open() -> String:
	if path.is_empty():
		return ""
	# TODO: _db = SQLite.new(); _db.path = path; _db.foreign_keys = true; _db.verbosity_level = SQLite.QUIET
	#       if not _db.open_db(): var error := _db.error_message; _db = null; return error
	#       return _migrate()
	return "SQLite storage is not implemented yet."


func close() -> void:
	if _db:
		_db.close_db()
		_db = null


func is_in_memory() -> bool:
	return _db == null


## {"id", "name", "elo", "wins", "losses", "draws", "created_at"}; created
## with starting_elo on first run.
func load_profile() -> Dictionary:
	if _db == null:
		if _memory_profile.is_empty():
			_memory_profile = _new_profile()
		return _memory_profile
	# TODO: SELECT * FROM profiles ORDER BY id LIMIT 1
	#       none -> INSERT _new_profile() and set its id from _db.last_insert_rowid
	return _new_profile()


func save_profile(profile: Dictionary) -> void:
	if _db == null:
		_memory_profile = profile
		return
	# TODO: UPDATE profiles SET name=?, elo=?, wins=?, losses=?, draws=? WHERE id=?


## `record` is a `matches` row without id (stats as a Dictionary); `history`
## is Match.history. Returns the new match id.
func save_result(record: Dictionary, history: Array[Dictionary]) -> int:
	if _db == null:
		var row := record.duplicate()
		row.id = _memory_matches.size() + 1
		row.actions = history.duplicate(true)
		_memory_matches.append(row)
		return row.id
	# TODO: BEGIN; INSERT INTO matches (...) with stats = var_to_str(record.stats); id = _db.last_insert_rowid
	#       for entry in history: INSERT INTO match_actions (match_id, tick, action) VALUES (id, entry.tick, var_to_str(entry.action))
	#       COMMIT (ROLLBACK on failure)
	return 0


## Newest first.
func history(limit: int) -> Array[Dictionary]:
	if _db == null:
		var newest: Array[Dictionary] = _memory_matches.duplicate()
		newest.reverse()
		return newest.slice(0, limit)
	# TODO: SELECT * FROM matches WHERE profile_id = ? ORDER BY played_at DESC, id DESC LIMIT ?
	#       stats = str_to_var(row.stats)
	return []


## Updates a profile's counters after a match. `score` is Elo.score_for:
## 1.0 win, 0.0 loss, 0.5 draw.
static func apply_result(profile: Dictionary, score: float, elo_after: int) -> void:
	profile.elo = elo_after
	if score >= 1.0:
		profile.wins += 1
	elif score <= 0.0:
		profile.losses += 1
	else:
		profile.draws += 1


## One-time import of LEGACY_JSON. Renames it to *.imported afterwards so it
## never runs twice. Returns true when something was imported.
func import_legacy_json(_legacy_path := LEGACY_JSON) -> bool:
	# TODO: port duel_main.gd _load_profile:
	#   not FileAccess.file_exists(path) -> false; data = JSON.parse_string(text); not a Dictionary -> false
	#   old files used "rating" before "elo": elo = int(data.get("elo", data.get("rating", starting_elo)))
	#   profile = load_profile(); copy elo / wins / losses; save_profile(profile)
	#   DirAccess.rename_absolute(path, path + ".imported"); return true
	return false


## Runs every SCHEMA step newer than schema_version, in one transaction.
func _migrate() -> String:
	# TODO: CREATE TABLE IF NOT EXISTS schema_version (version INTEGER NOT NULL)
	#       current = SELECT version (0 when empty)
	#       BEGIN; run SCHEMA[current..]; store SCHEMA.size(); COMMIT (ROLLBACK + return error on failure)
	return ""


func _new_profile() -> Dictionary:
	return {
		"id": 1, "name": "Player", "elo": starting_elo,
		"wins": 0, "losses": 0, "draws": 0,
		"created_at": int(Time.get_unix_time_from_system()),
	}
