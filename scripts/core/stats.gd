extends RefCounted
## Your record, kept on this device: totals across every mission you've
## played, and the commendations (achievements) you've earned.
##
## The match tallies what you do as it happens (see EventPresenter), then
## hands it to record() at the end, which adds it to the totals and returns
## any commendations newly earned.

const PATH := "user://record.cfg"
## Every character there is to play as (Agent.SKINS).
const SKINS := ["spy", "alien", "monster", "robot", "gorilla", "ghost", "box"]

## Totals kept: key -> how it's shown on the case record.
const TOTALS := [
	["missions", "Missions"],
	["wins", "Wins"],
	["escapes", "Escapes with the intel"],
	["takedowns", "Rivals taken out"],
	["taken_out", "Times taken out"],
	["trapped", "Rivals caught in your traps"],
	["defused", "Traps defused"],
	["items", "Intel found"],
	["vents", "Air ducts crawled"],
	["slips", "Slips in Nacho's mess"],
	["nacho", "Times Nacho was yours"],
	["taunts", "Taunts"],
]

## id -> [title, how to earn it].
const COMMENDATIONS := {
	"first_win": ["IN FROM THE COLD", "Win a mission."],
	"clean": ["CLEAN GETAWAY", "Escape without being taken out once."],
	"speedy": ["IN AND OUT", "Escape within three minutes."],
	"trapper": ["THE TRAPPER", "Catch three rivals in your traps in one mission."],
	"petard": ["HOIST BY YOUR OWN PETARD", "Walk into your own trap."],
	"bomb_squad": ["BOMB SQUAD", "Defuse ten traps in all."],
	"good_boy": ["GOOD BOY", "Find Nacho in his kennel."],
	"oops": ["WATCH YOUR STEP", "Slip in Nacho's mess."],
	"brawler": ["HEAVYWEIGHT", "Take out 25 rivals in all."],
	"ducts": ["RAT RUN", "Crawl through 20 air ducts in all."],
	"veteran": ["OLD HAND", "Play 25 missions."],
	"lip": ["SMACK TALK", "Taunt 50 times in all."],
	"hard": ["TOP OF THE CLASS", "Beat the hard bots."],
	"disguise": ["MASTER OF DISGUISE", "Win as every one of the seven characters."],
}


## Whether commendation `id` is earned, given the totals `t` (this mission
## included) and this mission's tallies `m`.
static func earned(id: String, t: Dictionary, m: Dictionary) -> bool:
	var escaped: bool = m.get("escaped", false)
	match id:
		"first_win":
			return t.get("wins", 0) >= 1
		"clean":
			return escaped and m.get("taken_out", 0) == 0
		"speedy":
			return escaped and m.get("seconds", 999.0) < 180.0
		"trapper":
			return m.get("trapped", 0) >= 3
		"petard":
			return m.get("own_trap", 0) > 0
		"bomb_squad":
			return t.get("defused", 0) >= 10
		"good_boy":
			return t.get("nacho", 0) >= 1
		"oops":
			return t.get("slips", 0) >= 1
		"brawler":
			return t.get("takedowns", 0) >= 25
		"ducts":
			return t.get("vents", 0) >= 20
		"veteran":
			return t.get("missions", 0) >= 25
		"lip":
			return t.get("taunts", 0) >= 50
		"hard":
			return m.get("won", false) and m.get("bots", "") == "hard"
		"disguise":
			return SKINS.all(func(s): return t.get("won_as_" + s, 0) > 0)
	return false


## Your totals and commendations so far: {"totals": {...}, "earned": {id: unix time}}.
static func load_record(path := PATH) -> Dictionary:
	var cfg := ConfigFile.new()
	var out := {"totals": {}, "earned": {}}
	if cfg.load(path) == OK:
		out["totals"] = cfg.get_value("record", "totals", {})
		out["earned"] = cfg.get_value("record", "earned", {})
	return out


## Adds one finished mission (`m`: this match's tallies, plus "won",
## "escaped", "seconds", "skin" and "bots") to the record; returns the
## titles of commendations earned for the first time.
static func record(m: Dictionary, path := PATH) -> Array:
	var rec := load_record(path)
	var t: Dictionary = rec["totals"]
	t["missions"] = t.get("missions", 0) + 1
	for key in m:
		if m[key] is int:
			t[key] = t.get(key, 0) + m[key]
	if m.get("won", false):
		t["wins"] = t.get("wins", 0) + 1
		var as_key := "won_as_" + str(m.get("skin", "spy"))
		t[as_key] = t.get(as_key, 0) + 1
	if m.get("escaped", false):
		t["escapes"] = t.get("escapes", 0) + 1
		var best: float = t.get("fastest", INF)
		t["fastest"] = minf(best, m.get("seconds", INF))
	var fresh := []
	for id in COMMENDATIONS:
		if not rec["earned"].has(id) and earned(id, t, m):
			rec["earned"][id] = int(Time.get_unix_time_from_system())
			fresh.append(COMMENDATIONS[id][0])
	var cfg := ConfigFile.new()
	cfg.set_value("record", "totals", t)
	cfg.set_value("record", "earned", rec["earned"])
	cfg.save(path)
	return fresh
