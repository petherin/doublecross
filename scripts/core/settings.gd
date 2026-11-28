extends Node
## Player settings, saved on the device (user://settings.cfg).

signal changed

const PATH := "user://settings.cfg"

var music_volume := 0.7
var sfx_volume := 0.9
var vibration := true
## First person with the rooms next door and moving screens (off for slow phones).
var fp_detail := true
## Calmer screen: no shake, slow motion, film grain, strobing or iris wipes.
var reduced_motion := false
## Hosting: fill the seats nobody joined with bots (at bot_level).
var host_bots := false
var clock_minutes := 6
var bot_level := "medium"
## Computer rivals in a one-player game (1-3).
var bot_count := 1
var last_ip := ""
## Field tips already shown (tip id -> true), so each appears once ever.
var tips_seen := {}
## Codename shown on your agent (blank = AGENT CRIMSON / COBALT).
var player_name := ""
## Match rules, for games this device hosts (see Game.RULES).
var rule_traps := 3
var rule_cases := "usual"
var rule_exit := "shown"
var rule_locks := "on"
## Finished SOLO TRAINING (the menu stops suggesting it).
var trained := false
## Who you play as: "spy", "alien", "monster" or "robot".
var skin := "spy"


func _ready() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(PATH) == OK:
		music_volume = cfg.get_value("audio", "music", music_volume)
		sfx_volume = cfg.get_value("audio", "sfx", sfx_volume)
		vibration = cfg.get_value("game", "vibration", vibration)
		fp_detail = cfg.get_value("game", "fp_detail", fp_detail)
		reduced_motion = cfg.get_value("game", "reduced_motion", reduced_motion)
		host_bots = cfg.get_value("game", "host_bots", host_bots)
		clock_minutes = cfg.get_value("game", "clock_minutes", clock_minutes)
		bot_level = cfg.get_value("game", "bot_level", bot_level)
		bot_count = cfg.get_value("game", "bot_count", bot_count)
		last_ip = cfg.get_value("net", "last_ip", last_ip)
		tips_seen = cfg.get_value("game", "tips_seen", tips_seen)
		player_name = cfg.get_value("game", "player_name", player_name)
		skin = cfg.get_value("game", "skin", skin)
		rule_traps = cfg.get_value("rules", "traps", rule_traps)
		rule_cases = cfg.get_value("rules", "cases", rule_cases)
		rule_exit = cfg.get_value("rules", "exit", rule_exit)
		rule_locks = cfg.get_value("rules", "locks", rule_locks)
		trained = cfg.get_value("game", "trained", trained)
	changed.emit()


## The rules this device sets when it hosts (or plays the bots).
func match_rules() -> Dictionary:
	return {"traps": rule_traps, "cases": rule_cases, "exit": rule_exit, "locks": rule_locks}


func save() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("audio", "music", music_volume)
	cfg.set_value("audio", "sfx", sfx_volume)
	cfg.set_value("game", "vibration", vibration)
	cfg.set_value("game", "fp_detail", fp_detail)
	cfg.set_value("game", "reduced_motion", reduced_motion)
	cfg.set_value("game", "host_bots", host_bots)
	cfg.set_value("game", "clock_minutes", clock_minutes)
	cfg.set_value("game", "bot_level", bot_level)
	cfg.set_value("game", "bot_count", bot_count)
	cfg.set_value("net", "last_ip", last_ip)
	cfg.set_value("game", "tips_seen", tips_seen)
	cfg.set_value("game", "player_name", player_name)
	cfg.set_value("game", "skin", skin)
	cfg.set_value("rules", "traps", rule_traps)
	cfg.set_value("rules", "cases", rule_cases)
	cfg.set_value("rules", "exit", rule_exit)
	cfg.set_value("rules", "locks", rule_locks)
	cfg.set_value("game", "trained", trained)
	cfg.save(PATH)
	changed.emit()


## A short buzz on phones/tablets (if enabled).
func buzz(ms: int) -> void:
	if vibration and OS.has_feature("mobile"):
		Input.vibrate_handheld(ms)
