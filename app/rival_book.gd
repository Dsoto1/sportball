extends RefCounted
## Local exhibition history. Keys are player IDs, never a batting slot or
## position. A substitution can take a rivalry off the field.
const FILE := "user://sportball-rivals-v1.cfg"
const DUEL := "duel"
const WALL := "wall"
const PLATE := "plate"
const TANDEM := "tandem"
const BONUS := 10
var _data := ConfigFile.new()
var _file: String
var _dirty := false


func _init(path := "") -> void:
	_file = path
	if path != "" and FileAccess.file_exists(path) and _data.load(path) != OK:
		push_warning("Rival history unavailable. Keeping this session in memory.")
		_data.clear()
		_file = ""


func save() -> void:
	if not _dirty or _file == "":
		return
	var temp := _file + ".tmp"
	if _data.save(temp) != OK or DirAccess.rename_absolute(temp, _file) != OK:
		push_warning("Unable to save rival history. Keeping this session in memory.")
		_file = ""
	_dirty = false


func _read(section: String, a: StringName, b: StringName) -> int:
	var n: Variant = _data.get_value(section, "%s.%s" % [a, b], 0)
	return clampi(n, -99999, 99999) if n is int else 0


func _write(section: String, a: StringName, b: StringName, n: int) -> void:
	_data.set_value(section, "%s.%s" % [a, b], n)
	_dirty = true


## Signed streak of decisive results. Walks, ordinary outs and fouls
## leave a challenge open until a hit or K changes the balance.
func duel(batter: StringName, pitcher: StringName, hit: bool) -> bool:
	if batter == &"" or pitcher == &"":
		return false
	var before := _read(DUEL, batter, pitcher)
	var side := 1 if hit else -1
	_write(DUEL, batter, pitcher, side * (1 + maxi(0, side * before)))
	return side * before < 0


func deny(kind: String, runner: StringName, defender: StringName) -> void:
	if runner != &"" and defender != &"":
		_write(kind, runner, defender, 1 + _read(kind, runner, defender))


## Only active opponents count. Robberies need extra bases, plate tags
## need a run that counts. A reply closes the outstanding challenge.
func reply(kind: String, runner: StringName, defense: Dictionary) -> bool:
	var answered := false
	for id: StringName in defense.values():
		if _read(kind, runner, id) > 0:
			_write(kind, runner, id, 0)
			answered = true
	return answered


func matchup(batter: StringName, pitcher: StringName, defense: Dictionary) -> Dictionary:
	for kind in [WALL, PLATE]:
		for id: StringName in defense.values():
			var n := _read(kind, batter, id)
			if n > 0:
				return {"kind": kind, "opponent": id, "count": n}
	var record := _read(DUEL, batter, pitcher)
	if record == 0:
		return {}
	return {"kind": DUEL, "opponent": pitcher, "count": record}


## Require the feed, the return throw and both force outs. A catch and
## appeal, a rundown or an error never earn a shared turn.
static func clean_turn(o: PlayOutcome) -> bool:
	if o.outs.size() != 2 or o.throws.size() != 2 or not o.errors.is_empty():
		return false
	for i in 2:
		var leg := o.throws[i]
		if o.outs[i].kind != PlayOutcome.OUT_FORCE or o.outs[i].base != 2 - i or leg.base != 2 - i:
			return false
		if leg.get("wild", false) or leg.get("no_look", "") == "early":
			return false
	return true


func turn(a: StringName, b: StringName) -> int:
	if a == b or a == &"" or b == &"":
		return 0
	if String(a) > String(b):
		return turn(b, a)
	var count := _read(TANDEM, a, b) + 1
	_write(TANDEM, a, b, count)
	return count


## Observe the settled exhibition play once. The game still owns the
## outcome, lineup, scoring and order of throws.
func observe(o: PlayOutcome, bip: BallInPlay, state: MatchState) -> Dictionary:
	var replies := {}
	var record := {"answers": replies, "partner": -1, "turns": 0}
	var defense: Dictionary = state.defense[state.fielding_team()]
	var batter := bip.batter_id
	if o.is_hit():
		if duel(batter, state.pitcher(state.fielding_team()), true):
			replies[batter] = "HIT BACK"
		if o.kind != PlayOutcome.KIND_SINGLE and reply(WALL, batter, defense):
			replies[batter] = "WALL PAYBACK"
	for runner in o.runs:
		if reply(PLATE, runner, defense):
			replies[runner] = "PLATE PAYBACK"
	var f := bip.fielding
	if f == null or not f.has_fielder() or f.fielder_index >= bip.fielders.size():
		return record
	var first := f.fielder_index
	var id := bip.fielders[first].player_id
	if f.is_wall_jump and f.caught_in_air and o.outs.any(func(out: Dictionary) -> bool: return out.kind == PlayOutcome.OUT_CATCH):
		deny(WALL, batter, id)
	var covers := FieldLayout.cover_assignments(bip.tuning, first)
	for out in o.outs:
		if out.base == 4 and out.kind == PlayOutcome.OUT_TAG:
			var receiver := first
			for leg in o.throws:
				if leg.arrival <= out.time and not leg.get("wild", false):
					receiver = covers.get(leg.base, first)
			deny(PLATE, out.runner_id, bip.fielders[receiver].player_id)
	if clean_turn(o) and covers.has(2):
		var pivot: int = covers[2]
		record.turns = turn(id, bip.fielders[pivot].player_id)
		record.partner = first if o.throws[1].get("no_look", "") == "clean" else pivot
	return record
