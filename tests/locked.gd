extends SceneTree
## Headless regression for the secure room:
## - its doors don't let you in without the real KEYCARD (and say so), but
##   do with it; anyone inside can always leave;
## - the KEYCARD never ends up locked inside: not when scattered, and not
##   swapped out of full hands in there;
## - bots without the KEYCARD don't plan routes or searches into it;
## - a host can turn it off.
##   godot --headless --fixed-fps 60 -s res://tests/locked.gd

const World = preload("res://scripts/core/world.gd")

var g: Node
var game_script: Script
var _f := 0
var _failures := 0
var _push := Vector2.ZERO
var _bumps := 0
var _outside := Vector2i.ZERO
var _into := 0


func _process(_d: float) -> bool:
	if g == null:
		game_script = load("res://scripts/game/game.gd")
		g = game_script.new()
		root.add_child(g)
		g.setup(7, 1, [1, 5], "", 6, {1: "ME", 5: "RIVAL"})
		return false
	_f += 1
	var me: Node = g.local_agent
	var sr: Vector2i = g.world.secure_room
	if _f == 3:
		_check(sr.x >= 0, "there's a secure room")
		for a in g.agents:
			a.frozen = false
		me.door_locked.connect(func(): _bumps += 1)
		# Stand in a neighbouring room, by the door into it, and walk at it.
		for d in World.DIR_VEC:
			var n: Vector2i = sr - World.DIR_VEC[d]
			if g.world.rooms.has(n):
				_outside = n
				_into = d
				break
		_stand_by_door(me, _outside, _into)
		_push = Vector2(World.DIR_VEC[_into])
	if _f == 40:
		_check(me.room == _outside and _bumps > 0, "no KEYCARD: the door won't open, and says so")
		me.has_keycard = true
		_stand_by_door(me, _outside, _into)
	if _f == 80:
		_check(me.room == sr, "with the KEYCARD, in you go")
		me.has_keycard = false
		var back: int = World.OPPOSITE[_into]
		_stand_by_door(me, sr, back)
		_push = Vector2(World.DIR_VEC[back])
	if _f == 120:
		_push = Vector2.ZERO
		_check(me.room == _outside, "and anyone can leave")
		# Scattered (say, when taken out in there): never locked inside.
		var inside := 0
		for i in 30:
			var before: Dictionary = g.contents.duplicate()
			g.referee._hide_somewhere(World.KEYCARD, sr)
			for k in g.contents:
				if not before.has(k):
					inside += 1 if k.begins_with("%d,%d," % [sr.x, sr.y]) else 0
					g.contents.erase(k)
		_check(inside == 0, "a scattered KEYCARD never lands in the secure room")
		# Hands full, holding only the KEYCARD, searching in there: you keep it.
		var key := World.furniture_key(sr, 0)
		g.contents[key] = "CASH"
		g.traps.erase(key)
		g.inventories[1]["items"] = [World.KEYCARD]
		g.inventories[1]["case"] = false
		g.referee.handle_search(1, sr, 0)
		_check(g.inventories[1]["items"] == [World.KEYCARD] and g.contents.get(key) == "CASH",
				"full hands in there: you can't swap the KEYCARD for what you find")
		# Bots without it keep out.
		var b: Node = load("res://scripts/game/bot.gd").new()
		b.set_physics_process(false)
		g.add_child(b)
		var bot_agent: Node = g.agent_of(5)
		b.setup(g, bot_agent, 5, "hard")
		bot_agent.room = _outside
		bot_agent.has_keycard = false
		_check(b._targets_in(sr).is_empty(), "bots without the KEYCARD don't plan searches in there")
		var step: Dictionary = b._route_step(_outside, sr)
		_check(not (step.get("type", "") == "door" and step["dir"] == _into), "nor walk at its door")
		bot_agent.has_keycard = true
		_check(not b._targets_in(sr).is_empty(), "with it, they do")
		# The host's rule turns it off.
		var off: Node = game_script.new()
		root.add_child(off)
		off.setup(7, 1, [1, 5], "", 6, {}, 1, {}, {"locks": "off"})
		_check(off.world.secure_room.x < 0, "a host can do without it")
		off.queue_free()
		print("locked: %s" % ("ok" if _failures == 0 else "%d failure(s)" % _failures))
		g.queue_free()
		quit(0 if _failures == 0 else 1)
		return true
	return false


## (Pushes the stick just before the agents move.)
func _physics_process(_d: float) -> bool:
	if g != null and g.local_agent:
		g.local_agent.move_input = _push
	return false


func _stand_by_door(a: Node, room: Vector2i, dir: int) -> void:
	a.room = room
	var half := World.ROOM.size / 2.0 - Vector2(a.RADIUS + 6.0, a.RADIUS + 6.0)
	a.position = World.ROOM.get_center() + Vector2(World.DIR_VEC[dir]) * half
	a._target = a.position


func _check(ok: bool, what: String) -> void:
	if not ok:
		_failures += 1
		print("FAIL: ", what)
