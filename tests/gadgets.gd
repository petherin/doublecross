extends SceneTree
## Headless regression for the newer gadgets and traps:
## - a glue trap doesn't knock you out or cost you anything, but you can
##   barely move for a while;
## - a smoke bomb hides you (rivals can't target you) and is used up;
## - a planted bug shows who's in its room on your map, from anywhere;
## - decoy intel passes for what you're missing, until you try to leave
##   with it: then it's exposed and gone, and you need the real thing.
##   godot --headless --fixed-fps 60 -s res://tests/gadgets.gd

const World = preload("res://scripts/core/world.gd")

var g: Node
var _f := 0
var _failures := 0
var _x0 := 0.0


func _process(_d: float) -> bool:
	if g == null:
		g = load("res://scripts/game/game.gd").new()
		root.add_child(g)
		g.setup(7, 1, [1, 5], "", 6, {1: "ME", 5: "RIVAL"})
		return false
	_f += 1
	var me: Node = g.local_agent
	var rival: Node = g.agent_of(5)
	var room: Vector2i = me.room
	if _f == 5:
		for a in [me, rival]:
			a.frozen = false
			a.protect_time = 0.0
		# Glue: the rival's trap on furniture you then search.
		var key := _empty_furniture(room)
		g.inventories[1]["items"] = ["CASH"]
		g.referee.handle_trap(5, {"kind": "GLUE", "key": key})
		g.referee.handle_search(1, room, int(key.get_slice(",", 2)))
		_check(me.glue_time > 0.0 and me.ko_time == 0.0, "glue: stuck, not knocked out")
		_check(g.inventories[1]["items"] == ["CASH"] and not g.traps.has(key), "nothing lost, and the trap's used up")
		me.position = World.ROOM.get_center()
		_x0 = me.position.x
	if _f == 35:
		var moved: float = me.position.x - _x0
		var full: float = me.SPEED * 30.0 / 60.0
		_check(moved > 0.0 and moved < full * 0.4, "and can barely move (%.0f of %.0f)" % [moved, full])
		me.glue_time = 0.0
		me.move_input = Vector2.ZERO
		# Smoke bomb.
		g.inventories[1]["gadgets"] = [World.SMOKE]
		g.gadgets.tick()
		_check(g.hud.gadget_button.visible and g.hud.gadget_button.label == "SMOKE", "a SMOKE button while you've one")
		rival.room = room
		rival.position = me.position + Vector2(80, 0)
		rival._target = rival.position
		g.gadgets.use()
	if _f == 37:
		_check(me.hidden_time > 0.0, "smoke: you're hidden")
		_check(g.rival_near(rival, 1.0e9) == null, "rivals can't target you")
		_check(not g.inventories[1]["gadgets"].has(World.SMOKE), "it's used up")
		g.gadgets.tick()
		_check(not g.hud.gadget_button.visible, "and the button's gone")
		me.hidden_time = 0.0
		# Bug: plant it here, walk off, and it hears the rival here.
		g.inventories[1]["gadgets"] = [World.BUG]
		g.gadgets.use()
	if _f == 39:
		_check(g.gadgets.bug_room == room and g.hud.bug_room == room, "bug planted in this room")
		me.room = _other_room(room)
		g.gadgets.tick()
		_check(g.hud.bug_marks == [rival.accent], "your map shows who the bug hears there")
		# Decoy: passes for what you're missing...
		var key := _empty_furniture(room)
		g.contents[key] = World.DECOY
		g.inventories[1]["items"] = ["PASSPORT", "CASH", "KEYCARD"]
		g.inventories[1]["case"] = true
		g.referee.handle_search(1, room, int(key.get_slice(",", 2)))
		var held: Array = g.inventories[1]["items"]
		_check(held.has(World.DECOY + ":MICROFILM"), "a decoy passes for what you're missing (%s)" % [held])
		_check(held.map(World.shown_item).has("MICROFILM") and not g.missing_intel(1).is_empty(),
				"it looks real to you, but it isn't")
		# ...until you try to leave with it.
		g.referee.handle_escape(1)
	if _f == 41:
		_check(not g.over, "no escape with a decoy")
		_check(not g.inventories[1]["items"].any(func(i): return str(i).begins_with(World.DECOY)),
				"it's exposed, and gone")
		g.inventories[1]["items"].append("MICROFILM")
		g.referee.handle_escape(1)
	if _f == 43:
		_check(g.over and g.result["winner"] == 1, "with the real thing, out you go")
		print("gadgets: %s" % ("ok" if _failures == 0 else "%d failure(s)" % _failures))
		g.queue_free()
		quit(0 if _failures == 0 else 1)
		return true
	return false


## (Pushes the stick just before the agents move, after the game reads the
## real, idle, one.)
func _physics_process(_d: float) -> bool:
	if g != null and _f >= 5 and _f < 35:
		g.local_agent.move_input = Vector2.RIGHT
	return false


func _empty_furniture(room: Vector2i) -> String:
	for i in g.world.furniture(room).size():
		var k: String = World.furniture_key(room, i)
		if not g.contents.has(k) and not g.traps.has(k) and not g.world.is_kennel(room, i):
			return k
	return ""


func _other_room(not_this: Vector2i) -> Vector2i:
	for r in g.world.rooms:
		if r != not_this:
			return r
	return not_this


func _check(ok: bool, what: String) -> void:
	if not ok:
		_failures += 1
		print("FAIL: ", what)
