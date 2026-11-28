extends SceneTree
## Headless regression for the host's match rules: traps each agent may have
## set, just one briefcase, and an exit that's off the map until you find it.
## Without rules, matches are as before.
##   godot --headless --fixed-fps 60 -s res://tests/rules.gd

const World = preload("res://scripts/core/world.gd")

var g: Node
var game_script: Script
var plain: Node
var _f := 0
var _failures := 0


func _process(_d: float) -> bool:
	_f += 1
	if _f == 1:
		game_script = load("res://scripts/game/game.gd")
		g = game_script.new()
		root.add_child(g)
		g.setup(7, 1, [1, 5, 6, 7], "", 6, {}, 1, {}, {"traps": 1, "cases": "one", "exit": "hidden"})
		return false
	if _f == 5:
		_check(g.world.briefcases == 1 and g.world.hidden.values().count(World.BRIEFCASE) == 1,
				"just one briefcase in the base")
		_check(g.max_traps == 1, "one trap each")
		var room: Vector2i = g.local_agent.room
		g.referee.handle_trap(1, {"kind": "SPRING", "key": World.furniture_key(room, 0)})
		g.referee.handle_trap(1, {"kind": "SHOCK", "key": World.furniture_key(room, 1)})
		_check(g.traps_owned_by(1) == 1, "and a second won't set")
		_check(not g.hud.exit_known, "the exit's off the map")
		g.local_agent.room = g.world.exit_room
		g._on_room_changed(g.world.exit_room, false)
		_check(g.hud.exit_known, "until you find it")
		g.queue_free()
		plain = game_script.new()
		root.add_child(plain)
		plain.setup(7, 1, [1, 5, 6, 7])
		return false
	if _f == 10:
		_check(plain.world.briefcases == 3 and plain.max_traps == plain.MAX_TRAPS and plain.hud.exit_known,
				"no rules: one briefcase fewer than agents, the usual traps, the exit on the map")
		print("rules: %s" % ("ok" if _failures == 0 else "%d failure(s)" % _failures))
		plain.queue_free()
		quit(0 if _failures == 0 else 1)
		return true
	return false


func _check(ok: bool, what: String) -> void:
	if not ok:
		_failures += 1
		print("FAIL: ", what)
