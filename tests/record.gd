extends SceneTree
## Headless regression for taunts and the player's case record:
## - taunting shows a speech bubble and counts towards the record;
## - a match counts what you did (takedowns, traps, taunts) and, at the end,
##   files it and hands back the commendations earned for the first time,
##   which the debrief shows; earning one twice doesn't happen;
## - the CASE RECORD screen lists totals and commendations.
##   godot --headless --fixed-fps 60 -s res://tests/record.gd

const Stats = preload("res://scripts/core/stats.gd")
const PATH := "user://test_record.cfg"

var g: Node
var _f := 0
var _failures := 0


func _process(_d: float) -> bool:
	_f += 1
	if _f == 1:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(PATH))
		# Filing missions straight into the record.
		var fresh := Stats.record({"won": true, "escaped": true, "seconds": 150.0, "taken_out": 0, "trapped": 3,
				"own_trap": 1, "skin": "alien", "bots": "hard"}, PATH)
		for title in ["IN FROM THE COLD", "CLEAN GETAWAY", "IN AND OUT", "THE TRAPPER", "HOIST BY YOUR OWN PETARD",
				"TOP OF THE CLASS"]:
			_check(title in fresh, "earned: " + title)
		_check(not "OLD HAND" in fresh and not "MASTER OF DISGUISE" in fresh, "and not ones you haven't earned")
		var again := Stats.record({"won": true, "escaped": true, "seconds": 150.0, "trapped": 3, "skin": "spy"}, PATH)
		_check(again.is_empty(), "each commendation is earned once (%s)" % [again])
		var rec := Stats.load_record(PATH)
		_check(rec["totals"]["missions"] == 2 and rec["totals"]["trapped"] == 6 and rec["totals"]["wins"] == 2,
				"totals add up")
		_check(is_equal_approx(rec["totals"]["fastest"], 150.0), "fastest escape kept")
		var page: String = load("res://scripts/ui/menu.gd").record_text(rec)
		_check(page.contains("✔ [b]THE TRAPPER") and page.contains("☐ OLD HAND"), "the case record lists them")
		DirAccess.remove_absolute(ProjectSettings.globalize_path(PATH))
		# A match: you take out the rival, taunt, and escape.
		g = load("res://scripts/game/game.gd").new()
		g.record_path = PATH
		root.add_child(g)
		g.setup(7, 1, [1, 5], "", 6, {1: "ME", 5: "RIVAL"})
		return false
	if _f == 10:
		var me: Node = g.local_agent
		var rival: Node = g.agent_of(5)
		for a in [me, rival]:
			a.frozen = false
			a.protect_time = 0.0
			a.room = me.room
		rival.position = me.position + Vector2(50, 0)
		rival._target = rival.position
		g.inventories[5]["hp"] = 1
		g.referee.handle_hit(1, 5, "melee")
		g.taunt(1)
	if _f == 12:
		_check(g.local_agent.taunt_time > 0.0 and g.local_agent.taunt_line != "", "a taunt: a speech bubble")
		_check(g.presenter.tally.get("takedowns", 0) == 1 and g.presenter.tally.get("taunts", 0) == 1,
				"the match counts what you do (%s)" % [g.presenter.tally])
		g.game_over(1, "escape")
	if _f == 14:
		_check("IN FROM THE COLD" in g.new_commendations and "CLEAN GETAWAY" in g.new_commendations,
				"at the end, new commendations (%s)" % [g.new_commendations])
		_check(g.hud._end != null and g.hud._end._medals == g.new_commendations, "shown in the debrief")
		var rec := Stats.load_record(PATH)
		_check(rec["totals"].get("takedowns", 0) == 1 and rec["totals"].get("taunts", 0) == 1, "and filed")
		DirAccess.remove_absolute(ProjectSettings.globalize_path(PATH))
		print("record: %s" % ("ok" if _failures == 0 else "%d failure(s)" % _failures))
		g.queue_free()
		quit(0 if _failures == 0 else 1)
		return true
	return false


func _check(ok: bool, what: String) -> void:
	if not ok:
		_failures += 1
		print("FAIL: ", what)
