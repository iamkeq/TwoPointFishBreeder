extends RefCounted
## What you've achieved across every game on this computer (or browser): challenges beaten
## and the prize items they unlocked. Kept in its own file so new games and loads never
## touch it.

const PATH := "user://profile.json"
const Challenges := preload("res://scripts/challenges.gd")

static var _cache: Dictionary = {}


static func data() -> Dictionary:
	if _cache.is_empty():
		_cache = {"challenges": {}}
		if OS.get_cmdline_user_args().has("--unlock-all"):  # testing: everything beaten, nothing saved
			for id in Challenges.LIST:
				_cache["challenges"][id] = {"days": 100, "when": "test"}
		elif FileAccess.file_exists(PATH):
			var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(PATH))
			if parsed is Dictionary and parsed.get("challenges") is Dictionary:
				_cache = parsed
	return _cache


static func _write() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--screenshot"):
			return  # test runs never touch the player's real profile
	var f := FileAccess.open(PATH, FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify(_cache, "\t"))
		f.close()


## Save settings kept in the profile (like the music volume).
static func save_settings() -> void:
	_write()


## Ids of every challenge beaten.
static func beaten() -> Array:
	return data()["challenges"].keys().filter(func(id): return Challenges.LIST.has(id))


static func has_beaten(id: String) -> bool:
	return data()["challenges"].has(id)


## Record a win (keeps the fastest). Returns true if it's the first time.
static func record_win(id: String, days: int) -> bool:
	var c: Dictionary = data()["challenges"]
	var first := not c.has(id)
	if first or days < int(c[id].get("days", 99999)):
		c[id] = {"days": days, "when": Time.get_date_string_from_system()}
	_write()
	return first


static func best_days(id: String) -> int:
	return int(data()["challenges"].get(id, {}).get("days", 0))


## Prize items you may build: one per challenge beaten, plus milestone prizes.
static func unlocked_items() -> Array:
	var out: Array = []
	for id in beaten():
		if Challenges.LIST.has(id) and Challenges.LIST[id].has("unlock"):
			out.append(Challenges.LIST[id]["unlock"])
	for m in Challenges.MILESTONES:
		if String(m[2]) != "" and beaten().size() >= Challenges.milestone_target(m):
			out.append(m[2])
	return out


static func is_unlocked(item_id: String) -> bool:
	return unlocked_items().has(item_id)


## Which challenge (or milestone) unlocks an item: its name, for "Win X to unlock".
static func unlocked_by(item_id: String) -> String:
	for id in Challenges.LIST:
		if Challenges.LIST[id].get("unlock", "") == item_id or Challenges.LIST[id].get("perk", "") == item_id:
			return "the %s challenge" % Challenges.LIST[id]["name"]
	for m in Challenges.MILESTONES:
		if m[2] == item_id:
			return "every challenge"
	return "a challenge"


## Perks you can use: one per challenge beaten that gives one (see Challenges.PERKS).
static func unlocked_perks() -> Array:
	var out: Array = []
	for id in beaten():
		if Challenges.LIST.has(id) and Challenges.LIST[id].has("perk"):
			out.append(Challenges.LIST[id]["perk"])
	return out


static func has_perk(perk_id: String) -> bool:
	return unlocked_perks().has(perk_id)
